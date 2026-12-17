import AppKit
import Combine
import ServiceManagement
import SwiftUI
import WebKit

@MainActor
final class ClockController: NSObject, ObservableObject, NSApplicationDelegate {
    @Published private(set) var settings: ClockSettings
    private let defaults: UserDefaults
    let alarm: ClockAlarm
    @Published var settingsTab = ClockSettingsTab.appearance
    private var alarmWindow: NSWindow?
    @Published private(set) var loginEnabled = false
    @Published private(set) var loginMessage = ""
    var draggingClock = false
    private var window: ClockWindow?
    private var preferencesWindow: NSWindow?
    private var web: WKWebView?
    private var rendererHost: NSView?
    private let silhouetteMask = CAShapeLayer()
    private var clockHitPath: CGPath?
    private var lastClip: ClipState?
    private struct ClipState: Equatable {
        var size: CGSize
        var rotation: Double
        var tilt: Double
        var shadow: Bool
    }
    private var navigation: LocalNavigation?
    private var menuItem: NSStatusItem?
    private var observers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []
    private var localMouse: Any?
    private var globalMouse: Any?
    private var ready = false
    private var asleep = false
    private var waitingForRenderer = false
    private var pendingRenderer = false
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.settings = ClockSettings.load(from: defaults)
        self.alarm = ClockAlarm(defaults: defaults)
        super.init()
    }
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        applyActivationPolicy()
        createWindow()
        installMenu()
        addObservers()
        updateLoginStatus()
        applyWindowSettings(reposition: true)
        alarm.onRingChanged = { [weak self] ringing in self?.showAlarmIndicator(ringing) }
        alarm.check()
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        observers.forEach(NotificationCenter.default.removeObserver)
        workspaceObservers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        removeMouseMonitors()
        alarm.invalidate()
        settings.save(to: defaults)
    }
    
    private func applyActivationPolicy() {
        let policy: NSApplication.ActivationPolicy = settings.showInDock ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
    }
    
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? { makeMenu() }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }
    
    private func createWindow() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        let initial = NSRect(x: 0, y: 0, width: settings.size, height: settings.size)
        let container = NSView(frame: initial)
        let host = NSView(frame: container.bounds)
        host.autoresizingMask = [.width, .height]
        host.wantsLayer = true
        host.layer?.masksToBounds = false
        let renderer = WKWebView(frame: host.bounds, configuration: configuration)
        renderer.wantsLayer = true
        silhouetteMask.fillColor = NSColor.black.cgColor
        renderer.layer?.mask = silhouetteMask
        host.addSubview(renderer)
        rendererHost = host
        renderer.autoresizingMask = [.width, .height]
        renderer.underPageBackgroundColor = .clear
        if #available(macOS 13.3, *) { renderer.isInspectable = false }
        let interaction = ClockInteraction(frame: container.bounds)
        interaction.autoresizingMask = [.width, .height]
        interaction.owner = self
        container.addSubview(host)
        container.addSubview(interaction)
        let clockWindow = ClockWindow(contentRect: initial, styleMask: [.borderless], backing: .buffered, defer: false)
        clockWindow.isOpaque = false
        clockWindow.backgroundColor = .clear
        clockWindow.hasShadow = false
        clockWindow.hidesOnDeactivate = false
        clockWindow.isReleasedWhenClosed = false
        clockWindow.acceptsMouseMovedEvents = true
        clockWindow.contentView = container
        clockWindow.contextClick = { [weak self, weak interaction] event in
            guard let self, let interaction, !self.settings.clickThrough,
                  self.clockHitPath?.contains(event.locationInWindow) == true else { return false }
            interaction.presentContextMenu(event)
            return true
        }
        clockWindow.animationBehavior = .none
        window = clockWindow
        web = renderer
        updateSilhouette()
        
        let delegate = LocalNavigation()
        delegate.onReady = { [weak self] in
            self?.ready = true
            self?.updateRenderer()
        }
        navigation = delegate
        renderer.navigationDelegate = delegate
        if let page = Bundle.main.url(forResource: "Clock", withExtension: "html") {
            delegate.allowLocalizedFile = page
            let rules = """
            [{"trigger":{"url-filter":"^https?://"},"action":{"type":"block"}}]
            """
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: "SwissClockOffline", encodedContentRuleList: rules
            ) { [weak renderer] list, _ in
                guard let renderer else { return }
                if let list { renderer.configuration.userContentController.add(list) }
                renderer.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
            }
        }
    }
    
    private func addObservers() {
        let listen: (Notification.Name, @escaping @MainActor () -> Void) -> Void = { name, callback in
            let token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { callback() }
            }
            self.observers.append(token)
        }
        listen(NSApplication.didChangeScreenParametersNotification) { [weak self] in
            self?.applyWindowSettings(reposition: true)
        }
        listen(.NSSystemClockDidChange) { [weak self] in
            self?.updateRenderer()
            self?.alarm.check()
        }
        listen(.NSSystemTimeZoneDidChange) { [weak self] in
            self?.updateRenderer()
            self?.alarm.timeZoneChanged()
        }
        let center = NSWorkspace.shared.notificationCenter
        for (name, sleeping) in [(NSWorkspace.willSleepNotification, true), (NSWorkspace.didWakeNotification, false)] {
            workspaceObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.asleep = sleeping
                    self?.updateRenderer()
                    if sleeping { self?.alarm.stop() }
                    else { self?.alarm.check() }
                }
            })
        }
        workspaceObservers.append(center.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateHitBehavior() }
        })
    }
    
    private func update(_ change: (inout ClockSettings) -> Void) {
        var next = settings
        change(&next)
        next.normalize()
        guard next != settings else { return }
        let previous = settings
        settings = next
        settings.save(to: defaults)
        if next.showInDock != previous.showInDock { applyActivationPolicy() }
        if next.visible != previous.visible || next.level != previous.level || next.allSpaces != previous.allSpaces || next.opacity != previous.opacity || next.clickThrough != previous.clickThrough {
            applyWindowSettings(reposition: false)
        }
        updateRenderer()
        updateMenuLabels()
    }
    
    func set<Value>(_ key: WritableKeyPath<ClockSettings, Value>, _ value: Value) {
        update { $0[keyPath: key] = value }
    }
    
    private func preferredScreen() -> NSScreen? {
        if let wanted = settings.displayIdentifier,
           let matching = NSScreen.screens.first(where: { screenIdentifier($0) == wanted }) { return matching }
        if let x = settings.originX, let y = settings.originY,
           let matching = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: x, y: y)) }) { return matching }
        return NSScreen.main ?? NSScreen.screens.first
    }
    
    private func applyWindowSettings(reposition: Bool) {
        guard let window else { return }
        let level: NSWindow.Level
        switch settings.level {
        case .desktop:
            // Finder owns a screen-filling layer at desktopIconWindow. The clock
            // must sit just above it for clock-face gestures, below normal apps.
            level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        case .normal: level = .normal
        case .floating: level = .floating
        }
        window.level = level
        var behavior: NSWindow.CollectionBehavior = [.ignoresCycle]
        if settings.level == .desktop { behavior.insert(.stationary) }
        if settings.allSpaces { behavior.formUnion([.canJoinAllSpaces, .fullScreenAuxiliary]) }
        window.collectionBehavior = behavior
        window.alphaValue = settings.opacity
        if reposition, let screen = preferredScreen() {
            let frame = screen.visibleFrame
            let rememberedScreen = settings.displayIdentifier == nil || settings.displayIdentifier == screenIdentifier(screen)
            let x = rememberedScreen ? (settings.originX ?? frame.maxX - settings.size - 30) : frame.maxX - settings.size - 30
            let y = rememberedScreen ? (settings.originY ?? frame.maxY - settings.size - 25) : frame.maxY - settings.size - 25
            let size = min(settings.size, frame.width, frame.height)
            window.setFrame(clampedClockFrame(NSRect(x: x, y: y, width: size, height: size), to: frame), display: true)
        }
        if settings.visible {
            window.orderFrontRegardless()
            if settings.clickThrough { removeMouseMonitors() }
            else { addMouseMonitors() }
        } else {
            window.orderOut(nil)
            removeMouseMonitors()
        }
        updateSilhouette()
        updateHitBehavior()
        updateRenderer()
    }
    
    func setSize(_ requested: Double) {
        guard let window else { return }
        let center = NSPoint(x: window.frame.midX, y: window.frame.midY)
        let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) ?? preferredScreen()
        let fixed = min(max(requested, 130), 720)
        let size = screen.map { min(fixed, Double($0.visibleFrame.width), Double($0.visibleFrame.height)) } ?? fixed
        var frame = NSRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
        if let screen { frame = clampedClockFrame(frame, to: screen.visibleFrame) }
        window.setFrame(frame, display: true)
        update {
            $0.size = fixed
            $0.originX = frame.minX
            $0.originY = frame.minY
            $0.displayIdentifier = screen.flatMap(screenIdentifier)
        }
        updateSilhouette()
        updateHitBehavior()
    }
    
    func rememberCurrentPosition() {
        guard let window else { return }
        var frame = window.frame
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? window.screen ?? preferredScreen()
        if let screen {
            frame = clampedClockFrame(frame, to: screen.visibleFrame)
            window.setFrame(frame, display: true)
        }
        update {
            $0.originX = frame.minX
            $0.originY = frame.minY
            $0.displayIdentifier = screen.flatMap(screenIdentifier)
        }
    }
    
    func setView(rotation: Double, tilt: Double) {
        update { $0.rotation = rotation; $0.tilt = tilt }
    }
    
    func resetView() { setView(rotation: 0, tilt: 0) }
    func resetPosition() {
        update { $0.originX = nil; $0.originY = nil; $0.displayIdentifier = nil }
        applyWindowSettings(reposition: true)
    }
    func resetSize() { setSize(ClockSettings().size) }
    
    func resetSettings() {
        if loginEnabled { setLogin(false) }
        alarm.reset()
        update { $0 = ClockSettings() }
        applyWindowSettings(reposition: true)
    }
    
    private func addMouseMonitors() {
        guard globalMouse == nil, localMouse == nil else { return }
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        globalMouse = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            // AppKit runs monitor callbacks on the main thread. Update the hit
            // state before the next button-down, rather than enqueueing a task.
            MainActor.assumeIsolated { self?.updateHitBehavior() }
        }
        localMouse = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated { self?.updateHitBehavior() }
            return event
        }
    }
    
    private func removeMouseMonitors() {
        if let localMouse { NSEvent.removeMonitor(localMouse) }
        if let globalMouse { NSEvent.removeMonitor(globalMouse) }
        localMouse = nil
        globalMouse = nil
    }
    
    func updateHitBehavior() {
        guard let window else { return }
        if settings.clickThrough || !settings.visible { setIgnoring(true); return }
        if draggingClock { setIgnoring(false); return }
        let pointer = window.convertPoint(fromScreen: NSEvent.mouseLocation)
        setIgnoring(clockHitPath?.contains(pointer) != true)
    }
    
    private func setIgnoring(_ value: Bool) {
        if window?.ignoresMouseEvents != value { window?.ignoresMouseEvents = value }
    }

    private func updateSilhouette() {
        guard let web, let host = rendererHost else { return }
        let bounds = web.bounds
        let next = ClipState(size: bounds.size, rotation: settings.rotation,
                             tilt: settings.tilt, shadow: settings.shadows)
        guard next != lastClip, bounds.width > 0, bounds.height > 0 else { return }
        lastClip = next
        let flipped = web.layer?.isGeometryFlipped ?? false
        let path = projectedClockPath(size: next.size, yaw: next.rotation, pitch: next.tilt, flipped: flipped)
        clockHitPath = projectedClockPath(size: next.size, yaw: next.rotation, pitch: next.tilt, flipped: false)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        silhouetteMask.frame = bounds
        silhouetteMask.path = path
        host.layer?.shadowPath = projectedClockPath(size: next.size, yaw: next.rotation,
                                                    pitch: next.tilt, flipped: host.layer?.isGeometryFlipped ?? false)
        host.layer?.shadowColor = NSColor.black.cgColor
        host.layer?.shadowOpacity = next.shadow ? 0.32 : 0
        host.layer?.shadowRadius = bounds.width * 0.027
        host.layer?.shadowOffset = CGSize(width: 0, height: -bounds.width * 0.019)
        CATransaction.commit()
    }

    private func updateRenderer() {
        updateSilhouette()
        updateHitBehavior()
        guard ready, let web else { return }
        if waitingForRenderer { pendingRenderer = true; return }
        let payload: [String: Any] = [
            "rotation": settings.rotation, "tilt": settings.tilt,
            "shadows": settings.shadows, "reflections": settings.reflections,
            "seconds": settings.seconds, "swiss": settings.swiss,
            "fps": settings.fps, "paused": asleep || !settings.visible,
            "nativeShadow": true, "dialStyle": settings.dialStyle.rawValue,
            "locale": Bundle.main.preferredLocalizations.first ?? "en"
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else { return }
        waitingForRenderer = true
        web.evaluateJavaScript("window.swissClock?.configure(\(json))") { [weak self] _, _ in
            guard let self else { return }
            self.waitingForRenderer = false
            if self.pendingRenderer {
                self.pendingRenderer = false
                self.updateRenderer()
            }
        }
    }
    
    private func installMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "clock", accessibilityDescription: "TaktAtlas")
        item.button?.toolTip = "TaktAtlas"
        menuItem = item
        updateMenuLabels()
    }
    
    private func updateMenuLabels() {
        menuItem?.button?.image = NSImage(systemSymbolName: alarm.ringing ? "alarm.fill" : "clock",
                                         accessibilityDescription: alarm.ringing ? L("alarmRinging") : "TaktAtlas")
        menuItem?.menu = makeMenu()
    }
    
    private func showAlarmIndicator(_ ringing: Bool) {
        updateMenuLabels()
        if !ringing {
            alarmWindow?.orderOut(nil)
            return
        }
        let host = NSHostingController(rootView: AlarmRingingView(stop: { [weak self] in self?.alarm.stop() }))
        let panel = NSPanel(contentViewController: host)
        panel.styleMask = [.titled, .nonactivatingPanel]
        panel.title = L("alarm")
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.center()
        alarmWindow = panel
        panel.orderFrontRegardless()
    }
    
    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        func add(_ title: String, _ selector: Selector, check: Bool? = nil, shortcut: String = "") {
            let item = NSMenuItem(title: L(title), action: selector, keyEquivalent: shortcut)
            item.target = self
            if let check { item.state = check ? .on : .off }
            menu.addItem(item)
        }
        add(settings.visible ? "hideClock" : "showClock", #selector(toggleClock))
        add("settings", #selector(openSettings), shortcut: ",")
        add("alarmSettings", #selector(openAlarmSettings))
        if alarm.ringing { add("alarmStop", #selector(stopAlarm)) }
        menu.addItem(.separator())
        add("resetView", #selector(menuResetView))
        add("resetPosition", #selector(menuResetPosition))
        add("resetSize", #selector(menuResetSize))
        add("lockPosition", #selector(toggleLock), check: settings.locked)
        add("clickThrough", #selector(toggleClickThrough), check: settings.clickThrough)
        add("showInDock", #selector(toggleDock), check: settings.showInDock)
        add("login", #selector(toggleLogin), check: loginEnabled)
        menu.addItem(.separator())
        add("about", #selector(showAbout))
        add("quit", #selector(quit), shortcut: "q")
        return menu
    }
    
    @objc private func toggleClock() { set(\.visible, !settings.visible) }
    @objc private func menuResetView() { resetView() }
    @objc private func menuResetPosition() { resetPosition() }
    @objc private func menuResetSize() { resetSize() }
    @objc private func toggleLock() { set(\.locked, !settings.locked) }
    @objc private func toggleClickThrough() { set(\.clickThrough, !settings.clickThrough) }
    @objc private func toggleDock() { set(\.showInDock, !settings.showInDock) }
    @objc private func toggleLogin() { setLogin(!loginEnabled) }
    @objc private func quit() { NSApp.terminate(self) }
    
    @objc private func stopAlarm() { alarm.stop() }
    
    @objc private func openAlarmSettings() {
        settingsTab = .alarm
        openSettings()
    }
    
    @objc func openSettings() {
        if preferencesWindow == nil {
            let host = NSHostingController(rootView: SettingsView(controller: self))
            let window = NSWindow(contentViewController: host)
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.title = L("settings")
            window.isReleasedWhenClosed = false
            window.center()
            preferencesWindow = window
        }
        updateLoginStatus()
        NSApp.activate()
        preferencesWindow?.makeKeyAndOrderFront(nil)
    }
    
    @objc private func showAbout() {
        NSApp.activate()
        var options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: "TaktAtlas",
            .credits: NSAttributedString(string: L("tagline") + "\n\nSchrotty74")
        ]
        if let tag = Bundle.main.object(forInfoDictionaryKey: "TaktAtlasReleaseTag") as? String {
            options[.applicationVersion] = tag
        }
        NSApp.orderFrontStandardAboutPanel(options: options)
    }
    
    func updateLoginStatus() {
        let status = SMAppService.mainApp.status
        loginEnabled = status == .enabled || status == .requiresApproval
        if status == .requiresApproval { loginMessage = L("loginApproval") }
        else { loginMessage = "" }
        updateMenuLabels()
    }
    
    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            updateLoginStatus()
        } catch {
            updateLoginStatus()
            loginMessage = L("loginUnavailable")
        }
    }
    
    func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }
}

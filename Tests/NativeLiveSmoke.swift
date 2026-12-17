import AppKit

@main
struct NativeLiveSmoke {
    @MainActor static func main() {
        let suite = "SwissClock.live-selftest.\(UUID().uuidString)"
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        guard let defaults = UserDefaults(suiteName: suite) else { fatalError("No disposable test defaults") }
        var initial = ClockSettings()
        initial.visible = false
        initial.save(to: defaults)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let controller = ClockController(defaults: defaults)
        controller.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        guard let window = NSApplication.shared.windows.first(where: { $0 is ClockWindow }) as? ClockWindow else {
            fatalError("Missing real AppKit clock window")
        }

        func clickMenu(_ action: String) {
            guard let item = controller.makeMenu().items.first(where: {
                $0.action.map(NSStringFromSelector) == action
            }), let selector = item.action else { fatalError("Missing menu action \(action)") }
            precondition(app.sendAction(selector, to: item.target, from: item))
        }

        precondition(!window.isVisible && window.ignoresMouseEvents)
        precondition(app.activationPolicy() == .accessory && !controller.settings.showInDock)
        clickMenu("toggleDock")
        precondition(app.activationPolicy() == .regular && controller.settings.showInDock)
        guard let dockMenu = controller.applicationDockMenu(app) else { fatalError("Missing Dock menu") }
        precondition(dockMenu.items.contains { $0.action.map(NSStringFromSelector) == "openSettings" })
        clickMenu("toggleDock")
        precondition(app.activationPolicy() == .accessory && !controller.settings.showInDock)
        clickMenu("toggleClock")
        precondition(window.isVisible && !window.isOpaque && window.backgroundColor == .clear)
        precondition(window.level.rawValue > Int(CGWindowLevelForKey(.desktopIconWindow)))
        precondition(window.level.rawValue < NSWindow.Level.normal.rawValue)
        guard let overlay = window.contentView?.subviews.last as? ClockInteraction else { fatalError("Missing gesture surface") }
        precondition(window.contentView?.hitTest(NSPoint(x: 120, y: 120)) === overlay)
        let frameBeforeDrag = window.frame
        func mouse(_ type: NSEvent.EventType, _ at: NSPoint, flags: NSEvent.ModifierFlags = [], count: Int = 1) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: at, modifierFlags: flags, timestamp: 0,
                               windowNumber: window.windowNumber, context: nil,
                               eventNumber: 0, clickCount: count, pressure: 1)!
        }
        let start = NSPoint(x: 130, y: 130)
        guard let menu = overlay.menu(for: mouse(.rightMouseDown, start)) else { fatalError("Missing context menu") }
        precondition(menu.items.contains { $0.action.map(NSStringFromSelector) == "openSettings" })
        precondition(menu.items.contains { $0.action.map(NSStringFromSelector) == "toggleClickThrough" })
        precondition(menu.items.contains { $0.action.map(NSStringFromSelector) == "toggleLogin" })
        var routed: [NSEvent.EventType] = []
        let actualContextClick = window.contextClick
        window.contextClick = { event in routed.append(event.type); return true }
        window.sendEvent(mouse(.rightMouseDown, start))
        window.sendEvent(mouse(.leftMouseDown, start, flags: .control))
        precondition(routed == [.rightMouseDown, .leftMouseDown])
        window.contextClick = actualContextClick
        let finish = NSPoint(x: 91, y: 95)
        overlay.mouseDown(with: mouse(.leftMouseDown, start))
        overlay.mouseDragged(with: mouse(.leftMouseDragged, finish))
        precondition(window.frame.origin == NSPoint(x: frameBeforeDrag.minX - 39, y: frameBeforeDrag.minY - 35))
        overlay.mouseUp(with: mouse(.leftMouseUp, start))
        precondition(controller.settings.originX == window.frame.minX)
        let frameBeforeRotate = window.frame
        overlay.mouseDown(with: mouse(.leftMouseDown, start, flags: .option))
        overlay.mouseDragged(with: mouse(.leftMouseDragged, NSPoint(x: 250, y: 180), flags: .option))
        precondition(abs(controller.settings.rotation - 1) < 0.001 && abs(controller.settings.tilt - 0.4) < 0.001)
        precondition(window.frame == frameBeforeRotate)
        overlay.mouseUp(with: mouse(.leftMouseUp, start, flags: .option))
        overlay.mouseDown(with: mouse(.leftMouseDown, start, count: 2))
        precondition(controller.settings.rotation == 0 && controller.settings.tilt == 0)
        controller.setView(rotation: .pi, tilt: -0.5)
        precondition(controller.settings.tiltMagnitude == 0.5)
        controller.set(\.tiltMagnitude, 0.8)
        precondition(controller.settings.tilt == -0.8)
        controller.set(\.tiltMagnitude, 5.7)
        precondition(controller.settings.tilt == -5.7 && controller.settings.tiltMagnitude == 5.7)
        controller.set(\.rotation, 0)
        controller.set(\.tiltMagnitude, 0)
        precondition(controller.settings.rotation == 0 && controller.settings.tilt == 0)
        precondition(window.frame == frameBeforeRotate)
        controller.set(\.locked, true)
        overlay.mouseDown(with: mouse(.leftMouseDown, start))
        overlay.mouseDragged(with: mouse(.leftMouseDragged, finish))
        precondition(window.frame == frameBeforeRotate)
        overlay.mouseUp(with: mouse(.leftMouseUp, start))
        controller.set(\.locked, false)
        clickMenu("toggleClickThrough")
        precondition(controller.settings.clickThrough && window.ignoresMouseEvents)
        clickMenu("toggleClickThrough")
        precondition(!controller.settings.clickThrough)
        controller.setView(rotation: .pi, tilt: 0.3)
        clickMenu("menuResetView")
        precondition(controller.settings.rotation == 0 && controller.settings.tilt == 0)
        controller.setSize(400)
        clickMenu("menuResetSize")
        precondition(controller.settings.size == 290)
        controller.set(\.allSpaces, true)
        precondition(window.collectionBehavior.contains(.canJoinAllSpaces))
        controller.set(\.level, .floating)
        precondition(window.level == .floating)
        clickMenu("toggleClock")
        precondition(!window.isVisible && window.ignoresMouseEvents)
        controller.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification))
        print("PASS: AppKit live window, desktop above Finder/below apps, synthetic drag/rotation/double-click and lock, right/Control context route, runtime Dock toggle, menu recovery, Spaces flag, no login change")
    }
}

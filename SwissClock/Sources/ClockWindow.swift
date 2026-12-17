import AppKit
import WebKit

// Keep this projection in sync with the horizontal/vertical rendering in Clock.html.
func projectedClockPath(size: CGSize, yaw input: Double, pitch: Double, flipped: Bool) -> CGPath {
    let pi = Double.pi
    func snapNearZero(_ value: Double) -> Double { abs(value) < 1e-12 ? 0 : value }
    let nx = snapNearZero(sin(input))
    let ny = snapNearZero(-sin(pitch) * cos(input))
    let nz = snapNearZero(cos(pitch) * cos(input))
    let sign: Double = nz < 0 ? -1 : 1
    let x = sign * nx
    let y = sign * ny
    let z = max(0.0001, abs(nz))
    let rotation = atan2(y,x)
    let halfSpan = 95*hypot(x,y)
    let scale = min(size.width,size.height)*0.425/500
    let path = CGMutablePath()
    for side in 0...1 {
        for step in 0...64 {
            let t = (side == 0 ? pi/2 : -pi/2) + pi*Double(step)/64
            let a = (side == 0 ? -halfSpan : halfSpan) + 500*z*cos(t)
            let b = 500*sin(t)
            let px = a*cos(rotation)-b*sin(rotation)
            let py = a*sin(rotation)+b*cos(rotation)
            let point = CGPoint(x:size.width/2+scale*px, y:size.height/2+(flipped ? scale*py : -scale*py))
            if side == 0 && step == 0 { path.move(to:point) } else { path.addLine(to:point) }
        }
    }
    path.closeSubpath()
    return path
}


final class ClockWindow: NSWindow {
    var contextClick: ((NSEvent) -> Bool)?
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    
    override func sendEvent(_ event: NSEvent) {
        let controlClick = event.type == .leftMouseDown && event.modifierFlags.contains(.control)
        if (event.type == .rightMouseDown || controlClick),
           contextClick?(event) == true { return }
        super.sendEvent(event)
    }
}

@MainActor
final class LocalNavigation: NSObject, WKNavigationDelegate {
    var onReady: (() -> Void)?
    var allowLocalizedFile: URL?
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        onReady?()
    }
    
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        let target = navigationAction.request.url?.standardizedFileURL
        let valid = target?.isFileURL == true && target == allowLocalizedFile?.standardizedFileURL
        decisionHandler(valid ? .allow : .cancel)
    }
}

final class ClockInteraction: NSView {
    weak var owner: ClockController?
    private var startMouse = NSPoint.zero
    private var startWindow = NSPoint.zero
    private var startAngles = NSPoint.zero
    private var rotating = false
    
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    
    override func mouseDown(with event: NSEvent) {
        guard let owner, let window else { return }
        if event.clickCount == 2 { owner.resetView(); return }
        startMouse = window.convertPoint(toScreen: event.locationInWindow)
        startWindow = window.frame.origin
        startAngles = NSPoint(x: owner.settings.rotation, y: owner.settings.tilt)
        rotating = event.modifierFlags.contains(.option)
        owner.draggingClock = true
    }
    
    override func mouseDragged(with event: NSEvent) {
        guard let owner, owner.draggingClock, !owner.settings.locked, let window else { return }
        let current = window.convertPoint(toScreen: event.locationInWindow)
        let dx = current.x - startMouse.x
        let dy = current.y - startMouse.y
        if rotating {
            owner.setView(rotation: startAngles.x + dx / 120, tilt: startAngles.y + dy / 125)
        } else {
            window.setFrameOrigin(NSPoint(x: startWindow.x + dx, y: startWindow.y + dy))
        }
    }
    
    override func mouseUp(with event: NSEvent) {
        guard let owner else { return }
        if owner.draggingClock && !rotating { owner.rememberCurrentPosition() }
        owner.draggingClock = false
        owner.updateHitBehavior()
    }
    
    override func menu(for event: NSEvent) -> NSMenu? { owner?.makeMenu() }
    
    override func rightMouseDown(with event: NSEvent) {
        presentContextMenu(event)
    }
    
    func presentContextMenu(_ event: NSEvent) {
        guard let menu = menu(for: event) else { return }
        menu.popUp(positioning: nil, at: convert(event.locationInWindow, from: nil), in: self)
    }
    
    override func scrollWheel(with event: NSEvent) {
        guard let owner, !owner.settings.locked, event.momentumPhase == [] else { return }
        owner.setSize(owner.settings.size * exp(event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.0025 : 0.035)))
    }
    
    override func magnify(with event: NSEvent) {
        guard let owner, !owner.settings.locked else { return }
        owner.setSize(owner.settings.size * (1 + event.magnification))
    }
}

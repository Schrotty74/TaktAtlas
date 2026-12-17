import AppKit
import Foundation

@main
struct NativeSmoke {
    static func main() {
        let suite = "SwissClock.selftest.\(UUID().uuidString)"
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        guard let defaults = UserDefaults(suiteName: suite) else { fatalError("No disposable test defaults") }
        precondition(ClockSettings.load(from: defaults) == ClockSettings())

        var settings = ClockSettings()
        settings.size = 571.5
        settings.opacity = 0.61
        settings.rotation = 2.3
        settings.tilt = -0.5
        settings.shadows = false
        settings.reflections = false
        settings.dialStyle = .calendar
        settings.seconds = false
        settings.swiss = false
        settings.fps = 60
        settings.allSpaces = true
        settings.showInDock = true
        settings.locked = true
        settings.clickThrough = true
        settings.level = .floating
        settings.visible = false
        settings.originX = -672.5
        settings.originY = 904
        settings.displayIdentifier = "test-display"
        settings.save(to: defaults)
        precondition(settings == ClockSettings.load(from: defaults), "All settings must round-trip")
        var legacy = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as! [String: Any]
        legacy.removeValue(forKey: "dialChoice")
        legacy.removeValue(forKey: "dockChoice")
        let older = try! JSONDecoder().decode(ClockSettings.self, from: JSONSerialization.data(withJSONObject: legacy))
        precondition(older.dialStyle == .classic && !older.showInDock && older.tilt == -0.5 && older.size == 571.5 && older.originX == -672.5, "Previous preferences must migrate intact")
        let reloaded = ClockSettings.load(from: defaults)
        precondition(reloaded.dialStyle == .calendar)
        settings.dialStyle = .classic
        settings.save(to: defaults)
        precondition(ClockSettings.load(from: defaults).dialStyle == .classic)
        
        settings.size = 9999
        settings.opacity = -.infinity
        settings.tilt = 24
        settings.fps = 75
        settings.rotation = -.pi
        settings.normalize()
        precondition(settings.size == 720 && settings.opacity == 1 && settings.tilt == 24.truncatingRemainder(dividingBy: 2 * .pi) && settings.fps == 30 && settings.rotation == .pi)
        
        let secondMonitor = NSRect(x: -1280, y: -120, width: 1280, height: 900)
        let offscreen = NSRect(x: -1300, y: 1200, width: 290, height: 290)
        let frame = clampedClockFrame(offscreen, to: secondMonitor)
        precondition(secondMonitor.contains(frame) && frame.size == offscreen.size)
        let oversized = clampedClockFrame(NSRect(x: 0, y: 0, width: 3000, height: 4000), to: secondMonitor)
        precondition(oversized == secondMonitor)
        print("PASS: defaults, all-setting persistence, angle/size normalization, offscreen and oversized frame clamps")
    }
}

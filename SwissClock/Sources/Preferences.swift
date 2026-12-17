import AppKit
import Combine

enum ClockLevel: String, CaseIterable, Identifiable, Codable {
    case desktop, normal, floating
    var id: String { rawValue }
    var title: String { L(rawValue) }
}

enum ClockDial: String, CaseIterable, Identifiable {
    case classic, calendar
    var id: String { rawValue }
    var title: String { L(rawValue == "classic" ? "dialClassic" : "dialCalendar") }
}

enum ClockSettingsTab: Hashable {
    case appearance, time, alarm, desktop
}

struct ClockSettings: Equatable, Codable {
    var size = 290.0
    var opacity = 1.0
    var rotation = 0.0
    var tilt = 0.0
    var tiltMagnitude: Double {
        get { abs(tilt) }
        set {
            guard newValue.isFinite else { return }
            if newValue <= 0 { tilt = 0 }
            else { tilt = min(newValue, (2 * .pi) - 0.001) * (tilt < 0 ? -1 : 1) }
        }
    }
    var shadows = true
    var reflections = true
    private var dialChoice: String?
    var dialStyle: ClockDial {
        get { dialChoice.flatMap(ClockDial.init(rawValue:)) ?? .classic }
        set { dialChoice = newValue == .classic ? nil : newValue.rawValue }
    }
    var seconds = true
    var swiss = true
    var fps = 30
    var allSpaces = false
    private var dockChoice: Bool?
    var showInDock: Bool {
        get { dockChoice ?? false }
        set { dockChoice = newValue ? true : nil }
    }
    var locked = false
    var clickThrough = false
    var level = ClockLevel.desktop
    var visible = true
    var originX: Double?
    var originY: Double?
    var displayIdentifier: String?
    
    mutating func normalize() {
        size = min(max(size.isFinite ? size : 290, 130), 720)
        opacity = min(max(opacity.isFinite ? opacity : 1, 0.15), 1)
        rotation = (rotation.isFinite ? rotation : 0).truncatingRemainder(dividingBy: 2 * .pi)
        if rotation < 0 { rotation += 2 * .pi }
        tilt = (tilt.isFinite ? tilt : 0).truncatingRemainder(dividingBy: 2 * .pi)
        if ![15, 30, 60].contains(fps) { fps = 30 }
    }
    
    static func load(from defaults: UserDefaults) -> Self {
        guard let data = defaults.data(forKey: "SwissClockSettings"),
              var value = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        value.normalize()
        return value
    }
    
    func save(to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: "SwissClockSettings")
    }
}

func L(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: key, table: nil)
}

func screenIdentifier(_ screen: NSScreen) -> String? {
    guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
          let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue() else { return nil }
    return CFUUIDCreateString(nil, uuid) as String
}

func clampedClockFrame(_ frame: NSRect, to screen: NSRect) -> NSRect {
    let width = min(frame.width, screen.width)
    let height = min(frame.height, screen.height)
    return NSRect(x: min(max(frame.minX, screen.minX), screen.maxX - width),
                  y: min(max(frame.minY, screen.minY), screen.maxY - height),
                  width: width, height: height)
}

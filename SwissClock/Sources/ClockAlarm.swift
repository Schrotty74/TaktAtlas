import AppKit
import Combine
import SwiftUI

struct AlarmConfiguration: Codable, Equatable {
    var enabled = false
    var minuteOfDay = 7 * 60
    var daily = false
    var nextFire: Date?
    var lastConsumed: Date?
    
    var hour: Int { minuteOfDay / 60 }
    var minute: Int { minuteOfDay % 60 }
}

@MainActor
final class ClockAlarm: ObservableObject {
    @Published private(set) var configuration: AlarmConfiguration
    @Published private(set) var ringing = false
    var onRingChanged: ((Bool) -> Void)?
    private let defaults: UserDefaults
    private let playSound: (() -> Void)?
    private static let key = "SwissClockAlarmConfiguration"
    private var scheduleTimer: Timer?
    private var ringTimer: Timer?
    private var stopTimer: Timer?
    private let sound = NSSound(named: NSSound.Name("Glass"))
    
    init(defaults: UserDefaults, playSound: (() -> Void)? = nil) {
        self.defaults = defaults
        self.playSound = playSound
        let stored = defaults.data(forKey: Self.key).flatMap {
            try? JSONDecoder().decode(AlarmConfiguration.self, from: $0)
        }
        if let stored, (0..<1440).contains(stored.minuteOfDay) { configuration = stored }
        else { configuration = AlarmConfiguration() }
    }
    
    func setEnabled(_ enabled: Bool, now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) {
        var next = configuration
        next.enabled = enabled
        if enabled {
            next.lastConsumed = nil
            next.nextFire = nextDate(for: next, after: now, calendar: calendar)
            if next.nextFire == nil { next.enabled = false }
        } else {
            next.nextFire = nil
            stop()
        }
        save(next)
        armTimer()
    }
    
    func setDaily(_ daily: Bool, now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) {
        var next = configuration
        next.daily = daily
        if next.enabled { next.nextFire = nextDate(for: next, after: now, calendar: calendar) }
        save(next)
        armTimer()
    }
    
    func setTime(hour: Int, minute: Int, now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) {
        guard (0..<24).contains(hour), (0..<60).contains(minute) else { return }
        var next = configuration
        guard next.minuteOfDay != hour * 60 + minute else { return }
        next.minuteOfDay = hour * 60 + minute
        next.lastConsumed = nil
        if next.enabled { next.nextFire = nextDate(for: next, after: now, calendar: calendar) }
        save(next)
        armTimer()
    }
    
    func timeZoneChanged(now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) {
        guard configuration.enabled else { return }
        var next = configuration
        next.nextFire = nextDate(for: next, after: now, calendar: calendar)
        save(next)
        armTimer()
    }
    
    // Wake, launch, clock adjustments and the timer all go through this path.
    // Commit the consumed occurrence before sound, so another event cannot ring it twice.
    func check(now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) {
        guard configuration.enabled else { armTimer(); return }
        var next = configuration
        guard let occurrence = next.nextFire else {
            next.nextFire = nextDate(for: next, after: now, calendar: calendar)
            if next.nextFire == nil { next.enabled = false }
            save(next)
            armTimer()
            return
        }
        guard occurrence <= now else { armTimer(); return }
        let shouldRing = SwissClockAlarm.due(scheduled: occurrence, now: now)
        next.lastConsumed = occurrence
        if next.daily {
            next.nextFire = nextDate(for: next, after: now, calendar: calendar)
        } else {
            next.enabled = false
            next.nextFire = nil
        }
        if next.nextFire == nil { next.enabled = false }
        save(next)
        armTimer()
        if shouldRing { startRinging() }
    }
    
    private func nextDate(for state: AlarmConfiguration, after reference: Date, calendar: Calendar) -> Date? {
        guard let candidate = SwissClockAlarm.next(after: reference, hour: state.hour, minute: state.minute, calendar: calendar)
        else { return nil }
        if state.daily, let last = state.lastConsumed, calendar.isDate(candidate, inSameDayAs: last) {
            guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: last)) else { return nil }
            return SwissClockAlarm.next(after: tomorrow.addingTimeInterval(-0.001), hour: state.hour, minute: state.minute, calendar: calendar)
        }
        return candidate
    }
    
    private func save(_ value: AlarmConfiguration) {
        configuration = value
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: Self.key) }
    }
    
    private func armTimer() {
        scheduleTimer?.invalidate()
        scheduleTimer = nil
        guard configuration.enabled, let date = configuration.nextFire else { return }
        let timer = Timer(fire: max(date, Date().addingTimeInterval(0.1)), interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        scheduleTimer = timer
    }
    
    private func chime() {
        if let playSound { playSound(); return }
        if let sound {
            if !sound.isPlaying { sound.play() }
        } else { NSSound.beep() }
    }
    
    private func startRinging() {
        guard !ringing else { return }
        ringing = true
        onRingChanged?(true)
        chime()
        let repeatSound = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.chime() }
        }
        RunLoop.main.add(repeatSound, forMode: .common)
        ringTimer = repeatSound
        let safetyStop = Timer(timeInterval: 90, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        RunLoop.main.add(safetyStop, forMode: .common)
        stopTimer = safetyStop
    }
    
    func stop() {
        ringTimer?.invalidate()
        ringTimer = nil
        stopTimer?.invalidate()
        stopTimer = nil
        sound?.stop()
        guard ringing else { return }
        ringing = false
        onRingChanged?(false)
    }
    
    func reset() {
        invalidate()
        save(AlarmConfiguration())
    }
    
    func invalidate() {
        scheduleTimer?.invalidate()
        scheduleTimer = nil
        stop()
    }
}

struct AlarmSettingsView: View {
    @ObservedObject var alarm: ClockAlarm
    
    private var time: Binding<Date> {
        Binding {
            let calendar = Calendar.autoupdatingCurrent
            return calendar.date(from: DateComponents(year: 2001, month: 2, day: 1, hour: alarm.configuration.hour, minute: alarm.configuration.minute)) ?? Date()
        } set: { value in
            let components = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: value)
            if let hour = components.hour, let minute = components.minute {
                alarm.setTime(hour: hour, minute: minute)
            }
        }
    }
    
    var body: some View {
        Form {
            Section(L("alarm")) {
                Toggle(L("alarmEnabled"), isOn: Binding(
                    get: { alarm.configuration.enabled },
                    set: { alarm.setEnabled($0) }
                ))
                DatePicker(L("alarmTime"), selection: time, displayedComponents: .hourAndMinute)
                Picker(L("alarmRepeat"), selection: Binding(
                    get: { alarm.configuration.daily },
                    set: { alarm.setDaily($0) }
                )) {
                    Text(L("alarmOnce")).tag(false)
                    Text(L("alarmDaily")).tag(true)
                }
                if let target = alarm.configuration.nextFire, alarm.configuration.enabled {
                    LabeledContent(L("alarmNext")) {
                        Text(target, format: .dateTime.weekday().hour().minute())
                    }
                }
                if alarm.ringing {
                    Button(L("alarmStop"), action: alarm.stop)
                        .controlSize(.large)
                        .buttonStyle(.borderedProminent)
                }
            }
            Section {
                Text(L("alarmSleepHint")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct AlarmRingingView: View {
    var stop: () -> Void
    
    var body: some View {
        VStack(spacing: 17) {
            Image(systemName: "alarm.fill")
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text(L("alarmRinging")).font(.title2.bold())
            Button(L("alarmStop"), action: stop)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding(28)
        .frame(width: 290, height: 185)
    }
}

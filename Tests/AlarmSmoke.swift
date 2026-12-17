import Foundation

@main
struct AlarmSmoke {
    @MainActor static func main() {
        let suite = "SwissClock.alarm-selftest.\(UUID().uuidString)"
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let defaults = UserDefaults(suiteName: suite)!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Vienna")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 5))!
        let seven = now.addingTimeInterval(7200)
        var chimeCount = 0
        let alarm = ClockAlarm(defaults: defaults) { chimeCount += 1 }
        defer { alarm.invalidate() }
        precondition(!alarm.configuration.enabled && !alarm.ringing && chimeCount == 0)
        
        alarm.setEnabled(true, now: now, calendar: calendar)
        precondition(alarm.configuration.nextFire == seven)
        alarm.check(now: seven.addingTimeInterval(-1), calendar: calendar)
        precondition(chimeCount == 0)
        alarm.check(now: seven, calendar: calendar)
        precondition(alarm.ringing && chimeCount == 1 && !alarm.configuration.enabled)
        alarm.check(now: seven.addingTimeInterval(1), calendar: calendar)
        precondition(chimeCount == 1)
        alarm.stop()
        precondition(!alarm.ringing)
        
        alarm.setDaily(true, now: now, calendar: calendar)
        alarm.setEnabled(true, now: now, calendar: calendar)
        alarm.check(now: seven.addingTimeInterval(240), calendar: calendar)
        precondition(chimeCount == 2 && alarm.ringing && alarm.configuration.enabled)
        alarm.stop()
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: seven)!
        precondition(alarm.configuration.nextFire == tomorrow)
        
        alarm.invalidate()
        let relaunched = ClockAlarm(defaults: defaults) { chimeCount += 1 }
        defer { relaunched.invalidate() }
        precondition(relaunched.configuration.nextFire == tomorrow)
        relaunched.check(now: seven.addingTimeInterval(240), calendar: calendar)
        precondition(chimeCount == 2)
        relaunched.check(now: tomorrow.addingTimeInterval(301), calendar: calendar)
        precondition(chimeCount == 2 && !relaunched.ringing)
        precondition(relaunched.configuration.nextFire == calendar.date(byAdding: .day, value: 1, to: tomorrow))
        relaunched.setEnabled(false, now: now, calendar: calendar)
        precondition(relaunched.configuration.nextFire == nil)
        relaunched.reset()
        precondition(relaunched.configuration == AlarmConfiguration())
        print("PASS: default off, single/daily repeats, before/exact due, 4-min catch-up, 5-min cutoff, no duplicate, restart, stop/reset; no audible alarm")
    }
}

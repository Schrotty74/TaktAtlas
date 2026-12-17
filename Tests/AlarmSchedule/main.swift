import Foundation

var vienna = Calendar(identifier: .gregorian)
vienna.timeZone = TimeZone(identifier: "Europe/Vienna")!
let iso = ISO8601DateFormatter()
func date(_ s: String) -> Date { iso.date(from: s)! }
func next(_ start: String, _ h: Int, _ m: Int) -> Date? {
    SwissClockAlarm.next(after: date(start), hour: h, minute: m, calendar: vienna)
}
func expect(_ start: String, _ h: Int, _ m: Int, _ expected: String) {
    let n = next(start, h, m)
    precondition(n == date(expected), "From \(start), got \(String(describing: n)); expected \(expected)")
}
expect("2026-01-03T08:29:59+01:00", 8, 30, "2026-01-03T08:30:00+01:00")
expect("2026-01-03T08:30:00+01:00", 8, 30, "2026-01-04T08:30:00+01:00")
expect("2026-01-03T23:59:59+01:00", 0, 0, "2026-01-04T00:00:00+01:00")
expect("2026-03-29T01:55:00+01:00", 2, 30, "2026-03-29T03:00:00+02:00")
expect("2026-03-29T03:01:00+02:00", 2, 30, "2026-03-30T02:30:00+02:00")
expect("2026-10-25T02:20:00+02:00", 2, 30, "2026-10-25T02:30:00+02:00")
expect("2026-10-25T02:45:00+02:00", 2, 30, "2026-10-26T02:30:00+01:00")
expect("2026-10-25T02:10:00+01:00", 2, 30, "2026-10-26T02:30:00+01:00")
precondition(next("2026-01-03T08:29:59+01:00", 24, 0) == nil)
precondition(next("2026-01-03T08:29:59+01:00", 1, 60) == nil)
let slot = date("2026-01-03T08:30:00+01:00")
for (offset, shouldFire) in [(-0.1, false), (0, true), (15, true), (300, true), (300.001, false)] {
    precondition(SwissClockAlarm.due(scheduled: slot, now: slot.addingTimeInterval(offset)) == shouldFire)
}
precondition(!SwissClockAlarm.due(scheduled: nil, now: slot))
precondition(!SwissClockAlarm.due(scheduled: slot, now: slot, grace: -1))
print("17 alarm calendar assertions passed")

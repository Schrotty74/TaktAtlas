import Foundation

/// Local wall-clock scheduling only. The caller persists a scheduled slot and
/// consumes it before delivering audio, so wake/relaunch cannot fire it twice.
enum SwissClockAlarm {
    static func next(
        after date: Date,
        hour: Int,
        minute: Int,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Date? {
        guard (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }

        // Calculate at most one occurrence per civil day. On a spring gap,
        // use the first valid wall-clock time after the gap. On a fall fold,
        // use only the first matching time, even if queried between folds.
        let midnight = calendar.startOfDay(for: date)
        for offset in 0...2 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: midnight),
                  let occurrence = calendar.date(
                    bySettingHour: hour, minute: minute, second: 0,
                    of: day, matchingPolicy: .nextTime,
                    repeatedTimePolicy: .first, direction: .forward
                  ),
                  calendar.isDate(occurrence, inSameDayAs: day)
            else { continue }
            if occurrence > date { return occurrence }
        }
        return nil
    }

    /// Fires at the scheduled slot or up to the inclusive grace period later.
    /// Older slots are missed, not replayed. Dates before a slot never fire.
    static func due(scheduled: Date?, now: Date, grace: TimeInterval = 300) -> Bool {
        guard let scheduled, grace.isFinite, grace >= 0 else { return false }
        let delay = now.timeIntervalSince(scheduled)
        return delay >= 0 && delay <= grace
    }
}

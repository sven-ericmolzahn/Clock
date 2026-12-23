import Foundation

/// The hours of one day as seen from here, for places in other time zones.
/// All times are minutes since local midnight.
enum DayTimeline {
    static let minutesPerDay = 24 * 60
    static let workHours = 9..<17
    static let wakingHours = 7..<22

    enum Phase: Equatable { case night, awake, work }

    struct Segment: Equatable {
        let start: Int
        let end: Int
        let phase: Phase
    }

    struct Place {
        let name: String
        /// Difference to local time.
        let offset: Int
    }

    struct SharedHours: Equatable {
        let names: [String]
        let start: Int
        /// May exceed `minutesPerDay` when the hours run past local midnight.
        let end: Int
    }

    static func phase(at minute: Int, offset: Int) -> Phase {
        let hour = wrap(minute + offset) / 60
        if workHours.contains(hour) { return .work }
        return wakingHours.contains(hour) ? .awake : .night
    }

    /// The day split at every full local hour and wherever the phase changes, which
    /// falls between full hours for places like India (UTC+5:30).
    static func segments(offset: Int) -> [Segment] {
        var result: [Segment] = []
        for start in stride(from: 0, to: minutesPerDay, by: 15) {
            let phase = phase(at: start, offset: offset)
            if let last = result.last, last.phase == phase, start % 60 != 0 {
                result[result.count - 1] = Segment(start: last.start, end: start + 15, phase: phase)
            } else {
                result.append(Segment(start: start, end: start + 15, phase: phase))
            }
        }
        return result
    }

    /// Working hours that several places have in common: largest group first, then longest.
    static func sharedWorkHours(_ places: [Place]) -> [SharedHours] {
        let slots = Array(stride(from: 0, to: minutesPerDay, by: 15))
        let working = slots.map { slot in
            Set(places.indices.filter { phase(at: slot, offset: places[$0].offset) == .work })
        }

        var result: [(group: Set<Int>, hours: SharedHours)] = []
        for group in Set(working.filter { $0.count > 1 }) {
            var runs: [(start: Int, end: Int)] = []
            for (slot, set) in zip(slots, working) where group.isSubset(of: set) {
                if let last = runs.last, last.end == slot {
                    runs[runs.count - 1].end = slot + 15
                } else {
                    runs.append((slot, slot + 15))
                }
            }
            // Hours that continue after midnight are one stretch, not two.
            if runs.count > 1, runs[0].start == 0, runs[runs.count - 1].end == minutesPerDay {
                runs[runs.count - 1].end += runs[0].end
                runs.removeFirst()
            }
            let names = group.sorted().map { places[$0].name }
            result += runs.map { (group, SharedHours(names: names, start: $0.start, end: $0.end)) }
        }
        return result.sorted {
            if $0.group.count != $1.group.count { return $0.group.count > $1.group.count }
            let (a, b) = ($0.hours.end - $0.hours.start, $1.hours.end - $1.hours.start)
            return a != b ? a > b : $0.hours.start < $1.hours.start
        }.map(\.hours)
    }

    static func wrap(_ minute: Int) -> Int {
        ((minute % minutesPerDay) + minutesPerDay) % minutesPerDay
    }
}

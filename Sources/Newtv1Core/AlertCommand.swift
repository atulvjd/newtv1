import Foundation

public enum AlertRepeat: String, Codable, Sendable { case once, daily, weekdays }
public struct AlertSchedule: Equatable, Codable, Sendable {
    public let title: String
    public let date: Date
    public let repetition: AlertRepeat
    public let timeZone: String
    public init(title: String, date: Date, repetition: AlertRepeat = .once, timeZone: String = TimeZone.current.identifier) {
        self.title = title; self.date = date; self.repetition = repetition; self.timeZone = timeZone
    }
    public var summary: String {
        let formatter = DateFormatter(); formatter.dateStyle = .medium; formatter.timeStyle = .short
        formatter.timeZone = TimeZone(identifier: timeZone)
        return "\(title) · \(formatter.string(from: date)) · \(timeZone) · \(repetition.rawValue)"
    }
    public func next(after now: Date) -> Date? {
        if date > now { return date }
        guard repetition != .once else { return nil }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: timeZone) ?? .current
        let clock = calendar.dateComponents([.hour, .minute, .second], from: date)
        var cursor = now
        for _ in 0..<8 {
            guard let next = calendar.nextDate(after: cursor, matching: clock, matchingPolicy: .nextTime, repeatedTimePolicy: .first) else { return nil }
            if repetition != .weekdays || (2...6).contains(calendar.component(.weekday, from: next)) { return next }
            cursor = next
        }
        return nil
    }
}

public enum AlertCommand: Equatable, Codable, Sendable {
    case create(AlertSchedule), cancel(String), snooze(String, Int), show
    public var summary: String {
        switch self {
        case .create(let schedule): return "Schedule alert: " + schedule.summary
        case .cancel(let title): return "Cancel Newtv1 alert “\(title)”"
        case .snooze(let title, let minutes): return "Snooze Newtv1 alert “\(title)” for \(minutes) minutes"
        case .show: return "Show Newtv1 alerts"
        }
    }
    public static func parse(_ text: String, now: Date = Date(), calendar input: Calendar = .current) throws -> Self? {
        let lower = text.lowercased()
        if ["show reminders", "show alarms", "show alerts", "upcoming reminders"].contains(lower) { return .show }
        for prefix in ["cancel reminder ", "cancel alarm ", "cancel alert "] where lower.hasPrefix(prefix) {
            let title = String(text.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
            guard !title.isEmpty else { throw CommandError.invalid("Name the alert to cancel.") }
            return .cancel(title)
        }
        for prefix in ["snooze reminder ", "snooze alarm ", "snooze alert "] where lower.hasPrefix(prefix) {
            let rest = String(text.dropFirst(prefix.count))
            guard let range = rest.range(of: " for ", options: [.backwards, .caseInsensitive]),
                  let minutes = CommandParser.number(String(rest[range.upperBound...]).lowercased().replacingOccurrences(of: " minutes", with: "").replacingOccurrences(of: " minute", with: "")), (1...1440).contains(minutes), !rest[..<range.lowerBound].isEmpty else {
                throw CommandError.invalid("Try “snooze reminder Tea for ten minutes” (1–1440 minutes).")
            }
            return .snooze(String(rest[..<range.lowerBound]), minutes)
        }
        var title: String
        var timing: String
        if lower.hasPrefix("remind me "), !lower.hasPrefix("remind me to "), let range = text.range(of: " to ", options: .caseInsensitive) {
            timing = String(text[text.index(text.startIndex, offsetBy: 10)..<range.lowerBound]); title = String(text[range.upperBound...])
        } else if lower.hasPrefix("remind me to ") {
            let rest = String(text.dropFirst(13))
            let markers = [" tomorrow at ", " today at ", " every day at ", " every weekday at ", " at "]
            guard let range = markers.compactMap({ rest.range(of: $0, options: [.backwards, .caseInsensitive]) }).min(by: { $0.lowerBound < $1.lowerBound }) else { return nil }
            title = String(rest[..<range.lowerBound]); timing = String(rest[range.lowerBound...]).trimmingCharacters(in: .whitespaces)
        } else {
            let prefixes = ["set an alarm for ", "set alarm for ", "set an alarm ", "set alarm ", "wake me "]
            guard let prefix = prefixes.first(where: lower.hasPrefix) else { return nil }
            title = "Alarm"; timing = String(text.dropFirst(prefix.count))
            if let name = timing.range(of: " called ", options: [.backwards, .caseInsensitive]) {
                title = String(timing[name.upperBound...]); timing = String(timing[..<name.lowerBound])
            }
            timing = timing.lowercased()
            if timing.range(of: #"^(\d{1,2}|[a-z]+)(:\d{2})?\s*(am|pm)?$"#, options: [.regularExpression, .caseInsensitive]) != nil {
                timing = "at " + timing
            }
            if timing.range(of: #"^\d+ (seconds?|minutes?|hours?)$"#, options: .regularExpression) != nil { return nil }
            // Relative durations remain handled by the legacy typed command.
            if !timing.contains("at "), !timing.hasPrefix("tomorrow"), !timing.hasPrefix("today") { return nil }
        }
        title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 200 else { throw CommandError.invalid("Use an alert title of 1–200 characters.") }
        timing = timing.lowercased().trimmingCharacters(in: .whitespaces)
        let calendar = input
        var repetition = AlertRepeat.once
        var dayOffset: Int? = nil
        for (prefix, offset, repeatValue) in [("tomorrow at ", 1, AlertRepeat.once), ("today at ", 0, .once), ("every day at ", 0, .daily), ("every weekday at ", 0, .weekdays), ("at ", -1, .once)] where timing.hasPrefix(prefix) {
            timing = String(timing.dropFirst(prefix.count)); dayOffset = offset; repetition = repeatValue; break
        }
        guard let dayOffset else { throw CommandError.invalid("Try “remind me tomorrow at 7 am to call Dad” or “remind me every day at 6 pm to exercise”.") }
        let pattern = #"^(\d{1,2}|[a-z]+)(?::(\d{2}))?\s*(am|pm)?$"#
        let regex = try NSRegularExpression(pattern: pattern)
        guard let match = regex.firstMatch(in: timing, range: NSRange(timing.startIndex..., in: timing)) else { throw CommandError.invalid("Use a clock time such as 7 am, 6:30 pm, or 19:00.") }
        func group(_ index: Int) -> String? { Range(match.range(at: index), in: timing).map { String(timing[$0]) } }
        guard var hour = group(1).flatMap(CommandParser.number), let minute = Int(group(2) ?? "0"), (0...59).contains(minute) else { throw CommandError.invalid("Invalid alert time.") }
        if let period = group(3) {
            guard (1...12).contains(hour) else { throw CommandError.invalid("Use 1–12 with am or pm.") }
            hour = hour % 12 + (period == "pm" ? 12 : 0)
        } else { guard (0...23).contains(hour) else { throw CommandError.invalid("Use a time from 00:00 to 23:59.") } }
        let date: Date
        if dayOffset == -1 || repetition != .once {
            var clock = DateComponents(); clock.hour = hour; clock.minute = minute; clock.second = 0
            guard let next = calendar.nextDate(after: now, matching: clock, matchingPolicy: .nextTime, repeatedTimePolicy: .first) else { throw CommandError.invalid("Cannot resolve that time.") }
            date = next
        } else {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now))!
            guard let resolved = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day), calendar.isDate(resolved, inSameDayAs: day), resolved > now else { throw CommandError.invalid("That time has passed. Choose a future time.") }
            date = resolved
        }
        let schedule = AlertSchedule(title: title, date: date, repetition: repetition, timeZone: calendar.timeZone.identifier)
        let first = repetition == .weekdays ? schedule.next(after: now) : date
        // Skip a weekend first occurrence as well as subsequent weekends.
        if repetition == .weekdays, !(2...6).contains(calendar.component(.weekday, from: date)) {
            guard let next = schedule.next(after: date) else { throw CommandError.invalid("Cannot resolve a weekday alert.") }
            return .create(AlertSchedule(title: title, date: next, repetition: repetition, timeZone: calendar.timeZone.identifier))
        }
        guard first != nil else { throw CommandError.invalid("Cannot resolve alert time.") }
        return .create(schedule)
    }
}

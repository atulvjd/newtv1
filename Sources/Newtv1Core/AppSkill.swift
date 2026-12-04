import Foundation

public enum AppSkill: Equatable, Codable, Sendable {
    public static let plannerCommands = "create note TITLE saying BODY; draft mail to EMAIL subject SUBJECT saying BODY; draft mail reply saying BODY (selected Mail message); list safari tabs; next safari tab; previous safari tab; close safari tab; prepare calendar event TITLE tomorrow at TIME for N minutes with EMAIL (Calendar import for review, not sending invitations). Never invent recipients, times or message content."
    case note(title: String, body: String)
    case mailDraft(to: String, subject: String, body: String)
    case mailReply(String)
    case safariTabs, safariNext, safariPrevious
    case safariClose
    case calendarInvite(title: String, start: Date, minutes: Int, attendee: String)
    public var summary: String {
        switch self {
        case .note(let title, let body): return "Create Notes note “\(title)”\n\(body)"
        case .mailDraft(let to, let subject, let body): return "Draft Mail to \(to) · \(subject)\n\(body)"
        case .mailReply(let body): return "Draft reply to the currently selected Mail message\n\(body)"
        case .safariTabs: return "List Safari tabs locally"
        case .safariNext: return "Select next Safari tab"
        case .safariPrevious: return "Select previous Safari tab"
        case .safariClose: return "Close current Safari tab"
        case .calendarInvite(let title, let start, let minutes, let attendee): return "Prepare Calendar import: \(title) · \(start.formatted()) · \(minutes) minutes · attendee \(attendee). Review and save in Calendar; no invitation is sent by Newtv1."
        }
    }
    public static func parse(_ text: String) throws -> Self? {
        let lower = text.lowercased()
        switch lower {
        case "list safari tabs", "show safari tabs": return .safariTabs
        case "next safari tab": return .safariNext
        case "previous safari tab": return .safariPrevious
        case "close safari tab": return .safariClose
        default: break
        }
        func split(_ value: String, marker: String) throws -> (String, String) {
            guard let range = value.range(of: marker, options: .caseInsensitive) else { throw CommandError.invalid("Separate the fields using “\(marker.trimmingCharacters(in: .whitespaces))”.") }
            let first = String(value[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let second = String(value[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !first.isEmpty, !second.isEmpty, first.count <= 300, second.count <= 8000 else { throw CommandError.invalid("Provide nonempty fields; title/address up to 300 characters and content up to 8,000.") }
            return (first, second)
        }
        if lower.hasPrefix("create note ") {
            let (title, body) = try split(String(text.dropFirst(12)), marker: " saying ")
            return .note(title: title, body: body)
        }
        if lower.hasPrefix("prepare calendar event ") {
            let rest = String(text.dropFirst(23))
            guard let at = rest.range(of: " tomorrow at ", options: .caseInsensitive),
                  let duration = rest.range(of: " for ", options: [.backwards, .caseInsensitive]),
                  let with = rest.range(of: " with ", options: [.backwards, .caseInsensitive]), at.lowerBound < duration.lowerBound, duration.upperBound < with.lowerBound else {
                throw CommandError.invalid("Try “prepare calendar event Review tomorrow at 3 pm for thirty minutes with alex@example.com”.")
            }
            let title = String(rest[..<at.lowerBound])
            let email = String(rest[with.upperBound...])
            let length = String(rest[duration.upperBound..<with.lowerBound]).lowercased().replacingOccurrences(of: " minutes", with: "").replacingOccurrences(of: " minute", with: "")
            guard let minutes = CommandParser.number(length), (1...480).contains(minutes), email.range(of: #"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#, options: .regularExpression) != nil,
                  case .create(let schedule)? = try AlertCommand.parse("remind me " + String(rest[at.lowerBound..<duration.lowerBound]).trimmingCharacters(in: .whitespaces) + " to " + title) else { throw CommandError.invalid("Use a valid time, 1–480 minutes, and one explicit attendee email.") }
            return .calendarInvite(title: title, start: schedule.date, minutes: minutes, attendee: email)
        }
        if lower.hasPrefix("draft mail to ") {
            let (to, remainder) = try split(String(text.dropFirst(14)), marker: " subject ")
            guard to.range(of: #"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#, options: .regularExpression) != nil else { throw CommandError.invalid("Specify one explicit recipient email address.") }
            let (subject, body) = try split(remainder, marker: " saying ")
            return .mailDraft(to: to, subject: subject, body: body)
        }
        if lower.hasPrefix("draft mail reply saying ") {
            let body = String(text.dropFirst(24)).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty, body.count <= 8000 else { throw CommandError.invalid("Provide 1–8,000 characters for the reply draft.") }
            return .mailReply(body)
        }
        return nil
    }
}

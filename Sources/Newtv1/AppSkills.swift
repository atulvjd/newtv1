import AppKit
import Newtv1Core

extension Automation {
    func performAppSkill(_ skill: AppSkill) async throws -> String {
        func quoted(_ value: String) -> String {
            "\"" + value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"").replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: "\" & linefeed & \"") + "\""
        }
        let script: String
        switch skill {
        case .calendarInvite(let title, let start, let minutes, let attendee):
            func escaped(_ value: String) -> String { value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: ";", with: "\\;").replacingOccurrences(of: ",", with: "\\,").replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "\\n") }
            let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(secondsFromGMT: 0); formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
            let lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Newtv1//Calendar Draft//EN", "BEGIN:VEVENT", "UID:\(UUID().uuidString)@newtv1.local", "DTSTAMP:" + formatter.string(from: Date()), "DTSTART:" + formatter.string(from: start), "DTEND:" + formatter.string(from: start.addingTimeInterval(Double(minutes * 60))), "SUMMARY:" + escaped(title), "ATTENDEE:mailto:" + attendee, "END:VEVENT", "END:VCALENDAR"]
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent("newtv1-calendar-drafts", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let file = directory.appendingPathComponent(UUID().uuidString + ".ics")
            try Data((lines.joined(separator: "\r\n") + "\r\n").utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            guard let calendar = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") else { throw Newtv1Failure("Calendar is unavailable.") }
            _ = try await NSWorkspace.shared.open([file], withApplicationAt: calendar, configuration: NSWorkspace.OpenConfiguration())
            return "Opened event import in Calendar. Review the attendee and event, then save there. Newtv1 has not sent an invitation."
        case .note(let title, let body):
            func html(_ value: String) -> String { value.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\n", with: "<br>") }
            script = "tell application \"Notes\"\nset created to make new note at default folder with properties {name:\(quoted(title)), body:\(quoted("<h1>" + html(title) + "</h1><div>" + html(body) + "</div>"))}\nshow created\nreturn id of created\nend tell"
        case .mailDraft(let to, let subject, let body):
            script = "tell application \"Mail\"\nset draft to make new outgoing message with properties {subject:\(quoted(subject)), content:\(quoted(body)), visible:true}\ntell draft to make new to recipient at end of to recipients with properties {address:\(quoted(to))}\nactivate\nreturn \"Draft opened; nothing sent.\"\nend tell"
        case .mailReply(let body):
            script = "tell application \"Mail\"\nset chosen to selection\nif (count of chosen) is not 1 then error \"Select exactly one message in Mail before drafting a reply.\"\nset draft to reply (item 1 of chosen) opening window yes reply to all no\nset content of draft to \(quoted(body)) & linefeed & (content of draft)\nactivate\nreturn \"Reply draft opened; nothing sent.\"\nend tell"
        case .safariTabs:
            script = "if application \"Safari\" is not running then error \"Open Safari first.\"\ntell application \"Safari\"\nif (count of windows) is 0 then error \"No Safari window.\"\nset resultText to \"\"\nrepeat with t in tabs of front window\nset resultText to resultText & (name of t) & linefeed\nend repeat\nreturn resultText\nend tell"
        case .safariNext, .safariPrevious:
            let delta = skill == .safariNext ? 1 : -1
            script = "if application \"Safari\" is not running then error \"Open Safari first.\"\ntell application \"Safari\"\nif (count of windows) is 0 then error \"No Safari window.\"\ntell front window\nset total to count of tabs\nset n to ((index of current tab) - 1 + total + (\(delta))) mod total + 1\nset current tab to tab n\nend tell\nactivate\nreturn \"Safari tab selected.\"\nend tell"
        case .safariClose:
            script = "if application \"Safari\" is not running then error \"Open Safari first.\"\ntell application \"Safari\"\nif (count of windows) is 0 then error \"No Safari window.\"\nclose current tab of front window\nreturn \"Safari tab close requested.\"\nend tell"
        }
        let result = try await runner.run("/usr/bin/osascript", ["-e", "with timeout of 10 seconds\n" + script + "\nend timeout"], timeout: 12)
        return skill.summary + "\n" + result
    }
}

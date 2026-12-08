import Foundation

public enum MediaAction: Equatable, Sendable, Codable {
    case play, pause, stop, shuffle, repeatTrack, next, previous
    case playQuery(String)
    public var summary: String {
        switch self {
        case .play: return "Play media"
        case .pause: return "Pause media"
        case .stop: return "Stop media"
        case .shuffle: return "Toggle media shuffle"
        case .repeatTrack: return "Toggle media repeat"
        case .next: return "Next media track"
        case .previous: return "Previous media track"
        case .playQuery(let query): return "Play “\(query)”"
        }
    }
}

public enum Action: Equatable, Sendable, Codable {
    case openApp(String), quitApp(String), openURL(String), search(String)
    case typeText(String), shortcut(String), click(String), clickNumber(Int)
    case showNumbers, hideNumbers, scroll(String, Int), window(String)
    case volume(Int), mute(Bool), screenshot, lock, sleep, restart, shutdown
    case reminder(String, Int?), alarm(Int)
    case alert(AlertCommand)
    case appSkill(AppSkill)
    case message(recipient: String, body: String), call(recipient: String, video: Bool)
    case media(MediaAction)
    case findFiles(String)
    case file(FileAction)
    case workspace(name: String, restore: Bool)
    case reveal(String), shell(String), workflow(String), wait(Double)
    case system(SystemCommand)

    public var needsConfirmation: Bool {
        switch self {
        case .quitApp, .shell, .lock, .sleep, .restart, .shutdown, .reminder, .alarm, .message, .call, .workspace, .file: return true
        case .system(let command): return command.needsConfirmation
        case .alert(let command): if case .show = command { return false }; return true
        case .appSkill: return true
        default: return false
        }
    }

    public var requiresAccessibility: Bool {
        switch self {
        case .typeText, .shortcut, .click, .clickNumber, .showNumbers, .scroll, .window, .lock, .workspace: return true
        case .system(let command): return command.requiresAccessibility
        default: return false
        }
    }

    public var summary: String {
        switch self {
        case .openApp(let value): return "Open \(value)"
        case .quitApp(let value): return "Quit \(value)"
        case .openURL(let value): return "Go to \(value)"
        case .search(let value): return "Search for \(value)"
        case .typeText(let value): return "Type “\(value)”"
        case .shortcut(let value): return "Press \(value)"
        case .click(let value): return "Click “\(value)”"
        case .clickNumber(let number): return "Click target \(number)"
        case .showNumbers: return "Show numbered controls"
        case .hideNumbers: return "Hide numbered controls"
        case .scroll(let direction, let amount): return "Scroll \(direction) \(amount)"
        case .window(let position): return "Move window: \(position)"
        case .volume(let value): return "Set volume to \(value)%"
        case .mute(let muted): return muted ? "Mute audio" : "Unmute audio"
        case .screenshot: return "Save screenshot to Desktop"
        case .lock: return "Lock screen"
        case .sleep: return "Put Mac to sleep"
        case .restart: return "Restart Mac"
        case .shutdown: return "Shut down Mac"
        case .reminder(let title, let seconds): return seconds.map { "Remind: \(title) in \($0) seconds" } ?? "Remind: \(title)"
        case .alarm(let seconds): return "Set an alarm in \(seconds) seconds"
        case .alert(let command): return command.summary
        case .appSkill(let skill): return skill.summary
        case .message(let recipient, let body): return "Message \(recipient): “\(body)”"
        case .call(let recipient, let video): return "Start \(video ? "FaceTime" : "phone") call with \(recipient)"
        case .media(let command): return command.summary
        case .findFiles(let query): return "Find files named “\(query)” in Spotlight"
        case .file(let operation): return operation.summary
        case .workspace(let name, let restore): return "\(restore ? "Restore" : "Save") window layout “\(name)”"
        case .reveal(let path): return "Reveal \(path) in Finder"
        case .shell(let command): return "Run shell: \(command)"
        case .workflow(let name): return "Run workflow “\(name)”"
        case .wait(let seconds): return "Wait \(seconds) seconds"
        case .system(let command): return command.summary
        }
    }
}

public struct CommandPlan: Equatable, Sendable {
    public let transcript: String
    public let actions: [Action]
    public let requiresReview: Bool
    public var needsConfirmation: Bool { requiresReview || actions.contains { $0.needsConfirmation } }
    public var requiresAccessibility: Bool { actions.contains { $0.requiresAccessibility } }
    /// Only for a fresh, explicit user request. Scheduled, resumed and screen-guided
    /// plans retain review. An unfamiliar model action always falls back to review.
    public func forInteractiveRequest() -> CommandPlan {
        let routine = !actions.isEmpty && actions.allSatisfy { action in
            switch action {
            case .openApp, .showNumbers, .hideNumbers, .scroll, .window, .volume, .mute, .findFiles, .reveal, .wait: return true
            case .system(let command):
                switch command {
                case .appearance, .dockAutoHide, .volumeChange, .brightness, .media, .settings: return true
                default: return false
                }
            default: return false
            }
        }
        return CommandPlan(transcript: transcript, actions: actions, requiresReview: requiresReview && !routine)
    }
    public init(transcript: String, actions: [Action], requiresReview: Bool = false) {
        self.transcript = transcript
        self.actions = actions
        self.requiresReview = requiresReview
    }
}

public enum CommandError: LocalizedError {
    case empty, unknown(String), invalid(String)
    public var errorDescription: String? {
        switch self {
        case .empty: return "Say or type a command first."
        case .unknown(let text): return "I don’t recognize “\(text)”. Open the command guide for supported phrases."
        case .invalid(let text): return text
        }
    }
}

public struct CommandParser {
    public init() {}
    public static let workspaceCommands = "find files named QUERY, move window to next display, move window to previous display, next space, previous space, save workspace NAME, restore workspace NAME. File search only reveals local Spotlight filename matches. Workspace layouts save one window per app and restore currently running apps."

    public func parse(_ input: String) throws -> CommandPlan {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw CommandError.empty }
        // Literal commands consume the whole remainder. Never split dictated text or shell code.
        var pieces: [String] = []
        var remaining = text
        while true {
            let literal = ["type ", "write ", "dictate ", "shell ", "search for ", "search ", "message ", "send message to ", "remind me to ", "set a reminder to ", "set reminder ", "find file", "copy file ", "move file ", "rename file ", "trash file ", "play song ", "play music "].contains { remaining.lowercased().hasPrefix($0) }
            let alertLiteral = ["prepare calendar event ", "create note ", "draft mail ", "remind me ", "cancel alert ", "cancel reminder ", "cancel alarm ", "snooze alert ", "snooze reminder ", "snooze alarm "].contains(where: remaining.lowercased().hasPrefix)
            if !literal, !alertLiteral, remaining.lowercased().hasSuffix(" then") { throw CommandError.invalid("Add a command after “then”.") }
            if !literal, !alertLiteral, let separator = remaining.range(of: " then ", options: .caseInsensitive) {
                pieces.append(String(remaining[..<separator.lowerBound]))
                remaining = String(remaining[separator.upperBound...]).trimmingCharacters(in: .whitespaces)
            } else { pieces.append(remaining); break }
        }
        guard pieces.count <= 20 else { throw CommandError.invalid("A command can contain at most 20 steps.") }
        return CommandPlan(transcript: text, actions: try pieces.map(parseAction))
    }

    private func parseAction(_ input: String) throws -> Action {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = text.lowercased()
        func argument(_ prefix: String) -> String? {
            guard lower.hasPrefix(prefix) else { return nil }
            let value = String(text.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        switch lower {
        case "show numbers", "show controls": return .showNumbers
        case "hide numbers", "hide controls": return .hideNumbers
        case "screenshot", "take screenshot", "take a screenshot": return .screenshot
        case "mute", "mute audio": return .mute(true)
        case "unmute", "unmute audio": return .mute(false)
        case "lock", "lock screen", "lock my mac", "lock computer": return .lock
        case "sleep", "sleep my mac", "put my mac to sleep", "put computer to sleep": return .sleep
        case "restart", "restart my mac", "restart computer": return .restart
        case "shut down", "shutdown", "shut down my mac", "turn off my mac", "turn off computer": return .shutdown
        case "play", "play music", "resume music", "resume playback": return .media(.play)
        case "pause", "pause music", "pause playback": return .media(.pause)
        case "stop music", "stop playback": return .media(.stop)
        case "shuffle", "shuffle music": return .media(.shuffle)
        case "repeat", "repeat track", "loop track": return .media(.repeatTrack)
        case "skip song", "skip media": return .media(.next)
        case "last song", "previous media": return .media(.previous)
        case "open settings", "open system settings", "system settings", "settings": return .openApp("System Settings")
        case "open downloads", "show downloads", "open download folder": return .reveal("downloads")
        case "open documents", "show documents", "open document folder": return .reveal("documents")
        case "open desktop", "show desktop folder": return .reveal("desktop")
        case "open home folder", "show home folder": return .reveal("home")
        case "move window to next display", "move window to next monitor", "next display": return .window("nextDisplay")
        case "move window to previous display", "move window to previous monitor", "previous display": return .window("previousDisplay")
        case "next space", "next desktop": return .shortcut("control right")
        case "previous space", "previous desktop": return .shortcut("control left")
        case "maximize", "maximize window", "fill screen": return .window("maximize")
        case "center window": return .window("center")
        case "minimize", "minimize window": return .window("minimize")
        case "left half", "window left", "move window left": return .window("left")
        case "right half", "window right", "move window right": return .window("right")
        case "top half", "window top": return .window("top")
        case "bottom half", "window bottom": return .window("bottom")
        case "top left quarter", "top left corner": return .window("topLeft")
        case "top right quarter", "top right corner": return .window("topRight")
        case "bottom left quarter", "bottom left corner": return .window("bottomLeft")
        case "bottom right quarter", "bottom right corner": return .window("bottomRight")
        case "show desktop": return .shortcut("command f3")
        case "mission control": return .shortcut("control up")
        case "app windows": return .shortcut("control down")
        case "copy": return .shortcut("command c")
        case "paste": return .shortcut("command v")
        case "undo": return .shortcut("command z")
        case "redo": return .shortcut("command shift z")
        case "select all": return .shortcut("command a")
        case "new tab": return .shortcut("command t")
        case "close tab": return .shortcut("command w")
        case "next tab": return .shortcut("control tab")
        case "previous tab": return .shortcut("control shift tab")
        case "go back": return .shortcut("command [")
        case "go forward": return .shortcut("command ]")
        case "enter", "return": return .shortcut("return")
        case "escape": return .shortcut("escape")
        default: break
        }
        if let command = try SystemCommand.parse(text) { return .system(command) }
        if let command = try AlertCommand.parse(text) { return .alert(command) }
        if let skill = try AppSkill.parse(text) { return .appSkill(skill) }
        if let operation = try FileAction.parse(text) { return .file(operation) }
        for prefix in ["type ", "write ", "dictate "] {
            if let value = argument(prefix) { return .typeText(value) }
        }
        if let value = argument("shell ") { return .shell(value) }
        if let value = argument("run ") { return .workflow(value) }
        for prefix in ["search for ", "search "] {
            if let value = argument(prefix) { return .search(value) }
        }
        // This must be checked before the generic “open <app>” rule below.
        if let value = argument("open folder ") { return .reveal(value) }
        if let value = argument("save workspace ") { return .workspace(name: value, restore: false) }
        if let value = argument("restore workspace ") { return .workspace(name: value, restore: true) }
        for prefix in ["find files named ", "find file ", "find files "] {
            if let value = argument(prefix) { return .findFiles(value) }
        }
        if let value = argument("play song ") { return .media(.playQuery(value)) }
        if let value = argument("play music ") { return .media(.playQuery(value)) }
        if let value = argument("play ") { return .media(.playQuery(value)) }
        if let value = argument("remind me to ") { return try Self.parseReminder(value) }
        if let value = argument("set a reminder to ") { return try Self.parseReminder(value) }
        if let value = argument("set reminder ") { return try Self.parseReminder(value) }
        if let value = argument("set an alarm for ") { return try Self.parseAlarm(value) }
        if let value = argument("set alarm for ") { return try Self.parseAlarm(value) }
        if let value = argument("wake me in ") { return try Self.parseAlarm(value) }
        if let value = argument("send message to ") { return try Self.parseMessage(value) }
        if let value = argument("message ") { return try Self.parseMessage(value) }
        if let value = argument("facetime ") { return .call(recipient: value, video: true) }
        if let value = argument("video call ") { return .call(recipient: value, video: true) }
        if let value = argument("call ") { return .call(recipient: value, video: false) }
        for prefix in ["open ", "launch ", "switch to "] {
            if let value = argument(prefix) {
                if value.contains("://") || (value.contains(".") && !value.contains(" ") && !value.lowercased().hasSuffix(".app")) {
                    return .openURL(value)
                }
                return .openApp(value)
            }
        }
        if let value = argument("go to ") { return .openURL(value) }
        if let value = argument("quit ") { return .quitApp(value) }
        for prefix in ["reveal ", "show folder "] {
            if let value = argument(prefix) { return .reveal(value) }
        }
        if let value = argument("press ") { return .shortcut(value.lowercased()) }
        if let value = argument("click ") {
            if let number = Self.number(value.lowercased()) {
                guard (1...150).contains(number) else { throw CommandError.invalid("Target numbers range from 1 to 150.") }
                return .clickNumber(number)
            }
            return .click(value)
        }
        for prefix in ["set volume to ", "volume "] {
            if let value = argument(prefix) {
                let cleaned = value.lowercased().replacingOccurrences(of: "%", with: "").replacingOccurrences(of: " percent", with: "")
                guard let number = Self.number(cleaned), (0...100).contains(number) else { throw CommandError.invalid("Volume must be between 0 and 100.") }
                return .volume(number)
            }
        }
        if let value = argument("scroll ") {
            let parts = value.lowercased().split(separator: " ").map(String.init)
            guard let direction = parts.first, ["up", "down", "left", "right"].contains(direction), parts.count <= 2 else {
                throw CommandError.invalid("Try “scroll down” or “scroll up 5”.")
            }
            let amount = parts.count == 2 ? Self.number(parts[1]) : 5
            guard let amount, (1...100).contains(amount) else { throw CommandError.invalid("Scroll amount must be between 1 and 100.") }
            return .scroll(direction, amount)
        }
        if let value = argument("wait ") {
            let cleaned = value.lowercased().replacingOccurrences(of: " seconds", with: "").replacingOccurrences(of: " second", with: "")
            guard let seconds = Double(cleaned) ?? Self.number(cleaned).map(Double.init), (0...30).contains(seconds), seconds.isFinite else {
                throw CommandError.invalid("Wait time must be between 0 and 30 seconds.")
            }
            return .wait(seconds)
        }
        throw CommandError.unknown(text)
    }

    public static func number(_ value: String) -> Int? {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if let number = Int(clean) { return number }
        let words = ["zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6,
                     "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12,
                     "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17,
                     "eighteen": 18, "nineteen": 19, "twenty": 20, "thirty": 30, "forty": 40,
                     "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90, "hundred": 100]
        let parts = clean.replacingOccurrences(of: "-", with: " ").split(separator: " ").map(String.init)
        if parts.count == 1 { return words[clean] }
        if parts.count == 2, let tens = words[parts[0]], let units = words[parts[1]], tens >= 20, tens < 100, tens % 10 == 0, (1...9).contains(units) { return tens + units }
        if clean == "one hundred" { return 100 }
        return nil
    }

    private static func duration(_ value: String) -> Int? {
        let normalized = value.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = normalized.split(separator: " ").map(String.init)
        guard parts.count >= 2, let unit = parts.last,
              let amount = number(parts.dropLast().joined(separator: " ")), amount > 0 else { return nil }
        let multiplier: Int
        switch unit { case "second", "seconds": multiplier = 1; case "minute", "minutes": multiplier = 60; case "hour", "hours": multiplier = 3600; default: return nil }
        let (seconds, overflow) = amount.multipliedReportingOverflow(by: multiplier)
        guard !overflow, seconds <= 31_536_000 else { return nil }
        return seconds
    }

    private static func parseReminder(_ value: String) throws -> Action {
        let lower = value.lowercased()
        for marker in [" in ", " after "] {
            if let range = lower.range(of: marker), let seconds = duration(String(value[range.upperBound...])) {
                let title = String(value[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                return .reminder(title, seconds)
            }
        }
        if value.range(of: #"\b(in|after)\s+.*\b(seconds?|minutes?|hours?)\b"#, options: [.regularExpression, .caseInsensitive]) != nil {
            throw CommandError.invalid("Use a positive duration up to one year, such as “in ten minutes”.")
        }
        return .reminder(value.trimmingCharacters(in: .whitespacesAndNewlines), nil)
    }

    private static func parseAlarm(_ value: String) throws -> Action {
        guard let seconds = duration(value) else { throw CommandError.invalid("Try “set an alarm for ten minutes”.") }
        return .alarm(seconds)
    }

    private static func parseMessage(_ value: String) throws -> Action {
        let lower = value.lowercased()
        guard let marker = lower.range(of: " saying ") ?? lower.range(of: " that says ") else {
            throw CommandError.invalid("Try “send message to Alex saying I’m on my way”.")
        }
        let recipient = String(value[..<marker.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        let body = String(value[marker.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !recipient.isEmpty, !body.isEmpty else { throw CommandError.invalid("A message needs a recipient and text.") }
        return .message(recipient: recipient, body: body)
    }
}

public struct Workflow: Identifiable, Codable, Equatable {
    public var id: UUID
    public var name: String
    public var commands: String
    public init(id: UUID = UUID(), name: String, commands: String) {
        self.id = id; self.name = name; self.commands = commands
    }
}

public struct WorkflowResolver {
    public init() {}
    public func expand(_ plan: CommandPlan, workflows: [Workflow]) throws -> CommandPlan {
        var stack: [String] = []
        var total = 0
        func resolve(_ actions: [Action]) throws -> [Action] {
            var result: [Action] = []
            for action in actions {
                if case .workflow(let name) = action {
                    let key = name.lowercased()
                    guard !stack.contains(key), stack.count < 8 else { throw CommandError.invalid("Workflow cycle or nesting limit reached: \(name).") }
                    guard let workflow = workflows.first(where: { $0.name.lowercased() == key }) else { throw CommandError.invalid("No workflow named “\(name)”. Create it in Workflows.") }
                    stack.append(key)
                    let lines = workflow.commands.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                    guard !lines.isEmpty else { throw CommandError.invalid("Workflow “\(name)” is empty.") }
                    for line in lines { result += try resolve(CommandParser().parse(line).actions) }
                    stack.removeLast()
                } else {
                    total += 1
                    guard total <= 50 else { throw CommandError.invalid("A workflow can execute at most 50 steps.") }
                    result.append(action)
                }
            }
            return result
        }
        return CommandPlan(transcript: plan.transcript, actions: try resolve(plan.actions), requiresReview: plan.requiresReview)
    }
}

public struct ModelPlan: Decodable {
    public let commands: [String]
    public let explanation: String
    public func validated(transcript: String, workflows: [Workflow]) throws -> CommandPlan {
        guard !commands.isEmpty, commands.count <= 20, commands.allSatisfy({ $0.count <= 4000 }) else { throw CommandError.invalid("The model did not return a supported plan. Try a more specific command.") }
        var actions: [Action] = []
        for command in commands { actions += try CommandParser().parse(command).actions }
        let expanded = try WorkflowResolver().expand(CommandPlan(transcript: transcript, actions: actions, requiresReview: true), workflows: workflows)
        guard !expanded.actions.contains(where: { if case .shell = $0 { return true }; return false }) else { throw CommandError.invalid("AI plans cannot execute shell commands, including inside workflows. Use an explicit shell command instead.") }
        return expanded
    }
}

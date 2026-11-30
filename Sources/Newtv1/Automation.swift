import AppKit
import ApplicationServices
import Carbon
import Newtv1Core

struct Newtv1Failure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

final class ProcessRunner: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false
    func stop() {
        lock.lock(); cancelled = true; let running = process; lock.unlock()
        guard let running, running.isRunning else { return }
        running.terminate()
        DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
            if running.isRunning { kill(running.processIdentifier, SIGKILL) }
        }
    }
    func run(_ path: String, _ arguments: [String], timeout: Double = 30) async throws -> String {
        reset()
        try Task.checkCancellation()
        return try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { continuation in
                let task = Process()
                let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                FileManager.default.createFile(atPath: output.path, contents: nil)
                do {
                    let handle = try FileHandle(forWritingTo: output)
                    task.executableURL = URL(fileURLWithPath: path)
                    task.arguments = arguments
                    task.standardOutput = handle; task.standardError = handle
                    task.standardInput = FileHandle.nullDevice
                    task.terminationHandler = { process in
                        try? handle.close()
                        defer { try? FileManager.default.removeItem(at: output) }
                        let reader = try? FileHandle(forReadingFrom: output)
                        let data = (try? reader?.read(upToCount: 16_384)) ?? Data()
                        try? reader?.close()
                        let result = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                        if process.terminationStatus == 0 { continuation.resume(returning: result) }
                        else { continuation.resume(throwing: Newtv1Failure(result.isEmpty ? "Command stopped or failed (\(process.terminationStatus))." : result)) }
                    }
                    try self.launch(task)
                    DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                        if task.isRunning {
                            task.terminate()
                            DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                                if task.isRunning { kill(task.processIdentifier, SIGKILL) }
                            }
                        }
                    }
                } catch {
                    try? FileManager.default.removeItem(at: output)
                    continuation.resume(throwing: error)
                }
            }
        }, onCancel: { self.stop() })
    }
    private func reset() {
        lock.lock(); defer { lock.unlock() }
        cancelled = false; process = nil
    }
    private func launch(_ task: Process) throws {
        lock.lock(); defer { lock.unlock() }
        guard !cancelled else { throw CancellationError() }
        process = task
        try task.run()
    }
}

struct ControlTarget: Identifiable {
    let id: Int
    let label: String
    let element: AXUIElement
    let frame: CGRect
}

@MainActor
final class Automation {
    var targetApp: NSRunningApplication?
    private(set) var targets: [ControlTarget] = []
    private var numberedPID: pid_t?
    private var overlays: [NSPanel] = []
    let runner = ProcessRunner()
    let system = SystemControls()
    private let applicationCatalog = ApplicationCatalog()
    private var openedApplication: NSRunningApplication?
    private var quittingApplication: NSRunningApplication?

    func validateAppTargets(in plan: CommandPlan) throws {
        for action in plan.actions {
            if case .openApp(let name) = action { _ = try applicationCatalog.resolve(name) }
        }
    }
    private var windowVerification: (AXUIElement, CGRect?, Bool)?
    private var globalInterrupt: Any?
    private var localInterrupt: Any?
    var trusted: Bool { AXIsProcessTrusted() }

    func watchForUserInterruption(_ stop: @escaping @MainActor () -> Void) {
        stopWatchingForInterruption()
        let mask: NSEvent.EventTypeMask = [.keyDown, .mouseMoved, .leftMouseDown, .rightMouseDown]
        let handle: (NSEvent) -> Void = { event in
            guard event.cgEvent?.getIntegerValueField(.eventSourceUserData) != 0x4E545631 else { return }
            guard event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) != Int64(ProcessInfo.processInfo.processIdentifier) else { return }
            guard event.type != .keyDown || event.keyCode == 53 else { return }
            Task { @MainActor in stop() }
        }
        globalInterrupt = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handle)
        localInterrupt = NSEvent.addLocalMonitorForEvents(matching: mask) { event in handle(event); return event }
    }
    func stopWatchingForInterruption() {
        if let globalInterrupt { NSEvent.removeMonitor(globalInterrupt) }
        if let localInterrupt { NSEvent.removeMonitor(localInterrupt) }
        globalInterrupt = nil; localInterrupt = nil
    }

    func externalAppActivated(_ app: NSRunningApplication) {
        if let numberedPID, numberedPID != app.processIdentifier { hideNumbers() }
    }

    func requireAccessibility() throws {
        let pane = ControlPermission.paneName(macOSMajorVersion: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
        guard trusted else { throw Newtv1Failure("Enable this Newtv1 copy in System Settings → Privacy & Security → \(pane). If already enabled, re-add the current app and restart it.") }
    }

    func focusTarget() async throws {
        guard let targetApp, !targetApp.isTerminated, targetApp.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            throw Newtv1Failure("Switch to the app you want to control first, then use Option–Space to speak.")
        }
        if NSWorkspace.shared.frontmostApplication?.processIdentifier != targetApp.processIdentifier {
            targetApp.activate(options: [.activateIgnoringOtherApps])
            try await Task.sleep(nanoseconds: 250_000_000)
        }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == targetApp.processIdentifier else {
            throw Newtv1Failure("Could not focus \(targetApp.localizedName ?? "the target app").")
        }
    }

    func execute(_ action: Action) async throws -> String {
        try Task.checkCancellation()
        switch action {
        case .openApp(let name):
            let application = try applicationCatalog.resolve(name)
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            let launched = try await NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: application.path), configuration: configuration)
            openedApplication = launched
            try Task.checkCancellation()
            guard !launched.isTerminated, launched.bundleIdentifier == application.bundleID else {
                throw Newtv1Failure("The requested app did not finish launching. Check it and try again.")
            }
            targetApp = launched
            return "Opened " + (launched.localizedName ?? application.name) + ". Verified the requested app is running."
        case .quitApp(let name):
            let running = NSWorkspace.shared.runningApplications
            let candidates = running.compactMap { app -> InstalledApplication? in
                guard let url = app.bundleURL, let identifier = app.bundleIdentifier else { return nil }
                return InstalledApplication(name: app.localizedName ?? url.deletingPathExtension().lastPathComponent, bundleID: identifier, path: url.path)
            }
            let match = try ApplicationMatch.resolve(name, in: candidates)
            guard let app = running.first(where: { $0.bundleURL?.path == match.path }) else { throw Newtv1Failure("The requested app is no longer running.") }
            guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { throw Newtv1Failure("Use Newtv1’s menu to quit Newtv1.") }
            quittingApplication = app
            guard app.terminate() else { throw Newtv1Failure("The app declined to quit. Check it for an unsaved document dialog.") }
            for _ in 0..<30 {
                try Task.checkCancellation()
                if app.isTerminated { break }
                try await Task.sleep(nanoseconds: 100_000_000)
            }
            guard app.isTerminated else {
                throw Newtv1Failure("The app is waiting to quit. Check for an unsaved document dialog before continuing.")
            }
            return "Verified " + (app.localizedName ?? match.name) + " exited."
        case .openURL(let raw):
            let value = raw.contains("://") ? raw : "https://\(raw)"
            guard let url = URL(string: value), ["https", "http"].contains(url.scheme?.lowercased() ?? ""), let host = url.host, !host.isEmpty else { throw Newtv1Failure("Use a valid http or https address.") }
            guard NSWorkspace.shared.open(url) else { throw Newtv1Failure("Could not open that address.") }
            try await Task.sleep(nanoseconds: 350_000_000)
            targetApp = NSWorkspace.shared.frontmostApplication
        case .search(let query):
            var url = URLComponents(string: "https://www.google.com/search")!
            url.queryItems = [URLQueryItem(name: "q", value: query)]
            guard let destination = url.url, NSWorkspace.shared.open(destination) else { throw Newtv1Failure("Could not open search.") }
            try await Task.sleep(nanoseconds: 350_000_000)
            targetApp = NSWorkspace.shared.frontmostApplication
        case .typeText(let text):
            try requireAccessibility(); try await focusTarget()
            var chunks: [[UInt16]] = [[]]
            for scalar in text.unicodeScalars {
                let units = Array(String(scalar).utf16)
                if chunks[chunks.count - 1].count + units.count > 20 { chunks.append([]) }
                chunks[chunks.count - 1] += units
            }
            // CGEvent supports short Unicode chunks; no clipboard overwrite or restore race.
            for chunk in chunks where !chunk.isEmpty {
                try Task.checkCancellation()
                guard let down = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true),
                      let up = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false) else { throw Newtv1Failure("Cannot create keyboard event.") }
                chunk.withUnsafeBufferPointer { buffer in
                    down.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: buffer.baseAddress!)
                    up.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: buffer.baseAddress!)
                }
                down.flags = []; up.flags = []
                down.postForNewt(); up.postForNewt()
                try await Task.sleep(nanoseconds: 8_000_000)
            }
        case .shortcut(let combo):
            try requireAccessibility(); try await focusTarget(); try press(combo)
        case .showNumbers:
            try requireAccessibility(); try await focusTarget(); try showNumbers()
            return "Numbered \(targets.count) controls in \(targetApp?.localizedName ?? "app"). Say “click 12”."
        case .hideNumbers: hideNumbers()
        case .clickNumber(let number):
            try requireAccessibility(); try await focusTarget()
            guard numberedPID == targetApp?.processIdentifier, let target = targets.first(where: { $0.id == number }) else { throw Newtv1Failure("Say “show numbers” in this app first.") }
            guard try scanControls().contains(where: { CFEqual($0.element, target.element) }) else {
                hideNumbers()
                throw Newtv1Failure("That control is no longer visible in the focused window. Show numbers again.")
            }
            try click(target.element); hideNumbers()
        case .click(let label):
            try requireAccessibility(); try await focusTarget()
            let all = try scanControls()
            let exact = all.filter { $0.label.localizedCaseInsensitiveCompare(label) == .orderedSame }
            let matches = exact.isEmpty ? all.filter { $0.label.localizedCaseInsensitiveContains(label) } : exact
            guard matches.count == 1, let target = matches.first else {
                throw Newtv1Failure(matches.isEmpty ? "No accessible control named “\(label)”. Try “show numbers”." : "More than one control matches “\(label)”. Use “show numbers” to choose.")
            }
            try click(target.element); hideNumbers()
        case .scroll(let direction, let amount):
            try requireAccessibility(); try await focusTarget()
            let vertical = direction == "up" ? amount : direction == "down" ? -amount : 0
            let horizontal = direction == "left" ? amount : direction == "right" ? -amount : 0
            guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: Int32(vertical), wheel2: Int32(horizontal), wheel3: 0) else { throw Newtv1Failure("Cannot create scroll event.") }
            event.postForNewt()
        case .window(let position):
            try requireAccessibility(); try await focusTarget(); try moveWindow(position)
        case .volume(let amount): _ = try await runner.run("/usr/bin/osascript", ["-e", "set volume output volume \(amount)"])
        case .mute(let muted): _ = try await runner.run("/usr/bin/osascript", ["-e", "set volume output muted \(muted ? "true" : "false")"])
        case .screenshot:
            guard CGPreflightScreenCaptureAccess() else {
                CGRequestScreenCaptureAccess()
                throw Newtv1Failure("Enable Screen Recording for Newtv1 in System Settings, then retry the screenshot.")
            }
            let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
            let file = desktop.appendingPathComponent("Newtv1-\(Int(Date().timeIntervalSince1970)).png")
            _ = try await runner.run("/usr/sbin/screencapture", ["-x", file.path])
            return "Saved \(file.lastPathComponent) to Desktop."
        case .lock: try press("control command q")
        case .sleep: _ = try await runner.run("/usr/bin/pmset", ["sleepnow"])
        case .restart:
            _ = try await runner.run("/usr/bin/osascript", ["-e", "tell application \"System Events\" to restart"])
            return "Restart was requested. macOS may show a confirmation before closing apps."
        case .shutdown:
            _ = try await runner.run("/usr/bin/osascript", ["-e", "tell application \"System Events\" to shut down"])
            return "Shutdown was requested. macOS may show a confirmation before closing apps."
        case .reminder(let title, let seconds):
            let escapedTitle = appleScriptString(title)
            let due = seconds.map { "(current date) + \($0)" } ?? "missing value"
            let script = "tell application \"Reminders\"\nset targetList to list \"Reminders\"\nif not (exists targetList) then set targetList to make new list with properties {name:\"Reminders\"}\ntell targetList\nmake new reminder with properties {name:\(escapedTitle), remind me date:\(due)}\nend tell\nend tell"
            _ = try await runner.run("/usr/bin/osascript", ["-e", script])
            return seconds.map { "Reminder created for \(title) in \($0) seconds." } ?? "Reminder created: \(title)."
        case .alarm(let seconds):
            guard seconds > 0 else { throw Newtv1Failure("Specify an alarm duration, such as “ten minutes”.") }
            let script = "tell application \"Calendar\"\nset targetCalendar to first calendar\nset startAt to (current date) + \(seconds)\nset alarmEvent to make new event at end of events of targetCalendar with properties {summary:\"Newtv1 alarm\", start date:startAt, end date:(startAt + 60)}\ntell alarmEvent to make new display alarm at end of display alarms with properties {trigger interval:0}\nend tell"
            _ = try await runner.run("/usr/bin/osascript", ["-e", script])
            return "Alarm scheduled in \(seconds) seconds."
        case .message(let recipient, let body):
            let script = "tell application \"Messages\"\nset targetService to first service whose service type is iMessage\nset targetBuddy to buddy \(appleScriptString(recipient)) of targetService\nsend \(appleScriptString(body)) to targetBuddy\nend tell"
            _ = try await runner.run("/usr/bin/osascript", ["-e", script])
            return "Message sent to \(recipient)."
        case .call(let recipient, let video):
            let scheme = video ? "facetime" : "tel"
            let encoded = recipient.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? recipient
            guard let url = URL(string: "\(scheme):\(encoded)"), NSWorkspace.shared.open(url) else { throw Newtv1Failure("Could not start the call for \(recipient).") }
            return "Started \(video ? "FaceTime" : "phone") call with \(recipient)."
        case .media(let command):
            return try await performMedia(command)
        case .reveal(let raw):
            let aliases: [String: String] = ["downloads": "~/Downloads", "desktop": "~/Desktop", "documents": "~/Documents", "home": "~"]
            let path = NSString(string: aliases[raw.lowercased()] ?? raw).expandingTildeInPath
            guard FileManager.default.fileExists(atPath: path) else { throw Newtv1Failure("That path does not exist: \(path)") }
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        case .shell(let command):
            let output = try await runner.run("/bin/zsh", ["-c", command])
            return output.isEmpty ? "Shell command completed." : output
        case .wait(let seconds): try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        case .workflow: throw Newtv1Failure("Workflow was not expanded.")
        case .system(let command): return try await system.perform(command, runner: runner)
        }
        return action.summary
    }

    private func appleScriptString(_ value: String) -> String {
        "\"" + value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"").replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ") + "\""
    }

    private func performMedia(_ command: MediaAction) async throws -> String {
        if case .playQuery(let query) = command {
            let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? query
            guard let url = URL(string: "spotify:search:\(encoded)"), NSWorkspace.shared.open(url) else { throw Newtv1Failure("Could not open a media search for \(query).") }
            return "Opened media search for \(query)."
        }
        let operation: String
        switch command {
        case .play: operation = "play"
        case .pause: operation = "pause"
        case .stop: operation = "stop"
        case .shuffle: operation = "shuffle"
        case .repeatTrack: operation = "repeat"
        case .next: operation = "next track"
        case .previous: operation = "previous track"
        case .playQuery: operation = "play"
        }
        let musicOperation: String
        let spotifyOperation: String
        if operation == "shuffle" {
            musicOperation = "set shuffle enabled to not shuffle enabled"
            spotifyOperation = "set shuffling to not shuffling"
        } else if operation == "repeat" {
            musicOperation = "set song repeat to not song repeat"
            spotifyOperation = "set repeating to not repeating"
        } else {
            musicOperation = operation
            spotifyOperation = operation
        }
        let script = "tell application \"System Events\"\nset runningNames to name of every process\nif runningNames contains \"Music\" then\n tell application \"Music\" to \(musicOperation)\n return \"Music\"\nelse if runningNames contains \"Spotify\" then\n tell application \"Spotify\" to \(spotifyOperation)\n return \"Spotify\"\nelse\n return \"none\"\nend if\nend tell"
        let player = try await runner.run("/usr/bin/osascript", ["-e", script])
        guard player != "none" else { throw Newtv1Failure("No supported media player is currently running.") }
        return "Sent \(command.summary.lowercased()) to \(player)."
    }

    func controlObservation() throws -> String {
        try requireAccessibility()
        let controls = try scanControls().prefix(80).map { "\($0.id): \(String($0.label.prefix(100)))" }
        return localObservation() + "\nAccessible controls (labels only, no field values):\n" + controls.joined(separator: "\n")
    }

    func localObservation() -> String {
        guard let targetApp else { return "No target app" }
        var parts = [targetApp.localizedName ?? "App"]
        if trusted, let app = try? appElement(), let value = attribute(app, kAXFocusedWindowAttribute), CFGetTypeID(value) == AXUIElementGetTypeID() {
            let window = value as! AXUIElement
            if let title = attribute(window, kAXTitleAttribute) as? String { parts.append(String(title.prefix(160))) }
            if let rect = frame(window) { parts.append("window \(Int(rect.minX)),\(Int(rect.minY)) \(Int(rect.width))×\(Int(rect.height))") }
        }
        return parts.joined(separator: " · ")
    }

    func verify(_ action: Action) throws -> String {
        switch action {
        case .system(let command): return try system.verification(command)
        case .openApp:
            guard let app = openedApplication, !app.isTerminated else {
                throw Newtv1Failure("The requested app is no longer running.")
            }
            return "Verified " + (app.localizedName ?? "requested app") + " is running."
        case .quitApp:
            guard let app = quittingApplication, app.isTerminated else {
                throw Newtv1Failure("App is still running. Check for an unsaved document or confirmation dialog before continuing.")
            }
            return "Verified app exited."
        case .window:
            guard let (window, expected, minimized) = windowVerification else { throw Newtv1Failure("Window verification was unavailable.") }
            defer { windowVerification = nil }
            if minimized {
                guard attribute(window, kAXMinimizedAttribute) as? Bool == true else { throw Newtv1Failure("Window did not minimize.") }
            } else {
                guard let expected, let actual = frame(window), abs(actual.minX - expected.minX) < 24, abs(actual.minY - expected.minY) < 24, abs(actual.width - expected.width) < 24, abs(actual.height - expected.height) < 24 else { throw Newtv1Failure("The app did not accept the requested window bounds. Inspect it before continuing.") }
            }
            return "Verified window geometry."
        default: return "Dispatched; app-specific outcome is not automatically verified."
        }
    }

    private func press(_ combo: String) throws {
        try requireAccessibility()
        let parts = combo.lowercased().replacingOccurrences(of: "+", with: " ").split(separator: " ").map(String.init)
        var flags: CGEventFlags = []
        var key: String?
        for part in parts {
            switch part {
            case "command", "cmd": flags.insert(.maskCommand)
            case "shift": flags.insert(.maskShift)
            case "option", "alt": flags.insert(.maskAlternate)
            case "control", "ctrl": flags.insert(.maskControl)
            default:
                guard key == nil else { throw Newtv1Failure("Use one key with optional command, shift, option, or control modifiers.") }
                key = part
            }
        }
        let codes: [String: CGKeyCode] = ["a":0,"s":1,"d":2,"f":3,"h":4,"g":5,"z":6,"x":7,"c":8,"v":9,"b":11,"q":12,"w":13,"e":14,"r":15,"y":16,"t":17,"1":18,"2":19,"3":20,"4":21,"6":22,"5":23,"=":24,"9":25,"7":26,"-":27,"8":28,"0":29,
            "]":30,"o":31,"u":32,"[":33,"i":34,"p":35,"return":36,"enter":36,"l":37,"j":38,"'":39,"k":40,";":41,"\\":42,",":43,"/":44,"n":45,"m":46,".":47,"tab":48,"space":49,"`":50,"delete":51,"escape":53,"esc":53,"left":123,"right":124,"down":125,"up":126,"home":115,"end":119,"pageup":116,"pagedown":121,"forwarddelete":117,"f1":122,"f2":120,"f3":99,"f4":118,"f5":96,"f6":97,"f7":98,"f8":100,"f9":101,"f10":109,"f11":103,"f12":111]
        guard let key, let code = codes[key], let down = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true), let up = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false) else { throw Newtv1Failure("Unknown key. Try “press command shift s” or “press return”.") }
        down.flags = flags; up.flags = flags
        down.postForNewt(); up.postForNewt()
    }

    private func appElement() throws -> AXUIElement {
        guard let app = targetApp, !app.isTerminated else { throw Newtv1Failure("No target app. Switch to an app first.") }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.3)
        return element
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func frame(_ element: AXUIElement) -> CGRect? {
        guard let p = attribute(element, kAXPositionAttribute), let s = attribute(element, kAXSizeAttribute), CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero; var size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &point), AXValueGetValue(s as! AXValue, .cgSize, &size), size.width > 2, size.height > 2 else { return nil }
        return CGRect(origin: point, size: size)
    }

    private func scanControls() throws -> [ControlTarget] {
        let app = try appElement()
        guard let root = attribute(app, kAXFocusedWindowAttribute), CFGetTypeID(root) == AXUIElementGetTypeID() else { throw Newtv1Failure("This app has no accessible focused window.") }
        var queue: [(AXUIElement, Int)] = [(root as! AXUIElement, 0)]
        var index = 0; var visited = Set<CFHashCode>(); var found: [ControlTarget] = []
        let deadline = Date().addingTimeInterval(2)
        let visible = NSScreen.screens.map { screen -> CGRect in
            let top = NSScreen.screens.first?.frame.maxY ?? 0
            return CGRect(x: screen.frame.minX, y: top - screen.frame.maxY, width: screen.frame.width, height: screen.frame.height)
        }
        while index < queue.count, index < 1200, found.count < 150, Date() < deadline {
            let (node, depth) = queue[index]; index += 1
            guard visited.insert(CFHash(node)).inserted else { continue }
            let role = attribute(node, kAXRoleAttribute) as? String ?? ""
            let actionable = [kAXButtonRole, kAXCheckBoxRole, kAXRadioButtonRole, "AXLink", kAXTextFieldRole, kAXTextAreaRole, kAXPopUpButtonRole, kAXMenuButtonRole, kAXComboBoxRole].contains(role)
            let enabled = attribute(node, kAXEnabledAttribute) as? Bool ?? true
            if actionable, enabled, let rect = frame(node), visible.contains(where: { $0.intersects(rect) }) {
                let title = [kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute].compactMap { attribute(node, $0) as? String }.first { !$0.isEmpty } ?? role.replacingOccurrences(of: "AX", with: "")
                found.append(ControlTarget(id: found.count + 1, label: String(title.prefix(120)), element: node, frame: rect))
            }
            if depth < 18, let children = attribute(node, kAXChildrenAttribute) as? [AXUIElement] { queue += children.prefix(300).map { ($0, depth + 1) } }
        }
        return found
    }

    private func click(_ element: AXUIElement) throws {
        if AXUIElementPerformAction(element, kAXPressAction as CFString) == .success { return }
        guard let rect = frame(element) else { throw Newtv1Failure("That control moved or disappeared. Show numbers again.") }
        let point = CGPoint(x: rect.midX, y: rect.midY)
        guard let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left), let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left) else { throw Newtv1Failure("Cannot create mouse event.") }
        down.postForNewt(); up.postForNewt()
    }

    func hideNumbers() { overlays.forEach { $0.close() }; overlays.removeAll(); targets.removeAll(); numberedPID = nil }

    private func showNumbers() throws {
        hideNumbers(); targets = try scanControls()
        guard !targets.isEmpty else { throw Newtv1Failure("No accessible controls found. This app may not expose its interface to macOS Accessibility.") }
        numberedPID = targetApp?.processIdentifier
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        for screen in NSScreen.screens {
            let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false; panel.level = .floating; panel.backgroundColor = .clear
            panel.isOpaque = false; panel.hasShadow = false; panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            let view = NumberOverlay(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.targets = targets.map { ($0.id, CGPoint(x: $0.frame.minX - screen.frame.minX, y: top - $0.frame.minY - screen.frame.minY)) }
            panel.contentView = view; panel.orderFrontRegardless(); overlays.append(panel)
        }
    }

    private func moveWindow(_ position: String) throws {
        let app = try appElement()
        guard let value = attribute(app, kAXFocusedWindowAttribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { throw Newtv1Failure("No focused window to move.") }
        let window = value as! AXUIElement
        if position == "minimize" {
            guard AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue) == .success else { throw Newtv1Failure("This window cannot be minimized.") }
            windowVerification = (window, nil, true)
            return
        }
        let current = frame(window) ?? .zero
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let cocoaCenter = CGPoint(x: current.midX, y: top - current.midY)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(cocoaCenter) }) ?? NSScreen.main else { throw Newtv1Failure("No display found.") }
        let bounds = screen.visibleFrame
        guard let rect = WindowPlacement.frame(position, visible: bounds, currentSize: current.size) else { throw Newtv1Failure("Unsupported window placement.") }
        var point = CGPoint(x: rect.minX, y: top - rect.maxY); var size = rect.size
        guard let p = AXValueCreate(.cgPoint, &point), let s = AXValueCreate(.cgSize, &size) else { throw Newtv1Failure("Cannot calculate window bounds.") }
        let moved = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p)
        let resized = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, s)
        guard moved == .success, resized == .success else { throw Newtv1Failure("This app restricts moving or resizing this window.") }
        windowVerification = (window, CGRect(origin: point, size: size), false)
        hideNumbers()
    }
}

private final class NumberOverlay: NSView {
    var targets: [(Int, CGPoint)] = []
    override func draw(_ dirtyRect: NSRect) {
        for (number, point) in targets {
            let text = "\(number)" as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.black]
            let width = max(23, text.size(withAttributes: attrs).width + 10)
            let rect = CGRect(x: min(max(point.x, 0), bounds.width - width), y: min(max(point.y - 19, 0), bounds.height - 21), width: width, height: 21)
            NSColor(calibratedRed: 0.79, green: 0.98, blue: 0.39, alpha: 1).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5).fill()
            text.draw(at: CGPoint(x: rect.minX + 5, y: rect.minY + 4), withAttributes: attrs)
        }
    }
}

private extension CGEvent {
    func postForNewt() {
        setIntegerValueField(.eventSourceUserData, value: 0x4E545631)
        post(tap: .cghidEventTap)
    }
}

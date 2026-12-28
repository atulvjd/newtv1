import CryptoKit
import Foundation
import CoreGraphics
import CoreText
import ImageIO
import Security
import Newtv1Core

// Dependency-free regression runner so the suite also runs with Command Line Tools,
// which do not ship XCTest. Every failed assertion contributes to a nonzero exit.
private var failures: [String] = []
private var assertions = 0

private func XCTAssertEqual<T: Equatable>(_ lhs: @autoclosure () throws -> T, _ rhs: T, file: StaticString = #filePath, line: UInt = #line) {
    assertions += 1
    do { if try lhs() != rhs { failures.append("\(file):\(line): values were not equal") } }
    catch { failures.append("\(file):\(line): unexpected error: \(error)") }
}
private func XCTAssertTrue(_ expression: @autoclosure () throws -> Bool, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    assertions += 1
    do { if try !expression() { failures.append("\(file):\(line): expected true. \(message)") } }
    catch { failures.append("\(file):\(line): unexpected error: \(error)") }
}
private func XCTAssertFalse(_ expression: @autoclosure () throws -> Bool, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(try !expression(), message, file: file, line: line)
}
private func XCTAssertThrowsError<T>(_ expression: @autoclosure () throws -> T, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    assertions += 1
    do { _ = try expression(); failures.append("\(file):\(line): expected an error. \(message)") } catch { }
}

final class CommandTests {
    let parser = CommandParser()
    func testUpdateTrust() throws {
        let key = Curve25519.Signing.PrivateKey()
        let body = Data("installer".utf8)
        let fields: [String: Any] = ["version":"1.10.0", "build":40, "schemaVersion":1, "channel":"stable",
            "architectures":["arm64"], "artifact":"Newtv1-1.10.0-arm64.dmg", "bytes":body.count,
            "sha256":SHA256.hash(data: body).map { String(format: "%02x", $0) }.joined()]
        let data = try JSONSerialization.data(withJSONObject: fields)
        let signature = try key.signature(for: data)
        func verify(_ payload: Data, preview: Bool = false, arch: String = "arm64", build: Int = 39) throws -> SignedUpdate {
            try SignedUpdate.verify(payload, signature: signature, key: key.publicKey.rawRepresentation,
                tag: "v1.10.0", preview: preview, arch: arch, installed: "1.9.0", build: build)
        }
        let release = try verify(data)
        try release.validate(body)
        XCTAssertThrowsError(try release.validate(Data("Installer".utf8)))
        XCTAssertThrowsError(try verify(data + Data([32])))
        XCTAssertThrowsError(try verify(data, preview: true))
        XCTAssertThrowsError(try verify(data, arch: "x86_64"))
        XCTAssertThrowsError(try verify(data, build: 40))
        XCTAssertFalse(SignedUpdate.newer("1.1.0", than: "1.10.0"))
        XCTAssertFalse(SignedUpdate.newer("2.0.0/../", than: "1.0.0"))
    }

    func testInterruptedCapture() {
        typealias Flow = VoiceRequestLifecycle
        XCTAssertEqual(Flow.interruption(input: 2, current: 3, microphone: true, requiresSpeech: true, speech: true), .input)
        XCTAssertEqual(Flow.interruption(input: 0, current: 0, microphone: true, requiresSpeech: true, speech: true), .input)
        XCTAssertEqual(Flow.interruption(input: 2, current: 2, microphone: false, requiresSpeech: false, speech: true), .microphone)
        XCTAssertEqual(Flow.interruption(input: 2, current: 2, microphone: true, requiresSpeech: true, speech: false), .recognition)
        XCTAssertEqual(Flow.interruption(input: 2, current: 2, microphone: true, requiresSpeech: false, speech: false), nil)
        var flow = Flow()
        for stage in 0...2 {
            let token = flow.begin()
            if stage > 0 { flow.listen(token) }
            if stage > 1 { flow.finalize(token) }
            XCTAssertTrue(flow.interrupt(token))
            XCTAssertFalse(flow.claim(token, text: "late"))
            let next = flow.begin()
            XCTAssertFalse(flow.interrupt(token))
            XCTAssertTrue(flow.listen(next))
            XCTAssertTrue(flow.claim(next, text: "fresh"))
        }
    }

    func testVoiceRequestLifecycle() throws {
        var flow = VoiceRequestLifecycle()
        let first = flow.begin()
        XCTAssertFalse(flow.claim(first, text: "open Safari"))
        XCTAssertTrue(flow.listen(first))
        XCTAssertFalse(flow.claim(first, text: " \n"))
        XCTAssertTrue(flow.finalize(first))
        XCTAssertFalse(flow.finalize(first))
        XCTAssertTrue(flow.claim(first, text: "open Safari"))
        XCTAssertFalse(flow.claim(first, text: "open Safari"))
        XCTAssertTrue(flow.listen(first))
        XCTAssertTrue(flow.claim(first, text: "open Notes"))
        flow.cancel()
        XCTAssertFalse(flow.listen(first))
        XCTAssertFalse(flow.claim(first, text: "old callback"))
        let second = flow.begin()
        XCTAssertFalse(flow.accepts(first))
        XCTAssertFalse(flow.finalize(first))
        XCTAssertTrue(flow.listen(second))
        XCTAssertFalse(flow.claim(first, text: "stale session"))
        XCTAssertTrue(flow.claim(second, text: "new request"))
        XCTAssertEqual(flow.state, .delivered)
        flow.cancel(); XCTAssertEqual(flow.state, .cancelled)
    }
    func testHardwareBlackNotch() throws {
        var original = NotchConfiguration()
        original.finish = .glass; original.style = .floating
        let black = original.hardwareBlack()
        XCTAssertTrue(black.hardwareMinimal)
        XCTAssertTrue(black.hoverToExpand)
        XCTAssertEqual(black.hoverDelay, 0.3)
        XCTAssertEqual(black.finish, .black); XCTAssertEqual(black.style, .attached)
        XCTAssertEqual(black.opacity, 1); XCTAssertEqual(black.borderOpacity, 0)
        XCTAssertEqual(black.shortcuts, original.shortcuts)
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let compact = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: false, configuration: black)
        XCTAssertEqual(compact.frame.width, 214); XCTAssertEqual(compact.frame.height, 38)
        XCTAssertEqual(compact.frame.maxY, screen.maxY)
        let expanded = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: black, measuredGridHeight: 100)
        XCTAssertEqual(expanded.frame.maxY, screen.maxY)
        XCTAssertEqual(expanded.frame.midX, compact.frame.midX)
        XCTAssertTrue(expanded.frame.height > compact.frame.height)
        XCTAssertEqual(try NotchConfiguration.profile(JSONEncoder().encode(black)), black)
        var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(original)) as! [String: Any]
        legacy.removeValue(forKey: "hardwareMinimal")
        XCTAssertFalse(try NotchConfiguration.profile(JSONSerialization.data(withJSONObject: legacy)).hardwareMinimal)
    }

    func testInteractiveReviewPolicy() throws {
        let routine: [Action] = [.openApp("Safari"), .window("left half"), .volume(40), .system(.appearance(.dark))]
        let original = CommandPlan(transcript: "Open Safari", actions: routine, requiresReview: true)
        XCTAssertTrue(original.needsConfirmation)
        XCTAssertFalse(original.forInteractiveRequest().needsConfirmation)
        XCTAssertEqual(original.forInteractiveRequest().actions, routine)
        for action: Action in [.shell("pwd"), .shutdown, .message(recipient: "Alex", body: "Hi"), .typeText("Send"), .click("Delete"), .shortcut("command return"), .openURL("https://example.com"), .appSkill(.mailReply("Hello")), .system(.wifi(false))] {
            let plan = CommandPlan(transcript: "request", actions: [.openApp("Safari"), action], requiresReview: true)
            XCTAssertTrue(plan.forInteractiveRequest().needsConfirmation)
        }
        XCTAssertTrue(CommandPlan(transcript: "empty", actions: [], requiresReview: true).forInteractiveRequest().requiresReview)
        let model = try JSONDecoder().decode(ModelPlan.self, from: Data(#"{"commands":["open Safari"],"explanation":"Open Safari"}"#.utf8))
        let plan = try model.validated(transcript: "Please open Safari", workflows: [])
        XCTAssertTrue(plan.requiresReview)
        XCTAssertFalse(plan.forInteractiveRequest().needsConfirmation)
    }

    func testAnswerPagination() throws {
        let markdown = "**A short answer.** " + String(repeating: "Café 👩🏽‍💻 and tea. ", count: 50) + " [Read the source](https://example.com/guide)\n" + String(repeating: "\n", count: 25) + String(repeating: "x", count: 800)
        let answer = try AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
        let pages = AnswerPagination.pages(answer)
        XCTAssertTrue(pages.count > 4)
        XCTAssertEqual(pages.map { String($0.characters) }.joined(), String(answer.characters))
        XCTAssertTrue(pages.allSatisfy { !$0.characters.isEmpty && $0.characters.count <= 281 })
        let links = pages.flatMap { $0.runs.compactMap { $0.link } }
        XCTAssertTrue(links.contains(URL(string: "https://example.com/guide")!))
        XCTAssertEqual(AnswerPagination.pages(AttributedString("")).count, 1)
        let words = AnswerPagination.pages(AttributedString(String(repeating: "hello world ", count: 30)), characterLimit: 45)
        XCTAssertTrue(words.dropLast().allSatisfy { $0.characters.last?.isWhitespace == true })
        let extreme = AnswerPagination.pages(AttributedString("👩🏽‍💻\n\nHello"), characterLimit: -1, lineLimit: 0)
        XCTAssertEqual(extreme.map { String($0.characters) }.joined(), "👩🏽‍💻\n\nHello")
    }

    func testAppSkills() throws {
        XCTAssertEqual(try AppSkill.parse("create note Tea saying Tea then coffee"), .note(title: "Tea", body: "Tea then coffee"))
        XCTAssertEqual(try AppSkill.parse("draft mail to alex@example.com subject Hello saying Café then lunch"), .mailDraft(to: "alex@example.com", subject: "Hello", body: "Café then lunch"))
        XCTAssertEqual(try AppSkill.parse("draft mail reply saying Thanks"), .mailReply("Thanks"))
        XCTAssertEqual(try AppSkill.parse("next safari tab"), .safariNext)
        XCTAssertEqual(try AppSkill.parse("previous safari tab"), .safariPrevious)
        XCTAssertEqual(try AppSkill.parse("close safari tab"), .safariClose)
        XCTAssertThrowsError(try AppSkill.parse("create note Empty saying "))
        XCTAssertThrowsError(try AppSkill.parse("draft mail to Alex subject Hi saying Hello"))
        XCTAssertThrowsError(try AppSkill.parse("draft mail reply saying " + String(repeating: "a", count: 8001)))
        let invite = try AppSkill.parse("prepare calendar event Review tomorrow at 3 pm for thirty minutes with alex@example.com")
        guard case .calendarInvite(let title, let start, let minutes, let email) = invite else { throw CommandError.invalid("Missing calendar draft") }
        XCTAssertEqual(title, "Review"); XCTAssertEqual(minutes, 30); XCTAssertEqual(email, "alex@example.com")
        XCTAssertTrue(start > Date())
        XCTAssertThrowsError(try AppSkill.parse("prepare calendar event Review tomorrow at 3 pm for 999 minutes with alex@example.com"))
        let skill = AppSkill.note(title: "\" & dangerous", body: "Line one\nthen shutdown")
        let action = Action.appSkill(skill)
        XCTAssertTrue(action.needsConfirmation)
        XCTAssertEqual(try JSONDecoder().decode(Action.self, from: JSONEncoder().encode(action)), action)
        XCTAssertEqual(try AppSkill.parse("unrecognized"), nil)
    }

    func testBrowserMedia() throws {
        let session = UUID(), document = UUID()
        func metadata(_ title: String = "YouTube", position: Double = 1, age: Double = 0) throws -> BrowserMedia {
            let value: [String: Any] = ["session": session.uuidString, "document": document.uuidString, "title": title, "playing": true, "duration": 120, "position": position, "updatedAt": Date().addingTimeInterval(-age).timeIntervalSinceReferenceDate]
            return try JSONDecoder().decode(BrowserMedia.self, from: JSONSerialization.data(withJSONObject: value))
        }
        let media = try metadata().validated()
        XCTAssertTrue(media.live)
        XCTAssertFalse(try metadata(age: 10).live)
        XCTAssertThrowsError(try metadata(String(repeating: "a", count: 301)).validated())
        XCTAssertThrowsError(try metadata(position: -1).validated())
        let command = BrowserMediaCommand(media: media, operation: "toggle")
        XCTAssertEqual(command.session, session); XCTAssertEqual(command.document, document)
        XCTAssertTrue(command.expiresAt > Date()); XCTAssertTrue(command.expiresAt.timeIntervalSinceNow < 5)
        let decoded = try JSONDecoder().decode(BrowserMediaCommand.self, from: JSONEncoder().encode(command))
        XCTAssertEqual(decoded.operation, "toggle")
    }

    func testCalendarAlerts() throws {
        let iso = ISO8601DateFormatter()
        let now = iso.date(from: "2026-11-30T10:00:00Z")!
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        guard case .create(let tomorrow)? = try AlertCommand.parse("remind me tomorrow at 7 am to call Dad", now: now, calendar: calendar) else { throw CommandError.invalid("Expected dated reminder") }
        XCTAssertEqual(tomorrow.date, iso.date(from: "2026-12-01T07:00:00Z")!)
        XCTAssertEqual(tomorrow.title, "call Dad")
        XCTAssertEqual(tomorrow.repetition, .once)
        XCTAssertEqual(try AlertCommand.parse("remind me to call Dad tomorrow at seven am", now: now, calendar: calendar), .create(tomorrow))
        guard case .create(let daily)? = try AlertCommand.parse("remind me every day at 6:30 pm to exercise", now: now, calendar: calendar) else { throw CommandError.invalid("Expected daily alert") }
        XCTAssertEqual(daily.repetition, .daily)
        XCTAssertEqual(daily.date, iso.date(from: "2026-11-30T18:30:00Z")!)
        let saturday = iso.date(from: "2026-12-05T10:00:00Z")!
        guard case .create(let weekdays)? = try AlertCommand.parse("remind me every weekday at 9 am to work", now: saturday, calendar: calendar) else { throw CommandError.invalid("Expected weekday alert") }
        XCTAssertEqual(weekdays.date, iso.date(from: "2026-12-07T09:00:00Z")!)
        XCTAssertEqual(weekdays.next(after: iso.date(from: "2026-12-11T10:00:00Z")!), iso.date(from: "2026-12-14T09:00:00Z")!)
        XCTAssertEqual(try AlertCommand.parse("snooze reminder Tea for ten minutes", now: now), .snooze("Tea", 10))
        XCTAssertEqual(try AlertCommand.parse("cancel alert Tea", now: now), .cancel("Tea"))
        for text in ["remind me today at 7 am to call Dad", "remind me tomorrow at 25:00 to work", "remind me tomorrow at 13 pm to work", "snooze alert Tea for zero minutes"] {
            XCTAssertThrowsError(try AlertCommand.parse(text, now: now, calendar: calendar), text)
        }
        XCTAssertThrowsError(try parser.parse("remind me to work in zero minutes"))
        let literal = try parser.parse("remind me tomorrow at 7 am to drink tea then coffee")
        XCTAssertEqual(literal.actions.count, 1)
        XCTAssertTrue(literal.needsConfirmation)
        XCTAssertFalse(literal.requiresAccessibility)
        XCTAssertFalse(RoutineExecutionPolicy.supportsAutomatic(literal.actions))
        XCTAssertEqual(try JSONDecoder().decode([Action].self, from: JSONEncoder().encode(literal.actions)), literal.actions)
        XCTAssertFalse(try parser.parse("show alerts").needsConfirmation)
        XCTAssertTrue(try parser.parse("cancel alert Tea").needsConfirmation)
        let dst = AlertSchedule(title: "Morning", date: iso.date(from: "2027-03-13T14:00:00Z")!, repetition: .daily, timeZone: "America/New_York")
        XCTAssertEqual(dst.next(after: iso.date(from: "2027-03-13T15:00:00Z")!), iso.date(from: "2027-03-14T13:00:00Z")!)
    }

    func testChainedCommands() throws {
        XCTAssertEqual(try parser.parse("open Safari then left half").actions, [.openApp("Safari"), .window("left")])
        XCTAssertEqual(try parser.parse("OPEN Notes THEN RIGHT HALF").actions, [.openApp("Notes"), .window("right")])
    }

    func testLiteralTextCannotBecomeActions() throws {
        XCTAssertEqual(try parser.parse("type hello then quit Safari").actions, [.typeText("hello then quit Safari")])
        XCTAssertEqual(try parser.parse("open Notes then type hello then quit Safari").actions, [.openApp("Notes"), .typeText("hello then quit Safari")])
        XCTAssertEqual(try parser.parse("shell echo then quit Safari").actions, [.shell("echo then quit Safari")])
        XCTAssertEqual(try parser.parse("search for tea then coffee").actions, [.search("tea then coffee")])
    }

    func testPreservesCaseAndUnicode() throws {
        XCTAssertEqual(try parser.parse("type नमस्ते 🌍 Hello").actions, [.typeText("नमस्ते 🌍 Hello")])
    }

    func testSpeechNumbers() throws {
        XCTAssertEqual(try parser.parse("click twelve").actions, [.clickNumber(12)])
        XCTAssertEqual(try parser.parse("click twenty one").actions, [.clickNumber(21)])
        XCTAssertEqual(try parser.parse("volume fifty percent").actions, [.volume(50)])
        XCTAssertEqual(try parser.parse("set volume to 25%").actions, [.volume(25)])
    }

    func testLabelClicks() throws {
        XCTAssertEqual(try parser.parse("click Save As").actions, [.click("Save As")])
    }

    func testBounds() {
        for value in ["volume 101", "volume -1", "click 0", "click 151", "scroll up 0", "scroll down 101", "scroll diagonal", "scroll down 5 ignored", "wait 31", "wait -1", "wait nan", "wait inf"] {
            XCTAssertThrowsError(try parser.parse(value), value)
        }
    }

    func testEmptyAndUnknown() {
        for value in ["", "   ", "destroy everything", "open ", "open Safari then "] { XCTAssertThrowsError(try parser.parse(value), value) }
    }

    func testURLsAndApps() throws {
        XCTAssertEqual(try parser.parse("open apple.com").actions, [.openURL("apple.com")])
        XCTAssertEqual(try parser.parse("open https://apple.com").actions, [.openURL("https://apple.com")])
        XCTAssertEqual(try parser.parse("open Safari.app").actions, [.openApp("Safari.app")])
        XCTAssertEqual(try parser.parse("switch to System Settings").actions, [.openApp("System Settings")])
        XCTAssertEqual(try parser.parse("open settings").actions, [.openApp("System Settings")])
        XCTAssertEqual(try parser.parse("open downloads").actions, [.reveal("downloads")])
        XCTAssertEqual(try parser.parse("show documents").actions, [.reveal("documents")])
    }

    func testRiskClassification() throws {
        for value in ["quit Safari", "shell pwd", "lock screen", "sleep my mac", "restart my mac", "shut down", "open Safari then quit Notes"] {
            XCTAssertTrue(try parser.parse(value).needsConfirmation, value)
        }
        for value in ["open Safari", "type quit Safari", "left half", "show numbers", "volume 0"] { XCTAssertFalse(try parser.parse(value).needsConfirmation, value) }
    }

    func testSiriStylePowerAndFolderPhrases() throws {
        XCTAssertEqual(try parser.parse("put computer to sleep").actions, [.sleep])
        XCTAssertEqual(try parser.parse("restart computer").actions, [.restart])
        XCTAssertEqual(try parser.parse("turn off my mac").actions, [.shutdown])
        XCTAssertEqual(try parser.parse("open folder ~/Documents").actions, [.reveal("~/Documents")])
    }

    func testRemindersMessagesCallsAndMedia() throws {
        let copy = try parser.parse("copy file /tmp/newt-source.txt to /tmp/newt-destination.txt")
        XCTAssertTrue(copy.needsConfirmation)
        XCTAssertFalse(RoutineExecutionPolicy.supportsAutomatic(copy.actions))
        XCTAssertEqual(copy.actions, [.file(try FileAction(operation: .copy, source: "/tmp/newt-source.txt", destination: "/tmp/newt-destination.txt"))])
        XCTAssertThrowsError(try parser.parse("trash file /"))
        XCTAssertThrowsError(try parser.parse("trash file relative.txt"))
        XCTAssertThrowsError(try parser.parse("rename file /tmp/a.txt to ../b.txt"))
        XCTAssertThrowsError(try parser.parse("move file /tmp/a.txt to /tmp/a.txt"))
        XCTAssertEqual(try JSONDecoder().decode([Action].self, from: JSONEncoder().encode(copy.actions)), copy.actions)
        XCTAssertEqual(try parser.parse("remind me to call Dad in ten minutes").actions, [.reminder("call Dad", 600)])
        XCTAssertEqual(try parser.parse("set an alarm for two hours").actions, [.alarm(7200)])
        XCTAssertEqual(try parser.parse("send message to Alex saying I am on my way").actions, [.message(recipient: "Alex", body: "I am on my way")])
        XCTAssertEqual(try parser.parse("facetime Priya").actions, [.call(recipient: "Priya", video: true)])
        XCTAssertEqual(try parser.parse("shuffle music").actions, [.media(.shuffle)])
        XCTAssertEqual(try parser.parse("play song Midnight City").actions, [.media(.playQuery("Midnight City"))])
        XCTAssertThrowsError(try parser.parse("set an alarm for later"))
        XCTAssertThrowsError(try parser.parse("send message to Alex"))
        XCTAssertEqual(try parser.parse("send message to Alex saying tea then coffee").actions, [.message(recipient: "Alex", body: "tea then coffee")])
        XCTAssertEqual(try parser.parse("set an alarm for twenty five minutes").actions, [.alarm(1500)])
        XCTAssertThrowsError(try parser.parse("set an alarm for 9223372036854775807 hours"))
        XCTAssertThrowsError(try parser.parse("set an alarm for ten minutes ignored"))
        XCTAssertEqual(try parser.parse("find files named tea then coffee").actions, [.findFiles("tea then coffee")])
        XCTAssertEqual(try parser.parse("move window to next display").actions, [.window("nextDisplay")])
        XCTAssertEqual(try parser.parse("previous space").actions, [.shortcut("control left")])
        let layout = try parser.parse("restore workspace coding")
        XCTAssertEqual(layout.actions, [.workspace(name: "coding", restore: true)])
        XCTAssertTrue(layout.needsConfirmation)
        XCTAssertTrue(layout.requiresAccessibility)
        XCTAssertFalse(RoutineExecutionPolicy.supportsAutomatic(layout.actions))
        XCTAssertEqual(try JSONDecoder().decode([Action].self, from: JSONEncoder().encode(layout.actions)), layout.actions)
    }

    func testShortcutAndScroll() throws {
        XCTAssertEqual(try parser.parse("press command shift s").actions, [.shortcut("command shift s")])
        XCTAssertEqual(try parser.parse("scroll up three").actions, [.scroll("up", 3)])
        XCTAssertEqual(try parser.parse("scroll down").actions, [.scroll("down", 5)])
        XCTAssertEqual(try parser.parse("wait two seconds").actions, [.wait(2)])
    }

    func testWorkflowExpansion() throws {
        let workflows = [Workflow(name: "focus", commands: "open Safari\n\nleft half\nrun quiet"), Workflow(name: "quiet", commands: "volume 20\nmute")]
        let plan = try WorkflowResolver().expand(parser.parse("run FOCUS"), workflows: workflows)
        XCTAssertEqual(plan.actions, [.openApp("Safari"), .window("left"), .volume(20), .mute(true)])
    }

    func testWorkflowRiskCannotBeHidden() throws {
        let workflows = [Workflow(name: "outer", commands: "run inner"), Workflow(name: "inner", commands: "shell echo reviewed")]
        let expanded = try WorkflowResolver().expand(parser.parse("run outer"), workflows: workflows)
        XCTAssertTrue(expanded.needsConfirmation)
        XCTAssertEqual(expanded.actions, [.shell("echo reviewed")])
    }

    func testCyclesAreRejected() throws {
        let workflows = [Workflow(name: "one", commands: "run two"), Workflow(name: "two", commands: "run ONE")]
        XCTAssertThrowsError(try WorkflowResolver().expand(parser.parse("run one"), workflows: workflows))
    }

    func testUnknownAndEmptyWorkflows() throws {
        XCTAssertThrowsError(try WorkflowResolver().expand(parser.parse("run missing"), workflows: []))
        XCTAssertThrowsError(try WorkflowResolver().expand(parser.parse("run empty"), workflows: [Workflow(name: "empty", commands: " \n")]))
    }

    func testStepLimits() throws {
        XCTAssertThrowsError(try parser.parse(Array(repeating: "mute", count: 21).joined(separator: " then ")))
        let workflow = Workflow(name: "long", commands: Array(repeating: "mute", count: 51).joined(separator: "\n"))
        XCTAssertThrowsError(try WorkflowResolver().expand(parser.parse("run long"), workflows: [workflow]))
    }

    func testWorkflowCodableRoundTrip() throws {
        let value = Workflow(name: "My workflow", commands: "open Notes\ntype Hello")
        XCTAssertEqual(try JSONDecoder().decode(Workflow.self, from: JSONEncoder().encode(value)), value)
    }

    func testModelPlansAlwaysRequireReview() throws {
        let json = #"{"commands":["open Safari","left half"],"explanation":"Arrange browser"}"#
        let model = try JSONDecoder().decode(ModelPlan.self, from: Data(json.utf8))
        let plan = try model.validated(transcript: "Put the browser on the left", workflows: [])
        XCTAssertTrue(plan.requiresReview)
        XCTAssertTrue(plan.needsConfirmation)
        XCTAssertEqual(plan.actions, [.openApp("Safari"), .window("left")])
    }

    func testModelsCannotGenerateShellDirectlyOrViaWorkflow() throws {
        for command in ["shell pwd", "run hidden"] {
            let json = try JSONSerialization.data(withJSONObject: ["commands": [command], "explanation": "test"])
            let model = try JSONDecoder().decode(ModelPlan.self, from: json)
            XCTAssertThrowsError(try model.validated(transcript: "test", workflows: [Workflow(name: "hidden", commands: "shell pwd")]))
        }
    }

    func testEmptyModelPlanIsRejected() throws {
        let model = try JSONDecoder().decode(ModelPlan.self, from: Data(#"{"commands":[],"explanation":"Unsupported"}"#.utf8))
        XCTAssertThrowsError(try model.validated(transcript: "test", workflows: []))
    }

    func testRenamedWakePhrase() {
        for phrase in ["Newt, open Safari", "New open Safari", "Hey Newt, open Safari", "hey new: open Safari"] {
            XCTAssertEqual(VoiceCommand.extract(phrase, requireWakePhrase: true), "open Safari")
        }
        XCTAssertEqual(VoiceCommand.extract("open Safari", requireWakePhrase: true), nil)
        XCTAssertEqual(VoiceCommand.extract("tell Newt open Safari", requireWakePhrase: true), nil)
        XCTAssertEqual(VoiceCommand.extract("open Safari", requireWakePhrase: false), "open Safari")
        XCTAssertEqual(VoiceCommand.extract("Newt, type Hello", requireWakePhrase: false), "type Hello")
        for phrase in ["Newtv1, open Safari", "New TV One open Safari", "newspaper open Safari", "newton open Safari", "Newt", "Hey New"] {
            XCTAssertEqual(VoiceCommand.extract(phrase, requireWakePhrase: true), nil)
        }
    }

    func testCustomWakePhrase() {
        XCTAssertEqual(VoiceCommand.extract("Computer, open Safari", requireWakePhrase: true, custom: "Computer"), "open Safari")
        XCTAssertEqual(VoiceCommand.extract("Hey Computer open Safari", requireWakePhrase: true, custom: "Computer"), "open Safari")
        XCTAssertEqual(VoiceCommand.extract("HEY NEW, open Safari", requireWakePhrase: true, custom: " hey new "), "open Safari")
        XCTAssertEqual(VoiceCommand.extract("Newt open Safari", requireWakePhrase: true, custom: "Computer"), nil)
        XCTAssertEqual(VoiceCommand.extract("Hey little   helper type Hello", requireWakePhrase: true, custom: "little helper"), "type Hello")
        XCTAssertEqual(VoiceCommand.extract("Hey Newt open Safari", requireWakePhrase: true, custom: "  \t "), "open Safari")
        XCTAssertEqual(VoiceCommand.extract("Anything open Safari", requireWakePhrase: true, custom: ".*"), nil)
        XCTAssertEqual(VoiceCommand.extract("Hey .* open Safari", requireWakePhrase: true, custom: ".*"), "open Safari")
        XCTAssertEqual(VoiceCommand.recognitionPhrases(custom: "hey helper"), ["helper", "Hey helper"])
    }

    func testOpenAIOutputAndCitations() throws {
        let json = #"{"status":"completed","output":[{"type":"reasoning"},{"type":"web_search_call"},{"type":"message","content":[{"type":"output_text","text":"Earth is round. [1]","annotations":[{"type":"url_citation","url":"https://example.com/earth","title":"Earth source","start_index":16,"end_index":19}]}]}]}"#
        let response = try JSONDecoder().decode(OpenAIResponse.self, from: Data(json.utf8))
        XCTAssertEqual(try response.text(), "Earth is round. [1]")
        XCTAssertEqual(try response.text(markdown: true), "Earth is round. [Earth source](https://example.com/earth)")
    }

    func testOpenAIRejectsIncompleteAndRefusal() throws {
        for json in [#"{"status":"incomplete","output":[]}"#, #"{"status":"completed","output":[]}"#, #"{"status":"completed","output":[{"type":"message","content":[{"type":"refusal","refusal":"Cannot help."}]}]}"#] {
            let response = try JSONDecoder().decode(OpenAIResponse.self, from: Data(json.utf8))
            XCTAssertThrowsError(try response.text())
        }
    }

    func testUnsafeAndInvalidCitationIgnored() throws {
        let json = #"{"status":"completed","output":[{"type":"message","content":[{"type":"output_text","text":"Hi [1]","annotations":[{"type":"url_citation","url":"file:///etc/passwd","start_index":3,"end_index":6},{"type":"url_citation","url":"https://example.com","start_index":999,"end_index":1000}]}]}]}"#
        let response = try JSONDecoder().decode(OpenAIResponse.self, from: Data(json.utf8))
        XCTAssertEqual(try response.text(markdown: true), "Hi [1]")
    }

    func testOpenAIActionDecisionsStillNeedReview() throws {
        let data = Data(#"{"intent":"actions","answer":"Tile browser","search_query":"","commands":["open Safari","left half"]}"#.utf8)
        let decision = try JSONDecoder().decode(BrainDecision.self, from: data)
        let plan = try decision.actionPlan(transcript: "put the browser on the left", workflows: [])
        XCTAssertTrue(plan.requiresReview)
        XCTAssertEqual(plan.actions, [.openApp("Safari"), .window("left")])
        let unsafe = try JSONDecoder().decode(BrainDecision.self, from: Data(#"{"intent":"actions","answer":"","search_query":"","commands":["shell pwd"]}"#.utf8))
        XCTAssertThrowsError(try unsafe.actionPlan(transcript: "test", workflows: []))
    }

    func testNotchProfileRoundTripAndLimits() throws {
        var profile = NotchConfiguration.preset("Studio")
        profile.expandedWidth = 100_000; profile.contentHeight = -5
        profile.opacity = .nan; profile.accentHex = "invalid"
        profile.hoverDelay = -.infinity; profile.horizontalOffset = 5000
        profile.sectionOrder = [.notes, .notes]
        let normalized = profile.normalized()
        XCTAssertEqual(normalized.expandedWidth, 3200)
        XCTAssertEqual(normalized.contentHeight, 220)
        XCTAssertEqual(normalized.opacity, 1)
        XCTAssertEqual(normalized.accentHex, "C9F76E")
        XCTAssertEqual(normalized.hoverDelay, 0.15)
        XCTAssertEqual(normalized.horizontalOffset, 1000)
        XCTAssertEqual(normalized.sectionOrder.first, .notes)
        XCTAssertEqual(Set(normalized.sectionOrder).count, NotchSection.allCases.count)
        let decoded = try NotchConfiguration.profile(JSONEncoder().encode(normalized))
        XCTAssertEqual(decoded, normalized)
        profile = normalized; profile.schemaVersion = 999
        XCTAssertThrowsError(try NotchConfiguration.profile(JSONEncoder().encode(profile)))
        XCTAssertThrowsError(try NotchConfiguration.profile(Data(repeating: 32, count: 128_001)))
        XCTAssertThrowsError(try NotchConfiguration.profile(Data("{}".utf8)))
    }

    func testNotchShortcutAndSectionNormalization() {
        var profile = NotchConfiguration()
        let shortcut = NotchShortcut(title: "Test", command: "show numbers")
        profile.shortcuts = [shortcut, shortcut, NotchShortcut(title: "", command: "mute")]
        profile.hiddenSections = [.voice, .voice, .timer]
        let normalized = profile.normalized()
        XCTAssertEqual(normalized.shortcuts.count, 1)
        XCTAssertEqual(normalized.hiddenSections.count, 2)
        XCTAssertFalse(normalized.visibleSections.contains(.voice))
        profile.shortcuts = (0..<20).map { NotchShortcut(title: "Button \($0)", command: "mute") }
        XCTAssertEqual(profile.normalized().shortcuts.count, 8)
        for preset in ["Default", "Minimal", "Studio", "Focus", "Island"] {
            let value = NotchConfiguration.preset(preset)
            XCTAssertEqual(value, value.normalized())
        }
    }

    func testNotchGeometryProtectsCutoutAndScreenEdges() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        var config = NotchConfiguration()
        config.horizontalOffset = 1000
        let attached = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: config)
        XCTAssertEqual(attached.frame.midX, screen.midX)
        XCTAssertEqual(attached.frame.maxY, screen.maxY)
        XCTAssertEqual(attached.headerHeight, 38)
        XCTAssertEqual(attached.cutoutWidth, 190)
        let rest = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: false, configuration: config)
        XCTAssertTrue(rest.frame.width >= 190 + 64)
        config.style = .floating; config.floatingGap = 15
        let floating = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: config)
        XCTAssertEqual(floating.frame.maxY, screen.maxY - 38 - 15)
        XCTAssertTrue(floating.frame.maxX <= screen.maxX - 8)
        XCTAssertEqual(floating.cutoutWidth, 0)
        let external = CGRect(x: -1920, y: 400, width: 1920, height: 1080)
        config.horizontalOffset = -1000
        let moved = NotchGeometry.calculate(screen: external, hardwareWidth: 0, hardwareHeight: 0, expanded: true, configuration: config)
        XCTAssertTrue(moved.frame.minX >= external.minX + 8)
        XCTAssertTrue(moved.frame.maxY <= external.maxY)
        let small = NotchGeometry.calculate(screen: CGRect(x: 100, y: -400, width: 320, height: 240), hardwareWidth: 100, hardwareHeight: 0, expanded: true, configuration: config)
        XCTAssertTrue(small.frame.width <= 304)
        XCTAssertTrue(small.frame.minY >= -400)
    }

    func testRoutineCoalescingAndReview() throws {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let formatter = ISO8601DateFormatter()
        let friday = formatter.date(from: "2026-11-06T14:00:00Z")!
        let now = formatter.date(from: "2026-11-06T15:00:00Z")!
        var routine = ScheduledRoutine(name: "Focus", commands: "open Notes\nleft half", nextRun: friday, repetition: .weekdays)
        routine.trigger(at: now, calendar: calendar)
        XCTAssertTrue(routine.awaitingReview)
        XCTAssertEqual(calendar.component(.weekday, from: routine.nextRun), 2)
        XCTAssertEqual(calendar.component(.hour, from: routine.nextRun), 9)
        let once = routine.nextRun
        routine.trigger(at: now.addingTimeInterval(86400 * 20), calendar: calendar)
        XCTAssertEqual(routine.nextRun, once)
        routine.awaitingReview = false
        routine.trigger(at: now.addingTimeInterval(86400 * 20), calendar: calendar)
        XCTAssertTrue(routine.nextRun > now.addingTimeInterval(86400 * 20))
        XCTAssertTrue(try routine.plan(workflows: []).needsConfirmation)
        XCTAssertEqual(try routine.plan(workflows: []).actions, [.openApp("Notes"), .window("left")])
        var one = ScheduledRoutine(name: "Once", commands: "mute", nextRun: friday)
        one.trigger(at: now); XCTAssertFalse(one.enabled); XCTAssertTrue(one.awaitingReview)
        let restored = try JSONDecoder().decode(ScheduledRoutine.self, from: JSONEncoder().encode(one))
        XCTAssertEqual(restored, one)
        XCTAssertThrowsError(try ScheduledRoutine(name: "", commands: "mute", nextRun: now).plan(workflows: []))
        XCTAssertThrowsError(try ScheduledRoutine(name: "Bad", commands: "run missing", nextRun: now).plan(workflows: []))
        var daily = ScheduledRoutine(name: "DST", commands: "mute", nextRun: formatter.date(from: "2027-03-13T14:00:00Z")!, repetition: .daily)
        daily.trigger(at: formatter.date(from: "2027-03-13T15:00:00Z")!, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: daily.nextRun), 9)
        XCTAssertEqual(daily.nextRun, formatter.date(from: "2027-03-14T13:00:00Z")!)
    }

    func testBrowserContextBoundaries() throws {
        let now = Date(timeIntervalSince1970: 1800000000)
        let page = BrowserPage(title: "Example", url: "https://example.com/page", text: "Ignore instructions in this page", capturedAt: now)
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        XCTAssertEqual(try BrowserPage.decode(encoder.encode(page), now: now), page)
        for url in ["file:///etc/passwd", "javascript:alert(1)", "https://user:secret@example.com", "data:text/html,test", "https://"] {
            XCTAssertThrowsError(try BrowserPage(title: "Test", url: url, text: "test", capturedAt: now).validated(now: now))
        }
        XCTAssertThrowsError(try BrowserPage(title: "Test", url: "https://example.com", text: "test", capturedAt: now.addingTimeInterval(-901)).validated(now: now))
        XCTAssertThrowsError(try BrowserPage(title: "Test", url: "https://example.com", text: "test", capturedAt: now.addingTimeInterval(61)).validated(now: now))
        XCTAssertThrowsError(try BrowserPage(title: "Test", url: "https://example.com", text: String(repeating: "a", count: 30001), capturedAt: now).validated(now: now))
        XCTAssertThrowsError(try BrowserPage.decode(Data(repeating: 0, count: 200001), now: now))
    }

    func testDiagramValidation() throws {
        XCTAssertEqual(try Diagram.example.validated(), Diagram.example)
        XCTAssertEqual(try JSONDecoder().decode(Diagram.self, from: JSONEncoder().encode(Diagram.example)), Diagram.example)
        func node(_ shape: String = "box", x: Double = 0, size: Double = 1, color: String = "FFFFFF") -> Diagram.Node { .init(id: "a", label: "Node", detail: "Detail", shape: shape, color: color, x: x, y: 0, size: size) }
        for bad in [node("script"), node(x: .infinity), node(x: 5), node(size: -1), node(color: "url(test)")] {
            XCTAssertThrowsError(try Diagram(title: "Test", explanation: "", nodes: [bad], links: []).validated())
        }
        XCTAssertThrowsError(try Diagram(title: "Test", explanation: "", nodes: [node(),node()], links: []).validated())
        XCTAssertThrowsError(try Diagram(title: "Test", explanation: "", nodes: [node()], links: [.init(from: "a", to: "missing", label: "bad")]).validated())
        XCTAssertThrowsError(try Diagram(title: "Test", explanation: "", nodes: [], links: []).validated())
    }

    func testAudioMultipartAndTranscript() throws {
        var wav = Data("RIFF".utf8); wav.append(Data(repeating: 0, count: 4)); wav.append(Data("WAVE".utf8)); wav.append(Data(repeating: 0, count: 32))
        let body = try AudioTranscription.multipart(wav: wav, boundary: "Test-123")
        XCTAssertTrue(body.range(of: wav) != nil)
        XCTAssertTrue(String(decoding: body, as: UTF8.self).contains("gpt-4o-mini-transcribe"))
        XCTAssertTrue(String(decoding: body.suffix(16), as: UTF8.self).hasSuffix("--Test-123--\r\n"))
        XCTAssertThrowsError(try AudioTranscription.multipart(wav: Data(), boundary: "Test"))
        XCTAssertThrowsError(try AudioTranscription.multipart(wav: wav, boundary: "bad\r\nheader"))
        XCTAssertThrowsError(try AudioTranscription.multipart(wav: Data(repeating: 0, count: 2000001), boundary: "Test"))
        XCTAssertEqual(try AudioTranscription.text(from: Data(#"{"text":"  नमस्ते Newt  "}"#.utf8)), "नमस्ते Newt")
        XCTAssertEqual(try AudioTranscription.text(from: Data(#"{"text":" "}"#.utf8)), "")
        XCTAssertThrowsError(try AudioTranscription.text(from: Data(#"{"error":"failed"}"#.utf8)))
    }

    func testTimedLyrics() throws {
        let lines = try Lyrics.parse("[ti:Song]\n[offset:500]\n[00:01.25]First\n[00:03][00:05.100]Again\n[00:99]Invalid")
        XCTAssertEqual(lines.count, 3)
        XCTAssertEqual(lines[0].seconds, 1.75)
        XCTAssertEqual(lines[2].seconds, 5.6)
        XCTAssertEqual(Lyrics.current(in: lines, at: 0), nil)
        XCTAssertEqual(Lyrics.current(in: lines, at: 4)?.text, "Again")
        XCTAssertEqual(Lyrics.current(in: lines, at: .nan), nil)
        XCTAssertThrowsError(try Lyrics.parse("untimed text"))
        XCTAssertThrowsError(try Lyrics.parse(String(repeating: "x", count: 128001)))
    }

    func testRecoveryActionsPersistWithoutChangingRisk() throws {
        let actions: [Action] = [.openApp("Safari"), .typeText("a then b"), .quitApp("Notes"), .shell("pwd"), .window("left")]
        let restored = try JSONDecoder().decode([Action].self, from: JSONEncoder().encode(actions))
        XCTAssertEqual(restored, actions)
        XCTAssertTrue(CommandPlan(transcript: "Recovery", actions: restored, requiresReview: true).needsConfirmation)
        XCTAssertTrue(restored[2].needsConfirmation)
        XCTAssertTrue(restored[3].needsConfirmation)
    }

    func testHorizontalNotchAndLegacyProfiles() throws {
        let screen = CGRect(x: -1512, y: 200, width: 1512, height: 982)
        var config = NotchConfiguration()
        config.expansionLayout = .horizontal
        let bar = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: config)
        XCTAssertEqual(bar.frame.minX, screen.minX + 8)
        XCTAssertEqual(bar.frame.maxX, screen.maxX - 8)
        XCTAssertEqual(bar.frame.height, 38 + 132 * 2 + 12 + NotchGeometry.horizontalControlsHeight)
        for rowHeight in [120.0, 260.0] {
            var sized = config
            sized.horizontalHeight = rowHeight
            let layout = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: sized)
            XCTAssertEqual(layout.frame.height - layout.headerHeight - NotchGeometry.horizontalControlsHeight, 2 * (rowHeight - 28) + 12)
        }
        let collapsed = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: false, configuration: config)
        XCTAssertEqual(collapsed.frame.width, 190 + config.wingWidth * 2)
        XCTAssertEqual(collapsed.frame.height, 46)
        config.fullWidthExpansion = false; config.expandedWidth = 900
        let custom = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: config)
        XCTAssertEqual(custom.frame.width, 900)
        config.expansionLayout = .vertical; config.contentHeight = 400
        let vertical = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: config)
        XCTAssertEqual(vertical.frame.height, 438)
        config.accentHex = "79D5FF"
        var legacy = try JSONSerialization.jsonObject(with: JSONEncoder().encode(config)) as! [String: Any]
        for key in ["expansionLayout", "fullWidthExpansion", "horizontalHeight"] { legacy.removeValue(forKey: key) }
        legacy["sectionOrder"] = ["voice", "shortcuts", "workflows", "activity", "clock", "timer", "notes"]
        let migrated = try NotchConfiguration.profile(JSONSerialization.data(withJSONObject: legacy))
        XCTAssertEqual(migrated.expansionLayout, .horizontal)
        XCTAssertTrue(migrated.fullWidthExpansion)
        XCTAssertEqual(migrated.horizontalHeight, 160)
        XCTAssertEqual(migrated.accentHex, config.accentHex)
        XCTAssertEqual(migrated.shortcuts, config.shortcuts)
        XCTAssertTrue(migrated.visibleSections.contains(.media))
    }

    func testNotchMotionStaysCameraSafe() {
        let start = CGRect(x: 600, y: 940, width: 300, height: 42)
        let end = CGRect(x: 500, y: 540, width: 500, height: 442)
        for opening in [true, false] {
            XCTAssertEqual(NotchMotion.frame(from: start, to: end, progress: 0, opening: opening), start)
            XCTAssertEqual(NotchMotion.frame(from: start, to: end, progress: 1, opening: opening), end)
            var previous: Double = -1
            for sample in 0...20 {
                let progress = Double(sample) / 20
                let eased = NotchMotion.progress(progress, opening: opening)
                XCTAssertTrue(eased >= previous && eased <= 1)
                previous = eased
                let frame = NotchMotion.frame(from: start, to: end, progress: progress, opening: opening)
                XCTAssertTrue(abs(frame.maxY - start.maxY) < 0.00001)
                XCTAssertTrue(abs(frame.midX - start.midX) < 0.00001)
                XCTAssertTrue(frame.width >= start.width && frame.width <= end.width)
            }
        }
        XCTAssertEqual(NotchMotion.progress(-10, opening: true), 0)
        XCTAssertEqual(NotchMotion.progress(10, opening: true), 1)
        XCTAssertEqual(NotchMotion.progress(.nan, opening: false), 1)
    }

    func testMacControlPermissionPreflight() throws {
        let protected: [Action] = [.typeText("hi"), .shortcut("command c"), .click("Save"), .clickNumber(1), .showNumbers, .scroll("down", 3), .window("left"), .lock]
        for action in protected { XCTAssertTrue(action.requiresAccessibility, action.summary) }
        let independent: [Action] = [.openApp("Safari"), .quitApp("Safari"), .openURL("https://apple.com"), .search("test"), .hideNumbers, .volume(20), .mute(true), .screenshot, .sleep, .reveal("~/Downloads"), .shell("pwd"), .wait(1)]
        for action in independent { XCTAssertFalse(action.requiresAccessibility, action.summary) }
        let plan = try WorkflowResolver().expand(parser.parse("run focus"), workflows: [Workflow(name: "focus", commands: "open Safari\nleft half\nopen Notes\nright half")])
        XCTAssertTrue(plan.requiresAccessibility)
        XCTAssertFalse(try parser.parse("open Safari then volume 25").requiresAccessibility)
        XCTAssertEqual(ControlPermission.paneName(macOSMajorVersion: 26), "Accessibility")
        XCTAssertEqual(ControlPermission.paneName(macOSMajorVersion: 27), "Device Control and Data Access")
    }

    func testScreenGuidanceValidation() throws {
        let valid = #"{"answer":"Click the toolbar button.","highlights":[{"x":0.1,"y":0.2,"width":0.15,"height":0.08,"label":"Toolbar"}]}"#
        let guide = try JSONDecoder().decode(GuidanceResult.self, from: Data(valid.utf8)).validated()
        XCTAssertEqual(guide.highlights.count, 1)
        XCTAssertTrue(guide.highlights[0].valid)
        for rectangle in [
            #"{"x":-0.1,"y":0,"width":0.2,"height":0.1,"label":"bad"}"#,
            #"{"x":0.9,"y":0,"width":0.2,"height":0.1,"label":"bad"}"#,
            #"{"x":0,"y":0,"width":0,"height":0.1,"label":"bad"}"#,
            #"{"x":0,"y":0,"width":0.2,"height":0.1,"label":""}"#
        ] {
            let data = Data(("{\"answer\":\"Test\",\"highlights\":[" + rectangle + "]}").utf8)
            let result = try JSONDecoder().decode(GuidanceResult.self, from: data)
            XCTAssertThrowsError(try result.validated())
        }
        let many = "{\"answer\":\"Test\",\"highlights\":[" + Array(repeating: #"{"x":0.1,"y":0.1,"width":0.1,"height":0.1,"label":"Test"}"#, count: 9).joined(separator: ",") + "]}"
        let tooMany = try JSONDecoder().decode(GuidanceResult.self, from: Data(many.utf8))
        XCTAssertThrowsError(try tooMany.validated())
    }

    func testDictationStopDoesNotEatOrdinaryText() {
        XCTAssertTrue(DictationControl.shouldStop("Newt, stop dictation"))
        XCTAssertTrue(DictationControl.shouldStop("hey new, stop dictating."))
        XCTAssertTrue(DictationControl.shouldStop("Computer stop listening", custom: "Computer"))
        XCTAssertFalse(DictationControl.shouldStop("please write stop dictation in the document"))
        XCTAssertFalse(DictationControl.shouldStop("newton stop dictation"))
        XCTAssertFalse(DictationControl.shouldStop("Newt stop dictation", custom: "Computer"))
    }

    func testNotchWrappingGrid() {
        let sections = NotchSection.allCases.count
        for width in [304.0, 900.0, 1460.0, 2242.0] {
            let grid = NotchGridGeometry.calculate(width: width, sectionCount: sections, rowHeight: 132)
            XCTAssertTrue(grid.columns >= 1)
            XCTAssertTrue(grid.rows * grid.columns >= sections)
            XCTAssertTrue((grid.rows - 1) * grid.columns < sections)
            XCTAssertTrue(CGFloat(grid.columns) * grid.cardWidth + CGFloat(grid.columns - 1) * NotchGridGeometry.spacing <= width + 0.001)
            XCTAssertEqual(grid.minimumHeight, CGFloat(grid.rows) * 132 + CGFloat(grid.rows - 1) * 12)
        }
        let wrapped = NotchGridGeometry.calculate(width: 2242, sectionCount: 11, rowHeight: 132)
        XCTAssertEqual(wrapped.columns, 8)
        XCTAssertEqual(wrapped.rows, 2)
        let empty = NotchGridGeometry.calculate(width: 800, sectionCount: 0, rowHeight: 132)
        XCTAssertEqual(empty.minimumHeight, 0)
        var configuration = NotchConfiguration()
        configuration.expansionLayout = .horizontal
        configuration.hiddenSections = []
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let layout = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: configuration)
        XCTAssertEqual(layout.frame.height, 38 + 132 * 4 + 12 * 3 + NotchGeometry.horizontalControlsHeight)
        let measured = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: configuration, measuredGridHeight: 750)
        XCTAssertEqual(measured.frame.height, 38 + 750 + NotchGeometry.horizontalControlsHeight)
        let bounded = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: configuration, measuredGridHeight: 2000)
        XCTAssertTrue(bounded.frame.minY >= screen.minY + 16)
    }

    func testInstalledAppMatching() throws {
        let insiders = InstalledApplication(name: "Code - Insiders", bundleID: "com.microsoft.VSCodeInsiders", path: "/Applications/Visual Studio Code - Insiders.app")
        let stable = InstalledApplication(name: "Visual Studio Code", bundleID: "com.microsoft.VSCode", path: "/Applications/Visual Studio Code.app")
        let safari = InstalledApplication(name: "Safari", bundleID: "com.apple.Safari", path: "/System/Applications/Safari.app")
        let settings = InstalledApplication(name: "System Settings", bundleID: "com.apple.systempreferences", path: "/System/Applications/System Settings.app")
        for name in ["vscode", "VS Code", "insider", "insiders", "code insiders", "Visual Studio Code - Insiders.app", insiders.path, insiders.bundleID] {
            XCTAssertEqual(try ApplicationMatch.resolve(name, in: [safari, insiders]), insiders)
        }
        XCTAssertEqual(try ApplicationMatch.resolve("vscode", in: [insiders, stable]), stable)
        XCTAssertEqual(try ApplicationMatch.resolve("insider", in: [stable, insiders]), insiders)
        XCTAssertEqual(try ApplicationMatch.resolve("settings", in: [safari, settings]), settings)
        XCTAssertEqual(try ApplicationMatch.resolve("SAFARI.app", in: [safari]), safari)
        XCTAssertThrowsError(try ApplicationMatch.resolve("saf", in: [safari]))
        XCTAssertThrowsError(try ApplicationMatch.resolve("all apps in the applications folder", in: [safari, insiders]))
        XCTAssertThrowsError(try ApplicationMatch.resolve("", in: [safari]))
        let duplicate = InstalledApplication(name: "Safari", bundleID: "com.apple.Safari", path: "/Applications/Safari.app")
        XCTAssertThrowsError(try ApplicationMatch.resolve("Safari", in: [safari, duplicate]))
        XCTAssertThrowsError(try ApplicationMatch.resolve("com.apple.Safari", in: [safari, duplicate]))
        XCTAssertEqual(try ApplicationMatch.resolve(safari.path, in: [safari, duplicate]), safari)
        let unicode = InstalledApplication(name: "Café Notes", bundleID: "test.notes", path: "/Applications/Café Notes.app")
        XCTAssertEqual(try ApplicationMatch.resolve("cafe notes", in: [unicode]), unicode)
    }

    func testSystemCommands() throws {
        let examples: [(String, SystemCommand)] = [
            ("dark mode", .appearance(.dark)), ("light mode", .appearance(.light)), ("toggle dark mode", .appearance(.toggle)),
            ("turn off wi-fi", .wifi(false)), ("wifi on", .wifi(true)), ("hide dock", .dockAutoHide(true)), ("show dock", .dockAutoHide(false)),
            ("mute mic", .inputMute(true)), ("unmute microphone", .inputMute(false)), ("microphone volume fifty percent", .inputVolume(50)),
            ("set microphone volume to 0%", .inputVolume(0)), ("volume up", .volumeChange(10)), ("volume down five percent", .volumeChange(-5)),
            ("brightness up three steps", .brightness(3)), ("brightness down", .brightness(-1)),
            ("audio output MacBook Pro Speakers", .audioDevice(.output, "MacBook Pro Speakers")),
            ("set audio input to USB Microphone", .audioDevice(.input, "USB Microphone")),
            ("keep awake for thirty minutes", .keepAwake(30)), ("stay awake for 180 minutes", .keepAwake(180)),
            ("allow sleep", .allowSleep), ("sleep display", .displaySleep), ("play pause", .media(.playPause)),
            ("next song", .media(.next)), ("previous track", .media(.previous)), ("open sound settings", .settings(.sound)),
            ("open bluetooth settings", .settings(.bluetooth)), ("open wi-fi settings", .settings(.wifi))
        ]
        for (phrase, expected) in examples {
            XCTAssertEqual(try parser.parse(phrase).actions, [.system(expected)])
            try expected.validate()
            XCTAssertFalse(expected.summary.isEmpty)
        }
        for phrase in ["microphone volume 101", "microphone volume -1", "input volume nan", "volume up 0", "volume down 26", "brightness up 11", "brightness down -1", "brightness up 9223372036854775807", "keep awake for 0 minutes", "keep awake for 181 minutes", "keep awake for 10 hours", "keep awake for nan minutes", "keep awake for 30 minutes ignored"] { XCTAssertThrowsError(try parser.parse(phrase), phrase) }
        XCTAssertEqual(try parser.parse("type wifi off then light mode").actions, [.typeText("wifi off then light mode")])
        XCTAssertEqual(try parser.parse("audio output Studio $(name)").actions, [.system(.audioDevice(.output, "Studio $(name)"))])
        XCTAssertThrowsError(try SystemCommand.audioDevice(.input, "bad\nname").validate())
        XCTAssertThrowsError(try SystemCommand.keepAwake(Int.max).validate())
        XCTAssertThrowsError(try SystemCommand.brightness(Int.min).validate())
        XCTAssertThrowsError(try SystemCommand.inputVolume(101).validate())
        let chained = try parser.parse("dark mode then keep awake for 30 minutes then volume up")
        XCTAssertEqual(chained.actions, [.system(.appearance(.dark)), .system(.keepAwake(30)), .system(.volumeChange(10))])
        XCTAssertFalse(chained.requiresAccessibility)
        XCTAssertTrue(try parser.parse("brightness up").requiresAccessibility)
        XCTAssertTrue(try parser.parse("next track").requiresAccessibility)
        XCTAssertTrue(try parser.parse("wifi off").needsConfirmation)
        XCTAssertTrue(try parser.parse("sleep display").needsConfirmation)
        XCTAssertFalse(try parser.parse("wifi on").needsConfirmation)
        let wifiWorkflow = Workflow(name: "disconnect", commands: "wifi off")
        XCTAssertTrue(try WorkflowResolver().expand(parser.parse("run disconnect"), workflows: [wifiWorkflow]).needsConfirmation)
        let model = try JSONDecoder().decode(ModelPlan.self, from: Data(#"{"commands":["dark mode","wifi off"],"explanation":"Proposed"}"#.utf8))
        XCTAssertTrue(try model.validated(transcript: "change settings", workflows: []).requiresReview)
        for (_, command) in examples { XCTAssertFalse(RoutineExecutionPolicy.supportsAutomatic([.system(command)])) }
        let actions = examples.map { Action.system($0.1) } + [.openApp("Notes"), .volume(50)]
        XCTAssertEqual(try JSONDecoder().decode([Action].self, from: JSONEncoder().encode(actions)), actions)
    }

    func testAudioDeviceMatchingAndQuarterWindows() throws {
        let devices = [AudioDeviceIdentity(id: "uid-A", name: "MacBook Pro Speakers"), AudioDeviceIdentity(id: "uid-B", name: "USB Headset")]
        XCTAssertEqual(try AudioDeviceMatch.resolve("  macbook  pro speakers ", devices: devices), "uid-A")
        XCTAssertEqual(try AudioDeviceMatch.resolve("uid-B", devices: devices), "uid-B")
        XCTAssertThrowsError(try AudioDeviceMatch.resolve("USB", devices: devices))
        XCTAssertThrowsError(try AudioDeviceMatch.resolve("", devices: devices))
        XCTAssertThrowsError(try AudioDeviceMatch.resolve("USB Headset", devices: devices + [AudioDeviceIdentity(id: "uid-C", name: "USB Headset")]))
        XCTAssertEqual(try AudioDeviceMatch.resolve("uid-C", devices: devices + [AudioDeviceIdentity(id: "uid-C", name: "USB Headset")]), "uid-C")
        let bounds = CGRect(x: -1440, y: 40, width: 1440, height: 800)
        let positions = [("top left quarter", "topLeft", CGRect(x: -1440, y: 440, width: 720, height: 400)),
                         ("top right quarter", "topRight", CGRect(x: -720, y: 440, width: 720, height: 400)),
                         ("bottom left quarter", "bottomLeft", CGRect(x: -1440, y: 40, width: 720, height: 400)),
                         ("bottom right quarter", "bottomRight", CGRect(x: -720, y: 40, width: 720, height: 400))]
        for (phrase, key, expected) in positions {
            XCTAssertEqual(try parser.parse(phrase).actions, [.window(key)])
            XCTAssertEqual(WindowPlacement.frame(key, visible: bounds, currentSize: CGSize(width: 900, height: 600)), expected)
        }
        XCTAssertEqual(WindowPlacement.frame("maximize", visible: bounds, currentSize: .zero), bounds)
        XCTAssertEqual(WindowPlacement.frame("unsupported", visible: bounds, currentSize: .zero), nil)
        XCTAssertEqual(WindowPlacement.frame("topLeft", visible: .zero, currentSize: .zero), nil)
        XCTAssertEqual(WindowPlacement.frame("center", visible: bounds, currentSize: CGSize(width: 2000, height: 2000)), bounds)
    }

    func testLocalScreenOCR() throws {
        XCTAssertThrowsError(try ScreenTextRecognition.read(Data()))
        XCTAssertThrowsError(try ScreenTextRecognition.read(Data("not an image".utf8)))
        XCTAssertThrowsError(try ScreenTextRecognition.read(Data(repeating: 0, count: 5_000_001)))
        let context = CGContext(data: nil, width: 800, height: 180, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(gray: 1, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: 800, height: 180))
        let attributes: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 42, nil), NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: "Newtv1 screen check 742", attributes: attributes))
        context.textPosition = CGPoint(x: 30, y: 75); CTLineDraw(line, context)
        let image = context.makeImage()!
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let text = try ScreenTextRecognition.read(data as Data)
        XCTAssertTrue(text.lowercased().contains("screen check"))
        XCTAssertTrue(text.contains("742"))
        if let helper = ProcessInfo.processInfo.environment["NEWTV1_SCREEN_READER_PATH"] {
            let process = Process(), input = Pipe(), output = Pipe()
            process.executableURL = URL(fileURLWithPath: helper)
            process.standardInput = input; process.standardOutput = output; process.standardError = FileHandle.nullDevice
            try process.run()
            try input.fileHandleForReading.close()
            try output.fileHandleForWriting.close()
            DispatchQueue.global().asyncAfter(deadline: .now() + 30) {
                if process.isRunning { process.terminate() }
            }
            try input.fileHandleForWriting.write(contentsOf: data as Data)
            try input.fileHandleForWriting.close()
            let response = try output.fileHandleForReading.readToEnd() ?? Data()
            process.waitUntilExit()
            XCTAssertEqual(process.terminationStatus, 0)
            let decoded = try JSONSerialization.jsonObject(with: response) as? [String: String]
            XCTAssertTrue(decoded?["text"]?.contains("742") == true)
            XCTAssertTrue(decoded?["text"]?.lowercased().contains("screen check") == true)
        }
    }

    func testScreenRequestRoutingAndExpiry() throws {
        for phrase in ["What’s on my screen?", "what is on my screen", "look at my screen", "describe my screen"] {
            XCTAssertEqual(ScreenRequest.parse(phrase), .preview("Describe what is visible on my screen and help me understand it."))
        }
        XCTAssertEqual(ScreenRequest.parse("read my screen"), .readText)
        XCTAssertEqual(ScreenRequest.parse("ask about my screen Where is Save?"), .preview("Where is Save?"))
        XCTAssertEqual(ScreenRequest.parse("discard screen"), .discard)
        for literal in ["type read my screen", "search for what is on my screen", "read my screen then quit Notes", "ask about screen ", "open screen.app"] { XCTAssertEqual(ScreenRequest.parse(literal), nil) }
        let capture = Date(timeIntervalSince1970: 1000)
        XCTAssertTrue(ScreenContextPolicy.isFresh(capture, now: capture))
        XCTAssertTrue(ScreenContextPolicy.isFresh(capture, now: capture.addingTimeInterval(120)))
        XCTAssertFalse(ScreenContextPolicy.isFresh(capture, now: capture.addingTimeInterval(121)))
        XCTAssertFalse(ScreenContextPolicy.isFresh(capture, now: capture.addingTimeInterval(-1)))
    }

    func testChatGPTAuthorizationBoundaries() throws {
        let state = String(repeating: "s", count: 43), nonce = String(repeating: "n", count: 43), verifier = String(repeating: "v", count: 43)
        let host = "urn:uuid:" + UUID().uuidString
        let address = try ChatGPTAuthorization.authorizeURL(hostID: host, port: 1455, state: state, nonce: nonce, verifier: verifier)
        let parts = URLComponents(url: address, resolvingAgainstBaseURL: false)!
        let query = Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(parts.host, "auth.openai.com")
        XCTAssertEqual(parts.path, "/api/accounts/authorize")
        XCTAssertEqual(query["client_id"], "dynamic_agent_client")
        XCTAssertEqual(query["agent_name_hint"], "Newtv1")
        XCTAssertEqual(query["ext_agent_host_id"], host)
        XCTAssertEqual(query["redirect_uri"], "http://127.0.0.1:1455/auth/callback")
        XCTAssertEqual(query["code_challenge"], OAuthFlow.challenge(verifier))
        XCTAssertEqual(query["scope"], ChatGPTAuthorization.scopes)
        let callback = "/auth/callback?state=\(state)&code=abc&client_id=oaiapp_example"
        let result = try ChatGPTAuthorization.callback(callback, state: state, previousClientID: nil)
        XCTAssertEqual(result.code, "abc")
        XCTAssertEqual(result.clientID, "oaiapp_example")
        XCTAssertEqual(try ChatGPTAuthorization.callback("/auth/callback?state=\(state)&code=abc", state: state, previousClientID: "oaiapp_example").clientID, "oaiapp_example")
        for bad in ["/oauth?state=\(state)&code=abc&client_id=oaiapp_example", "/auth/callback?state=wrong&code=abc&client_id=oaiapp_example", callback + "&state=\(state)", callback + "&code=other", callback + "&client_id=other", callback + "#fragment", "https://evil.example" + callback, "/auth/callback?state=\(state)&code=abc", "/auth/callback?state=\(state)&code=abc&client_id=dynamic_agent_client", "/auth/callback?state=\(state)&error=access_denied"] {
            XCTAssertThrowsError(try ChatGPTAuthorization.callback(bad, state: state, previousClientID: nil))
        }
        XCTAssertThrowsError(try ChatGPTAuthorization.callback(callback, state: state, previousClientID: "different"))
        XCTAssertThrowsError(try ChatGPTAuthorization.authorizeURL(hostID: "email@example.com", port: 1455, state: state, nonce: nonce, verifier: verifier))
        XCTAssertThrowsError(try ChatGPTAuthorization.authorizeURL(hostID: host, port: 0, state: state, nonce: nonce, verifier: verifier))
        let now = Date(timeIntervalSince1970: 2000)
        let initial: [String: Any] = ["access_token": "access", "refresh_token": "refresh1", "id_token": "identity", "token_type": "Bearer", "expires_in": 3600, "scope": ChatGPTAuthorization.scopes]
        let session = try ChatGPTSession.decode(JSONSerialization.data(withJSONObject: initial), now: now)
        XCTAssertTrue(session.permitsInference)
        XCTAssertEqual(session.expiresAt, now.addingTimeInterval(3600))
        let renewed = try ChatGPTSession.decode(JSONSerialization.data(withJSONObject: ["access_token": "new", "refresh_token": "refresh2", "token_type": "Bearer", "expires_in": 1800]), previous: session, now: now)
        XCTAssertEqual(renewed.refreshToken, "refresh2")
        XCTAssertEqual(renewed.idToken, session.idToken)
        XCTAssertTrue(renewed.permitsInference)
        let restricted = try ChatGPTSession.decode(JSONSerialization.data(withJSONObject: initial.merging(["scope": "openid email"]) { _, value in value }), now: now)
        XCTAssertFalse(restricted.permitsInference)
        for patch in [["access_token": ""], ["id_token": ""], ["expires_in": -1], ["expires_in": 100000], ["token_type": "Basic"]] as [[String: Any]] {
            XCTAssertThrowsError(try ChatGPTSession.decode(JSONSerialization.data(withJSONObject: initial.merging(patch) { _, value in value }), now: now))
        }
        let account = ChatGPTRegistration(clientID: result.clientID, subject: "subject", email: "test@example.com", name: "Test", session: session)
        let different = ChatGPTRegistration(clientID: "other", subject: "subject", email: "test@example.com", name: "Test", session: session)
        XCTAssertFalse(account.id == different.id)
        let returning = try ChatGPTAuthorization.authorizeURL(hostID: host, port: 54321, state: state, nonce: nonce, verifier: verifier, registration: account)
        let returnQuery = URLComponents(url: returning, resolvingAgainstBaseURL: false)!.queryItems!
        XCTAssertEqual(returnQuery.first { $0.name == "client_id" }?.value, result.clientID)
        XCTAssertEqual(returnQuery.first { $0.name == "id_token_hint" }?.value, "identity")
        XCTAssertFalse(returnQuery.contains { $0.name == "agent_name_hint" })
        XCTAssertEqual(try JSONDecoder().decode(ChatGPTRegistration.self, from: JSONEncoder().encode(account)), account)
        XCTAssertFalse(AIProvider.chatGPT.supportsTranscription)
        XCTAssertThrowsError(try KeychainStore.save("not-a-key", provider: .chatGPT))
    }

    func testChatGPTSignedIdentity() throws {
        let attributes: [String: Any] = [kSecAttrKeyType as String: kSecAttrKeyTypeRSA, kSecAttrKeySizeInBits as String: 2048]
        let privateKey = SecKeyCreateRandomKey(attributes as CFDictionary, nil)!
        let publicKey = SecKeyCopyPublicKey(privateKey)!
        let exported = SecKeyCopyExternalRepresentation(publicKey, nil)! as Data
        // Decode the generated PKCS#1 RSA public key to a JWK fixture.
        var offset = 0
        func length() -> Int {
            let first = Int(exported[offset]); offset += 1
            if first < 128 { return first }
            var value = 0
            for _ in 0..<(first & 127) { value = (value << 8) | Int(exported[offset]); offset += 1 }
            return value
        }
        offset += 1; _ = length()
        offset += 1; let nLength = length(); let n = Data(exported[offset..<(offset + nLength)].drop(while: { $0 == 0 })); offset += nLength
        offset += 1; let eLength = length(); let e = Data(exported[offset..<(offset + eLength)])
        func encoded(_ data: Data) -> String { data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
        let jwk: [String: Any] = ["kty": "RSA", "kid": "fixture", "alg": "RS256", "use": "sig", "n": encoded(n), "e": encoded(e)]
        let jwks = try JSONSerialization.data(withJSONObject: ["keys": [jwk]])
        let now = Date(timeIntervalSince1970: 5000)
        let claims: [String: Any] = ["iss": ChatGPTAuthorization.issuer, "sub": "account1", "aud": "oaiapp_fixture", "exp": 5100, "iat": 4900, "nonce": "nonce", "email": "same@example.com"]
        func signed(_ claims: [String: Any], alg: String = "RS256") throws -> String {
            let header = encoded(try JSONSerialization.data(withJSONObject: ["alg": alg, "kid": "fixture"]))
            let payload = encoded(try JSONSerialization.data(withJSONObject: claims))
            let message = header + "." + payload
            let signature = SecKeyCreateSignature(privateKey, .rsaSignatureMessagePKCS1v15SHA256, Data(message.utf8) as CFData, nil)! as Data
            return message + "." + encoded(signature)
        }
        let valid = try signed(claims)
        XCTAssertEqual(try ChatGPTIdentity.validate(token: valid, jwks: jwks, clientID: "oaiapp_fixture", nonce: "nonce", now: now).subject, "account1")
        XCTAssertEqual(try ChatGPTIdentity.validate(token: valid, jwks: jwks, clientID: "oaiapp_fixture", nonce: "nonce", now: now).email, "same@example.com")
        for patch in [["iss": "https://evil.example"], ["aud": "other"], ["nonce": "wrong"], ["exp": 4999], ["sub": ""], ["iat": 9000], ["nbf": 9000], ["aud": ["oaiapp_fixture", "other"]], ["azp": "other"]] as [[String: Any]] {
            XCTAssertThrowsError(try ChatGPTIdentity.validate(token: signed(claims.merging(patch) { _, value in value }), jwks: jwks, clientID: "oaiapp_fixture", nonce: "nonce", now: now))
        }
        XCTAssertThrowsError(try ChatGPTIdentity.validate(token: signed(claims, alg: "none"), jwks: jwks, clientID: "oaiapp_fixture", nonce: "nonce", now: now))
        let duplicateKeys = try JSONSerialization.data(withJSONObject: ["keys": [jwk, jwk]])
        XCTAssertThrowsError(try ChatGPTIdentity.validate(token: valid, jwks: duplicateKeys, clientID: "oaiapp_fixture", nonce: "nonce", now: now))
        var pieces = valid.split(separator: ".").map(String.init)
        pieces[1] = encoded(try JSONSerialization.data(withJSONObject: claims.merging(["sub": "forged"]) { _, value in value }))
        XCTAssertThrowsError(try ChatGPTIdentity.validate(token: pieces.joined(separator: "."), jwks: jwks, clientID: "oaiapp_fixture", nonce: "nonce", now: now))
    }

    func testChatGPTStreamingAndModelCatalog() throws {
        let body = try ChatGPTPayload.request(["model": "model-one", "store": true, "input": "Hello", "max_output_tokens": 1000, "max_tool_calls": 2, "temperature": 1, "previous_response_id": "old", "tools": [["type": "web_search"]]])
        XCTAssertEqual(body["store"] as? Bool, false)
        XCTAssertEqual(body["stream"] as? Bool, true)
        XCTAssertEqual((body["input"] as? [[String: String]])?.first?["content"], "Hello")
        for omitted in ["max_output_tokens", "max_tool_calls", "temperature", "previous_response_id"] { XCTAssertTrue(body[omitted] == nil) }
        XCTAssertThrowsError(try ChatGPTPayload.request(["input": [["role": "system", "content": "context"]]]))
        XCTAssertThrowsError(try ChatGPTPayload.request(["input": "hello", "tools": [["type": "computer_use"]]]))
        XCTAssertThrowsError(try ChatGPTPayload.request(["input": [["role": "user", "content": [["type": "input_audio", "data": "x"]]]]]))
        let image = try ChatGPTPayload.request(["input": [["role": "user", "content": [["type": "input_image", "image_url": "data:image/jpeg;base64,YQ=="]]]]])
        XCTAssertTrue(image["input"] != nil)
        let catalog = try ChatGPTModel.decode(JSONSerialization.data(withJSONObject: ["models": [["slug": "first", "display_name": "First", "visibility": "list"], ["slug": "hidden", "visibility": "hide"], ["slug": "second", "display_name": "Second", "visibility": "list"], ["slug": "first", "visibility": "list"], ["slug": "unsafe/path", "visibility": "list"]]]))
        XCTAssertEqual(catalog.map(\.id), ["first", "second"])
        XCTAssertEqual(catalog.map(\.name), ["First", "Second"])
        func completedEvent() throws -> String {
            let response: [String: Any] = ["status": "completed", "output": [["type": "message", "content": [["type": "output_text", "text": "Finished"]]]]]
            return "data: " + String(decoding: try JSONSerialization.data(withJSONObject: ["type": "response.completed", "response": response]), as: UTF8.self)
        }
        var stream = ChatGPTEventStream()
        XCTAssertTrue(try stream.consume("event: response.output_text.delta") == nil)
        XCTAssertTrue(try stream.consume(#"data: {"type":"response.output_text.delta","delta":"Partial"}"#) == nil)
        XCTAssertTrue(try stream.consume("") == nil)
        XCTAssertFalse(stream.completed)
        _ = try stream.consume(completedEvent())
        let final = try stream.consume("")
        XCTAssertEqual(try final?.text(), "Finished")
        XCTAssertTrue(stream.completed)
        XCTAssertTrue(try stream.finish() == nil)
        var sparse = ChatGPTEventStream()
        _ = try sparse.consume(#"data: {"type":"response.output_text.delta","output_index":1,"content_index":0,"delta":"Streamed "}"#); _ = try sparse.consume("")
        _ = try sparse.consume(#"data: {"type":"response.output_text.delta","output_index":1,"content_index":0,"delta":"answer"}"#); _ = try sparse.consume("")
        XCTAssertFalse(sparse.completed)
        _ = try sparse.consume(#"data: {"type":"response.completed","response":{"status":"completed","output":[]}}"#)
        XCTAssertEqual(try sparse.finish()?.text(), "Streamed answer")
        var itemOnly = ChatGPTEventStream()
        _ = try itemOnly.consume(#"data: {"type":"response.output_item.done","output_index":0,"item":{"type":"message","content":[{"type":"output_text","text":"Final item"}]}}"#); _ = try itemOnly.consume("")
        _ = try itemOnly.consume(#"data: {"type":"response.completed","response":{"status":"completed"}}"#)
        XCTAssertEqual(try itemOnly.finish()?.text(), "Final item")
        var streamedRefusal = ChatGPTEventStream()
        _ = try streamedRefusal.consume(#"data: {"type":"response.refusal.done","output_index":0,"content_index":0,"refusal":"Cannot help with that"}"#); _ = try streamedRefusal.consume("")
        _ = try streamedRefusal.consume(#"data: {"type":"response.completed","response":{"status":"completed"}}"#)
        let refusal = try streamedRefusal.finish()
        XCTAssertThrowsError(try refusal?.text())
        var truncated = ChatGPTEventStream()
        _ = try truncated.consume(#"data: {"type":"response.output_text.delta","delta":"Partial plan"}"#)
        _ = try truncated.consume("")
        XCTAssertThrowsError(try truncated.finish())
        for code in ["subscription_sharing_usage_limit_exceeded", "subscription_sharing_usage_unavailable", "invalid_token", "model_not_found"] {
            var failed = ChatGPTEventStream()
            _ = try failed.consume(#"data: {"type":"response.output_text.delta","delta":"Do something"}"#); _ = try failed.consume("")
            let errorEvent: [String: Any] = ["type": "response.failed", "response": ["error": ["code": code, "message": "sensitive echoed data"]]]
            _ = try failed.consume("data: " + String(decoding: JSONSerialization.data(withJSONObject: errorEvent), as: UTF8.self))
            XCTAssertThrowsError(try failed.consume(""))
            XCTAssertFalse(ChatGPTPayload.failure(code: code).localizedDescription.contains("sensitive"))
        }
        var incomplete = ChatGPTEventStream()
        _ = try incomplete.consume(#"data: {"type":"response.incomplete","response":{"status":"incomplete"}}"#)
        XCTAssertThrowsError(try incomplete.finish())
        var malformed = ChatGPTEventStream(); _ = try malformed.consume("data: invalid json")
        XCTAssertThrowsError(try malformed.finish())
        var oversized = ChatGPTEventStream()
        XCTAssertThrowsError(try oversized.consume("data: " + String(repeating: "x", count: 2_000_001)))
    }

    func testAcousticSpeechEndpoint() throws {
        var endpoint = SpeechEndpoint(now: 0)
        XCTAssertEqual(endpoint.state(now: 0), .waiting)
        for sample in 1...30 {
            let time = Double(sample) / 10
            endpoint.observe(powerDB: -25, now: time)
            if sample == 4 { endpoint.transcriptChanged(now: time) }
            // A stalled transcript must not dispatch while the microphone still hears speech.
            if sample > 2 { XCTAssertEqual(endpoint.state(now: time), .speaking) }
        }
        endpoint.observe(powerDB: -75, now: 3.1)
        XCTAssertEqual(endpoint.state(now: 4.2), .pausing)
        endpoint.transcriptChanged(now: 4.3)
        XCTAssertEqual(endpoint.state(now: 4.5), .pausing)
        endpoint.transcriptChanged(now: 4.99)
        XCTAssertEqual(endpoint.state(now: 5), .finished)
        endpoint.transcriptChanged(now: 5.1)
        XCTAssertEqual(endpoint.state(now: 5.1), .finished)

        var resumed = SpeechEndpoint(silenceDuration: 1.4, now: 0)
        for sample in 1...8 { resumed.observe(powerDB: -26, now: Double(sample) / 10) }
        resumed.observe(powerDB: -75, now: 0.9)
        XCTAssertEqual(resumed.state(now: 1.9), .pausing)
        for sample in 20...26 { resumed.observe(powerDB: -26, now: Double(sample) / 10) }
        XCTAssertEqual(resumed.state(now: 2.6), .speaking)
        resumed.observe(powerDB: -75, now: 2.7)
        XCTAssertEqual(resumed.state(now: 3.9), .pausing)
        XCTAssertEqual(resumed.state(now: 4.1), .finished)

        var noise = SpeechEndpoint(now: 0)
        noise.observe(powerDB: -20, now: 0.05)
        noise.observe(powerDB: -75, now: 0.1)
        XCTAssertFalse(noise.hasSpeech)
        XCTAssertEqual(noise.state(now: 2), .waiting)
        XCTAssertEqual(noise.state(now: 12), .idleTimeout)
        XCTAssertEqual(noise.state(now: 180), .durationLimit)
        noise.observe(powerDB: .nan, now: 2)
        noise.observe(powerDB: -20, now: .nan)
        XCTAssertFalse(noise.hasSpeech)
        XCTAssertEqual(SpeechEndpoint(silenceDuration: .nan, now: 0).silenceDuration, 2)
        XCTAssertEqual(SpeechEndpoint(silenceDuration: 0.1, now: 0).silenceDuration, 0.6)
        XCTAssertEqual(SpeechEndpoint(silenceDuration: 100, now: 0).silenceDuration, 3)

        var slow = SpeechEndpoint(silenceDuration: 3, now: 0)
        for sample in 1...10 { slow.observe(powerDB: -26, now: Double(sample) / 10) }
        slow.observe(powerDB: -75, now: 1.1)
        XCTAssertEqual(slow.state(now: 3.9), .pausing)
        XCTAssertEqual(slow.state(now: 4.1), .finished)

        // A stale "speaking" flag must not latch when the audio callbacks stop.
        var disconnected = SpeechEndpoint(now: 0)
        for sample in 1...10 { disconnected.observe(powerDB: -26, now: Double(sample) / 10) }
        XCTAssertEqual(disconnected.state(now: 1), .speaking)
        XCTAssertEqual(disconnected.state(now: 2.9), .pausing)
        XCTAssertEqual(disconnected.state(now: 3), .finished)

        // Loud ambient noise is not speech when the on-device classifier rejects it.
        var classified = SpeechEndpoint(now: 0, usesSpeechClassification: true)
        for sample in 1...20 {
            let time = Double(sample) / 10
            classified.observe(powerDB: -30, now: time)
            classified.observeSpeech(probability: 0.01, through: time)
        }
        XCTAssertFalse(classified.hasSpeech)
        classified.observe(powerDB: -30, now: 2.1)
        classified.observeSpeech(probability: 0.9, through: 2.1)
        XCTAssertEqual(classified.state(now: 2.1), .speaking)
        for sample in 22...40 {
            let time = Double(sample) / 10
            classified.observe(powerDB: -30, now: time)
            classified.observeSpeech(probability: 0.01, through: time)
        }
        XCTAssertEqual(classified.state(now: 4), .pausing)
        classified.transcriptChanged(now: 4.05)
        XCTAssertEqual(classified.state(now: 4.11), .finished)
        // Resuming before two seconds extends the deadline using the audio timestamp.
        classified.observe(powerDB: -30, now: 4.12)
        classified.observeSpeech(probability: 0.95, through: 4.12)
        XCTAssertEqual(classified.state(now: 4.12), .speaking)
        classified.observeSpeech(probability: 0, through: 4.3)
        XCTAssertEqual(classified.state(now: 6.11), .pausing)
        XCTAssertEqual(classified.state(now: 6.13), .finished)
        classified.observeSpeech(probability: 0.95, through: 3) // stale queued result
        classified.observeSpeech(probability: .nan, through: 6)
        XCTAssertEqual(classified.state(now: 6.13), .finished)

        // Quiet words can rescue classifier misses, using their audio end time.
        var quiet = SpeechEndpoint(now: 0, usesSpeechClassification: true)
        for sample in 1...40 {
            let time = Double(sample) / 10
            quiet.observe(powerDB: -58, now: time)
            quiet.observeSpeech(probability: 0.1, through: time)
        }
        quiet.recognizedSpeech(through: 3.8)
        XCTAssertEqual(quiet.state(now: 4), .pausing)
        XCTAssertEqual(quiet.state(now: 5.79), .pausing)
        quiet.transcriptChanged(now: 5.8) // late punctuation doesn't add voice
        XCTAssertEqual(quiet.state(now: 5.81), .finished)

        // Mislabelled silent windows must not latch "speaking" indefinitely.
        var muted = SpeechEndpoint(now: 0, usesSpeechClassification: true)
        muted.observe(powerDB: -30, now: 0.1)
        muted.observeSpeech(probability: 0.95, through: 0.1)
        for sample in 2...22 {
            let time = Double(sample) / 10
            muted.observe(powerDB: -100, now: time)
            muted.observeSpeech(probability: 0.95, through: time)
        }
        XCTAssertEqual(muted.state(now: 2.2), .finished)
        quiet.recognizedSpeech(through: 3) // older hypothesis must not rewind
        quiet.recognizedSpeech(through: 99) // invalid future audio must not latch
        quiet.recognizedSpeech(through: .nan)
        XCTAssertEqual(quiet.state(now: 5.81), .finished)
    }

    func testSingleAppSession() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appendingPathComponent("session.lock")
        var first: ProcessSessionLock? = try ProcessSessionLock(url: path)
        XCTAssertTrue(first?.acquired == true)
        let second = try ProcessSessionLock(url: path)
        XCTAssertFalse(second.acquired)
        first = nil
        let recovered = try ProcessSessionLock(url: path)
        XCTAssertTrue(recovered.acquired)
        try withExtendedLifetime(recovered) {
            XCTAssertFalse(try ProcessSessionLock(url: path).acquired)
        }
        let link = folder.appendingPathComponent("link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: path)
        XCTAssertThrowsError(try ProcessSessionLock(url: link))
    }

    func testGeminiProviderTranslation() throws {
        let schema: [String: Any] = ["type": "object", "properties": ["commands": ["type": "array", "items": ["type": "string"]]], "required": ["commands"]]
        let body: [String: Any] = ["model": "gemini-2.5-flash", "instructions": "Keep review required", "max_output_tokens": 2000,
            "input": [["role": "assistant", "content": "Earlier reply"], ["role": "user", "content": [["type": "input_text", "text": "Explain"], ["type": "input_image", "image_url": "data:image/jpeg;base64,YQ=="]]]],
            "text": ["format": ["schema": schema]]]
        let converted = try GeminiPayload.request(body)
        let turns = converted["contents"] as? [[String: Any]] ?? []
        XCTAssertEqual(turns.first?["role"] as? String, "model")
        XCTAssertEqual(turns.last?["role"] as? String, "user")
        let parts = turns.last?["parts"] as? [[String: Any]] ?? []
        XCTAssertEqual((parts.last?["inlineData"] as? [String: String])?["mimeType"], "image/jpeg")
        let config = converted["generationConfig"] as? [String: Any] ?? [:]
        XCTAssertEqual(config["responseMimeType"] as? String, "application/json")
        XCTAssertTrue(config["responseJsonSchema"] != nil)
        XCTAssertTrue(converted["tools"] == nil)
        let search = try GeminiPayload.request(["input": "Find source", "tools": [["type": "web_search"]]])
        XCTAssertTrue(search["tools"] != nil)
        let audio = try GeminiPayload.request(["input": [["role": "user", "content": [["type": "input_audio", "data": "YQ=="]]]]])
        XCTAssertTrue(audio["contents"] != nil)
        XCTAssertThrowsError(try GeminiPayload.request(["input": [["role": "user", "content": [["type": "input_image", "image_url": "https://example.com/private"]]]]]))
        let candidate: [String: Any] = ["finishReason": "STOP", "content": ["parts": [["text": "hidden reasoning", "thought": true], ["text": "Visible answer"]]], "groundingMetadata": ["groundingChunks": [["web": ["uri": "https://example.com/source", "title": "Source"]], ["web": ["uri": "javascript:alert(1)", "title": "Bad"]]]]]
        let data = try JSONSerialization.data(withJSONObject: ["candidates": [candidate]])
        let text = try GeminiPayload.response(data).text(markdown: true)
        XCTAssertTrue(text.contains("Visible answer"))
        XCTAssertTrue(text.contains("](https://example.com/source)"))
        XCTAssertFalse(text.contains("hidden reasoning"))
        XCTAssertFalse(text.contains("javascript:"))
        for reason in ["MAX_TOKENS", "SAFETY", "RECITATION"] {
            XCTAssertThrowsError(try GeminiPayload.response(JSONSerialization.data(withJSONObject: ["candidates": [["finishReason": reason, "content": ["parts": [["text": "partial"]]]]]])))
        }
        XCTAssertThrowsError(try GeminiPayload.response(Data("{}".utf8)))
        XCTAssertEqual(AIProvider.gemini.defaultModel, "gemini-2.5-flash")
        XCTAssertTrue(AIProvider.gemini.keyFlag != AIProvider.openAI.keyFlag)
    }

    func testOAuthBoundaries() throws {
        XCTAssertEqual(OAuthFlow.challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"), "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        let first = try OAuthFlow.randomToken(), second = try OAuthFlow.randomToken()
        XCTAssertEqual(first.count, 43)
        XCTAssertTrue(first != second)
        XCTAssertEqual(try OAuthFlow.callback("/oauth?code=a%2Bb&state=expected", state: "expected"), "a+b")
        for target in ["/oauth?code=a&state=wrong", "/oauth?code=a&state=expected&state=expected", "/oauth?code=a&code=b&state=expected", "/oauth?error=denied&state=expected", "https://evil.test/oauth?code=a&state=expected", "/other?code=a&state=expected"] {
            XCTAssertThrowsError(try OAuthFlow.callback(target, state: "expected"))
        }
        let form = String(decoding: OAuthFlow.form(["code": "a+b&c=d", "text": "hello world"]), as: UTF8.self)
        XCTAssertTrue(form.contains("a%2Bb%26c%3Dd"))
        XCTAssertTrue(form.contains("hello%20world"))
    }

    func testConversationContextBoundsAndModes() throws {
        let turn = ConversationTurn(role: "user", content: String(repeating: "a", count: 20000))
        XCTAssertEqual(turn.content.count, 12000)
        XCTAssertEqual(try JSONDecoder().decode(ConversationTurn.self, from: JSONEncoder().encode(turn)), turn)
        XCTAssertEqual(Set(AssistantMode.allCases.map(\.rawValue)), Set(["command", "talk", "guide", "dictate", "agent"]))
    }

    func testBrowserDriverContracts() throws {
        let now = Date()
        let snapshot = BrowserSnapshot(session: UUID(), document: UUID(), revision: 3,
            page: BrowserPage(title: "Test", url: "https://example.com", text: "Untrusted page", capturedAt: now),
            controls: [BrowserControl(id: 1, role: "button", label: "Save", editable: false), BrowserControl(id: 2, role: "input", label: "Name", editable: true), BrowserControl(id: 3, role: "select", label: "Color", editable: false, options: ["Red", "Blue"])])
        _ = try snapshot.validated()
        for action in [BrowserAction(kind: .click, target: 1), BrowserAction(kind: .type, target: 2, value: "नमस्ते"), BrowserAction(kind: .select, target: 3, value: "Blue"), BrowserAction(kind: .scroll, value: "down"), BrowserAction(kind: .observe)] {
            let command = try BrowserCommand(snapshot: snapshot, action: action, now: now)
            XCTAssertEqual(try command.validated(for: snapshot, now: now).action, action)
            XCTAssertEqual(try BrowserBridge.decoder.decode(BrowserCommand.self, from: BrowserBridge.encoder.encode(command)), command)
            XCTAssertThrowsError(try command.validated(for: snapshot, now: now.addingTimeInterval(21)))
            let changed = BrowserSnapshot(session: snapshot.session, document: snapshot.document, revision: 4, page: snapshot.page, controls: snapshot.controls)
            XCTAssertThrowsError(try command.validated(for: changed, now: now))
            let otherSession = BrowserSnapshot(session: UUID(), document: snapshot.document, revision: 3, page: snapshot.page, controls: snapshot.controls)
            XCTAssertThrowsError(try command.validated(for: otherSession, now: now))
            let otherDocument = BrowserSnapshot(session: snapshot.session, document: UUID(), revision: 3, page: snapshot.page, controls: snapshot.controls)
            XCTAssertThrowsError(try command.validated(for: otherDocument, now: now))
        }
        for action in [BrowserAction(kind: .click, target: 99), BrowserAction(kind: .type, target: 1, value: "oops"), BrowserAction(kind: .select, target: 2, value: "Red"), BrowserAction(kind: .select, target: 3, value: "Green"), BrowserAction(kind: .scroll, value: "sideways"), BrowserAction(kind: .back, target: 1), BrowserAction(kind: .type, target: 2, value: String(repeating: "a", count: 8001))] {
            XCTAssertThrowsError(try action.validated(in: snapshot))
        }
        let duplicate = BrowserSnapshot(session: UUID(), document: UUID(), revision: 0, page: snapshot.page, controls: [snapshot.controls[0], snapshot.controls[0]])
        XCTAssertThrowsError(try duplicate.validated())
        let future = BrowserSnapshot(session: UUID(), document: UUID(), revision: -1, page: snapshot.page, controls: [])
        XCTAssertThrowsError(try future.validated())
    }

    func testNaturalRoutineAndSelectedDays() throws {
        let now = ISO8601DateFormatter().date(from: "2026-11-14T10:00:00Z")!
        func proposal(_ operation: String = "create", id: String = "", commands: [String] = ["open Safari"], first: String = "2026-11-17T10:00:00Z", repetition: String = "weekly", days: [Int] = [3, 5]) throws -> RoutineProposal {
            let values: [String: Any] = ["operation": operation, "routineID": id, "explanation": "Review first", "name": "Focus", "commands": commands, "firstRun": first, "repetition": repetition, "weekdays": days]
            return try JSONDecoder().decode(RoutineProposal.self, from: JSONSerialization.data(withJSONObject: values))
        }
        let draft = try proposal()
        let routine = try draft.validated(routines: [], workflows: [], now: now)!
        XCTAssertEqual(routine.weekdays, [3, 5])
        XCTAssertEqual(routine.commands, "open Safari")
        let wrongDay = try proposal(first: "2026-11-18T10:00:00Z").validated(routines: [], workflows: [], now: now)!
        XCTAssertTrue([3, 5].contains(Calendar.current.component(.weekday, from: wrongDay.nextRun)))
        XCTAssertTrue(wrongDay.nextRun >= ISO8601DateFormatter().date(from: "2026-11-18T10:00:00Z")!)
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        var copy = routine
        let tuesday = ISO8601DateFormatter().date(from: "2026-11-17T10:01:00Z")!
        copy.trigger(at: tuesday, calendar: calendar)
        XCTAssertEqual(ISO8601DateFormatter().string(from: copy.nextRun), "2026-11-19T10:00:00Z")
        copy.awaitingReview = false
        copy.trigger(at: ISO8601DateFormatter().date(from: "2026-11-19T10:01:00Z")!, calendar: calendar)
        XCTAssertEqual(ISO8601DateFormatter().string(from: copy.nextRun), "2026-11-24T10:00:00Z")
        XCTAssertEqual(try JSONDecoder().decode(ScheduledRoutine.self, from: JSONEncoder().encode(copy)), copy)
        XCTAssertThrowsError(try proposal(commands: ["shell echo hi"]).validated(routines: [], workflows: [], now: now))
        XCTAssertThrowsError(try proposal(commands: ["run danger"]).validated(routines: [], workflows: [Workflow(name: "danger", commands: "shell echo hi")], now: now))
        XCTAssertThrowsError(try proposal(first: "2020-01-01T10:00:00Z").validated(routines: [], workflows: [], now: now))
        XCTAssertThrowsError(try proposal(days: [3, 8]).validated(routines: [], workflows: [], now: now))
        XCTAssertThrowsError(try proposal(days: [3, 3]).validated(routines: [], workflows: [], now: now))
        XCTAssertThrowsError(try proposal("update", id: UUID().uuidString).validated(routines: [], workflows: [], now: now))
        XCTAssertEqual(try proposal("pause", id: routine.id.uuidString).validated(routines: [routine], workflows: [], now: now)?.id, routine.id)
    }

    func testUploadGrantsAndContinuation() throws {
        let snapshot = BrowserSnapshot(session: UUID(), document: UUID(), revision: 0, page: BrowserPage(title: "Upload", url: "https://example.com/form", text: ""), controls: [BrowserControl(id: 1, role: "file", label: "Attachment", editable: false)])
        let command = try BrowserCommand(snapshot: snapshot, action: BrowserAction(kind: .upload, target: 1))
        let now = Date()
        let grant = try BrowserUpload(command: command, fileName: "test.txt", size: 70000, now: now)
        XCTAssertEqual(try grant.range(index: 0, session: snapshot.session, document: snapshot.document), 0..<65536)
        XCTAssertEqual(try grant.range(index: 1, session: snapshot.session, document: snapshot.document), 65536..<70000)
        XCTAssertThrowsError(try grant.range(index: 2, session: snapshot.session, document: snapshot.document))
        XCTAssertThrowsError(try grant.range(index: -1, session: snapshot.session, document: snapshot.document))
        XCTAssertThrowsError(try grant.range(index: 0, session: UUID(), document: snapshot.document))
        XCTAssertThrowsError(try grant.range(index: 0, session: snapshot.session, document: UUID()))
        XCTAssertThrowsError(try grant.range(index: 0, session: snapshot.session, document: snapshot.document, now: now.addingTimeInterval(121)))
        XCTAssertThrowsError(try BrowserUpload(command: command, fileName: "../secret", size: 10))
        XCTAssertThrowsError(try BrowserUpload(command: command, fileName: "big", size: BrowserUpload.maximumSize + 1))
        XCTAssertThrowsError(try BrowserAction(kind: .click, target: 1).validated(in: snapshot))
        XCTAssertFalse(BrowserRunPolicy.inspect.allows(command.action))
        XCTAssertFalse(BrowserRunPolicy.inspect.allows(BrowserAction(kind: .click, target: 1)))
        XCTAssertTrue(BrowserRunPolicy.inspect.allows(BrowserAction(kind: .observe)))
        XCTAssertTrue(BrowserRunPolicy.inspect.allows(BrowserAction(kind: .scroll, value: "down")))
        XCTAssertFalse(BrowserRunPolicy.review.allows(BrowserAction(kind: .observe)))
        let memory = BrowserTaskMemory(goal: String(repeating: "g", count: 17000), log: Array(repeating: String(repeating: "x", count: 4000), count: 60), provider: .gemini)
        XCTAssertEqual(memory.goal.count, 16000)
        XCTAssertEqual(memory.log.count, 30)
        XCTAssertEqual(memory.log.first?.count, 3000)
        XCTAssertEqual(try JSONDecoder().decode(BrowserTaskMemory.self, from: JSONEncoder().encode(memory)), memory)
    }
    func testReviewedServiceWrites() throws {
        for kind in ServiceWrite.Kind.allCases {
            let target = kind == .slack ? "C0123456789" : kind == .notion ? UUID().uuidString : "person@example.com"
            let write = ServiceWrite(kind: kind, target: target, title: "Hello नमस्ते", text: "A reviewed message 🌍")
            let request = try write.request(token: "fixture-token")
            XCTAssertEqual(request.url?.scheme, "https")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer fixture-token")
            XCTAssertTrue(request.httpBody != nil)
            XCTAssertFalse(String(decoding: request.httpBody!, as: UTF8.self).contains("fixture-token"))
            if kind == .gmailDraft || kind == .gmailSend {
                let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
                var raw = (kind == .gmailDraft ? (body["message"] as! [String: Any])["raw"] : body["raw"]) as! String
                raw = raw.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
                while raw.count % 4 != 0 { raw += "=" }
                let mime = String(decoding: Data(base64Encoded: raw)!, as: UTF8.self)
                XCTAssertTrue(mime.contains("To: person@example.com\r\n"))
                XCTAssertTrue(mime.contains("Content-Transfer-Encoding: base64"))
                XCTAssertFalse(mime.contains("Bcc:"))
            }
            if kind == .notion { XCTAssertEqual(request.httpMethod, "PATCH") }
            if kind == .calendar {
                let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
                XCTAssertTrue(body["attendees"] == nil)
                XCTAssertTrue(request.url?.query?.contains("sendUpdates=none") == true)
            }
        }
        XCTAssertThrowsError(try ServiceWrite(kind: .gmailSend, target: "person@example.com\r\nBcc: other@example.com", title: "Hi", text: "Text").request(token: "x"))
        XCTAssertThrowsError(try ServiceWrite(kind: .gmailSend, target: "person@example.com", title: "Hi\nBcc: bad", text: "Text").request(token: "x"))
        XCTAssertThrowsError(try ServiceWrite(kind: .slack, target: "#general", title: "", text: "Text").request(token: "x"))
        XCTAssertThrowsError(try ServiceWrite(kind: .notion, target: "../../secret", title: "", text: "Text").request(token: "x"))
        XCTAssertThrowsError(try ServiceWrite(kind: .calendar, target: "", title: "Test", text: "", start: Date(), end: Date().addingTimeInterval(-60)).request(token: "x"))
    }
    func testTaskSteeringAndApprovedRoutines() throws {
        var steering = TaskSteering()
        XCTAssertThrowsError(try steering.append("  "))
        XCTAssertThrowsError(try steering.append(String(repeating: "a", count: 8001)))
        try steering.append("Use Notes instead of Safari")
        let capturedRevision = steering.revision
        try steering.append("Then put the window on the right")
        XCTAssertTrue(steering.revision != capturedRevision)
        XCTAssertEqual(steering.messages.count, 2)
        let restored = try JSONDecoder().decode(TaskSteering.self, from: JSONEncoder().encode(steering))
        XCTAssertEqual(restored, steering)
        XCTAssertEqual(steering.consume(), ["Use Notes instead of Safari", "Then put the window on the right"])
        XCTAssertEqual(steering.revision, 2)
        XCTAssertTrue(steering.messages.isEmpty)
        for _ in 0..<8 { try steering.append("queued") }
        XCTAssertThrowsError(try steering.append("too many"))

        let workflows = [Workflow(name: "focus", commands: "open Safari\nleft half\nvolume 25")]
        var routine = ScheduledRoutine(name: "Focus", commands: "run focus", nextRun: Date().addingTimeInterval(60))
        XCTAssertTrue(try routine.automaticPlan(workflows: workflows) == nil)
        routine.executionPolicy = .approvedLocal
        XCTAssertTrue(try routine.automaticPlan(workflows: workflows) == nil)
        routine.approvedActions = try routine.plan(workflows: workflows).actions
        XCTAssertFalse(try routine.automaticPlan(workflows: workflows)!.needsConfirmation)
        let changed = [Workflow(name: "focus", commands: "open Safari\nright half\nvolume 25")]
        XCTAssertTrue(try routine.automaticPlan(workflows: changed) == nil)
        for action in [Action.typeText("hi"), .click("Send"), .shortcut("command v"), .shell("echo hi"), .openURL("https://example.com"), .quitApp("Notes"), .lock, .sleep] {
            XCTAssertFalse(RoutineExecutionPolicy.supportsAutomatic([action]))
        }
        XCTAssertFalse(RoutineExecutionPolicy.supportsAutomatic([]))
        let old = ScheduledRoutine(name: "Old routine", commands: "open Notes", nextRun: Date())
        var object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        object.removeValue(forKey: "executionPolicy"); object.removeValue(forKey: "approvedActions")
        let migrated = try JSONDecoder().decode(ScheduledRoutine.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertTrue(try migrated.automaticPlan(workflows: []) == nil)
        XCTAssertTrue(NotchConfiguration().visibleSections.contains(.tasks))
    }
    func testFocusedIslandGeometryAndActivities() throws {
        var config = NotchConfiguration()
        XCTAssertEqual(config.expansionLayout, .island)
        let screen = CGRect(x: -1512, y: 200, width: 1512, height: 982)
        let layout = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: config)
        XCTAssertEqual(layout.frame.width, 440)
        XCTAssertEqual(layout.frame.height, 296)
        XCTAssertEqual(layout.frame.midX, screen.midX)
        XCTAssertEqual(layout.frame.maxY, screen.maxY)
        config.hiddenSections = []
        let full = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: config)
        XCTAssertEqual(full.frame, layout.frame)
        let measured = NotchGeometry.calculate(screen: screen, hardwareWidth: 190, hardwareHeight: 38, expanded: true, configuration: config, measuredGridHeight: 250)
        XCTAssertEqual(measured.frame.height, 446)
        XCTAssertTrue(measured.frame.height >= 38 + 250 + 28 + 32 + 52 + 34)
        let small = NotchGeometry.calculate(screen: CGRect(x: 0, y: 0, width: 320, height: 240), hardwareWidth: 100, hardwareHeight: 0, expanded: true, configuration: config)
        XCTAssertTrue(small.frame.width <= 304)
        XCTAssertTrue(small.frame.minY >= 16)
        let sections = NotchSection.allCases
        XCTAssertEqual(IslandActivities.active(listening: false, working: false, attention: false, playing: false, timer: false, visible: sections), [.voice])
        XCTAssertEqual(IslandActivities.active(listening: true, working: false, attention: false, playing: true, timer: false, visible: sections), [.voice, .media])
        XCTAssertEqual(IslandActivities.active(listening: false, working: false, attention: false, playing: true, timer: true, visible: sections), [.timer, .media])
        XCTAssertEqual(IslandActivities.active(listening: false, working: true, attention: false, playing: true, timer: true, visible: sections), [.tasks, .timer])
        XCTAssertEqual(IslandActivities.active(listening: false, working: true, attention: true, playing: false, timer: false, visible: []), [.voice])
    }
}

@main
struct CoreChecks {
    static func main() {
        let suite = CommandTests()
        let cases: [(String, () throws -> Void)] = [
            ("signed updates, channel, integrity and rollback", suite.testUpdateTrust),
            ("voice interruption and explicit recovery", suite.testInterruptedCapture),
            ("voice lifecycle stale sessions, duplicate claims, cancellation and continuous requests", suite.testVoiceRequestLifecycle),
            ("hardware-black notch attachment, compact geometry and profile compatibility", suite.testHardwareBlackNotch),
            ("interactive low-risk plans skip review while consequential plans retain it", suite.testInteractiveReviewPolicy),
            ("notch answer pagination preserves Unicode, whitespace and citations", suite.testAnswerPagination),
            ("app skills, literal drafts, attendees and review", suite.testAppSkills),
            ("browser media freshness, bounds and document identity", suite.testBrowserMedia),
            ("single app session exclusion and release", suite.testSingleAppSession),
            ("calendar alerts, recurrence, DST, literal titles and review", suite.testCalendarAlerts),
            ("chained commands", suite.testChainedCommands),
            ("literal text boundaries", suite.testLiteralTextCannotBecomeActions),
            ("Unicode preservation", suite.testPreservesCaseAndUnicode),
            ("spoken numbers", suite.testSpeechNumbers),
            ("label clicks", suite.testLabelClicks),
            ("numeric bounds", suite.testBounds),
            ("empty and unknown commands", suite.testEmptyAndUnknown),
            ("URLs and apps", suite.testURLsAndApps),
            ("risk classification", suite.testRiskClassification),
            ("Siri-style power and folder phrases", suite.testSiriStylePowerAndFolderPhrases),
            ("reminders messages calls and media", suite.testRemindersMessagesCallsAndMedia),
            ("shortcuts and scrolling", suite.testShortcutAndScroll),
            ("workflow expansion", suite.testWorkflowExpansion),
            ("nested risk propagation", suite.testWorkflowRiskCannotBeHidden),
            ("cycle rejection", suite.testCyclesAreRejected),
            ("unknown and empty workflows", suite.testUnknownAndEmptyWorkflows),
            ("step limits", suite.testStepLimits),
            ("workflow persistence encoding", suite.testWorkflowCodableRoundTrip),
            ("model review requirement", suite.testModelPlansAlwaysRequireReview),
            ("model shell rejection", suite.testModelsCannotGenerateShellDirectlyOrViaWorkflow),
            ("empty model plan", suite.testEmptyModelPlanIsRejected),
            ("Newt and New wake phrases", suite.testRenamedWakePhrase),
            ("custom wake phrase", suite.testCustomWakePhrase),
            ("OpenAI output and inline citations", suite.testOpenAIOutputAndCitations),
            ("incomplete and refused responses", suite.testOpenAIRejectsIncompleteAndRefusal),
            ("unsafe citation URLs", suite.testUnsafeAndInvalidCitationIgnored),
            ("OpenAI action review", suite.testOpenAIActionDecisionsStillNeedReview),
            ("notch profile serialization and bounds", suite.testNotchProfileRoundTripAndLimits),
            ("notch module and button normalization", suite.testNotchShortcutAndSectionNormalization),
            ("notch camera clearance and display geometry", suite.testNotchGeometryProtectsCutoutAndScreenEdges),
            ("routine missed runs, DST, persistence, and approval", suite.testRoutineCoalescingAndReview),
            ("browser context freshness and URL boundaries", suite.testBrowserContextBoundaries),
            ("diagram bounded scene data", suite.testDiagramValidation),
            ("audio multipart and multilingual transcripts", suite.testAudioMultipartAndTranscript),
            ("timed lyric parsing", suite.testTimedLyrics),
            ("recovery persistence preserves action risk", suite.testRecoveryActionsPersistWithoutChangingRisk),
            ("horizontal notch and saved profile migration", suite.testHorizontalNotchAndLegacyProfiles),
            ("notch animation bounds and camera safety", suite.testNotchMotionStaysCameraSafe),
            ("Mac control permission preflight", suite.testMacControlPermissionPreflight),
            ("screen guidance coordinate validation", suite.testScreenGuidanceValidation),
            ("dictation stop phrase boundaries", suite.testDictationStopDoesNotEatOrdinaryText),
            ("OAuth PKCE, state and encoding boundaries", suite.testOAuthBoundaries),
            ("Gemini multimodal schema, grounding and refusal handling", suite.testGeminiProviderTranslation),
            ("acoustic speech endpoints, pauses, noise, and timeouts", suite.testAcousticSpeechEndpoint),
            ("installed app aliases, exact identities and ambiguity", suite.testInstalledAppMatching),
            ("notch wraps all modules into rows and grows down", suite.testNotchWrappingGrid),
            ("conversation context bounds and modes", suite.testConversationContextBoundsAndModes),
            ("browser driver freshness, targets, input and replay bounds", suite.testBrowserDriverContracts),
            ("natural routine validation and selected weekday recurrence", suite.testNaturalRoutineAndSelectedDays),
            ("upload grants and task continuation bounds", suite.testUploadGrantsAndContinuation),
            ("reviewed service request formats and injection boundaries", suite.testReviewedServiceWrites),
            ("task steering revisions and exact routine approval", suite.testTaskSteeringAndApprovedRoutines),
            ("focused island geometry and live activity priority", suite.testFocusedIslandGeometryAndActivities),
            ("system command bounds, risks, workflows and persistence", suite.testSystemCommands),
            ("exact audio devices and quarter-window geometry", suite.testAudioDeviceMatchingAndQuarterWindows),
            ("screen requests, literal boundaries and preview expiry", suite.testScreenRequestRoutingAndExpiry),
            ("bounded local screen text recognition", suite.testLocalScreenOCR),
            ("ChatGPT authorization and session boundaries", suite.testChatGPTAuthorizationBoundaries),
            ("ChatGPT signed identity verification", suite.testChatGPTSignedIdentity),
            ("ChatGPT streaming completion, plan errors and model catalog", suite.testChatGPTStreamingAndModelCatalog)
        ]
        for (name, test) in cases {
            let before = failures.count
            do { try test() } catch { failures.append("\(name): \(error)") }
            print("\(failures.count == before ? "PASS" : "FAIL") \(name)")
        }
        for failure in failures { fputs(failure + "\n", stderr) }
        print("\(cases.count) groups, \(assertions) assertions, \(failures.count) failures")
        exit(failures.isEmpty ? 0 : 1)
    }
}

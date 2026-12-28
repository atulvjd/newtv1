import Foundation

/// Main-actor owned by the speech controller. Tokens identify a recording
/// session; utterance claims prevent duplicate delivery within that session.
public struct VoiceRequestLifecycle: Sendable {
    public enum State: String, Sendable { case idle, authorizing, listening, transcribing, delivered, cancelled }
    public private(set) var state: State = .idle
    public private(set) var session: UUID?
    public init() {}
    @discardableResult public mutating func begin() -> UUID {
        let token = UUID(); session = token; state = .authorizing; return token
    }
    @discardableResult public mutating func listen(_ token: UUID) -> Bool {
        guard session == token, state == .authorizing || state == .delivered else { return false }
        state = .listening; return true
    }
    @discardableResult public mutating func finalize(_ token: UUID) -> Bool {
        guard session == token, state == .listening else { return false }
        state = .transcribing; return true
    }
    public mutating func claim(_ token: UUID, text: String) -> Bool {
        guard session == token, state == .listening || state == .transcribing,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        state = .delivered; return true
    }
    public enum Interruption: String, Sendable {
        case sleep = "Mac went to sleep"
        case input = "Microphone changed or disconnected"
        case microphone = "Enable Microphone in Privacy & Security"
        case recognition = "Enable Speech Recognition in Privacy & Security"
    }

    public static func interruption(input: UInt32, current: UInt32, microphone: Bool,
                                    requiresSpeech: Bool, speech: Bool) -> Interruption? {
        if !microphone { return .microphone }
        if requiresSpeech && !speech { return .recognition }
        if input == 0 || current != input { return .input }
        return nil
    }

    public mutating func interrupt(_ token: UUID) -> Bool {
        guard accepts(token) else { return false }
        cancel()
        return true
    }

    public mutating func cancel() { session = nil; state = .cancelled }
    public func accepts(_ token: UUID) -> Bool {
        session == token && [.authorizing, .listening, .transcribing].contains(state)
    }
}

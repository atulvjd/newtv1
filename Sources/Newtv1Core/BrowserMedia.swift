import Foundation

public struct BrowserMedia: Codable, Sendable {
    public let session: UUID
    public let document: UUID
    public let title: String
    public let playing: Bool
    public let duration: Double
    public let position: Double
    public let updatedAt: Date
    public func validated() throws -> Self {
        guard title.count <= 300, duration.isFinite, position.isFinite, duration >= 0, position >= 0 else { throw CommandError.invalid("Invalid browser media metadata.") }
        return self
    }
    public var live: Bool { abs(updatedAt.timeIntervalSinceNow) < 6 }
}
public struct BrowserMediaCommand: Codable {
    public let session: UUID
    public let document: UUID
    public let operation: String
    public let position: Double?
    public let expiresAt: Date
    public init(media: BrowserMedia, operation: String, position: Double? = nil) {
        session = media.session; document = media.document; self.operation = operation; self.position = position
        expiresAt = Date().addingTimeInterval(4)
    }
}

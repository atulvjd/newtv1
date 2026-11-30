import Foundation

public struct FileAction: Equatable, Codable, Sendable {
    public enum Operation: String, Codable, Sendable { case copy, move, rename, trash }
    public let operation: Operation
    public let source: String
    public let destination: String?

    public init(operation: Operation, source: String, destination: String? = nil) throws {
        func path(_ raw: String) throws -> String {
            guard raw.hasPrefix("/") || raw.hasPrefix("~/"), raw.count <= 4096,
                  !raw.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
                throw CommandError.invalid("Use an explicit absolute path or ~/path, without control characters.")
            }
            let result = URL(fileURLWithPath: NSString(string: raw).expandingTildeInPath).standardizedFileURL.path
            guard result != "/", result != NSHomeDirectory() else { throw CommandError.invalid("Choose an individual file or folder, rather than the root or home folder.") }
            return result
        }
        self.operation = operation
        self.source = try path(source)
        if operation == .trash { self.destination = nil }
        else {
            guard let destination, !destination.isEmpty else { throw CommandError.invalid("Specify the destination after “to”.") }
            if operation == .rename {
                guard destination != ".", destination != "..", !destination.contains("/"), destination.count <= 255,
                      !destination.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { throw CommandError.invalid("Use a filename without slashes or control characters.") }
                self.destination = URL(fileURLWithPath: self.source).deletingLastPathComponent().appendingPathComponent(destination).path
            } else { self.destination = try path(destination) }
            guard self.destination != self.source else { throw CommandError.invalid("Source and destination must differ.") }
        }
    }

    public var summary: String {
        operation == .trash ? "Move \(source) to Trash" : "\(operation.rawValue.capitalized) \(source) to \(destination ?? "")"
    }

    public static func parse(_ text: String) throws -> Self? {
        for operation in [Operation.copy, .move, .rename, .trash] {
            let prefix = operation.rawValue + " file "
            guard text.lowercased().hasPrefix(prefix) else { continue }
            let value = String(text.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if operation == .trash { return try Self(operation: .trash, source: value) }
            guard let separator = value.range(of: " to ", options: [.backwards, .caseInsensitive]) else { throw CommandError.invalid("Specify “\(prefix)SOURCE to DESTINATION”.") }
            return try Self(operation: operation, source: String(value[..<separator.lowerBound]), destination: String(value[separator.upperBound...]))
        }
        return nil
    }
}

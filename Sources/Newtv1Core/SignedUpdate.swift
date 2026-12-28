import Foundation
import CryptoKit

public struct SignedUpdate: Decodable {
    public let version, artifact, sha256, channel: String
    public let build, bytes, schemaVersion: Int
    public let architectures: [String]
    public enum Failure: LocalizedError {
        case signature, metadata, checksum
        public var errorDescription: String? {
            switch self {
            case .signature: return "Update signature rejected. Check the publisher key."
            case .metadata: return "The update does not match this Mac, channel, or installed version."
            case .checksum: return "Installer contents differ from the signed release. Download discarded."
            }
        }
    }

    public static func newer(_ candidate: String, than installed: String) -> Bool {
        func parts(_ value: String) -> [Int]? {
            let fields = value.split(separator: ".", omittingEmptySubsequences: false)
            let numbers = fields.compactMap { Int($0) }
            guard fields.count == 3, numbers.count == 3, numbers.allSatisfy({ $0 >= 0 }),
                  numbers.map(String.init).joined(separator: ".") == value else { return nil }
            return numbers
        }
        guard let a = parts(candidate), let b = parts(installed) else { return false }
        return b.lexicographicallyPrecedes(a)
    }

    public static func verify(_ data: Data, signature: Data, key: Data, tag: String,
                              preview: Bool, arch: String, installed: String, build: Int) throws -> Self {
        guard data.count <= 65536, let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: key),
              publicKey.isValidSignature(signature, for: data) else { throw Failure.signature }
        let release = try JSONDecoder().decode(Self.self, from: data)
        guard release.schemaVersion == 1, release.channel == (preview ? "prerelease" : "stable"),
              tag == "v" + release.version, newer(release.version, than: installed), release.build > build,
              release.architectures == [arch], release.artifact == "Newtv1-\(release.version)-\(arch).dmg",
              (1..<200_000_000).contains(release.bytes), release.sha256.count == 64 else { throw Failure.metadata }
        return release
    }

    public func validate(_ data: Data) throws {
        guard data.count == bytes, SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == sha256 else { throw Failure.checksum }
    }
}

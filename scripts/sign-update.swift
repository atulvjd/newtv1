import Foundation
import CryptoKit

// Run from the repository root. Read the 32-byte Ed25519 seed only from stdin.
func reject(_ reason: String) -> Never {
    FileHandle.standardError.write(Data((reason + "\n").utf8))
    exit(1)
}
guard CommandLine.arguments.count == 2 else { reject("Supply a release manifest path") }
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let payload = try Data(contentsOf: url)
guard let fields = try JSONSerialization.jsonObject(with: payload) as? [String: Any],
      let channel = fields["channel"] as? String, ["stable","prerelease"].contains(channel),
      fields["workingTreeDirty"] as? Bool == false,
      fields["notarization"] as? String == "staple-validated",
      let artifact = fields["artifact"] as? String, artifact.hasSuffix(".dmg"),
      url.deletingPathExtension().deletingPathExtension().appendingPathExtension("dmg").lastPathComponent == artifact
else { reject("Generate a clean distribution manifest first") }
let installer = try Data(contentsOf: url.deletingLastPathComponent().appendingPathComponent(artifact))
guard fields["sha256"] as? String == SHA256.hash(data: installer).map({ String(format: "%02x", $0) }).joined(),
      fields["bytes"] as? Int == installer.count else { reject("Installer mismatch") }
let trusted = try Data(contentsOf: URL(fileURLWithPath: "Resources/UpdateKey.pub"))
let key = try Curve25519.Signing.PrivateKey(rawRepresentation: FileHandle.standardInput.readDataToEndOfFile())
guard key.publicKey.rawRepresentation == trusted else { reject("Wrong publisher key") }
let signature = try key.signature(for: payload)
guard key.publicKey.isValidSignature(signature, for: payload) else { reject("Signature verification failed") }
try signature.write(to: url.appendingPathExtension("sig"), options: .atomic)

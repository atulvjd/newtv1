import SwiftUI
import CryptoKit
import AppKit

private typealias UpdateState<Value> = SwiftUI.State<Value>

struct UpdateCenterView: View {
    private struct Release: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: URL; let digest: String?; let size: Int }
        let tag_name: String
        let prerelease: Bool
        let draft: Bool
        let body: String?
        let assets: [Asset]
    }
    @UpdateState private var release: Release?
    @UpdateState private var status = "Check GitHub for the latest installer and release notes."
    @UpdateState private var working = false
    @UpdateState private var operation: Task<Void, Never>?
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("App updates").font(.headline)
            Text(status).font(.system(size: 12)).textSelection(.enabled)
            if let release {
                Text(release.tag_name + (release.prerelease ? " · Preview release" : "")).font(.system(size: 14, weight: .semibold))
                Text(String((release.body ?? "No release notes supplied.").prefix(3000))).font(.system(size: 12)).lineLimit(12)
            }
            HStack {
                Button("Check for updates") { check() }.disabled(working)
                if let asset = release?.assets.first(where: { $0.name == installerName }), asset.digest?.hasPrefix("sha256:") == true {
                    Button("Download verified installer") { download(asset) }.disabled(working)
                }
                if working { Button("Cancel") { operation?.cancel() } }
            }.buttonStyle(WorkspaceButtonStyle())
            Text("Development builds use drag-to-Applications installation. Automatic replacement stays unavailable until releases have a stable Developer ID signature and a signed update feed. GitHub's digest checks download integrity; it is not an independent developer signature.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(WorkspaceTheme.card, in: RoundedRectangle(cornerRadius: 16))
            .onDisappear { operation?.cancel() }
    }
    private var installerName: String {
        #if arch(arm64)
        return "Newtv1-" + (release?.tag_name.replacingOccurrences(of: "v", with: "") ?? "") + "-arm64.dmg"
        #else
        return "Newtv1-" + (release?.tag_name.replacingOccurrences(of: "v", with: "") ?? "") + "-x86_64.dmg"
        #endif
    }
    private func check() {
        working = true; status = "Checking GitHub…"
        operation = Task { @MainActor in
            defer { working = false; operation = nil }
            do {
                var request = URLRequest(url: URL(string: "https://api.github.com/repos/atulvjd/newtv1/releases?per_page=10")!)
                request.timeoutInterval = 20
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                let (data, response) = try await URLSession.shared.data(for: request)
                try Task.checkCancellation()
                guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 2_000_000 else { throw Newtv1Failure("GitHub did not return a release. Preview releases may require visiting the Releases page.") }
                release = try JSONDecoder().decode([Release].self, from: data).first(where: { !$0.draft })
                status = "Release information loaded. Compare the version with your running copy in Permission health."
            } catch { status = Task.isCancelled ? "Update check cancelled." : error.localizedDescription }
        }
    }
    private func download(_ asset: Release.Asset) {
        guard asset.browser_download_url.scheme == "https", asset.browser_download_url.host == "github.com",
              asset.browser_download_url.path.hasPrefix("/atulvjd/newtv1/releases/download/"), asset.size > 0, asset.size < 200_000_000,
              let digest = asset.digest, digest.count == 71 else { status = "The installer has no supported integrity information."; return }
        working = true; status = "Downloading installer…"
        operation = Task { @MainActor in
            defer { working = false; operation = nil }
            do {
                var request = URLRequest(url: asset.browser_download_url); request.timeoutInterval = 90
                let (temporary, response) = try await URLSession.shared.download(for: request)
                defer { try? FileManager.default.removeItem(at: temporary) }
                try Task.checkCancellation()
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      (try temporary.resourceValues(forKeys: [.fileSizeKey]).fileSize) == asset.size else { throw Newtv1Failure("The download size did not match the release.") }
                let data = try Data(contentsOf: temporary, options: .mappedIfSafe)
                let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                guard "sha256:" + hash == digest else { throw Newtv1Failure("Installer checksum mismatch. Nothing installed.") }
                let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
                let target = folder.appendingPathComponent(UUID().uuidString + "-" + asset.name)
                try FileManager.default.moveItem(at: temporary, to: target)
                NSWorkspace.shared.activateFileViewerSelecting([target])
                status = "Verified installer saved to Downloads. Open it and drag Newtv1 to Applications."
            } catch { status = Task.isCancelled ? "Download cancelled." : error.localizedDescription }
        }
    }
}

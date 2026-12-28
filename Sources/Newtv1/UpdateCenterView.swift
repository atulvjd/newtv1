import SwiftUI
import Newtv1Core
import AppKit



@MainActor final class UpdateCenter: ObservableObject {
    struct Release: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: URL; let digest: String?; let size: Int }
        let tag_name: String
        let prerelease: Bool
        let draft: Bool
        let body: String?
        let assets: [Asset]
    }
    @Published var release: Release?
    @Published var status = "Check GitHub for the latest installer and release notes."
    @Published var working = false
    @Published var operation: Task<Void, Never>?
    @Published var verified: SignedUpdate?
    @Published var automatic = UserDefaults.standard.bool(forKey: "automaticReleaseChecks") {
        didSet { UserDefaults.standard.set(automatic, forKey: "automaticReleaseChecks") }
    }
    @Published var preview = UserDefaults.standard.bool(forKey: "previewReleases") {
        didSet {
            UserDefaults.standard.set(preview, forKey: "previewReleases")
            release = nil
            verified = nil
            status = "Check the selected channel for updates."
        }
    }

    func scheduledCheck() {
        let defaults = UserDefaults.standard
        let last = defaults.double(forKey: "lastReleaseCheck")
        if automatic && !working && Date().timeIntervalSince1970 - last >= 86400 { check() }
    }

    private var arch: String {
        #if arch(arm64)
        return "arm64"
        #else
        return "x86_64"
        #endif
    }
    private func asset(_ name: String, in release: Release) throws -> Release.Asset {
        let expected = "https://github.com/atulvjd/newtv1/releases/download/" + release.tag_name + "/" + name
        guard let asset = release.assets.first(where: { $0.name == name && $0.browser_download_url.absoluteString == expected }) else {
            throw Newtv1Failure("Missing release file " + name + ". Download disabled.")
        }
        return asset
    }
    private func metadata(_ name: String, in release: Release) async throws -> Data {
        let file = try asset(name, in: release)
        guard (1...65536).contains(file.size) else { throw SignedUpdate.Failure.metadata }
        let (bytes, response) = try await URLSession.shared.bytes(from: file.browser_download_url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw SignedUpdate.Failure.metadata }
        var data = Data()
        for try await byte in bytes {
            guard data.count < file.size else { throw SignedUpdate.Failure.metadata }
            data.append(byte)
        }
        return data
    }
    func check() {
        guard !working else { return }
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "lastReleaseCheck")
        release = nil
        verified = nil
        working = true; status = "Checking GitHub…"
        operation = Task { @MainActor in
            defer { working = false; operation = nil }
            do {
                var request = URLRequest(url: URL(string: "https://api.github.com/repos/atulvjd/newtv1/releases?per_page=100")!)
                request.timeoutInterval = 20
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                let (data, response) = try await URLSession.shared.data(for: request)
                try Task.checkCancellation()
                guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 2_000_000 else { throw Newtv1Failure("GitHub did not return a release. Preview releases may require visiting the Releases page.") }
                guard let installed = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
                      let build = Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "") else { throw SignedUpdate.Failure.metadata }
                let candidates = try JSONDecoder().decode([Release].self, from: data).filter {
                    !$0.draft && (preview || !$0.prerelease) && $0.tag_name.first == "v"
                    && SignedUpdate.newer(String($0.tag_name.dropFirst()), than: installed)
                }
                guard let latest = candidates.max(by: { SignedUpdate.newer(String($1.tag_name.dropFirst()), than: String($0.tag_name.dropFirst())) }) else {
                    status = "No newer releases found on this channel."
                    return
                }
                release = latest
                guard let url = Bundle.main.url(forResource: "UpdateKey", withExtension: "pub") else {
                    status = "Release notes only. This build has no publisher verification key."
                    return
                }
                let key = try Data(contentsOf: url)
                let name = "Newtv1-" + latest.tag_name.dropFirst() + "-" + arch + ".manifest.json"
                let payload = try await metadata(String(name), in: latest)
                let signature = try await metadata(String(name) + ".sig", in: latest)
                try Task.checkCancellation()
                let update = try SignedUpdate.verify(payload, signature: signature, key: key, tag: latest.tag_name,
                    preview: latest.prerelease, arch: arch, installed: installed, build: build)
                guard try asset(update.artifact, in: latest).size == update.bytes else { throw SignedUpdate.Failure.metadata }
                verified = update
                status = "Signed release verified. Download to install manually."
            } catch { status = Task.isCancelled ? "Update check cancelled." : error.localizedDescription }
        }
    }
    func download() {
        guard !working, let release, let verified, let asset = try? asset(verified.artifact, in: release) else { return }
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
                try await Task.detached(priority: .utility) {
                    try verified.validate(Data(contentsOf: temporary, options: .mappedIfSafe))
                }.value
                try Task.checkCancellation()
                let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
                let target = folder.appendingPathComponent(UUID().uuidString + "-" + asset.name)
                try FileManager.default.moveItem(at: temporary, to: target)
                NSWorkspace.shared.activateFileViewerSelecting([target])
                status = "Verified installer saved to Downloads. Open it and drag Newtv1 to Applications."
            } catch { status = Task.isCancelled ? "Download cancelled." : error.localizedDescription }
        }
    }
}


struct UpdateCenterView: View {
    @ObservedObject var center: UpdateCenter
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("App updates", systemImage: "arrow.down.circle").font(.headline)
            Picker("Release channel", selection: $center.preview) {
                Text("Stable").tag(false)
                Text("Stable and previews").tag(true)
            }.pickerStyle(.segmented).disabled(center.working)
            Toggle("Check GitHub daily while Newtv1 is open", isOn: $center.automatic)
                .onChange(of: center.automatic) { _ in center.scheduledCheck() }
            if center.working { ProgressView().controlSize(.small) }
            Text(center.status).font(.callout).textSelection(.enabled)
            if let release = center.release {
                DisclosureGroup("Release notes · " + release.tag_name) {
                    Text(verbatim: String((release.body ?? "No notes available.").prefix(3000))).font(.callout).textSelection(.enabled)
                }
            }
            HStack {
                Button("Check now") { center.check() }.disabled(center.working).keyboardShortcut("r", modifiers: .command)
                if center.verified != nil { Button("Download installer") { center.download() }.disabled(center.working) }
                if center.working { Button("Cancel") { center.operation?.cancel() } }
            }.buttonStyle(WorkspaceButtonStyle())
            Text("Checks fetch release information only. Downloads require a signed manifest and matching installer. You choose when to install.").font(.caption).foregroundStyle(.secondary)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).workspaceCard()
    }
}

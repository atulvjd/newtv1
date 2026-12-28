import Newtv1Core
import AppKit
import ApplicationServices
import AVFoundation
import Speech
import EventKit
import Security
import UserNotifications
import SwiftUI

@MainActor
final class PermissionHealth: ObservableObject {
    static func requestScreenOnce() {
        guard !CGPreflightScreenCaptureAccess(), !UserDefaults.standard.bool(forKey: "screenPromptShown") else { return }
        UserDefaults.standard.set(true, forKey: "screenPromptShown")
        CGRequestScreenCaptureAccess()
    }

    static func requestControlOnce() {
        guard !controlAccess, !UserDefaults.standard.bool(forKey: "controlPromptShown") else { return }
        UserDefaults.standard.set(true, forKey: "controlPromptShown")
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static var lastFileAccess = "Per location"

    static var voiceAccess: (microphone: Bool, speech: Bool) {
        (AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
         SFSpeechRecognizer.authorizationStatus() == .authorized)
    }
    static var controlAccess: Bool { AXIsProcessTrusted() }

    // Never launch an app or prompt for consent during a health refresh.
    private func automationStatus() -> String {
        guard NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first != nil else { return "Unavailable" }
        let target = NSAppleEventDescriptor(bundleIdentifier: "com.apple.finder")
        switch AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, false) {
        case noErr: return "Granted for Finder"
        case -1743: return "Denied for Finder"
        case -1744: return "Not requested"
        default: return "Unknown"
        }
    }

    struct Grant: Identifiable {
        let id: String
        let title: String
        let status: String
        let detail: String
        let allowed: Bool
        let pane: String
    }
    @Published private(set) var grants: [Grant] = []
    @Published private(set) var identity = "Checking signature…"
    @Published private(set) var signatureHash = ""
    @Published private(set) var identityChanged = false
    @Published private(set) var pathChanged = false
    @Published private(set) var previousPath = ""
    @Published private(set) var adHoc = false
    @Published private(set) var checkedAt: Date?
    private var refreshing = false
    private let defaults = UserDefaults.standard
    private var inspected = false

    func refresh() async {
        guard !refreshing else { return }
        refreshing = true; defer { refreshing = false }
        if !inspected { inspectIdentity(); inspected = true }
        func capture(_ type: AVMediaType) -> (String, Bool) {
            switch AVCaptureDevice.authorizationStatus(for: type) {
            case .authorized: return ("Granted", true)
            case .notDetermined: return ("Not requested", false)
            case .denied: return ("Denied", false)
            case .restricted: return ("Restricted by policy", false)
            @unknown default: return ("Unknown", false)
            }
        }
        let mic = capture(.audio), camera = capture(.video)
        let speech: (String, Bool)
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: speech = ("Granted", true)
        case .notDetermined: speech = ("Not requested", false)
        case .denied: speech = ("Denied", false)
        case .restricted: speech = ("Restricted by policy", false)
        @unknown default: speech = ("Unknown", false)
        }
        let control = Self.controlAccess, screen = CGPreflightScreenCaptureAccess()
        let notifications = await UNUserNotificationCenter.current().notificationSettings()
        let notificationsAllowed = notifications.authorizationStatus == .authorized || notifications.authorizationStatus == .provisional
        let calendarStatus = EKEventStore.authorizationStatus(for: .event)
        let calendarAllowed: Bool
        let calendarLabel: String
        if #available(macOS 14, *) {
            calendarAllowed = calendarStatus == .fullAccess
            calendarLabel = calendarStatus == .writeOnly ? "Write-only · read access missing" : calendarAllowed ? "Granted" : calendarStatus == .notDetermined ? "Not requested" : "Not granted"
        } else {
            calendarAllowed = calendarStatus == .authorized
            calendarLabel = calendarAllowed ? "Granted" : calendarStatus == .notDetermined ? "Not requested" : "Not granted"
        }
        let automation = automationStatus()
        let bridge = try? BrowserBridge.read("state.json", as: BrowserBridgeState.self)
        let connected = bridge?.live == true && bridge?.snapshot != nil && (bridge?.updatedAt.timeIntervalSinceNow ?? 1) <= 0
        grants = [
            Grant(id: "automation", title: "Automation · Finder", status: automation, detail: "For Finder file actions, enable Finder under Newtv1 in Automation. Other apps have separate grants.", allowed: automation == "Granted for Finder", pane: "Automation"),
            Grant(id: "files", title: "Files and folders", status: Self.lastFileAccess, detail: "Access varies by folder. If a file action fails, check that folder under Newtv1 and retry manually.", allowed: false, pane: "FilesAndFolders"),
            Grant(id: "browser", title: "Browser extension", status: connected ? "Live tab" : "No live tab", detail: "Open the extension on the tab you want to share, connect it, then refresh here.", allowed: connected, pane: ""),
            Grant(id: "control", title: "Mac control", status: control ? "Granted" : "Not granted", detail: "Clicking, typing, shortcuts, and window layouts.", allowed: control, pane: "Accessibility"),
            Grant(id: "mic", title: "Microphone", status: mic.0, detail: "Voice capture while listening is active.", allowed: mic.1, pane: "Microphone"),
            Grant(id: "speech", title: "Speech recognition", status: speech.0, detail: "Apple speech transcription.", allowed: speech.1, pane: "SpeechRecognition"),
            Grant(id: "screen", title: "Screen Recording", status: screen ? "Granted" : "Not granted / unavailable", detail: "Screen previews, OCR, and screenshots. macOS may require relaunch after changes.", allowed: screen, pane: "ScreenCapture"),
            Grant(id: "camera", title: "Camera · optional", status: camera.0, detail: "Only needed for the camera mirror.", allowed: camera.1, pane: "Camera"),
            Grant(id: "calendar", title: "Calendar · optional", status: calendarLabel, detail: "Upcoming events require full read access; write-only access cannot list events.", allowed: calendarAllowed, pane: "Calendars"),
            Grant(id: "notifications", title: "Notifications · optional", status: notificationsAllowed ? "Granted" : notifications.authorizationStatus == .notDetermined ? "Not requested" : "Denied", detail: "Newtv1 reminders and alarms; Focus can still silence delivery.", allowed: notificationsAllowed, pane: "Notifications")
        ]
        checkedAt = Date()
    }

    private func inspectIdentity() {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { identity = "Cannot inspect running code signature"; return }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { identity = "Cannot inspect static signing identity"; return }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let values = info as? [String: Any], let hash = values[kSecCodeInfoUnique as String] as? Data else { identity = "Signature information unavailable"; return }
        signatureHash = hash.map { String(format: "%02x", $0) }.joined()
        let flags = (values[kSecCodeInfoFlags as String] as? NSNumber)?.uint32Value ?? 0
        adHoc = flags & 2 != 0
        let team = values[kSecCodeInfoTeamIdentifier as String] as? String
        identity = adHoc ? "Ad hoc development signature" : team.map { "Apple signing team: \($0)" } ?? "Signed · no team identifier"
        let oldHash = defaults.string(forKey: "permissionHealthSignature")
        previousPath = defaults.string(forKey: "permissionHealthPath") ?? ""
        identityChanged = oldHash != nil && oldHash != signatureHash
        pathChanged = !previousPath.isEmpty && previousPath != Bundle.main.bundleURL.path
        if oldHash == nil { acknowledgeIdentity() }
    }
    func acknowledgeIdentity() {
        guard !signatureHash.isEmpty else { return }
        defaults.set(signatureHash, forKey: "permissionHealthSignature")
        defaults.set(Bundle.main.bundleURL.path, forKey: "permissionHealthPath")
        identityChanged = false; pathChanged = false; previousPath = Bundle.main.bundleURL.path
    }
}

struct PermissionHealthView: View {
    @ObservedObject var health: PermissionHealth
    @ObservedObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Permission health center", systemImage: "checkmark.shield").font(.system(size: 18, weight: .semibold))
                Spacer()
                Button("Refresh") { Task { await health.refresh(); model.refreshPermissions() } }.buttonStyle(WorkspaceButtonStyle())
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Running Newtv1 \(model.runningVersion)").font(.system(size: 13, weight: .medium))
                Text(model.runningAppPath).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                Text(health.identity).font(.system(size: 12)).foregroundStyle(.secondary)
                if !health.signatureHash.isEmpty { Text("Code hash: " + health.signatureHash).font(.system(size: 10, design: .monospaced)).textSelection(.enabled).foregroundStyle(.secondary) }
                if model.runningAppPath.hasPrefix("/Volumes/") { Text("Running from a disk image. Install into Applications and open that copy before configuring access.").foregroundStyle(.orange) }
                if health.identityChanged || health.pathChanged {
                    Text(health.identityChanged ? "The executable signature changed since the recorded baseline. A rebuild can require renewed privacy or Keychain approval." : "This app is running from a different location than the recorded baseline.").foregroundStyle(.orange)
                    if health.pathChanged { Text("Previous: " + health.previousPath).font(.system(size: 10, design: .monospaced)).textSelection(.enabled) }
                    Button("Record this version as baseline") { health.acknowledgeIdentity() }.buttonStyle(WorkspaceButtonStyle())
                } else if !health.signatureHash.isEmpty { Text("No identity or location change detected since the recorded baseline.").foregroundStyle(.secondary) }
                if health.adHoc { Text("Development signing ties identity to this binary. A stable Apple signing certificate is needed for continuity across rebuilds.").foregroundStyle(.secondary) }
                Button("Show running app in Finder") { model.revealRunningApp() }.buttonStyle(WorkspaceButtonStyle())
            }.font(.system(size: 12)).padding(16).workspaceCard()
            if health.checkedAt == nil { ProgressView("Checking access…") }
            ForEach(health.grants) { grant in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: grant.allowed ? "checkmark.circle.fill" : "circle.dashed").foregroundStyle(grant.allowed ? Color.green : Color.orange)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(grant.title).font(.system(size: 13, weight: .medium))
                        Text(grant.detail).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(grant.status).font(.system(size: 10)).foregroundStyle(.secondary)
                    Button(grant.id == "browser" ? "Browser" : "Settings") {
                        if grant.id == "browser" { model.openCommandCenter(page: .browser) }
                        else if grant.id == "control" { model.requestAccessibility() }
                        else if grant.id == "notifications" { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!) }
                        else { model.openPrivacy(grant.pane) }
                    }.buttonStyle(WorkspaceButtonStyle()).accessibilityLabel("Open settings for " + grant.title)
                }.padding(14).workspaceCard()
            }
            Text("Automation access is granted separately for each target app. Keychain access is checked only when you use a saved credential; this health check never reads keys or triggers credential prompts. Granted permissions do not prove an operation will succeed.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
            HStack {
                Button("Automation settings") { model.openPrivacy("Automation") }.buttonStyle(WorkspaceButtonStyle())
                if let date = health.checkedAt { Text("Checked " + date.formatted(date: .omitted, time: .standard)).font(.system(size: 10)).foregroundStyle(.secondary) }
            }
        }.task { await health.refresh() }
    }
}

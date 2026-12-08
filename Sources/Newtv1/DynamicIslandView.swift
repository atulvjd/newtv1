import SwiftUI
import AppKit
import Newtv1Core

private typealias IslandState<Value> = SwiftUI.State<Value>

struct DynamicIslandView: View {
    @ObservedObject var controller: NotchController
    @ObservedObject var model: AppModel
    @ObservedObject var speech: SpeechController
    @ObservedObject var media: NowPlaying
    @ObservedObject var speaker: AnswerSpeaker
    @ObservedObject var browser: BrowserAgent
    private var config: NotchConfiguration { model.notch.normalized() }
    private var tint: Color { config.tint }
    private var section: NotchSection { controller.islandSection }
    private var activities: [NotchSection] { controller.islandActivities }
    private var radius: Double { controller.expanded ? config.cornerRadius : 24 }
    private var surface: NotchConfiguration { var copy = config; copy.cornerRadius = radius; return copy }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var transitionAnimation: Animation? { config.animations && !reduceMotion ? .spring(response: 0.38, dampingFraction: 0.88) : nil }
    private var signal: NewtSignalState { model.error != nil ? .attention : model.busy || model.speechStarting || speech.isTranscribing ? .working : speech.isListening || speaker.speaking ? .listening : .idle }
    private var foreground: Color { tint.islandForeground }

    var body: some View {
        VStack(spacing: 0) {
            compactHeader
            if controller.showsBody {
                VStack(spacing: 16) {
                    HStack(spacing: 8) {
                        Image(systemName: section.icon).font(.system(size: 11, weight: .semibold)).foregroundStyle(activityColor(section))
                        Text(section == .voice ? "Newtv1" : section.title).font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Button { controller.togglePin() } label: {
                            Image(systemName: controller.pinned ? "pin.fill" : "pin")
                                .font(.system(size: 11)).foregroundStyle(controller.pinned ? tint : .white.opacity(0.4))
                                .frame(width: 28, height: 28)
                        }.help(controller.pinned ? "Unpin island" : "Keep island expanded").accessibilityLabel(controller.pinned ? "Unpin island" : "Pin island")
                        moduleMenu
                        Button { controller.dismissIsland() } label: { Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).frame(width: 25, height: 25).background(.white.opacity(0.08), in: Circle()) }.help("Collapse island · Escape")
                    }.foregroundStyle(.white.opacity(0.8))
                    if activities.count > 1 {
                        HStack(spacing: 6) {
                            ForEach(activities) { item in
                                Button { controller.focus(item) } label: {
                                    Label(item.title, systemImage: item.icon)
                                        .font(.system(size: 10, weight: .medium))
                                        .padding(.horizontal, 11).padding(.vertical, 7)
                                        .foregroundStyle(section == item ? activityColor(item) : .white.opacity(0.45))
                                        .background(section == item ? activityColor(item).opacity(0.12) : .white.opacity(0.035), in: Capsule())
                                }.accessibilityAddTraits(section == item ? .isSelected : [])
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    content
                        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
                        .fixedSize(horizontal: false, vertical: true)
                        .background {
                            GeometryReader { actual in
                                Color.clear.preference(key: NotchGridMeasurementKey.self, value: NotchGridMeasurement(width: controller.panelWidth - 36,
                                    height: actual.size.height + (activities.count > 1 ? 46 : 0), sections: [section], rowHeight: config.horizontalHeight))
                            }
                        }
                    footer
                }
                .padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 22)
                .opacity(controller.bodyVisibility)
                .offset(y: (1 - controller.bodyVisibility) * -6)
                .allowsHitTesting(controller.expanded && controller.bodyVisibility > 0.85)
                .accessibilityHidden(!controller.expanded || controller.bodyVisibility < 0.85)
            }
        }
        .frame(width: controller.panelWidth, height: controller.panelHeight, alignment: .top)
        .background {
            NotchSurface(config: surface)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [IslandFinish.violet.opacity(controller.expanded ? 0.10 : 0), .clear], startPoint: .bottomLeading, endPoint: .topTrailing)
                        .frame(height: 130).allowsHitTesting(false)
                }
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(.white.opacity(controller.expanded ? 0.08 : 0.025), lineWidth: 0.7))
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .tint(tint).buttonStyle(.plain)
        .animation(transitionAnimation, value: section)
        .onHover { controller.hover($0) }
        .onLongPressGesture(minimumDuration: 0.32) { controller.setExpanded(true) }
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { value in
            guard value.startLocation.y < controller.topHeight + 48 else { return }
            if value.translation.height < -24 { controller.dismissIsland() }
            else if abs(value.translation.width) > 30, activities.count > 1 {
                controller.focus(section == activities[0] ? activities[1] : activities[0])
            }
        })
        .onPreferenceChange(NotchGridMeasurementKey.self) { measurement in
            if let measurement { Task { @MainActor in controller.updateGridMeasurement(measurement) } }
        }
        .onChange(of: section) { _ in controller.islandContentChanged() }
        .accessibilityElement(children: .contain).accessibilityLabel("Newtv1 Dynamic Island")
    }

    private var compactHeader: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            Button { controller.focus(activities[0]) } label: {
                activityIcon(activities[0]).frame(width: config.wingWidth, height: controller.topHeight)
            }.help("Expand \(activities[0].title)")
            Color.clear.frame(width: config.style == .attached ? controller.cutoutWidth : 112)
                .overlay { if config.style == .floating { Text("Newt").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.65)) } }
            Button { if activities.count > 1 { controller.focus(activities[1]) } else if controller.expanded { controller.dismissIsland() } else { controller.setExpanded(true) } } label: {
                Group {
                    if activities.count > 1 { activityIcon(activities[1]) }
                    else if activities[0] == .timer, let end = model.notchTimerEnd {
                        Text(end, style: .timer).font(.system(size: 11, weight: .medium, design: .rounded)).monospacedDigit().foregroundStyle(.orange)
                    }
                    else if activities[0] == .media { ListeningRibbon(level: media.track?.playing == true ? 0.8 : 0, tint: .pink, animated: config.animations).frame(width: 24) }
                    else { NewtSignal(state: signal, level: speech.level, tint: tint, animated: config.animations).frame(width: 24, height: 24) }
                }.frame(width: config.wingWidth, height: controller.topHeight)
            }.help(activities.count > 1 ? "Expand \(activities[1].title)" : controller.expanded ? "Collapse island" : "Expand island")
            Spacer(minLength: 0)
        }.frame(height: controller.topHeight)
    }

    private var moduleMenu: some View {
        Menu {
            ForEach(config.visibleSections) { item in Button { controller.focus(item) } label: { Label(item.title, systemImage: item.icon) } }
            if !config.visibleSections.contains(.voice) { Button("Voice") { controller.focus(.voice) } }
            Divider()
            if !model.undoSummary.isEmpty { Button("Undo supported steps from last task") { model.undoLastTask() }.help(model.undoSummary).disabled(model.busy || model.pending != nil) }
            Button("Enable offline voice mode") { model.submit("enable offline mode") }.disabled(model.busy || model.pending != nil)
            Button(controller.pinned ? "Unpin island" : "Keep expanded") { controller.togglePin() }
            Button("Customize island…") { model.openCommandCenter(page: .notch) }
            Button("Open workspace") { model.openCommandCenter(page: .companion) }
        } label: { Image(systemName: "ellipsis").font(.system(size: 15, weight: .medium)).frame(width: 28, height: 25) }
        .menuStyle(.borderlessButton).fixedSize().help("Activities and controls")
    }

    @ViewBuilder private var content: some View {
        switch section {
        case .voice:
            if speaker.speaking, model.error == nil, model.pending == nil, !speaker.caption.isEmpty, UserDefaults.standard.object(forKey: "spokenCaptions") as? Bool ?? true {
                VStack(alignment: .leading, spacing: 12) {
                    Label("NEWT", systemImage: "waveform").font(.system(size: 9, weight: .semibold)).tracking(1.5).foregroundStyle(IslandFinish.violet)
                    Text(speaker.caption).font(.system(size: 18, weight: .medium, design: .rounded)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                    Button("Stop speaking") { speaker.stop() }.font(.system(size: 11)).foregroundStyle(.secondary)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(IslandFinish.card, in: RoundedRectangle(cornerRadius: 22))
            } else {
            if model.notchAnswer != nil, model.error == nil, model.pending == nil, !model.speechStarting, !model.capturingScreen, !speech.isListening, !speech.isTranscribing, !model.busy {
                NotchAnswerView(model: model)
            } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Circle().fill(model.error != nil ? Color.orange : tint).frame(width: 5, height: 5)
                    Text(model.error != nil ? "NEEDS ATTENTION" : model.pending != nil ? "REVIEW" : model.speechStarting ? "STARTING" : speech.isTranscribing ? "TRANSCRIBING" : model.busy ? "WORKING" : speech.isListening ? "LISTENING" : "READY")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.5)
                    Spacer()
                    Label(model.targetName, systemImage: "app").font(.system(size: 10)).lineLimit(1)
                }.foregroundStyle(.white.opacity(0.4))
                HStack(spacing: 13) {
                    NewtSignal(state: signal, level: speech.level, tint: tint, animated: config.animations && !reduceMotion)
                        .frame(width: 38, height: 38).padding(8)
                        .background(tint.opacity(0.065), in: RoundedRectangle(cornerRadius: 17))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(model.error != nil ? "Needs your attention" : model.pending != nil ? "Your request is ready" : model.speechStarting ? "Opening the microphone" : speech.isTranscribing ? "Finishing your words" : model.busy ? "Working on it" : speech.isListening ? "I’m listening" : "Ready when you are")
                            .font(.system(size: 21, weight: .semibold, design: .rounded)).tracking(-0.5)
                        if model.busy, let activity = model.activities.first {
                            Text(activity.detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                }.padding(.vertical, 5)
                Text(model.error ?? (speech.isTranscribing ? "Microphone off. Preparing your request…" : speech.transcript.isEmpty ? captureHint : speech.transcript))
                    .font(.system(size: 13)).foregroundStyle(model.error != nil ? .orange : .white.opacity(0.65)).lineSpacing(3).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                if !speech.isListening, !model.busy { VoiceCorrectionView(model: model, speech: speech) }
                if let name = model.teachingName {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Learning ‘\(name)’ · \(model.teachingCommands.count)/20 commands").font(.system(size: 11, weight: .semibold))
                        Text("Supported local commands are recorded after success. No mouse recording. Say ‘save taught task’ when finished.").font(.system(size: 10)).foregroundStyle(.secondary)
                        HStack { Button("Save task") { model.submit("save taught task") }.disabled(model.teachingCommands.isEmpty || model.busy); Button("Cancel teaching") { model.teachingName = nil; model.teachingCommands = [] } }
                            .font(.system(size: 11))
                    }
                }
                if model.error != nil {
                    HStack {
                        Button("View details") { model.openCommandCenter(page: model.accessibilityIssue ? .settings : .companion) }
                        if !model.capturedVoiceCommand.isEmpty, !model.accessibilityIssue {
                            Button("Retry last voice request") { model.retryVoiceTranscript(model.capturedVoiceCommand) }
                                .help("Retry: “\(model.capturedVoiceCommand)”")
                                .disabled(model.busy || model.pending != nil || speech.isListening || model.speechStarting || model.capturingScreen)
                        }
                    }.font(.system(size: 11, weight: .medium)).foregroundStyle(tint)
                }
                if speech.isCapturing, config.showWaveform { ListeningRibbon(level: speech.level, tint: tint, animated: config.animations).frame(height: 20) }
                if !speech.isListening, !speech.isTranscribing, !model.busy, model.error == nil {
                    if let activity = model.activities.first, activity.date.timeIntervalSinceNow > -30 {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: activity.state == .success ? "checkmark.circle.fill" : activity.state == .failed ? "exclamationmark.circle" : "clock")
                                .foregroundStyle(activity.state == .success ? tint : .white.opacity(0.4))
                            Text(activity.detail).lineLimit(2).foregroundStyle(.white.opacity(0.5))
                        }.font(.system(size: 11)).padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
                    } else {
                        HStack(spacing: 8) {
                            ForEach(config.shortcuts.prefix(3)) { shortcut in
                                quickAction(shortcut.title, icon: shortcut.icon, command: shortcut.command)
                            }
                        }
                    }
                }
            }.padding(18)
                .background(IslandFinish.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.07), lineWidth: 0.7))
            }
            }
        case .media:
            IslandMediaView(media: media, tint: tint)
        case .timer:
            VStack(alignment: .leading, spacing: 16) {
                IslandFocusCard(model: model)
                AlertListView(store: model.automation.alerts, model: model, limit: 2)
            }
        default:
            NotchModule(section: section, model: model, speech: speech, showHeading: false)
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                if model.pending != nil { model.openCommandCenter(page: .control) }
                else if model.busy { model.stop() }
                else { model.toggleListening() }
            } label: {
                Label(model.pending != nil ? "Review request" : model.busy ? "Stop task" : model.speechStarting ? "Cancel startup" : speech.isTranscribing ? "Cancel transcription" : speech.isListening ? "Cancel listening" : "Start listening", systemImage: model.pending != nil ? "checklist" : model.busy || speech.isListening ? "stop.fill" : "mic.fill")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(foreground).frame(maxWidth: .infinity).frame(height: 40)
                    .background(tint, in: Capsule())
            }.disabled(model.capturingScreen)
            if model.busy || speech.isListening || speaker.speaking || model.speechStarting {
                Button { model.stop(); speech.stop() } label: { Image(systemName: "stop.fill").font(.system(size: 11)).frame(width: 38, height: 38).background(.white.opacity(0.09), in: Circle()) }.help("Stop all actions").accessibilityLabel("Stop all actions")
            } else {
                Text("⌥ Space").font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(.white.opacity(0.55))
                    .padding(.horizontal, 9).padding(.vertical, 7).background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
                    .help("Hold to talk, release to send")
            }
            Button { model.openCommandCenter(page: .companion) } label: { Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .medium)).frame(width: 38, height: 38).background(.white.opacity(0.09), in: Circle()) }.help("Open Newt workspace")
        }
        .padding(.top, 12)
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.065)).frame(height: 0.5) }
    }

    private var captureHint: String {
        if speech.isCapturing {
            return speech.submitsOnPause ? "Speak naturally. Pause for \(String(format: "%.1f", model.speechPauseDuration)) seconds to send." : "Keep ⌥ Space held while speaking. Release to run your request."
        }
        return model.pushToTalk ? "Hold ⌥ Space to speak. Release to run your request." : "Start listening, then speak naturally."
    }

    private func quickAction(_ title: String, icon: String, command: String) -> some View {
        Button { model.submit(command) } label: {
            Label(title, systemImage: icon).font(.system(size: 10, weight: .medium))
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
        }.help(command).disabled(model.busy || model.pending != nil)
    }

    @ViewBuilder private func activityIcon(_ item: NotchSection) -> some View {
        if item == .media, let track = media.track {
            IslandArtwork(track: track, tint: tint).frame(width: 22, height: 22).clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        } else if item == .voice {
            Image(systemName: speech.isListening ? "waveform" : "sparkle").font(.system(size: 15, weight: .semibold)).foregroundStyle(tint)
        } else { Image(systemName: item.icon).font(.system(size: 14, weight: .medium)).foregroundStyle(activityColor(item)) }
    }
    private func activityColor(_ item: NotchSection) -> Color { item == .timer ? .orange : item == .media ? .pink : tint }
}

private struct IslandArtwork: View {
    let track: NowPlaying.Track
    let tint: Color
    var body: some View {
        Group {
            if let data = track.artworkData, let image = NSImage(data: data) { Image(nsImage: image).resizable().scaledToFill() }
            else if let url = track.artworkURL { AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { placeholder } }
            else { placeholder }
        }.clipped()
    }
    private var placeholder: some View { ZStack { tint.opacity(0.16); Image(systemName: "music.note").foregroundStyle(tint) } }
}

struct IslandMediaView: View {
    @ObservedObject var media: NowPlaying
    let tint: Color
    @IslandState private var seeking = false
    @IslandState private var seekPosition = 0.0
    var body: some View {
        if let track = media.track {
            VStack(spacing: 18) {
                HStack(spacing: 14) {
                    IslandArtwork(track: track, tint: tint).frame(width: 58, height: 58).clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(track.player == .music ? "APPLE MUSIC" : track.player.rawValue.uppercased())
                            .font(.system(size: 8, weight: .semibold, design: .monospaced)).tracking(1.6).foregroundStyle(tint.opacity(0.8))
                        Text(track.title).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                        Text(track.artist).font(.system(size: 12)).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "waveform").foregroundStyle(.pink).font(.system(size: 22))
                }
                if track.duration > 0 {
                    VStack(spacing: 3) {
                        Slider(value: Binding(get: { seeking ? seekPosition : min(track.position, track.duration) }, set: { seekPosition = $0 }), in: 0...track.duration) { editing in
                            seeking = editing
                            if !editing { media.seek(to: seekPosition) }
                        }.tint(tint).disabled(media.refreshing).accessibilityLabel("Seek in track")
                        HStack {
                            Text(timestamp(seeking ? seekPosition : track.position))
                            Spacer()
                            Text("−" + timestamp(max(0, track.duration - (seeking ? seekPosition : track.position))))
                        }.font(.system(size: 9, design: .monospaced)).foregroundStyle(.white.opacity(0.35))
                    }
                }
                HStack(spacing: 42) {
                    Button { media.control(.previous) } label: { Image(systemName: "backward.fill") }.help("Previous track")
                    Button { media.control(.toggle) } label: { Image(systemName: track.playing ? "pause.fill" : "play.fill").font(.system(size: 20)).foregroundStyle(tint.islandForeground).frame(width: 54, height: 54).background(tint, in: Circle()) }.help(track.playing ? "Pause" : "Play")
                    Button { media.control(.next) } label: { Image(systemName: "forward.fill") }.help("Next track")
                }.font(.system(size: 18)).buttonStyle(.plain).disabled(media.refreshing)
                if let lyric = media.currentLyric { Text(lyric).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)).lineLimit(2) }
                Menu("Playback options") {
                    Button(media.preferredPlayer == nil ? "✓ Automatic source" : "Automatic source") { media.selectPlayer(nil) }
                    ForEach(media.availableTracks, id: \.player) { item in
                        Button((media.preferredPlayer == item.player ? "✓ " : "") + item.player.rawValue + " · " + String(item.title.prefix(35))) { media.selectPlayer(item.player) }
                    }
                    Divider()
                    Button("Load timed lyrics…") { media.importLyrics() }; Button("Clear lyrics") { media.clearLyrics() }; Button("Disconnect player") { media.disconnect() } }.font(.system(size: 10)).menuStyle(.borderlessButton).fixedSize().foregroundStyle(.gray)
            }.padding(18)
                .background(IslandFinish.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.07), lineWidth: 0.7))
        } else { NowPlayingView(media: media, tint: tint) }
    }
    private func timestamp(_ seconds: Double) -> String {
        let value = Int(max(0, seconds))
        return String(format: "%d:%02d", value / 60, value % 60)
    }
}

extension Color {
    /// Keep labels readable for both dark and light custom notch accents.
    var islandForeground: Color {
        guard let rgb = NSColor(self).usingColorSpace(.sRGB) else { return .black }
        func linear(_ value: CGFloat) -> Double { let v = Double(value); return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
        return luminance > 0.179 ? .black : .white
    }
}

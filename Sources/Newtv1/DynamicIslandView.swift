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
                        moduleMenu
                        Button { controller.dismissIsland() } label: { Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).frame(width: 25, height: 25).background(.white.opacity(0.08), in: Circle()) }.help("Collapse island · Escape")
                    }.foregroundStyle(.white.opacity(0.8))
                    content
                        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
                        .fixedSize(horizontal: false, vertical: true)
                        .background {
                            GeometryReader { actual in
                                Color.clear.preference(key: NotchGridMeasurementKey.self, value: NotchGridMeasurement(width: controller.panelWidth - 36,
                                    height: actual.size.height, sections: [section], rowHeight: config.horizontalHeight))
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
                    if config.finish != .black {
                    LinearGradient(colors: [IslandFinish.violet.opacity(controller.expanded ? 0.10 : 0), .clear], startPoint: .bottomLeading, endPoint: .topTrailing)
                        .frame(height: 130).allowsHitTesting(false)
                    }
                }
                .overlay(NotchShape(radius: radius, floating: config.style == .floating).stroke(.white.opacity(config.hardwareMinimal ? 0 : controller.expanded ? 0.08 : 0.025), lineWidth: 0.7))
        }
        .clipShape(NotchShape(radius: radius, floating: config.style == .floating))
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

    @ViewBuilder private var compactHeader: some View {
        if config.hardwareMinimal && config.style == .attached {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                Button { controller.setExpanded(!controller.expanded) } label: {
                    Circle().fill(Color.white.opacity(model.busy || speech.isListening ? 0.7 : 0))
                        .frame(width: 3, height: 3).frame(width: 12, height: controller.topHeight)
                        .contentShape(Rectangle())
                }.accessibilityLabel(controller.expanded ? "Collapse Newtv1" : "Expand Newtv1")
                Color.clear.frame(width: controller.cutoutWidth, height: controller.topHeight)
                Button { controller.setExpanded(!controller.expanded) } label: {
                    Color.clear.frame(width: 12, height: controller.topHeight).contentShape(Rectangle())
                }.accessibilityLabel(controller.expanded ? "Collapse Newtv1" : "Expand Newtv1")
                Spacer(minLength: 0)
            }.frame(height: controller.topHeight).background(.black)
        } else { standardCompactHeader }
    }

    private var standardCompactHeader: some View {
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
            if model.busy || speech.isListening || speaker.speaking { Button("Stop all actions") { model.stop(); speech.stop() } }
            Menu("Quick actions") {
                ForEach(config.shortcuts) { shortcut in Button(shortcut.title) { model.submit(shortcut.command) }.disabled(model.busy || model.pending != nil) }
            }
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
                    Label("NEWT", systemImage: "waveform").font(.system(size: 9, weight: .semibold)).tracking(1.5).foregroundStyle(config.hardwareMinimal ? Color.white : IslandFinish.violet)
                    Text(speaker.caption).font(.system(size: 18, weight: .medium, design: .rounded)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        if config.hardwareMinimal { Color.black }
                        else { RoundedRectangle(cornerRadius: 22).fill(IslandFinish.card) }
                    }
            } else {
            if model.notchAnswer != nil, model.error == nil, model.pending == nil, !model.speechStarting, !model.capturingScreen, !speech.isListening, !speech.isTranscribing, !model.busy {
                NotchAnswerView(model: model)
            } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 13) {
                    if !config.hardwareMinimal {
                        NewtSignal(state: signal, level: speech.level, tint: tint, animated: config.animations && !reduceMotion)
                            .frame(width: 28, height: 28)
                    }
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
                if model.error != nil, !speech.isListening, !model.busy { VoiceCorrectionView(model: model, speech: speech) }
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
                    }
                }
            }.padding(.horizontal, 4).padding(.vertical, 8)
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
                else if speaker.speaking { speaker.stop() }
                else { model.toggleListening() }
            } label: {
                Label(model.pending != nil ? "Review request" : model.busy ? "Stop task" : speaker.speaking ? "Stop speaking" : model.speechStarting ? "Cancel startup" : speech.isTranscribing ? "Cancel transcription" : speech.isListening ? "Cancel listening" : "Start listening", systemImage: model.pending != nil ? "checklist" : model.busy || speech.isListening ? "stop.fill" : "mic.fill")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(config.hardwareMinimal ? Color.white : foreground).frame(maxWidth: .infinity).frame(height: 40)
                    .background(config.hardwareMinimal ? Color.white.opacity(0.08) : tint, in: Capsule())
            }.disabled(model.capturingScreen)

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
            }.padding(.horizontal, 4).padding(.vertical, 8)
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

import SwiftUI
import Newtv1Core

struct IslandStudioPreview: View {
    @ObservedObject var model: AppModel
    var body: some View {
        if model.notch.hardwareMinimal {
            VStack(spacing: 0) {
                Color.black.frame(width: 180, height: 32)
                VStack(alignment: .leading, spacing: 18) {
                    HStack { Text("Newtv1").font(.system(size: 12, weight: .semibold)); Spacer(); Image(systemName: "ellipsis"); Image(systemName: "xmark").font(.system(size: 10)) }
                    Text("Ready when you are").font(.system(size: 20, weight: .semibold, design: .rounded))
                    Text("Hold ⌥ Space to speak. Release to send.").font(.system(size: 12)).foregroundStyle(.white.opacity(0.65))
                    Label("Start listening", systemImage: "mic.fill").font(.system(size: 12, weight: .semibold)).frame(maxWidth: .infinity).padding(12).background(.white.opacity(0.08), in: Capsule())
                }.padding(22).frame(maxWidth: 390).background(.black, in: NotchShape(radius: 20, floating: false))
                Spacer()
            }.foregroundStyle(.white).frame(maxWidth: .infinity)
        } else {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                LinearGradient(colors: [model.notch.tint.opacity(0.10), Color.white.opacity(0.025)], startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(spacing: 0) {
                    HStack { Image(systemName: "sparkle").foregroundStyle(model.notch.tint); Spacer(); Capsule().fill(.black).frame(width: 120, height: 24); Spacer(); Image(systemName: "waveform").foregroundStyle(model.notch.tint) }.padding(.horizontal, 26).frame(height: 38)
                    VStack(alignment: .leading, spacing: 16) {
                        HStack { Label("Newt", systemImage: "waveform").font(.system(size: 12, weight: .semibold)); Spacer(); Image(systemName: "ellipsis"); Image(systemName: "xmark.circle.fill").foregroundStyle(.gray) }
                        IslandFocusCard(model: model)
                        HStack(spacing: 10) { Label("Start listening", systemImage: "mic.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(model.notch.tint.islandForeground).frame(maxWidth: .infinity).frame(height: 40).background(model.notch.tint, in: Capsule()); Image(systemName: "stop.fill").font(.system(size: 11)).frame(width: 38, height: 38).background(.white.opacity(0.09), in: Circle()); Image(systemName: "arrow.up.right").frame(width: 38, height: 38).background(.white.opacity(0.09), in: Circle()) }.padding(.top, 4)
                    }.padding(24)
                }.frame(width: min(440, max(200, proxy.size.width - 48))).background(.black, in: RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).stroke(.white.opacity(0.08), lineWidth: 0.7))
                    .padding(.top, 20)
                VStack { Spacer(); Text("DYNAMIC ISLAND · COMPACT → FOCUSED → EXPANDED").font(.system(size: 8, design: .monospaced)).tracking(1.3).foregroundStyle(.gray).padding(15) }
            }.frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 18))
        }.allowsHitTesting(false)
        }
    }
}

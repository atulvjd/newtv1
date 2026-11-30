import SwiftUI

enum IslandFinish {
    static let violet = Color(red: 0.69, green: 0.58, blue: 0.85)
    static let rose = Color(red: 0.81, green: 0.62, blue: 0.76)
    static var card: LinearGradient {
        LinearGradient(colors: [violet.opacity(0.22), Color.white.opacity(0.055), rose.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct IslandFocusCard: View {
    @ObservedObject var model: AppModel
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 18) {
                ZStack {
                    Circle().stroke(.white.opacity(0.10), lineWidth: 3)
                    Circle().trim(from: 0, to: progress(at: context.date))
                        .stroke(AngularGradient(colors: [IslandFinish.violet, .white.opacity(0.9), IslandFinish.rose], center: .center), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 1) {
                        Text(model.notchTimerEnd.map { String(max(0, Int(ceil($0.timeIntervalSince(context.date) / 60)))) } ?? "25")
                            .font(.system(size: 25, weight: .medium, design: .rounded)).monospacedDigit()
                        Text("MIN").font(.system(size: 7, weight: .semibold)).tracking(1.2).foregroundStyle(.white.opacity(0.4))
                    }
                }.frame(width: 70, height: 70).accessibilityLabel("Focus timer")
                VStack(alignment: .leading, spacing: 7) {
                    Label("YOUR FOCUS", systemImage: "sparkle").font(.system(size: 8, weight: .semibold)).tracking(1.6).foregroundStyle(IslandFinish.violet)
                    Text(model.notchTimerEnd != nil ? "A little room to focus." : model.notchTimerFinished ? "A moment well spent." : "Make space for your next idea.")
                        .font(.system(size: 17, weight: .semibold, design: .rounded)).tracking(-0.4).fixedSize(horizontal: false, vertical: true)
                    if let end = model.notchTimerEnd {
                        HStack { Text(end, style: .timer).monospacedDigit(); Text("· ends " + end.formatted(date: .omitted, time: .shortened)) }.font(.system(size: 10)).foregroundStyle(.white.opacity(0.5))
                        Button("Finish session") { model.cancelNotchTimer() }.font(.system(size: 10, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 12).padding(.vertical, 7).background(IslandFinish.violet, in: Capsule())
                    } else {
                        HStack(spacing: 7) {
                            ForEach([5, 15, 25], id: \.self) { minutes in
                                Button("\(minutes)m") { model.startNotchTimer(minutes: minutes) }
                                    .font(.system(size: 10, weight: .medium)).padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(.white.opacity(0.08), in: Capsule())
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(18).background(IslandFinish.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.09), lineWidth: 0.7))
        }
    }
    private func progress(at date: Date) -> Double {
        guard let end = model.notchTimerEnd else { return model.notchTimerFinished ? 1 : 0.75 }
        return min(1, max(0, end.timeIntervalSince(date) / max(1, model.notchTimerDuration)))
    }
}

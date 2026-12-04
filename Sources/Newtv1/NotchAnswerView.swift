import SwiftUI
import AppKit

struct NotchAnswerView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        if let answer = model.notchAnswer {
            let pages = chunks(answer.markdown)
            let index = min(max(0, model.notchAnswerPage), pages.count - 1)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("NEWT’S ANSWER", systemImage: "sparkles").font(.system(size: 9, weight: .semibold)).tracking(1.3).foregroundStyle(IslandFinish.violet)
                    Spacer()
                    Button { model.notchAnswer = nil } label: { Image(systemName: "xmark.circle.fill") }.help("Dismiss answer")
                }
                Text(answer.question).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
                Text(pages[index])
                    .font(.system(size: 14)).lineSpacing(4).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    .environment(\.openURL, OpenURLAction { url in
                        guard ["https", "http"].contains(url.scheme?.lowercased() ?? ""), url.host != nil else { return .discarded }
                        return .systemAction
                    })
                HStack {
                    Button("Copy") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(answer.markdown, forType: .string) }
                    Button("Ask a follow-up") { model.askNotchFollowUp() }.disabled(model.busy || model.pending != nil)
                    Spacer()
                }.font(.system(size: 11))
                HStack {
                    if pages.count > 1 {
                        Button { model.notchAnswerPage = index - 1 } label: { Image(systemName: "chevron.left") }.disabled(index == 0).help("Previous page")
                        Text("\(index + 1) / \(pages.count)").monospacedDigit().foregroundStyle(.secondary)
                        Button { model.notchAnswerPage = index + 1 } label: { Image(systemName: "chevron.right") }.disabled(index == pages.count - 1).help("Next page")
                    }
                    Spacer()
                    Button("Full answer ↗") { model.openCommandCenter(page: .brain) }
                }.font(.system(size: 11))
            }.padding(18).background(IslandFinish.card, in: RoundedRectangle(cornerRadius: 22))
        }
    }
    private func chunks(_ text: String) -> [AttributedString] {
        let formatted = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
        var result: [AttributedString] = []
        var start = formatted.startIndex
        while start < formatted.endIndex {
            var end = start
            var count = 0
            var lines = 1
            while end < formatted.endIndex && count < 360 && lines <= 7 {
                if formatted.characters[end] == "\n" { lines += 1 }
                end = formatted.characters.index(after: end)
                count += 1
            }
            result.append(AttributedString(formatted[start..<end])); start = end
        }
        return result.isEmpty ? [AttributedString("")] : result
    }
}

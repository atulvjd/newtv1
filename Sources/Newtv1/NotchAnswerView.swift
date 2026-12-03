import SwiftUI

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
                Text(pages[index]).font(.system(size: 14)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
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
    private func chunks(_ text: String) -> [String] {
        var result: [String] = []; var page = ""
        for word in text.split(whereSeparator: \.isWhitespace) {
            // Bound each page even when an answer contains a very long URL or token.
            for part in stride(from: 0, to: word.count, by: 320) {
                let start = word.index(word.startIndex, offsetBy: part)
                let end = word.index(start, offsetBy: min(320, word.count - part))
                let token = String(word[start..<end])
                if page.count + token.count + 1 > 360, !page.isEmpty { result.append(page); page = "" }
                page += (page.isEmpty ? "" : " ") + token
            }
        }
        if !page.isEmpty { result.append(page) }
        return result.isEmpty ? [text] : result
    }
}

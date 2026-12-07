import Foundation

/// Split the already-parsed answer, preserving Markdown runs and citation targets.
public enum AnswerPagination {
    public static func pages(_ formatted: AttributedString, characterLimit: Int = 280, lineLimit: Int = 6) -> [AttributedString] {
        let limit = min(1000, max(40, characterLimit)), lines = min(20, max(1, lineLimit))
        var pages: [AttributedString] = []
        var start = formatted.startIndex
        while start < formatted.endIndex {
            var end = start
            var count = 0, breaks = 0
            var boundary: AttributedString.Index?
            while end < formatted.endIndex, count < limit {
                let character = formatted.characters[end]
                if character == "\n", breaks >= lines - 1 { break }
                end = formatted.characters.index(after: end)
                count += 1
                if character == "\n" { breaks += 1 }
                if character.isWhitespace { boundary = end }
            }
            if end < formatted.endIndex, count == limit, let boundary,
               formatted.characters.distance(from: boundary, to: end) <= 40 { end = boundary }
            // Consume a boundary newline on this page; never drop text or loop on it.
            if end == start || (end < formatted.endIndex && formatted.characters[end] == "\n") {
                end = formatted.characters.index(after: end)
            }
            pages.append(AttributedString(formatted[start..<end]))
            start = end
        }
        return pages.isEmpty ? [AttributedString("")] : pages
    }
}

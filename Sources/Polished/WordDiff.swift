import Foundation

struct WordDiff {
    struct Piece: Hashable { let text: String; let changed: Bool }
    let old: [Piece]
    let new: [Piece]
    /// Number of separate places that changed.
    let count: Int

    init(_ a: String, _ b: String) {
        let x = Self.words(a), y = Self.words(b)
        var removed = Set<Int>(), inserted = Set<Int>()
        for change in y.difference(from: x) {
            switch change {
            case .remove(let i, _, _): removed.insert(i)
            case .insert(let i, _, _): inserted.insert(i)
            }
        }
        old = x.enumerated().map { Piece(text: $1, changed: removed.contains($0)) }
        new = y.enumerated().map { Piece(text: $1, changed: inserted.contains($0)) }

        var i = 0, j = 0, groups = 0, inside = false
        while i < x.count || j < y.count {
            if i < x.count, removed.contains(i) { i += 1 }
            else if j < y.count, inserted.contains(j) { j += 1 }
            else { i += 1; j += 1; inside = false; continue }
            if !inside { groups += 1; inside = true }
        }
        count = groups
    }

    private static func words(_ s: String) -> [String] {
        var out: [String] = []
        s.enumerateSubstrings(in: s.startIndex..., options: .byComposedCharacterSequences) { c, _, _, _ in
            guard let c else { return }
            let space = c.allSatisfy(\.isWhitespace)
            if let last = out.last, last.allSatisfy(\.isWhitespace) == space, !c.contains("\n"), !last.contains("\n") {
                out[out.count - 1] += c
            } else { out.append(c) }
        }
        return out
    }
}

import Foundation

/// Authentic 3×5 / 4×5 / 5×5 monochrome bitmap font modeled after classic Nokia LCD menus.
///
/// Glyphs are stored as ASCII art strings (`#` = dark ink pixel on, `.` = pixel off) so they
/// can be blitted directly into ``LCDFramebuffer`` with zero external font dependencies.
public enum PixelFont {
    /// Fixed pixel height shared by every glyph in the font.
    public static let glyphHeight = 5

    /// Returns a 5-row bitmap where each character is `#` (lit/inked) or `.` (blank).
    ///
    /// Input characters are automatically uppercased; unsupported characters render as a 3px blank space.
    public static func glyph(for character: Character) -> [String] {
        switch Character(character.uppercased()) {
        case "0": return [
            "###",
            "#.#",
            "#.#",
            "#.#",
            "###"
        ]
        case "1": return [
            ".#.",
            "##.",
            ".#.",
            ".#.",
            "###"
        ]
        case "2": return [
            "###",
            "..#",
            "###",
            "#..",
            "###"
        ]
        case "3": return [
            "###",
            "..#",
            "###",
            "..#",
            "###"
        ]
        case "4": return [
            "#.#",
            "#.#",
            "###",
            "..#",
            "..#"
        ]
        case "5": return [
            "###",
            "#..",
            "###",
            "..#",
            "###"
        ]
        case "6": return [
            "###",
            "#..",
            "###",
            "#.#",
            "###"
        ]
        case "7": return [
            "###",
            "..#",
            "..#",
            ".#.",
            ".#."
        ]
        case "8": return [
            "###",
            "#.#",
            "###",
            "#.#",
            "###"
        ]
        case "9": return [
            "###",
            "#.#",
            "###",
            "..#",
            "###"
        ]
        case "A": return [
            ".#.",
            "#.#",
            "###",
            "#.#",
            "#.#"
        ]
        case "B": return [
            "##.",
            "#.#",
            "##.",
            "#.#",
            "##."
        ]
        case "C": return [
            ".##",
            "#..",
            "#..",
            "#..",
            ".##"
        ]
        case "D": return [
            "##.",
            "#.#",
            "#.#",
            "#.#",
            "##."
        ]
        case "E": return [
            "###",
            "#..",
            "##.",
            "#..",
            "###"
        ]
        case "F": return [
            "###",
            "#..",
            "##.",
            "#..",
            "#.."
        ]
        case "G": return [
            ".##",
            "#..",
            "#.#",
            "#.#",
            ".##"
        ]
        case "H": return [
            "#.#",
            "#.#",
            "###",
            "#.#",
            "#.#"
        ]
        case "I": return [
            "###",
            ".#.",
            ".#.",
            ".#.",
            "###"
        ]
        case "J": return [
            "..#",
            "..#",
            "..#",
            "#.#",
            ".#."
        ]
        case "K": return [
            "#.#",
            "#.#",
            "##.",
            "#.#",
            "#.#"
        ]
        case "L": return [
            "#..",
            "#..",
            "#..",
            "#..",
            "###"
        ]
        case "M": return [
            "#...#",
            "##.##",
            "#.#.#",
            "#...#",
            "#...#"
        ]
        case "N": return [
            "#..#",
            "##.#",
            "#.##",
            "#..#",
            "#..#"
        ]
        case "O": return [
            ".#.",
            "#.#",
            "#.#",
            "#.#",
            ".#."
        ]
        case "P": return [
            "##.",
            "#.#",
            "##.",
            "#..",
            "#.."
        ]
        case "Q": return [
            ".#.",
            "#.#",
            "#.#",
            ".##",
            "..#"
        ]
        case "R": return [
            "##.",
            "#.#",
            "##.",
            "#.#",
            "#.#"
        ]
        case "S": return [
            ".##",
            "#..",
            ".#.",
            "..#",
            "##."
        ]
        case "T": return [
            "###",
            ".#.",
            ".#.",
            ".#.",
            ".#."
        ]
        case "U": return [
            "#.#",
            "#.#",
            "#.#",
            "#.#",
            "###"
        ]
        case "V": return [
            "#.#",
            "#.#",
            "#.#",
            ".#.",
            ".#."
        ]
        case "W": return [
            "#...#",
            "#...#",
            "#.#.#",
            "##.##",
            "#...#"
        ]
        case "X": return [
            "#.#",
            "#.#",
            ".#.",
            "#.#",
            "#.#"
        ]
        case "Y": return [
            "#.#",
            "#.#",
            ".#.",
            ".#.",
            ".#."
        ]
        case "Z": return [
            "###",
            "..#",
            ".#.",
            "#..",
            "###"
        ]
        case ":": return [
            ".",
            "#",
            ".",
            "#",
            "."
        ]
        case "!": return [
            "#",
            "#",
            "#",
            ".",
            "#"
        ]
        case "-": return [
            "...",
            "...",
            "###",
            "...",
            "..."
        ]
        case "/": return [
            "..#",
            "..#",
            ".#.",
            "#..",
            "#.."
        ]
        case ".": return [
            ".",
            ".",
            ".",
            ".",
            "#"
        ]
        case " ": return [
            "..",
            "..",
            "..",
            "..",
            ".."
        ]
        default: return [
            "...",
            "...",
            "...",
            "...",
            "..."
        ]
        }
    }

    /// Measures the rendered pixel width of `text` using the given inter-character spacing.
    ///
    /// Used by ``LCDFramebuffer/drawCenteredText(_:y:invert:letterSpacing:)`` to center strings
    /// cleanly on the 96px-wide monochrome display.
    public static func measureWidth(_ text: String, letterSpacing: Int = 1) -> Int {
        guard !text.isEmpty else { return 0 }
        var total = 0
        for (idx, ch) in text.enumerated() {
            let g = glyph(for: ch)
            total += g.first?.count ?? 0
            if idx < text.count - 1 {
                total += letterSpacing
            }
        }
        return total
    }
}

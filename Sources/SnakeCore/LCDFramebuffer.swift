import Foundation

/// Pure monochrome 96×64 dot-matrix LCD framebuffer modeled after classic Nokia displays.
///
/// Screen pixel layout (`96 × 64` total):
/// - `y = 0...7`: Top HUD strip (5px Nokia score digits on the left, bonus critter countdown or
///   level/high-score/sound indicators on the right, and a 1px horizontal divider rule at `y = 7`).
/// - `y = 9...60, x = 2...93`: 1px outer playfield border frame (`92 × 52` px).
/// - `x = 4...91, y = 11...58`: Interior playfield (`88 × 48` px = `22 × 12` cells at `4 × 4` px per cell).
public struct LCDFramebuffer: Equatable, Sendable {
    /// Logical horizontal pixel count of the monochrome LCD.
    public static let width = 96
    /// Logical vertical pixel count of the monochrome LCD.
    public static let height = 64
    /// Pixel width and height of a single Snake grid cell.
    public static let cellSize = 4
    /// Leftmost LCD pixel X coordinate of grid column `0`.
    public static let playfieldOriginX = 4
    /// Topmost LCD pixel Y coordinate of grid row `0`.
    public static let playfieldOriginY = 11

    /// Row-major monochrome pixel buffer (`true` = dark LCD ink pixel on, `false` = off).
    public private(set) var pixels: [Bool]

    /// Creates a blank (all-off) `96 × 64` framebuffer.
    public init() {
        self.pixels = Array(repeating: false, count: Self.width * Self.height)
    }

    /// Safe bounds-checked pixel accessor. Reads outside `[0, width) × [0, height)` return `false`;
    /// out-of-bounds writes are ignored.
    public subscript(x: Int, y: Int) -> Bool {
        get {
            guard x >= 0, x < Self.width, y >= 0, y < Self.height else { return false }
            return pixels[y * Self.width + x]
        }
        set {
            guard x >= 0, x < Self.width, y >= 0, y < Self.height else { return }
            pixels[y * Self.width + x] = newValue
        }
    }

    /// Fills the entire framebuffer with `value` (`false` clears to blank LCD background).
    public mutating func clear(_ value: Bool = false) {
        for i in pixels.indices {
            pixels[i] = value
        }
    }

    /// Fills a solid axis-aligned rectangle of pixels.
    public mutating func fillRect(x: Int, y: Int, w: Int, h: Int, value: Bool = true) {
        for py in y..<(y + h) {
            for px in x..<(x + w) {
                self[px, py] = value
            }
        }
    }

    /// Draws a 1px hollow rectangular outline.
    public mutating func strokeRect(x: Int, y: Int, w: Int, h: Int, value: Bool = true) {
        guard w > 0, h > 0 else { return }
        for px in x..<(x + w) {
            self[px, y] = value
            self[px, y + h - 1] = value
        }
        for py in y..<(y + h) {
            self[x, py] = value
            self[x + w - 1, py] = value
        }
    }

    /// Draws a 1px horizontal line starting at `(x, y)`.
    public mutating func drawHLine(x: Int, y: Int, length: Int, value: Bool = true) {
        for px in x..<(x + length) {
            self[px, y] = value
        }
    }

    /// Blits an ASCII bitmap sprite (`#` = active pixel) at `(originX, originY)`.
    ///
    /// Set `invert: true` to punch light pixels out of a filled dark banner rectangle.
    public mutating func drawSprite(_ rows: [String], atX originX: Int, y originY: Int, invert: Bool = false) {
        for (dy, row) in rows.enumerated() {
            for (dx, ch) in row.enumerated() {
                if ch == "#" {
                    self[originX + dx, originY + dy] = !invert
                }
            }
        }
    }

    /// Draws bitmap text left-aligned starting at `(startX, startY)`.
    public mutating func drawText(_ text: String, x startX: Int, y startY: Int, invert: Bool = false, letterSpacing: Int = 1) {
        var cursorX = startX
        for ch in text {
            let g = PixelFont.glyph(for: ch)
            drawSprite(g, atX: cursorX, y: startY, invert: invert)
            cursorX += (g.first?.count ?? 0) + letterSpacing
        }
    }

    /// Draws bitmap text horizontally centered across the 96px LCD at row `startY`.
    public mutating func drawCenteredText(_ text: String, y startY: Int, invert: Bool = false, letterSpacing: Int = 1) {
        let w = PixelFont.measureWidth(text, letterSpacing: letterSpacing)
        let startX = (Self.width - w) / 2
        drawText(text, x: startX, y: startY, invert: invert, letterSpacing: letterSpacing)
    }

    // MARK: - High-Level Renderer from SnakeEngine

    /// Renders a complete monochrome LCD frame from the current state of `engine`.
    ///
    /// - Parameters:
    ///   - engine: The simulation engine providing game phase, snake, walls, food, and score.
    ///   - soundEnabled: Controls whether the mini speaker icon is shown in the top HUD.
    /// - Returns: A rasterized `96 × 64` ``LCDFramebuffer``.
    public static func render(engine: SnakeEngine, soundEnabled: Bool) -> LCDFramebuffer {
        var fb = LCDFramebuffer()
        switch engine.phase {
        case .title:
            fb.renderTitleScreen(engine: engine)
        case .playing:
            fb.renderPlayfield(engine: engine, soundEnabled: soundEnabled, hideSnakeForBlink: false)
        case .paused:
            fb.renderPlayfield(engine: engine, soundEnabled: soundEnabled, hideSnakeForBlink: false)
            fb.renderPausedOverlay()
        case .gameOver:
            let hideSnake = (engine.animationStep % 2 == 1)
            fb.renderPlayfield(engine: engine, soundEnabled: soundEnabled, hideSnakeForBlink: hideSnake)
            fb.renderGameOverOverlay(engine: engine)
        }
        return fb
    }

    // MARK: - Title Screen

    private mutating func renderTitleScreen(engine: SnakeEngine) {
        // Outer retro Nokia menu frame
        strokeRect(x: 1, y: 1, w: Self.width - 2, h: Self.height - 2)

        // Banner header
        fillRect(x: 3, y: 3, w: Self.width - 6, h: 11)
        drawCenteredText("SNAKE II", y: 6, invert: true, letterSpacing: 2)

        // Animated pixel snake crawling across middle of title screen
        let trackY = 20
        let totalCols = 20
        let step = engine.animationStep % (totalCols + 10)
        for segIdx in 0..<7 {
            let col = step - segIdx
            if col >= 1 && col < totalCols + 1 {
                let px = 4 + col * 4
                if segIdx == 0 {
                    drawSprite(Self.headSprite(direction: .right, mouthOpen: step % 4 == 0), atX: px, y: trackY)
                } else if segIdx == 6 {
                    drawSprite(Self.tailSprite(pointing: .left), atX: px, y: trackY)
                } else if segIdx == 2 {
                    drawSprite(Self.bellySprite, atX: px, y: trackY)
                } else {
                    drawSprite(Self.bodyHorizontalSprite, atX: px, y: trackY)
                }
            }
        }
        // Little food dot waiting on the right
        let foodCol = ((step / 2) % 3 == 0) ? 19 : 18
        if step < foodCol {
            drawSprite(Self.foodSprite, atX: 4 + foodCol * 4, y: trackY)
        }

        // Info lines: Maze & Level & Best
        drawHLine(x: 5, y: 28, length: Self.width - 10)
        drawText("MAZE: \(engine.maze.shortLabel)", x: 8, y: 32)
        drawText("LVL: \(engine.level)  HI: \(String(format: "%04d", engine.currentHighScore))", x: 8, y: 40)

        // Blinking Start prompt
        if engine.animationStep % 3 != 2 {
            fillRect(x: 10, y: 49, w: Self.width - 20, h: 9)
            drawCenteredText("PRESS SPACE", y: 51, invert: true)
        } else {
            drawCenteredText("PRESS SPACE", y: 51, invert: false)
        }
    }

    // MARK: - Active Playfield

    private mutating func renderPlayfield(engine: SnakeEngine, soundEnabled: Bool, hideSnakeForBlink: Bool) {
        // 1. Top HUD (y = 0..7)
        let scoreStr = String(format: "%04d", min(engine.score, 9999))
        drawText(scoreStr, x: 3, y: 1)

        // Bonus critter countdown in HUD if active, else show level & sound icon
        if let bonus = engine.bonusFood {
            // Draw mini critter icon + remaining ticks
            drawSprite(Self.miniBonusIcon, atX: 54, y: 1)
            let ticksStr = String(format: "%02d", bonus.ticksRemaining)
            drawText(ticksStr, x: 64, y: 1)
            // Tiny progress bar on far right
            let maxBarW = 16
            let filledW = max(1, (bonus.ticksRemaining * maxBarW + bonus.maxTicks - 1) / bonus.maxTicks)
            strokeRect(x: 76, y: 1, w: maxBarW + 2, h: 5)
            fillRect(x: 77, y: 2, w: filledW, h: 3)
        } else {
            drawText("L\(engine.level)", x: 60, y: 1)
            drawText("HI \(String(format: "%03d", min(engine.currentHighScore, 999)))", x: 70, y: 1)
            if soundEnabled {
                drawSprite(Self.soundOnIcon, atX: 50, y: 1)
            }
        }

        // Crisp HUD horizontal rule
        drawHLine(x: 2, y: 7, length: Self.width - 4)

        // 2. Solid 1px outer playfield border frame (y = 9...60, x = 2...93)
        strokeRect(x: 2, y: 9, w: Self.width - 4, h: 52)

        // 3. Maze Walls
        for wall in engine.walls {
            let px = Self.playfieldOriginX + wall.x * Self.cellSize
            let py = Self.playfieldOriginY + wall.y * Self.cellSize
            drawSprite(Self.wallSprite, atX: px, y: py)
        }

        // 4. Regular Food
        if let food = engine.food {
            let px = Self.playfieldOriginX + food.x * Self.cellSize
            let py = Self.playfieldOriginY + food.y * Self.cellSize
            drawSprite(Self.foodSprite, atX: px, y: py)
        }

        // 5. Bonus Critter (2 cells wide = 8x4 px)
        if let bonus = engine.bonusFood {
            let px = Self.playfieldOriginX + bonus.origin.x * Self.cellSize
            let py = Self.playfieldOriginY + bonus.origin.y * Self.cellSize
            drawSprite(Self.bonusSprite(for: bonus.kind), atX: px, y: py)
        }

        // 6. Snake (Head -> Body -> Tail)
        if !hideSnakeForBlink {
            renderSnake(engine: engine)
        }
    }

    private mutating func renderSnake(engine: SnakeEngine) {
        let snake = engine.snake
        guard !snake.isEmpty else { return }

        for i in snake.indices {
            let seg = snake[i]
            let px = Self.playfieldOriginX + seg.x * Self.cellSize
            let py = Self.playfieldOriginY + seg.y * Self.cellSize

            if i == 0 {
                // Head
                let headDir: Direction
                if snake.count > 1 {
                    headDir = directionBetween(from: snake[1], to: seg, config: engine.config) ?? engine.direction
                } else {
                    headDir = engine.direction
                }
                drawSprite(Self.headSprite(direction: headDir, mouthOpen: engine.isMouthOpen), atX: px, y: py)
            } else if i == snake.count - 1 {
                // Tail: points away from the preceding segment
                let prev = snake[i - 1]
                let toPrev = directionBetween(from: seg, to: prev, config: engine.config) ?? engine.direction
                drawSprite(Self.tailSprite(pointing: toPrev.opposite), atX: px, y: py)
            } else {
                // Middle body segment
                let isBelly = engine.bellyPoints.contains(seg)
                if isBelly {
                    drawSprite(Self.bellySprite, atX: px, y: py)
                } else {
                    let prev = snake[i - 1]
                    let next = snake[i + 1]
                    let dPrev = directionBetween(from: seg, to: prev, config: engine.config)
                    let dNext = directionBetween(from: seg, to: next, config: engine.config)
                    drawSprite(Self.bodySprite(dirA: dPrev, dirB: dNext), atX: px, y: py)
                }
            }
        }
    }

    private mutating func renderPausedOverlay() {
        let boxW = 54
        let boxH = 22
        let bx = (Self.width - boxW) / 2
        let by = 22
        fillRect(x: bx, y: by, w: boxW, h: boxH, value: false)
        strokeRect(x: bx, y: by, w: boxW, h: boxH, value: true)
        strokeRect(x: bx + 2, y: by + 2, w: boxW - 4, h: boxH - 4, value: true)
        drawCenteredText("PAUSED", y: by + 6)
        drawCenteredText("SPACE:GO", y: by + 13)
    }

    private mutating func renderGameOverOverlay(engine: SnakeEngine) {
        let boxW = 74
        let boxH = 36
        let bx = (Self.width - boxW) / 2
        let by = 16
        fillRect(x: bx, y: by, w: boxW, h: boxH, value: false)
        strokeRect(x: bx, y: by, w: boxW, h: boxH, value: true)

        fillRect(x: bx + 2, y: by + 2, w: boxW - 4, h: 9, value: true)
        if engine.isNewHighScore {
            drawCenteredText("NEW RECORD!", y: by + 4, invert: true)
        } else {
            drawCenteredText("GAME OVER", y: by + 4, invert: true)
        }

        drawCenteredText("SCORE \(String(format: "%04d", engine.score))", y: by + 14)
        drawCenteredText("BEST  \(String(format: "%04d", engine.currentHighScore))", y: by + 21)
        drawCenteredText("SPACE:RETRY", y: by + 29)
    }

    /// Computes cardinal direction from `a` to adjacent cell `b` (wrapping across board edges).
    private func directionBetween(from a: GridPoint, to b: GridPoint, config: GameConfig) -> Direction? {
        var dx = b.x - a.x
        var dy = b.y - a.y
        if dx > 1 { dx = -1 }
        if dx < -1 { dx = 1 }
        if dy > 1 { dy = -1 }
        if dy < -1 { dy = 1 }

        if dx == 1 && dy == 0 { return .right }
        if dx == -1 && dy == 0 { return .left }
        if dx == 0 && dy == 1 { return .down }
        if dx == 0 && dy == -1 { return .up }
        return nil
    }

    // MARK: - 4x4 & 8x4 Nokia Dot-Matrix Sprites

    private static let wallSprite: [String] = [
        "####",
        "#.##",
        "##.#",
        "####"
    ]

    private static let foodSprite: [String] = [
        ".##.",
        "#..#",
        "#..#",
        ".##."
    ]

    private static let bellySprite: [String] = [
        ".##.",
        "####",
        "####",
        ".##."
    ]

    private static let bodyHorizontalSprite: [String] = [
        ".#..",
        "####",
        "####",
        "..#."
    ]

    private static let bodyVerticalSprite: [String] = [
        ".##.",
        "###.",
        ".###",
        ".##."
    ]

    private static let headRightClosed: [String] = [
        ".##.",
        "#.##",
        "####",
        ".##."
    ]

    private static let headRightOpen: [String] = [
        ".###",
        "#.#.",
        "##..",
        ".###"
    ]

    private static let tailPointingLeft: [String] = [
        "....",
        ".###",
        "..##",
        "...."
    ]

    private static let soundOnIcon: [String] = [
        "..#..",
        ".##.#",
        "###.#",
        ".##.#",
        "..#.."
    ]

    private static let miniBonusIcon: [String] = [
        ".#.#.",
        "#####",
        ".###.",
        "#.#.#",
        "....."
    ]

    private static func headSprite(direction: Direction, mouthOpen: Bool) -> [String] {
        let base = mouthOpen ? headRightOpen : headRightClosed
        return rotateSprite(base, toFace: direction)
    }

    private static func tailSprite(pointing direction: Direction) -> [String] {
        // Base tail points LEFT (connects to RIGHT)
        switch direction {
        case .left:
            return tailPointingLeft
        case .up:
            return rotate90CW(tailPointingLeft)
        case .right:
            return rotate90CW(rotate90CW(tailPointingLeft))
        case .down:
            return rotate90CCW(tailPointingLeft)
        }
    }

    private static func bodySprite(dirA: Direction?, dirB: Direction?) -> [String] {
        guard let a = dirA, let b = dirB else { return bodyHorizontalSprite }
        let pair: Set<Direction> = [a, b]
        if pair == [.left, .right] {
            return bodyHorizontalSprite
        }
        if pair == [.up, .down] {
            return bodyVerticalSprite
        }
        // Corner pieces connecting the two orthogonal edges cleanly
        if pair == [.left, .down] {
            return [
                "....",
                "###.",
                "###.",
                ".##."
            ]
        }
        if pair == [.right, .down] {
            return [
                "....",
                ".###",
                ".###",
                ".##."
            ]
        }
        if pair == [.left, .up] {
            return [
                ".##.",
                "###.",
                "###.",
                "...."
            ]
        }
        if pair == [.right, .up] {
            return [
                ".##.",
                ".###",
                ".###",
                "...."
            ]
        }
        return bodyHorizontalSprite
    }

    private static func bonusSprite(for kind: BonusCritterKind) -> [String] {
        switch kind {
        case .bug:
            return [
                ".#.##.#.",
                "..####..",
                ".##..##.",
                "#.####.#"
            ]
        case .spider:
            return [
                "#..##..#",
                ".######.",
                "..#..#..",
                "##.##.##"
            ]
        case .mouse:
            return [
                "..#..#..",
                ".######.",
                "#.####.#",
                "..#..#.."
            ]
        case .fish:
            return [
                "..###..#",
                ".#.#####",
                "########",
                "..###..#"
            ]
        case .frog:
            return [
                ".#....#.",
                "########",
                ".##..##.",
                "#.####.#"
            ]
        }
    }

    /// Rotates a 4x4 sprite whose default orientation faces `.right`.
    private static func rotateSprite(_ sprite: [String], toFace direction: Direction) -> [String] {
        switch direction {
        case .right:
            return sprite
        case .down:
            return rotate90CW(sprite)
        case .left:
            return flipHorizontal(sprite)
        case .up:
            return rotate90CCW(sprite)
        }
    }

    private static func rotate90CW(_ sprite: [String]) -> [String] {
        let n = sprite.count
        let grid = sprite.map { Array($0) }
        var out = Array(repeating: Array(repeating: Character("."), count: n), count: n)
        for y in 0..<n {
            for x in 0..<n {
                out[x][n - 1 - y] = grid[y][x]
            }
        }
        return out.map { String($0) }
    }

    private static func rotate90CCW(_ sprite: [String]) -> [String] {
        let n = sprite.count
        let grid = sprite.map { Array($0) }
        var out = Array(repeating: Array(repeating: Character("."), count: n), count: n)
        for y in 0..<n {
            for x in 0..<n {
                out[n - 1 - x][y] = grid[y][x]
            }
        }
        return out.map { String($0) }
    }

    private static func flipHorizontal(_ sprite: [String]) -> [String] {
        sprite.map { String($0.reversed()) }
    }
}

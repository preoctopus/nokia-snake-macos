import Foundation

/// A discrete `(x, y)` coordinate on the Snake playfield grid.
///
/// The coordinate origin `(0, 0)` is the top-left playable cell, with `x` increasing
/// rightward and `y` increasing downward.
public struct GridPoint: Hashable, Sendable, Equatable {
    /// Zero-based horizontal column index.
    public var x: Int
    /// Zero-based vertical row index.
    public var y: Int

    /// Creates a new grid coordinate at `(x, y)`.
    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }

    /// Returns the neighboring cell reached by stepping one unit in `direction`.
    ///
    /// - Parameters:
    ///   - direction: Cardinal direction to step.
    ///   - width: Total board width in cells.
    ///   - height: Total board height in cells.
    ///   - wrap: When `true`, stepping past an edge wraps to the opposite edge;
    ///     when `false`, stepping outside `[0, width) × [0, height)` returns `nil`.
    /// - Returns: The destination ``GridPoint``, or `nil` if `wrap` is `false` and the step exits the board.
    public func moved(_ direction: Direction, width: Int, height: Int, wrap: Bool) -> GridPoint? {
        let nx = x + direction.dx
        let ny = y + direction.dy
        if wrap {
            // Double-modulo handles negative coordinates cleanly in Swift.
            return GridPoint(
                x: ((nx % width) + width) % width,
                y: ((ny % height) + height) % height
            )
        } else {
            guard nx >= 0, nx < width, ny >= 0, ny < height else {
                return nil
            }
            return GridPoint(x: nx, y: ny)
        }
    }
}

/// Cardinal movement directions on the playfield grid.
public enum Direction: CaseIterable, Sendable, Equatable {
    case up
    case down
    case left
    case right

    /// Horizontal delta (`-1`, `0`, or `+1`) for a single step in this direction.
    public var dx: Int {
        switch self {
        case .left: return -1
        case .right: return 1
        case .up, .down: return 0
        }
    }

    /// Vertical delta (`-1`, `0`, or `+1`) for a single step in this direction.
    public var dy: Int {
        switch self {
        case .up: return -1
        case .down: return 1
        case .left, .right: return 0
        }
    }

    /// The exact 180-degree opposite direction, used to prevent illegal instant reversals.
    public var opposite: Direction {
        switch self {
        case .up: return .down
        case .down: return .up
        case .left: return .right
        case .right: return .left
        }
    }
}

/// Playable obstacle layouts modeled after classic Nokia Snake II mazes.
public enum MazeType: String, CaseIterable, Identifiable, Sendable, Codable {
    case noMaze = "no_maze"
    case box = "box"
    case tunnel = "tunnel"
    case mill = "mill"
    case rails = "rails"
    case apartment = "apartment"

    public var id: String { rawValue }

    /// Full human-readable name shown in macOS menus and pickers.
    public var displayName: String {
        switch self {
        case .noMaze: return "No Maze"
        case .box: return "Box"
        case .tunnel: return "Tunnel"
        case .mill: return "Mill"
        case .rails: return "Rails"
        case .apartment: return "Apartment"
        }
    }

    /// Compact uppercase label sized to fit inside the 96px-wide monochrome LCD title screen.
    public var shortLabel: String {
        switch self {
        case .noMaze: return "CLASSIC"
        case .box: return "BOX"
        case .tunnel: return "TUNNEL"
        case .mill: return "MILL"
        case .rails: return "RAILS"
        case .apartment: return "APARTMT"
        }
    }

    /// Whether the outer playfield border acts as a solid lethal wall.
    ///
    /// Always `true` so touching any outer or interior wall ends the game immediately.
    public var hasSolidBoundary: Bool {
        true
    }
}

/// Visual sprite variants for timed 2-cell bonus critters that appear every 5 regular foods.
public enum BonusCritterKind: Int, CaseIterable, Sendable {
    case bug = 0
    case spider = 1
    case mouse = 2
    case fish = 3
    case frog = 4
}

/// A temporary high-value bonus critter occupying two horizontally adjacent cells.
public struct BonusFood: Equatable, Sendable {
    /// Leftmost cell of the 2-cell wide critter; the right cell is `(origin.x + 1, origin.y)`.
    public let origin: GridPoint
    /// Which pixel-art critter sprite to draw on the LCD.
    public let kind: BonusCritterKind
    /// Remaining simulation ticks before the bonus critter disappears.
    public var ticksRemaining: Int
    /// Initial tick budget, used to compute the HUD countdown bar ratio.
    public let maxTicks: Int

    /// Creates a new timed bonus critter at `origin`.
    public init(origin: GridPoint, kind: BonusCritterKind, ticksRemaining: Int, maxTicks: Int) {
        self.origin = origin
        self.kind = kind
        self.ticksRemaining = ticksRemaining
        self.maxTicks = maxTicks
    }

    /// Both grid cells covered by this critter (`[left, right]`).
    public var cells: [GridPoint] {
        [origin, GridPoint(x: origin.x + 1, y: origin.y)]
    }

    /// Returns `true` when `point` overlaps either half of the critter.
    public func contains(_ point: GridPoint) -> Bool {
        point == origin || (point.x == origin.x + 1 && point.y == origin.y)
    }
}

/// High-level lifecycle phase of a Snake game session.
public enum GamePhase: Equatable, Sendable {
    /// Title screen with animated demo snake and maze/level selection.
    case title
    /// Active gameplay advancing on each tick.
    case playing
    /// Simulation frozen with the in-LCD pause dialog visible.
    case paused
    /// End-of-run state displaying the score summary and blinking snake.
    case gameOver
}

/// Discrete domain events emitted by ``SnakeEngine/step()`` for audio and UI reactions.
public enum GameEvent: Equatable, Sendable {
    case started
    case moved
    case ateFood(points: Int)
    case spawnedBonus
    case ateBonus(points: Int)
    case bonusExpired
    case died(isNewHighScore: Bool)
    case won(isNewHighScore: Bool)
}

/// Playfield grid dimensions in discrete snake cells.
public struct GameConfig: Equatable, Sendable {
    /// Number of horizontal cells across the playfield.
    public let width: Int
    /// Number of vertical cells down the playfield.
    public let height: Int

    /// Standard 22×12 playfield matching the 96×64 monochrome LCD at 4×4 pixels per cell.
    public static let classic = GameConfig(width: 22, height: 12)

    /// Creates a board configuration with the specified dimensions.
    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }
}

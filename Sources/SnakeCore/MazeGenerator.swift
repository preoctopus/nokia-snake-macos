import Foundation

/// Procedural generator for classic Nokia Snake II obstacle layouts and safe starting positions.
public enum MazeGenerator {
    /// Generates obstacle wall coordinates for a given maze and board size.
    ///
    /// Every maze layout is designed to keep the horizontal center spawn lane
    /// (`y = height / 2`, `x = 3...9`) completely clear so the starting snake never spawns on or
    /// immediately facing a wall.
    ///
    /// - Parameters:
    ///   - maze: The selected ``MazeType``.
    ///   - width: Playfield width in cells (layouts require at least 12).
    ///   - height: Playfield height in cells (layouts require at least 8).
    /// - Returns: The set of impassable wall coordinates.
    public static func walls(for maze: MazeType, width: Int, height: Int) -> Set<GridPoint> {
        var walls = Set<GridPoint>()
        guard width >= 12, height >= 8 else { return walls }

        switch maze {
        case .noMaze:
            // Open interior; only the outer playfield border is solid.
            break

        case .box:
            // Thick brick perimeter inset along the entire outer ring of cells.
            for x in 0..<width {
                walls.insert(GridPoint(x: x, y: 0))
                walls.insert(GridPoint(x: x, y: height - 1))
            }
            for y in 0..<height {
                walls.insert(GridPoint(x: 0, y: y))
                walls.insert(GridPoint(x: width - 1, y: y))
            }

        case .tunnel:
            // Iconic Nokia Snake II "Tunnel": corner L-brackets + two centered horizontal rails.
            let cornerLen = 3
            for i in 0..<cornerLen {
                // Top-left L-bracket
                walls.insert(GridPoint(x: i, y: 0))
                walls.insert(GridPoint(x: 0, y: i))
                // Top-right L-bracket
                walls.insert(GridPoint(x: width - 1 - i, y: 0))
                walls.insert(GridPoint(x: width - 1, y: i))
                // Bottom-left L-bracket
                walls.insert(GridPoint(x: i, y: height - 1))
                walls.insert(GridPoint(x: 0, y: height - 1 - i))
                // Bottom-right L-bracket
                walls.insert(GridPoint(x: width - 1 - i, y: height - 1))
                walls.insert(GridPoint(x: width - 1, y: height - 1 - i))
            }
            let railStart = 5
            let railEnd = width - 6
            let topRailY = 3
            let bottomRailY = height - 4
            if railStart <= railEnd {
                for x in railStart...railEnd {
                    walls.insert(GridPoint(x: x, y: topRailY))
                    walls.insert(GridPoint(x: x, y: bottomRailY))
                }
            }

        case .mill:
            // Iconic Nokia Snake II "Mill": four offset arms creating a pinwheel circulation path.
            let leftBarX = 5
            let rightBarX = width - 6
            for y in 0..<5 {
                walls.insert(GridPoint(x: leftBarX, y: y))
            }
            for y in (height - 5)..<height {
                walls.insert(GridPoint(x: rightBarX, y: y))
            }
            for x in (width - 9)..<width {
                walls.insert(GridPoint(x: x, y: 3))
            }
            for x in 0..<9 {
                walls.insert(GridPoint(x: x, y: height - 4))
            }

        case .rails:
            // Top and bottom border rails paired with split horizontal ledges inside the arena.
            for x in 0..<width {
                walls.insert(GridPoint(x: x, y: 0))
                walls.insert(GridPoint(x: x, y: height - 1))
            }
            let innerTop = 3
            let innerBottom = height - 4
            for x in 3..<(width - 3) {
                // Leave a wide vertical corridor through the middle of the arena.
                if x < 9 || x > width - 10 {
                    walls.insert(GridPoint(x: x, y: innerTop))
                    walls.insert(GridPoint(x: x, y: innerBottom))
                }
            }

        case .apartment:
            // Classic Nokia "Apartment": perimeter walls plus interior room partitions with doorways.
            for x in 0..<width {
                walls.insert(GridPoint(x: x, y: 0))
                walls.insert(GridPoint(x: x, y: height - 1))
            }
            for y in 0..<height {
                if y != 5 && y != 6 {
                    walls.insert(GridPoint(x: 0, y: y))
                    walls.insert(GridPoint(x: width - 1, y: y))
                }
            }
            // Vertical partition dividing left and right rooms with three doorways.
            let midX = width / 2 + 2
            for y in 1..<(height - 1) {
                if y != 2 && y != 6 && y != 9 {
                    walls.insert(GridPoint(x: midX, y: y))
                }
            }
            // Horizontal shelf subdividing the upper-left chamber with a 2-cell doorway.
            let shelfY = 3
            for x in 1..<midX {
                if x != 5 && x != 6 {
                    walls.insert(GridPoint(x: x, y: shelfY))
                }
            }
        }

        return walls
    }

    /// Returns the safe initial 5-segment snake body (head-first) and starting heading for `maze`.
    ///
    /// - Parameters:
    ///   - maze: The active maze layout.
    ///   - width: Playfield width in cells.
    ///   - height: Playfield height in cells.
    /// - Returns: A tuple of ordered snake segments (index `0` is the head) and initial ``Direction``.
    public static func initialSnake(for maze: MazeType, width: Int, height: Int) -> (segments: [GridPoint], direction: Direction) {
        let y = height / 2
        // Place a 5-segment snake moving right along the guaranteed-clear center row.
        let headX = 7
        let segments = [
            GridPoint(x: headX, y: y),
            GridPoint(x: headX - 1, y: y),
            GridPoint(x: headX - 2, y: y),
            GridPoint(x: headX - 3, y: y),
            GridPoint(x: headX - 4, y: y)
        ]
        return (segments, .right)
    }
}

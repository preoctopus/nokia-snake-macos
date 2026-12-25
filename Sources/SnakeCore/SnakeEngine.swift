import Foundation

/// Pure, deterministic simulation engine for Nokia Snake II.
///
/// `SnakeEngine` owns all gameplay state (snake segments, maze walls, regular food,
/// timed bonus critters, score, high scores, and input buffering) with zero UI or
/// audio dependencies so it can be unit-tested deterministically with a seeded RNG.
public final class SnakeEngine {
    /// Immutable board dimensions for this engine instance.
    public let config: GameConfig
    /// Current lifecycle phase (title, playing, paused, or game over).
    public private(set) var phase: GamePhase = .title
    /// Active maze layout determining interior obstacle walls.
    public private(set) var maze: MazeType = .noMaze
    /// Gameplay speed level clamped to `1...9`; also scales points awarded per food.
    public private(set) var level: Int = 5 {
        didSet {
            level = min(max(level, 1), 9)
        }
    }

    /// Ordered body segments from head (`snake[0]`) to tail (`snake.last`).
    public private(set) var snake: [GridPoint] = []
    /// Direction the snake moved on its most recent tick.
    public private(set) var direction: Direction = .right
    /// Impassable interior wall coordinates generated for ``maze``.
    public private(set) var walls: Set<GridPoint> = []
    /// Position of the active regular food pellet, or `nil` on the title screen / board-full win.
    public private(set) var food: GridPoint?
    /// Active timed 2-cell bonus critter, spawned after every 5 regular foods eaten.
    public private(set) var bonusFood: BonusFood?

    /// Grid cells currently holding digested food.
    ///
    /// Because a snake's body occupies the exact trail of cells its head visited, recording
    /// the eaten food coordinate makes the classic Nokia Snake II belly bulge naturally
    /// travel from head to tail until the tail vacates that coordinate.
    public private(set) var bellyPoints: Set<GridPoint> = []

    /// Current run score.
    public private(set) var score: Int = 0
    /// Best recorded score keyed by ``MazeType``.
    public private(set) var highScores: [MazeType: Int] = [:]
    /// Total regular food pellets consumed during the current run.
    public private(set) var foodsEaten: Int = 0
    /// `true` if the most recently ended run beat the previous high score for ``maze``.
    public private(set) var isNewHighScore: Bool = false

    /// Monotonic counter incremented by the UI animation timer for title crawl and game-over blink effects.
    public private(set) var animationStep: Int = 0

    /// Up to two queued directional turns so rapid double-taps (such as tight U-turns)
    /// execute across consecutive ticks without dropping input.
    private var directionQueue: [Direction] = []
    /// Remaining tail-retention ticks from recently consumed regular food.
    private var pendingGrowth: Int = 0
    /// Rotating index selecting which ``BonusCritterKind`` spawns next.
    private var nextCritterIndex: Int = 0
    /// Injectable random number generator for food and bonus critter placement.
    private var rng: any RandomNumberGenerator

    /// Creates a new Snake simulation engine.
    ///
    /// - Parameters:
    ///   - config: Board dimensions (defaults to ``GameConfig/classic``).
    ///   - maze: Initial maze layout.
    ///   - level: Starting speed level (`1...9`).
    ///   - highScores: Persisted high scores per maze loaded from storage.
    ///   - rng: Random number generator (inject a seeded RNG in unit tests).
    public init(
        config: GameConfig = .classic,
        maze: MazeType = .noMaze,
        level: Int = 5,
        highScores: [MazeType: Int] = [:],
        rng: any RandomNumberGenerator = SystemRandomNumberGenerator()
    ) {
        self.config = config
        self.maze = maze
        self.level = min(max(level, 1), 9)
        self.highScores = highScores
        self.rng = rng
        self.walls = MazeGenerator.walls(for: maze, width: config.width, height: config.height)
        let initial = MazeGenerator.initialSnake(for: maze, width: config.width, height: config.height)
        self.snake = initial.segments
        self.direction = initial.direction
    }

    /// Best recorded score for the currently selected ``maze``.
    public var currentHighScore: Int {
        highScores[maze] ?? 0
    }

    /// Tick interval in seconds for the current ``level``.
    public var tickInterval: TimeInterval {
        Self.tickInterval(forLevel: level)
    }

    /// Maps Nokia Snake II speed levels `1...9` to discrete simulation tick intervals in seconds.
    ///
    /// Level 1 is relaxed (`250ms`), Level 5 is classic medium (`130ms`), and Level 9 is rapid (`62ms`).
    public static func tickInterval(forLevel level: Int) -> TimeInterval {
        let clamped = min(max(level, 1), 9)
        let intervals: [TimeInterval] = [
            0.250, // Level 1
            0.215, // Level 2
            0.185, // Level 3
            0.155, // Level 4
            0.130, // Level 5
            0.110, // Level 6
            0.092, // Level 7
            0.076, // Level 8
            0.062  // Level 9
        ]
        return intervals[clamped - 1]
    }

    /// Returns `true` when the cell directly ahead of the snake's head holds regular or bonus food,
    /// triggering the iconic Nokia Snake II open-mouth head sprite.
    public var isMouthOpen: Bool {
        guard phase == .playing, let head = snake.first else { return false }
        let wrap = !maze.hasSolidBoundary
        guard let ahead = head.moved(direction, width: config.width, height: config.height, wrap: wrap) else {
            return false
        }
        if food == ahead { return true }
        if let bonus = bonusFood, bonus.contains(ahead) { return true }
        return false
    }

    /// Updates the speed level, clamped to `1...9`.
    public func setLevel(_ newLevel: Int) {
        level = min(max(newLevel, 1), 9)
    }

    /// Switches the active maze and regenerates its wall coordinates.
    public func setMaze(_ newMaze: MazeType) {
        maze = newMaze
        walls = MazeGenerator.walls(for: newMaze, width: config.width, height: config.height)
        if phase == .title {
            let initial = MazeGenerator.initialSnake(for: newMaze, width: config.width, height: config.height)
            snake = initial.segments
            direction = initial.direction
        }
    }

    /// Clears all stored per-maze high scores.
    public func resetHighScores() {
        highScores = [:]
        isNewHighScore = false
    }

    /// Resets the board, spawns initial food, and transitions into ``GamePhase/playing``.
    ///
    /// - Parameters:
    ///   - maze: Optional maze override for the new run.
    ///   - level: Optional speed level override (`1...9`).
    /// - Returns: ``GameEvent/started``.
    @discardableResult
    public func startNewGame(maze: MazeType? = nil, level: Int? = nil) -> GameEvent {
        if let maze { self.maze = maze }
        if let level { self.level = min(max(level, 1), 9) }

        walls = MazeGenerator.walls(for: self.maze, width: config.width, height: config.height)
        let initial = MazeGenerator.initialSnake(for: self.maze, width: config.width, height: config.height)
        snake = initial.segments
        direction = initial.direction
        directionQueue.removeAll()
        bellyPoints.removeAll()
        pendingGrowth = 0
        score = 0
        foodsEaten = 0
        bonusFood = nil
        isNewHighScore = false
        phase = .playing

        spawnFood()
        return .started
    }

    /// Toggles between ``GamePhase/playing`` and ``GamePhase/paused``.
    public func togglePause() {
        switch phase {
        case .playing:
            phase = .paused
        case .paused:
            phase = .playing
        case .title, .gameOver:
            break
        }
    }

    /// Abandons the current run and returns to the animated ``GamePhase/title`` screen.
    public func returnToTitle() {
        phase = .title
        directionQueue.removeAll()
        bonusFood = nil
        food = nil
        let initial = MazeGenerator.initialSnake(for: maze, width: config.width, height: config.height)
        snake = initial.segments
        direction = initial.direction
    }

    /// Advances the wrapping UI animation counter used by ``LCDFramebuffer``.
    public func advanceAnimationStep() {
        animationStep &+= 1
    }

    /// Enqueues a directional turn into the 2-deep input buffer.
    ///
    /// Each candidate turn is validated against the most recently queued direction (or the current
    /// heading if the queue is empty) so duplicate inputs and illegal 180-degree reversals are ignored.
    public func enqueueDirection(_ newDirection: Direction) {
        guard phase == .playing else { return }
        let referenceDirection = directionQueue.last ?? direction
        guard newDirection != referenceDirection, newDirection != referenceDirection.opposite else {
            return
        }
        if directionQueue.count < 2 {
            directionQueue.append(newDirection)
        } else {
            // Allow the player to refine the second queued turn before the tick fires.
            let first = directionQueue[0]
            if newDirection != first && newDirection != first.opposite {
                directionQueue[1] = newDirection
            }
        }
    }

    /// Advances the simulation by one discrete game tick.
    ///
    /// Touching any outer boundary wall, interior maze wall, or snake body segment immediately
    /// ends the game and emits ``GameEvent/died(isNewHighScore:)``.
    ///
    /// - Returns: All ``GameEvent`` values produced during this tick.
    @discardableResult
    public func step() -> [GameEvent] {
        guard phase == .playing else { return [] }
        var events: [GameEvent] = []

        // Pop the next buffered turn, or continue straight if no turn is queued.
        let candidateDirection = directionQueue.isEmpty ? direction : directionQueue.removeFirst()

        guard let head = snake.first else { return [] }
        let wrap = !maze.hasSolidBoundary

        let nextHeadOpt = head.moved(candidateDirection, width: config.width, height: config.height, wrap: wrap)

        // Detect collision with outer border, maze walls, or the snake's own body.
        let willCollide: Bool
        if let nextHead = nextHeadOpt {
            let hitsWall = walls.contains(nextHead)
            // The tail cell will vacate on this tick unless the snake is growing,
            // so chasing your own tail tip is legal when not growing.
            let bodyToCheck: ArraySlice<GridPoint>
            if pendingGrowth > 0 {
                bodyToCheck = snake[...]
            } else {
                bodyToCheck = snake.dropLast()
            }
            let hitsSelf = bodyToCheck.contains(nextHead)
            willCollide = hitsWall || hitsSelf
        } else {
            // Stepped outside the solid outer boundary.
            willCollide = true
        }

        if willCollide {
            phase = .gameOver
            let newRecord = updateHighScoreIfNeeded()
            events.append(.died(isNewHighScore: newRecord))
            return events
        }

        // Commit the safe move.
        direction = candidateDirection
        guard let nextHead = nextHeadOpt else { return events }
        snake.insert(nextHead, at: 0)

        // Check regular food consumption.
        var ateRegularFood = false
        if food == nextHead {
            ateRegularFood = true
            pendingGrowth += 1
            foodsEaten += 1
            let points = level
            score += points
            bellyPoints.insert(nextHead)
            events.append(.ateFood(points: points))
            food = nil
        }

        // Check timed bonus critter consumption (either cell counts).
        if let bonus = bonusFood, bonus.contains(nextHead) {
            let bonusPoints = Self.bonusPoints(level: level, ticksRemaining: bonus.ticksRemaining)
            score += bonusPoints
            bellyPoints.insert(nextHead)
            bonusFood = nil
            events.append(.ateBonus(points: bonusPoints))
        }

        // Advance the tail unless growth retains it for this tick.
        if pendingGrowth > 0 {
            pendingGrowth -= 1
        } else if let removedTail = snake.popLast() {
            bellyPoints.remove(removedTail)
        }

        // Keep belly markers strictly bounded to cells currently occupied by the snake.
        let snakeSet = Set(snake)
        bellyPoints.formIntersection(snakeSet)

        // Decrement active bonus critter lifetime.
        if var activeBonus = bonusFood {
            activeBonus.ticksRemaining -= 1
            if activeBonus.ticksRemaining <= 0 {
                bonusFood = nil
                events.append(.bonusExpired)
            } else {
                bonusFood = activeBonus
            }
        }

        // Spawn replacement food (and a bonus critter on every 5th pellet).
        if ateRegularFood {
            if !spawnFood() {
                // No empty cells remain on the board — player achieved a perfect win!
                phase = .gameOver
                let newRecord = updateHighScoreIfNeeded()
                events.append(.won(isNewHighScore: newRecord))
                return events
            }
            if foodsEaten % 5 == 0 && bonusFood == nil {
                if spawnBonusFood() {
                    events.append(.spawnedBonus)
                }
            }
        }

        if events.isEmpty {
            events.append(.moved)
        }

        return events
    }

    /// Computes bonus points awarded for eating a critter, scaling with both speed `level`
    /// and how quickly the player reached it (`ticksRemaining`).
    public static func bonusPoints(level: Int, ticksRemaining: Int) -> Int {
        let base = max(level, 1)
        let remaining = max(ticksRemaining, 1)
        return base * 2 + remaining * max(1, (base + 1) / 2)
    }

    /// Testing helper: places regular food at an exact coordinate.
    public func setFoodForTesting(_ point: GridPoint?) {
        food = point
    }

    /// Testing helper: places a bonus critter at an exact coordinate.
    public func setBonusFoodForTesting(_ bonus: BonusFood?) {
        bonusFood = bonus
    }

    /// Updates the high-score dictionary if the current score exceeds the saved best for ``maze``.
    @discardableResult
    private func updateHighScoreIfNeeded() -> Bool {
        let previous = highScores[maze] ?? 0
        if score > previous && score > 0 {
            highScores[maze] = score
            isNewHighScore = true
            return true
        }
        isNewHighScore = false
        return false
    }

    /// Spawns regular food uniformly at random on any unoccupied cell.
    ///
    /// - Returns: `false` when the board has zero free cells left.
    @discardableResult
    private func spawnFood() -> Bool {
        var occupied = walls
        for seg in snake { occupied.insert(seg) }
        if let bonus = bonusFood {
            for cell in bonus.cells { occupied.insert(cell) }
        }

        var available: [GridPoint] = []
        available.reserveCapacity(config.width * config.height - occupied.count)
        for y in 0..<config.height {
            for x in 0..<config.width {
                let pt = GridPoint(x: x, y: y)
                if !occupied.contains(pt) {
                    available.append(pt)
                }
            }
        }

        guard !available.isEmpty else {
            food = nil
            return false
        }

        let idx = Int.random(in: 0..<available.count, using: &rng)
        food = available[idx]
        return true
    }

    /// Spawns a 2-cell wide timed bonus critter on a random pair of horizontally adjacent free cells.
    ///
    /// - Returns: `true` if a valid 2-cell placement existed and the critter was spawned.
    @discardableResult
    private func spawnBonusFood() -> Bool {
        var occupied = walls
        for seg in snake { occupied.insert(seg) }
        if let food { occupied.insert(food) }

        var candidates: [GridPoint] = []
        for y in 0..<config.height {
            for x in 0..<(config.width - 1) {
                let left = GridPoint(x: x, y: y)
                let right = GridPoint(x: x + 1, y: y)
                if !occupied.contains(left) && !occupied.contains(right) {
                    candidates.append(left)
                }
            }
        }

        guard !candidates.isEmpty else { return false }
        let origin = candidates[Int.random(in: 0..<candidates.count, using: &rng)]
        let kind = BonusCritterKind.allCases[nextCritterIndex % BonusCritterKind.allCases.count]
        nextCritterIndex += 1
        let maxTicks = 22
        bonusFood = BonusFood(origin: origin, kind: kind, ticksRemaining: maxTicks, maxTicks: maxTicks)
        return true
    }
}

import Foundation
import Testing
@testable import SnakeCore

/// Deterministic linear congruential generator used so food and bonus critter spawns
/// are 100% reproducible across test runs.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64 = 42) {
        self.state = seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

@Suite("Nokia Snake Core Tests")
struct SnakeCoreTests {
    @Test("All mazes keep initial snake spawn completely clear of walls")
    func allMazesHaveClearSpawn() {
        let config = GameConfig.classic
        for maze in MazeType.allCases {
            let walls = MazeGenerator.walls(for: maze, width: config.width, height: config.height)
            let initial = MazeGenerator.initialSnake(for: maze, width: config.width, height: config.height)
            for seg in initial.segments {
                #expect(!walls.contains(seg), "Maze \(maze.rawValue) collided with spawn segment \(seg)")
            }
            let head = initial.segments[0]
            let ahead1 = GridPoint(x: head.x + 1, y: head.y)
            let ahead2 = GridPoint(x: head.x + 2, y: head.y)
            #expect(!walls.contains(ahead1), "Maze \(maze.rawValue) blocked 1 cell ahead of spawn")
            #expect(!walls.contains(ahead2), "Maze \(maze.rawValue) blocked 2 cells ahead of spawn")
        }
    }

    @Test("Touching the outer boundary wall is an immediate lose condition in No Maze mode")
    func outerWallCollisionLosesImmediately() {
        let engine = SnakeEngine(config: .classic, maze: .noMaze, level: 5, rng: SeededRNG(seed: 1))
        engine.startNewGame()
        engine.setFoodForTesting(GridPoint(x: 0, y: 0))

        let startHead = engine.snake[0]
        let stepsToEdge = engine.config.width - 1 - startHead.x
        for _ in 0..<stepsToEdge {
            engine.step()
        }
        #expect(engine.snake[0].x == engine.config.width - 1)
        #expect(engine.phase == .playing)

        // Next step touches the outer wall -> immediate Game Over
        let events = engine.step()
        #expect(events == [.died(isNewHighScore: false)])
        #expect(engine.phase == .gameOver)
    }

    @Test("Two-deep input buffer prevents 180-degree reversal and executes rapid U-turns cleanly")
    func inputBufferRapidUTurn() {
        let engine = SnakeEngine(config: .classic, maze: .noMaze, level: 5, rng: SeededRNG(seed: 2))
        engine.startNewGame()
        engine.setFoodForTesting(GridPoint(x: 0, y: 0))

        engine.enqueueDirection(.left)
        let before = engine.snake[0]
        engine.step()
        #expect(engine.direction == .right)
        #expect(engine.snake[0] == GridPoint(x: before.x + 1, y: before.y))

        engine.enqueueDirection(.up)
        engine.enqueueDirection(.left)

        let p0 = engine.snake[0]
        engine.step()
        #expect(engine.direction == .up)
        #expect(engine.snake[0] == GridPoint(x: p0.x, y: p0.y - 1))

        engine.step()
        #expect(engine.direction == .left)
        #expect(engine.snake[0] == GridPoint(x: p0.x - 1, y: p0.y - 1))
    }

    @Test("Eating food grows snake, awards level points, creates belly bulge, and spawns bonus on 5th food")
    func foodGrowthAndBonusSpawn() {
        let engine = SnakeEngine(config: .classic, maze: .noMaze, level: 6, rng: SeededRNG(seed: 7))
        engine.startNewGame()
        let initialLength = engine.snake.count

        for i in 1...5 {
            let head = engine.snake[0]
            let foodSpot = GridPoint(x: (head.x + 1) % engine.config.width, y: head.y)
            engine.setFoodForTesting(foodSpot)
            #expect(engine.isMouthOpen == true)

            let events = engine.step()
            #expect(events.contains(.ateFood(points: 6)))
            #expect(engine.score == i * 6)
            #expect(engine.snake.count == initialLength + i)
            #expect(engine.bellyPoints.contains(foodSpot))

            if i == 5 {
                #expect(events.contains(.spawnedBonus))
                #expect(engine.bonusFood != nil)
            }
        }
    }

    @Test("Eating bonus critter awards bonus points and clears bonus")
    func eatBonusCritter() {
        let engine = SnakeEngine(config: .classic, maze: .noMaze, level: 5, rng: SeededRNG(seed: 9))
        engine.startNewGame()
        engine.setFoodForTesting(GridPoint(x: 0, y: 0))

        let head = engine.snake[0]
        let critterOrigin = GridPoint(x: head.x + 1, y: head.y)
        engine.setBonusFoodForTesting(BonusFood(origin: critterOrigin, kind: .mouse, ticksRemaining: 18, maxTicks: 22))
        #expect(engine.isMouthOpen == true)

        let events = engine.step()
        let expectedPoints = SnakeEngine.bonusPoints(level: 5, ticksRemaining: 18)
        #expect(events.contains(.ateBonus(points: expectedPoints)))
        #expect(engine.score == expectedPoints)
        #expect(engine.bonusFood == nil)
    }

    @Test("Touching a maze wall triggers immediate Game Over")
    func mazeWallCollisionLosesImmediately() {
        let engine = SnakeEngine(config: .classic, maze: .box, level: 5, rng: SeededRNG(seed: 11))
        engine.startNewGame()
        engine.setFoodForTesting(GridPoint(x: 2, y: 2))

        // Drive snake right until head is adjacent to right wall (wall is at x = width - 1)
        while engine.snake[0].x < engine.config.width - 2 {
            engine.step()
        }
        #expect(engine.phase == .playing)

        // Next tick touches the wall -> immediate Game Over!
        let events = engine.step()
        #expect(events == [.died(isNewHighScore: false)])
        #expect(engine.phase == .gameOver)
    }

    @Test("LCDFramebuffer renders non-empty pixels for all game phases")
    func framebufferRendersAllPhases() {
        let engine = SnakeEngine(config: .classic, maze: .mill, level: 4, rng: SeededRNG(seed: 3))

        let titleFB = LCDFramebuffer.render(engine: engine, soundEnabled: true)
        #expect(titleFB.pixels.count == LCDFramebuffer.width * LCDFramebuffer.height)
        #expect(titleFB.pixels.contains(true))

        engine.startNewGame()
        let playFB = LCDFramebuffer.render(engine: engine, soundEnabled: true)
        #expect(playFB.pixels.contains(true))
        #expect(playFB != titleFB)

        engine.togglePause()
        let pauseFB = LCDFramebuffer.render(engine: engine, soundEnabled: true)
        #expect(pauseFB != playFB)
    }
}

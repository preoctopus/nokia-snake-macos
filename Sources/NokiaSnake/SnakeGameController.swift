import Foundation
import Observation
import SnakeCore

/// Selectable monochrome LCD backlight and reflective glass color schemes.
enum BacklightStyle: String, CaseIterable, Identifiable {
    case nokiaGreen = "nokia_green"
    case classicOlive = "classic_olive"
    case iceBlue = "ice_blue"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .nokiaGreen: return "3310 Green Backlight"
        case .classicOlive: return "Unlit Olive LCD"
        case .iceBlue: return "Ice Blue Backlight"
        }
    }
}

/// Top-level window chrome presentation mode.
enum DisplayMode: String, CaseIterable, Identifiable {
    /// Full Nokia 3310 handset chassis with interactive tactile keypad.
    case handset = "handset"
    /// Minimal desktop window containing only the enlarged LCD and native macOS controls.
    case compact = "compact"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .handset: return "Nokia 3310 Handset"
        case .compact: return "Compact LCD Screen"
        }
    }
}

/// Logical hardware keys on the Nokia 3310 handset, used for mouse clicks and visual press feedback.
enum NokiaKey: Hashable {
    case navi
    case clear
    case navUp
    case navDown
    case digit(String) // "1"..."9", "*", "0", "#"
}

/// Main-actor observable coordinator bridging ``SnakeEngine``, ``NokiaAudioEngine``,
/// `UserDefaults` persistence, discrete game timers, and SwiftUI views.
@MainActor
@Observable
final class SnakeGameController {
    // MARK: - UserDefaults Keys

    private static let highScoresKey = "NokiaSnake.highScores.v1"
    private static let levelKey = "NokiaSnake.level.v1"
    private static let mazeKey = "NokiaSnake.maze.v1"
    private static let soundKey = "NokiaSnake.soundEnabled.v1"
    private static let backlightKey = "NokiaSnake.backlight.v1"
    private static let displayModeKey = "NokiaSnake.displayMode.v1"

    /// Pure simulation engine instance.
    let engine: SnakeEngine
    private let audio = NokiaAudioEngine()
    private let defaults = UserDefaults.standard

    // MARK: - Observable UI State

    /// Latest rasterized `96 × 64` monochrome LCD pixel grid rendered by ``LCDDisplayView``.
    var framebuffer: LCDFramebuffer
    var phase: GamePhase
    var score: Int
    var highScore: Int
    var level: Int
    var maze: MazeType

    /// Persisted mute toggle synchronized with ``NokiaAudioEngine`` and the LCD HUD speaker icon.
    var soundEnabled: Bool {
        didSet {
            audio.isEnabled = soundEnabled
            defaults.set(soundEnabled, forKey: Self.soundKey)
            refreshFramebuffer()
        }
    }

    /// Persisted LCD backlight color scheme.
    var backlight: BacklightStyle {
        didSet {
            defaults.set(backlight.rawValue, forKey: Self.backlightKey)
        }
    }

    /// Persisted window layout mode (Handset vs. Compact LCD).
    var displayMode: DisplayMode {
        didSet {
            defaults.set(displayMode.rawValue, forKey: Self.displayModeKey)
        }
    }

    /// Temporarily highlighted handset button so keyboard presses animate the on-screen keypad.
    var pressedKey: NokiaKey?

    private var gameTimer: Timer?
    private var animationTimer: Timer?
    private var keyHighlightWorkItem: DispatchWorkItem?

    /// Restores persisted user preferences and high scores, then starts the title animation timer.
    init() {
        let savedScores = Self.loadHighScores(from: UserDefaults.standard)
        let savedLevel = UserDefaults.standard.object(forKey: Self.levelKey) as? Int ?? 5
        let savedMaze = (UserDefaults.standard.string(forKey: Self.mazeKey)).flatMap(MazeType.init(rawValue:)) ?? .noMaze
        let savedSound = UserDefaults.standard.object(forKey: Self.soundKey) as? Bool ?? true
        let savedBacklight = (UserDefaults.standard.string(forKey: Self.backlightKey)).flatMap(BacklightStyle.init(rawValue:)) ?? .nokiaGreen
        let savedDisplay = (UserDefaults.standard.string(forKey: Self.displayModeKey)).flatMap(DisplayMode.init(rawValue:)) ?? .handset

        let engine = SnakeEngine(
            config: .classic,
            maze: savedMaze,
            level: savedLevel,
            highScores: savedScores
        )
        self.engine = engine
        self.phase = engine.phase
        self.score = engine.score
        self.highScore = engine.currentHighScore
        self.level = engine.level
        self.maze = engine.maze
        self.soundEnabled = savedSound
        self.backlight = savedBacklight
        self.displayMode = savedDisplay
        self.framebuffer = LCDFramebuffer.render(engine: engine, soundEnabled: savedSound)

        self.audio.isEnabled = savedSound
        startAnimationTimer()
    }

    // MARK: - Player Actions

    /// Starts a fresh run with the currently selected maze and speed level.
    func startNewGame() {
        flashKey(.navi)
        engine.startNewGame(maze: maze, level: level)
        syncStateFromEngine()
        audio.playStart()
        restartGameTimer()
    }

    /// Context-sensitive primary button (`Space`, `Return`, `5`, or Navi bar):
    /// starts/restarts from Title or Game Over, and pauses/resumes during play.
    func primaryAction() {
        flashKey(.navi)
        switch engine.phase {
        case .title, .gameOver:
            startNewGame()
        case .playing, .paused:
            togglePause()
        }
    }

    /// Toggles pause state while preserving the current board and starting/stopping the tick timer.
    func togglePause() {
        guard engine.phase == .playing || engine.phase == .paused else { return }
        engine.togglePause()
        syncStateFromEngine()
        audio.playKeyClick()
        if engine.phase == .playing {
            restartGameTimer()
        } else {
            stopGameTimer()
        }
    }

    /// Stops gameplay and returns to the animated title screen.
    func returnToTitle() {
        flashKey(.clear)
        stopGameTimer()
        engine.returnToTitle()
        syncStateFromEngine()
        audio.playKeyClick()
    }

    /// Handles directional steering input from keyboard arrows, WASD, or Nokia `2/4/6/8` keys.
    ///
    /// On the title screen, Left/Right cycles mazes and Up/Down adjusts speed level.
    /// During pause, pressing a direction immediately resumes and queues that turn.
    func steer(_ direction: Direction, sourceKey: NokiaKey? = nil) {
        if let sourceKey {
            flashKey(sourceKey)
        } else {
            switch direction {
            case .up: flashKey(.digit("2"))
            case .left: flashKey(.digit("4"))
            case .right: flashKey(.digit("6"))
            case .down: flashKey(.digit("8"))
            }
        }

        switch engine.phase {
        case .title:
            switch direction {
            case .left:
                stepMaze(by: -1)
            case .right:
                stepMaze(by: 1)
            case .up:
                setLevel(level + 1)
            case .down:
                setLevel(level - 1)
            }
        case .playing:
            engine.enqueueDirection(direction)
        case .paused:
            engine.togglePause()
            engine.enqueueDirection(direction)
            syncStateFromEngine()
            restartGameTimer()
        case .gameOver:
            break
        }
    }

    /// Changes speed level (`1...9`), persists it, and adjusts the live tick timer if playing.
    func setLevel(_ newLevel: Int) {
        let clamped = min(max(newLevel, 1), 9)
        guard clamped != level else { return }
        engine.setLevel(clamped)
        level = engine.level
        defaults.set(level, forKey: Self.levelKey)
        audio.playKeyClick()
        refreshFramebuffer()
        if engine.phase == .playing {
            restartGameTimer()
        }
    }

    /// Selects a maze layout, persists it, and restarts immediately if a game is already active.
    func setMaze(_ newMaze: MazeType) {
        guard newMaze != maze else { return }
        maze = newMaze
        engine.setMaze(newMaze)
        defaults.set(newMaze.rawValue, forKey: Self.mazeKey)
        audio.playKeyClick()
        if engine.phase == .playing || engine.phase == .paused {
            startNewGame()
        } else {
            syncStateFromEngine()
        }
    }

    /// Steps through ``MazeType/allCases`` by `delta` with wrap-around.
    func stepMaze(by delta: Int) {
        let all = MazeType.allCases
        guard let idx = all.firstIndex(of: maze) else { return }
        let nextIdx = ((idx + delta) % all.count + all.count) % all.count
        setMaze(all[nextIdx])
    }

    /// Advances to the next maze layout (bound to `*`).
    func cycleMaze() {
        flashKey(.digit("*"))
        stepMaze(by: 1)
    }

    /// Toggles piezo sound effects on or off (bound to `#` / `⌘M`).
    func toggleSound() {
        flashKey(.digit("#"))
        soundEnabled.toggle()
        if soundEnabled {
            audio.playKeyClick()
        }
    }

    /// Cycles through the three LCD backlight color schemes (bound to `0` / `⌘B`).
    func cycleBacklight() {
        flashKey(.digit("0"))
        let all = BacklightStyle.allCases
        if let idx = all.firstIndex(of: backlight) {
            backlight = all[(idx + 1) % all.count]
        }
        audio.playKeyClick()
    }

    /// Clears all persisted per-maze high scores.
    func resetHighScores() {
        engine.resetHighScores()
        saveHighScores()
        syncStateFromEngine()
        audio.playKeyClick()
    }

    /// Dispatches clicks on the interactive Nokia 3310 handset buttons.
    func handleKeypadPress(_ key: NokiaKey) {
        flashKey(key)
        switch key {
        case .navi:
            primaryAction()
        case .clear:
            if engine.phase == .title {
                audio.playKeyClick()
            } else {
                returnToTitle()
            }
        case .navUp:
            if engine.phase == .playing {
                steer(.up, sourceKey: .navUp)
            } else {
                setLevel(level + 1)
            }
        case .navDown:
            if engine.phase == .playing {
                steer(.down, sourceKey: .navDown)
            } else {
                setLevel(level - 1)
            }
        case .digit("2"):
            steer(.up, sourceKey: .digit("2"))
        case .digit("4"):
            steer(.left, sourceKey: .digit("4"))
        case .digit("6"):
            steer(.right, sourceKey: .digit("6"))
        case .digit("8"):
            steer(.down, sourceKey: .digit("8"))
        case .digit("5"):
            primaryAction()
        case .digit("*"):
            cycleMaze()
        case .digit("0"):
            cycleBacklight()
        case .digit("#"):
            toggleSound()
        case .digit("1"):
            setLevel(level - 1)
        case .digit("3"):
            setLevel(level + 1)
        default:
            audio.playKeyClick()
        }
    }

    // MARK: - Timers & Simulation Tick

    /// Recreates the repeating simulation timer at the current level's tick interval.
    ///
    /// Added to `.common` run-loop modes so menu tracking doesn't stall gameplay unexpectedly.
    private func restartGameTimer() {
        stopGameTimer()
        let interval = engine.tickInterval
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickGame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        gameTimer = timer
    }

    private func stopGameTimer() {
        gameTimer?.invalidate()
        gameTimer = nil
    }

    /// Starts the 300 ms animation clock driving the title-screen snake crawl and game-over blink.
    private func startAnimationTimer() {
        animationTimer?.invalidate()
        let timer = Timer(timeInterval: 0.30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickAnimation()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    private func tickAnimation() {
        if engine.phase == .title || engine.phase == .gameOver {
            engine.advanceAnimationStep()
            refreshFramebuffer()
        }
    }

    /// Advances the engine by one tick, updates the LCD framebuffer, and triggers piezo sound effects.
    private func tickGame() {
        guard engine.phase == .playing else {
            stopGameTimer()
            return
        }

        let events = engine.step()
        syncStateFromEngine()

        for event in events {
            switch event {
            case .ateFood:
                audio.playEat()
            case .spawnedBonus:
                audio.playBonusSpawn()
            case .ateBonus:
                audio.playEatBonus()
            case .died(let isNewHighScore), .won(let isNewHighScore):
                stopGameTimer()
                if isNewHighScore {
                    saveHighScores()
                    audio.playNewHighScore()
                } else {
                    audio.playGameOver()
                }
            case .started, .moved, .bonusExpired:
                break
            }
        }
    }

    /// Copies core engine state into observable properties and re-renders the LCD framebuffer.
    private func syncStateFromEngine() {
        phase = engine.phase
        score = engine.score
        highScore = engine.currentHighScore
        level = engine.level
        maze = engine.maze
        refreshFramebuffer()
    }

    private func refreshFramebuffer() {
        framebuffer = LCDFramebuffer.render(engine: engine, soundEnabled: soundEnabled)
    }

    /// Briefly depresses a virtual handset key for 110 ms to provide crisp visual feedback.
    private func flashKey(_ key: NokiaKey) {
        pressedKey = key
        keyHighlightWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                if self?.pressedKey == key {
                    self?.pressedKey = nil
                }
            }
        }
        keyHighlightWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11, execute: item)
    }

    // MARK: - Persistence

    /// Encodes the `[MazeType: Int]` high-score table as a string-keyed dictionary in `UserDefaults`.
    private func saveHighScores() {
        var encoded: [String: Int] = [:]
        for (maze, value) in engine.highScores {
            encoded[maze.rawValue] = value
        }
        defaults.set(encoded, forKey: Self.highScoresKey)
    }

    /// Loads saved per-maze high scores from `UserDefaults`, ignoring unknown maze keys.
    private static func loadHighScores(from defaults: UserDefaults) -> [MazeType: Int] {
        guard let raw = defaults.dictionary(forKey: Self.highScoresKey) as? [String: Int] else {
            return [:]
        }
        var result: [MazeType: Int] = [:]
        for (key, value) in raw {
            if let maze = MazeType(rawValue: key) {
                result[maze] = value
            }
        }
        return result
    }
}

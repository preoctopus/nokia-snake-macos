import AppKit
import SnakeCore
import SwiftUI

/// Native macOS application entry point configuring the single game window and menu bar commands.
@main
struct NokiaSnakeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var controller = SnakeGameController()

    var body: some Scene {
        Window("Nokia Snake", id: "main") {
            MainContentView(controller: controller)
                .background(KeyboardMonitorInstaller(controller: controller))
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Game") {
                    controller.startNewGame()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button(controller.phase == .paused ? "Resume Game" : "Pause Game") {
                    controller.togglePause()
                }
                .keyboardShortcut("p", modifiers: .command)
                .disabled(controller.phase != .playing && controller.phase != .paused)

                Button("Return to Title") {
                    controller.returnToTitle()
                }
                .keyboardShortcut(.escape, modifiers: [])

                Divider()

                Menu("Speed Level") {
                    ForEach(1...9, id: \.self) { lvl in
                        Button {
                            controller.setLevel(lvl)
                        } label: {
                            if controller.level == lvl {
                                Text("✓ Level \(lvl)")
                            } else {
                                Text("Level \(lvl)")
                            }
                        }
                    }
                }

                Menu("Maze") {
                    ForEach(MazeType.allCases) { maze in
                        Button {
                            controller.setMaze(maze)
                        } label: {
                            if controller.maze == maze {
                                Text("✓ \(maze.displayName)")
                            } else {
                                Text(maze.displayName)
                            }
                        }
                    }
                }

                Divider()

                Button("Reset High Scores") {
                    controller.resetHighScores()
                }
            }

            CommandMenu("Display") {
                Button(controller.displayMode == .handset ? "✓ Nokia 3310 Handset" : "Nokia 3310 Handset") {
                    controller.displayMode = .handset
                }
                .keyboardShortcut("1", modifiers: .command)

                Button(controller.displayMode == .compact ? "✓ Compact LCD Screen" : "Compact LCD Screen") {
                    controller.displayMode = .compact
                }
                .keyboardShortcut("2", modifiers: .command)

                Divider()

                Menu("LCD Backlight") {
                    ForEach(BacklightStyle.allCases) { style in
                        Button {
                            controller.backlight = style
                        } label: {
                            if controller.backlight == style {
                                Text("✓ \(style.displayName)")
                            } else {
                                Text(style.displayName)
                            }
                        }
                    }
                }

                Button("Cycle Backlight") {
                    controller.cycleBacklight()
                }
                .keyboardShortcut("b", modifiers: .command)

                Divider()

                Button(controller.soundEnabled ? "Mute Piezo Sound" : "Enable Piezo Sound") {
                    controller.toggleSound()
                }
                .keyboardShortcut("m", modifiers: .command)
            }
        }
    }
}

/// Ensures the app activates as a foreground macOS GUI application (including when launched from CLI)
/// and quits cleanly when its window closes.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

/// Installs an AppKit local keyDown monitor so Arrow keys, WASD, Nokia 2/4/6/8 keypad keys,
/// Space, Return, and Escape respond with zero latency and no macOS alert beep.
private struct KeyboardMonitorInstaller: NSViewRepresentable {
    let controller: SnakeGameController

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.installIfNeeded()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.controller = controller
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.tearDown()
    }

    @MainActor
    final class Coordinator {
        var controller: SnakeGameController
        private var monitor: Any?

        init(controller: SnakeGameController) {
            self.controller = controller
        }

        func tearDown() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        func installIfNeeded() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                // Let Command/Control menu shortcuts pass through to AppKit menu bar
                let mods = event.modifierFlags.intersection([.command, .control, .option])
                if !mods.isEmpty {
                    return event
                }
                return self.handleKeyEvent(event) ? nil : event
            }
        }

        /// Translates raw macOS `keyCode` and character events into game actions.
        ///
        /// Returns `true` when the key was consumed (suppressing the default macOS system alert beep).
        private func handleKeyEvent(_ event: NSEvent) -> Bool {
            // Arrow keys & special keyCodes
            switch event.keyCode {
            case 126: // Up arrow
                controller.steer(.up)
                return true
            case 125: // Down arrow
                controller.steer(.down)
                return true
            case 123: // Left arrow
                controller.steer(.left)
                return true
            case 124: // Right arrow
                controller.steer(.right)
                return true
            case 49: // Space
                controller.primaryAction()
                return true
            case 36, 76: // Return / Enter
                controller.primaryAction()
                return true
            case 53: // Escape
                if controller.phase == .playing {
                    controller.togglePause()
                } else if controller.phase == .paused || controller.phase == .gameOver {
                    controller.returnToTitle()
                }
                return true
            default:
                break
            }

            guard let chars = event.charactersIgnoringModifiers?.lowercased() else {
                return false
            }

            switch chars {
            case "w", "2":
                controller.steer(.up, sourceKey: .digit("2"))
                return true
            case "s", "8":
                controller.steer(.down, sourceKey: .digit("8"))
                return true
            case "a", "4":
                controller.steer(.left, sourceKey: .digit("4"))
                return true
            case "d", "6":
                controller.steer(.right, sourceKey: .digit("6"))
                return true
            case "5", "p":
                controller.primaryAction()
                return true
            case "r":
                controller.startNewGame()
                return true
            case "m", "#":
                controller.toggleSound()
                return true
            case "b", "0":
                controller.cycleBacklight()
                return true
            case "*":
                controller.cycleMaze()
                return true
            case "-", "_", "1":
                controller.setLevel(controller.level - 1)
                return true
            case "=", "+", "3":
                controller.setLevel(controller.level + 1)
                return true
            default:
                return false
            }
        }
    }
}

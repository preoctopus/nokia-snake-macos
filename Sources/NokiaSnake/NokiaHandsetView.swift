import SnakeCore
import SwiftUI

/// Root content view switching between the full Nokia 3310 handset chassis and compact LCD mode.
struct MainContentView: View {
    @Bindable var controller: SnakeGameController

    var body: some View {
        Group {
            switch controller.displayMode {
            case .handset:
                NokiaHandsetView(controller: controller)
            case .compact:
                CompactLCDWindowView(controller: controller)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - Full Iconic Nokia 3310 Handset Mode

/// Tactile Nokia 3310 shell featuring the recessed monochrome LCD, Navi/C/rocker cluster,
/// and clickable 3×4 numeric keypad that visually depresses on both mouse and keyboard input.
struct NokiaHandsetView: View {
    @Bindable var controller: SnakeGameController

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // Outer iconic Nokia 3310 navy-slate rounded shell
                RoundedRectangle(cornerRadius: 46, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.22, green: 0.26, blue: 0.36),
                                Color(red: 0.14, green: 0.17, blue: 0.25),
                                Color(red: 0.10, green: 0.12, blue: 0.19)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 46, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.24), Color.black.opacity(0.55)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    )
                    .shadow(color: Color.black.opacity(0.42), radius: 18, x: 0, y: 10)

                VStack(spacing: 12) {
                    // Earpiece speaker dots
                    HStack(spacing: 6) {
                        ForEach(0..<5, id: \.self) { _ in
                            Circle()
                                .fill(Color.black.opacity(0.65))
                                .frame(width: 5, height: 5)
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                                )
                        }
                    }
                    .padding(.top, 18)

                    // Iconic silver-grey curved inner screen bezel
                    VStack(spacing: 8) {
                        // NOKIA retro badge
                        Text("NOKIA")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .tracking(3.5)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(white: 0.94), Color(white: 0.72)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .padding(.horizontal, 12)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color(red: 0.14, green: 0.17, blue: 0.24))
                            )

                        // Recessed LCD Screen
                        LCDDisplayView(
                            framebuffer: controller.framebuffer,
                            backlight: controller.backlight
                        )
                        .frame(width: 288, height: 192)
                        .padding(6)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(red: 0.11, green: 0.13, blue: 0.18))
                        )
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.80, green: 0.83, blue: 0.87),
                                        Color(red: 0.66, green: 0.70, blue: 0.76)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.45), lineWidth: 1)
                            )
                    )

                    // Navigation Cluster: [C]  [=== NAVI ===]  [▲/▼]
                    HStack(spacing: 14) {
                        HandsetActionButton(
                            label: "C",
                            subtitle: "MENU",
                            isPressed: controller.pressedKey == .clear,
                            width: 58,
                            height: 34
                        ) {
                            controller.handleKeypadPress(.clear)
                        }

                        // Signature blue-accent Nokia Navi bar
                        Button {
                            controller.handleKeypadPress(.navi)
                        } label: {
                            VStack(spacing: 2) {
                                Capsule()
                                    .fill(Color(red: 0.20, green: 0.48, blue: 0.88))
                                    .frame(width: 44, height: 4)
                                Text(controller.phase == .playing ? "PAUSE" : "PLAY")
                                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color(red: 0.16, green: 0.20, blue: 0.28))
                            }
                            .frame(width: 112, height: 36)
                            .background(
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: controller.pressedKey == .navi
                                                ? [Color(white: 0.72), Color(white: 0.84)]
                                                : [Color(white: 0.96), Color(white: 0.78)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.black.opacity(0.35), lineWidth: 1)
                            )
                            .scaleEffect(controller.pressedKey == .navi ? 0.96 : 1.0)
                        }
                        .buttonStyle(.plain)

                        // Up / Down Rocker
                        HStack(spacing: 4) {
                            HandsetActionButton(
                                label: "▲",
                                subtitle: nil,
                                isPressed: controller.pressedKey == .navUp,
                                width: 32,
                                height: 34
                            ) {
                                controller.handleKeypadPress(.navUp)
                            }
                            HandsetActionButton(
                                label: "▼",
                                subtitle: nil,
                                isPressed: controller.pressedKey == .navDown,
                                width: 32,
                                height: 34
                            ) {
                                controller.handleKeypadPress(.navDown)
                            }
                        }
                    }
                    .padding(.top, 2)

                    // Classic 3x4 Nokia Numeric Keypad (2/4/6/8 steering + shortcuts)
                    VStack(spacing: 8) {
                        keypadRow([
                            ("1", "LVL-"),
                            ("2", "▲ UP"),
                            ("3", "LVL+")
                        ])
                        keypadRow([
                            ("4", "◄ L"),
                            ("5", "GO"),
                            ("6", "R ►")
                        ])
                        keypadRow([
                            ("7", "PQRS"),
                            ("8", "▼ DN"),
                            ("9", "WXYZ")
                        ])
                        keypadRow([
                            ("*", "MAZE"),
                            ("0", "LIGHT"),
                            ("#", "MUTE")
                        ])
                    }
                    .padding(.top, 4)

                    // Subtle bottom key hint strip
                    Text("ARROWS / WASD / 2·4·6·8  •  SPACE: START/PAUSE")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.45))
                        .padding(.top, 4)
                        .padding(.bottom, 16)
                }
                .padding(.horizontal, 22)
            }
            .frame(width: 376, height: 612)
            .padding(18)
        }
    }

    private func keypadRow(_ items: [(String, String)]) -> some View {
        HStack(spacing: 12) {
            ForEach(items, id: \.0) { digit, hint in
                let isDirKey = (digit == "2" || digit == "4" || digit == "6" || digit == "8")
                let key = NokiaKey.digit(digit)
                let isPressed = controller.pressedKey == key
                Button {
                    controller.handleKeypadPress(key)
                } label: {
                    HStack(spacing: 5) {
                        Text(digit)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(
                                isDirKey
                                    ? Color(red: 0.10, green: 0.25, blue: 0.55)
                                    : Color(red: 0.14, green: 0.18, blue: 0.26)
                            )
                        Text(hint)
                            .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(
                                isDirKey
                                    ? Color(red: 0.16, green: 0.36, blue: 0.72)
                                    : Color(red: 0.34, green: 0.38, blue: 0.45)
                            )
                    }
                    .frame(width: 92, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: isPressed
                                        ? [Color(white: 0.70), Color(white: 0.82)]
                                        : [Color(white: 0.94), Color(white: 0.80)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                isDirKey ? Color(red: 0.25, green: 0.45, blue: 0.82).opacity(0.45) : Color.black.opacity(0.28),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: Color.black.opacity(isPressed ? 0.08 : 0.25), radius: isPressed ? 1 : 2, x: 0, y: isPressed ? 0.5 : 2)
                    .scaleEffect(isPressed ? 0.96 : 1.0)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Reusable molded plastic action button used for the C and ▲/▼ handset navigation keys.
private struct HandsetActionButton: View {
    let label: String
    let subtitle: String?
    let isPressed: Bool
    let width: CGFloat
    let height: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(label)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.14, green: 0.18, blue: 0.26))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 7.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.36, green: 0.40, blue: 0.48))
                }
            }
            .frame(width: width, height: height)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isPressed
                                ? [Color(white: 0.70), Color(white: 0.82)]
                                : [Color(white: 0.93), Color(white: 0.78)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.black.opacity(0.32), lineWidth: 1)
            )
            .scaleEffect(isPressed ? 0.95 : 1.0)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Compact LCD Desktop Mode

/// Minimal desktop view showing an enlarged 5× scale monochrome LCD paired with native macOS controls.
struct CompactLCDWindowView: View {
    @Bindable var controller: SnakeGameController

    var body: some View {
        VStack(spacing: 14) {
            // Crisp recessed LCD screen scaled large for desktop play
            LCDDisplayView(
                framebuffer: controller.framebuffer,
                backlight: controller.backlight
            )
            .frame(width: 480, height: 320)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(red: 0.13, green: 0.15, blue: 0.19))
                    .shadow(color: Color.black.opacity(0.35), radius: 10, x: 0, y: 4)
            )

            // Native macOS control strip
            HStack(spacing: 12) {
                Button(controller.phase == .playing ? "Pause" : (controller.phase == .paused ? "Resume" : "Play")) {
                    controller.primaryAction()
                }
                .controlSize(.regular)

                Picker("Maze", selection: Binding(
                    get: { controller.maze },
                    set: { controller.setMaze($0) }
                )) {
                    ForEach(MazeType.allCases) { maze in
                        Text(maze.displayName).tag(maze)
                    }
                }
                .labelsHidden()
                .frame(width: 120)

                Stepper("Lvl \(controller.level)", value: Binding(
                    get: { controller.level },
                    set: { controller.setLevel($0) }
                ), in: 1...9)
                .monospacedDigit()

                Spacer()

                Button {
                    controller.cycleBacklight()
                } label: {
                    Image(systemName: "sun.max.fill")
                }
                .help("Cycle LCD Backlight (⌘B)")

                Button {
                    controller.toggleSound()
                } label: {
                    Image(systemName: controller.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                }
                .help("Toggle Sound (⌘M)")
            }
            .padding(.horizontal, 4)
        }
        .padding(18)
        .frame(width: 536)
    }
}

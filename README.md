# Nokia Snake for macOS

A native macOS (SwiftUI + AppKit + AVAudioEngine) recreation of classic **Nokia 3310 Snake II**, featuring an authentic dot-matrix monochrome LCD framebuffer, real-time piezo buzzer synthesis, classic mazes, and an interactive Nokia 3310 handset chassis.

## Features

- **Authentic 96×64 Monochrome Dot-Matrix LCD**: Crisp sub-pixel dot grid, reflective backing shadow, and 3 switchable LCD styles (*3310 Green Backlight*, *Unlit Olive LCD*, and *Ice Blue Backlight*).
- **True Snake II Details**:
  - Open-mouth head animation when 1 cell away from food
  - Traveling belly bulges where swallowed food digests along the body
  - 5 pixel-art bonus critters (*Bug, Spider, Mouse, Fish, Frog*) spawning every 5 foods with a live HUD countdown timer
  - 6 classic mazes: **No Maze (Classic Walls)**, **Box**, **Tunnel**, **Mill**, **Rails**, and **Apartment**
  - Speed Levels **1–9**
  - 2-deep turn input buffer for crisp high-speed U-turns; touching any outer or maze wall immediately ends the game
  - Per-maze persistent high scores stored in `UserDefaults`
- **Real-Time Piezo Buzzer Audio (`AVAudioEngine`)**: Pure square-wave synthesis with zero external audio assets (eat chirps, bonus fanfares, grace tick, game over buzz, and new record jingle).
- **Two Native Display Modes**:
  - **Nokia 3310 Handset** (`⌘1`): Full interactive phone shell with clickable & keyboard-reactive keypad
  - **Compact LCD Screen** (`⌘2`): Focused desktop LCD window with native macOS controls

## Controls

| Action | Keys |
|---|---|
| Steer Up / Down / Left / Right | Arrow Keys, `W A S D`, or classic Nokia `2 8 4 6` |
| Start / Pause / Resume / Retry | `Space`, `Return`, or `5` |
| Return to Title Screen | `Esc` (or `C` button on handset) |
| Speed Level - / + | `-` / `=` (or `1` / `3`) |
| Cycle Maze | `*` (or `Left` / `Right` on Title Screen) |
| Cycle LCD Backlight | `⌘B` or `0` or `B` |
| Toggle Piezo Sound | `⌘M` or `#` or `M` |
| Switch Handset / Compact Mode | `⌘1` / `⌘2` |
| New Game | `⌘N` or `R` |

## Building & Running

### Launch the prebuilt macOS app
```bash
open NokiaSnake.app
```

### Rebuild `NokiaSnake.app`
```bash
bash scripts/build-app.sh
```

### Run Unit Tests
```bash
swift test --disable-xctest --enable-swift-testing \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/usr/lib
```

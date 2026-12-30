# Chess

A polished local two-player chess app built with Flutter. It enforces the full
rules of chess, detects checkmate and draws, shows captured pieces and material
advantage, and records the game in algebraic notation.

## Features

- Complete legal move validation, including pins and checks
- Castling (both sides), en passant and pawn promotion with a piece chooser
- Check, checkmate, stalemate and automatic draw detection:
  insufficient material, the fifty-move rule and threefold repetition
- Captured pieces panel for both players with material lead
- Move history in standard algebraic notation (SAN), with `+` / `#` markers
- Undo last move and reset game buttons
- Responsive layout for phones and wide screens
- No image assets, custom fonts or network access required; pieces are drawn
  with Unicode symbols, so the app works completely offline

## Screens

The screen is arranged for pass-and-play on one device:

1. **Status banner** – whose turn it is, or the result of the game.
2. **Player panels** – active player indicator, captured pieces and material
   advantage for White and Black.
3. **Board** – tap one of your pieces to highlight it and its legal moves, then
   tap a highlighted square to move. When a pawn reaches the last rank, pick
   queen, rook, bishop or knight. A pulsing red glow marks a king in check.
4. **Controls** – `Reset game` starts a fresh game; `Undo` takes back the last
   move.
5. **Move history** – numbered pairs of moves, with the latest pair highlighted.

## Project structure

```
lib/
  chess_engine.dart   Pure Dart rules engine (move generation, draws, SAN, undo)
  main.dart           Flutter UI (board, panels, dialogs, responsive layout)
test/
  chess_engine_test.dart  Engine tests, including reference perft positions
  widget_test.dart        Widget tests for moves, checkmate, promotion and reset
android/              Android project (Kotlin DSL Gradle files)
.github/workflows/build.yml  CI workflow that builds the release APK
```

## Requirements

- Flutter 3.50.4 (stable channel) with Dart 3.14
- JDK 17
- Android SDK with platform 36 (set up automatically by the Flutter tooling or
  Android Studio)

## Run locally

```bash
flutter pub get
flutter run
```

To select a device:

```bash
flutter devices
flutter run -d <device-id>
```

## Tests and analysis

```bash
flutter analyze
flutter test
```

The engine tests include perft checks against well-known reference positions
to verify move generation, castling, en passant, promotion and pin handling.

## Build the release APK

```bash
flutter build apk --release
```

The APK is written to:

```
build/app/outputs/flutter-apk/app-release.apk
```

The release build is signed with the debug keystore so it works out of the box.
Configure your own signing key before publishing to a store.

## Continuous integration

`.github/workflows/build.yml` runs on every push (and can also be started
manually):

1. Checks out the repository and sets up Java 17 (Temurin).
2. Installs Flutter 3.50.4 (stable) using `subosito/flutter-action@v2`.
3. Runs `flutter pub get` and `flutter build apk --release`.
4. Uploads the APK as the `chess-release-apk` workflow artifact (kept for 30
   days). Download it from the **Actions** tab of the GitHub repository.

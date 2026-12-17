# Chrono Launcher Plus (`ChronoLauncherPlus`)

A native Apple silicon Mac launcher in SwiftUI that installs, updates, and plays
[Egg of Time](https://github.com/power-pudu/egg-of-time) (a native static recompilation of
*Chrono Trigger* for Nintendo DS) from your own `.nds` ROM, keeping saves, settings, and mods
isolated across profiles. A sibling of Oracle Launcher Plus and SM Launcher Plus.

Shared rules for my Mac apps (build and check, design rules, skills, git):
@~/.claude/mac-app-conventions.md

Shared rules for how every project is laid out and named:
@~/.claude/project-layout.md

## Layout

- `Sources/ChronoLauncherPlus/` the app. `App.swift` has the window, menus, and the database location.
- `Sources/ChronoLauncherPlusKit/` Egg of Time and DS logic: game constants (`Game.swift`), NDS ROM
  verification (`ROMCheck.swift`), Egg of Time GitHub release lookup & download (`GameRelease.swift`,
  `UpdateCheck.swift`), portable profile layout and updates (`ProfileBuilder.swift`, `ProfileFiles.swift`,
  `ProfileUpdate.swift`), `eggoftime.ini` & `controls.ini` settings (`GameSettings.swift`,
  `Controls.swift`, `SDLScancode.swift`), save backup & import (`SaveBackup.swift`, `SaveImport.swift`),
  mods management (`ModFiles.swift`), game art (`GameArt.swift`), launch & crash reports
  (`GameLaunch.swift`, `GameReport.swift`), and credits (`Credits.swift`).
  Tests in `Tests/ChronoLauncherPlusKitTests/`.
- Shared kits: `LogKit`, `ProcessKit`, `ArchiveKit`, `DownloadKit`, `FileKit`, `AppTestKit`,
  `AchievementsKit`, and `Sparkle`.
- `Package.swift` a Swift package. There is no Xcode project.
- `build.sh` builds, signs, and installs `~/Applications/ChronoLauncherPlus.app`.
- Release: `tools/release.sh <version>` (settings in `release.conf`, version in `Info.plist.in`). Use the `mac-release` skill.
- `docs/` the brief (`BRIEF.md`).

## How Egg of Time works in this launcher

- **Prebuilt macOS arm64 releases (`power-pudu/egg-of-time`).** Each release ships
  `EggOfTime-<version>-macos-arm64.zip` with `Egg of Time.app` containing the runtime, FFmpeg LGPL
  dylibs, and the first-start recompilation kit (`dsd`, `zig`, `python`).
- **Portable per-profile isolation.** Inside `.app/Contents/`, Egg of Time writes all data to
  `~/Library/Application Support/EggOfTime/`. Outside `.app/Contents/`, Egg of Time uses the
  executable's own folder as `data_dir` and loads FFmpeg from `@executable_path/../Frameworks`.
  Each profile lays out:
  - `<ProfileDir>/Frameworks` -> symlink to the downloaded release's `Frameworks`
  - `<ProfileDir>/game/Egg of Time` -> executable copied from the release
  - `<ProfileDir>/game/kit` -> symlink to the downloaded release's `kit`
  - `<ProfileDir>/game/rom/CT.sav` & `CT.state` -> per-profile DS save & save state
  - `<ProfileDir>/game/eggoftime.ini`, `controls.ini`, `retroachievements.ini`, `mods/` -> per-profile config & mods
  - `<ProfileDir>/game/game/eggoftime_game.dylib` -> recompiled once by Egg of Time on first start
- **Supported ROMs.** Unmodified Nintendo DS dumps of *Chrono Trigger* (plain `.nds`, `.zip`, or `.7z`):
  USA (`YQUE`), Europe (`YQUP`), and Japan (`YQUJ`), verified by SHA-1.
- **No permanent ROM copy.** The player's ROM stays where it is. At Play, a plain `.nds` is
  symlinked as `<ProfileDir>/game/rom/CT.nds` for the duration of the run; a `.zip` or `.7z` is
  unpacked into a private temp folder (mode 700) and symlinked for the run, then both the symlink
  and temp folder are removed when the game exits (and any leftovers are cleaned on next launch).
- **RetroAchievements.** Egg of Time has built-in `rcheevos` support via `retroachievements.ini`,
  and the launcher shows Chrono Trigger DS achievements through `AchievementsKit` (softcore).

## Checks specific to this app

- `APP_SNAPSHOT_MIN=1 tools/snap.sh` shoots the window at its smallest size.
- `APP_SNAPSHOT_CONTROLLER="Pro Controller;Stadia Controller" tools/snap.sh` shows Settings › Controls as with those
  controllers connected, the first in use (ControllerKit guesses the family from the name); empty for none.
  `APP_SNAPSHOT_PRESSED=right,l1` holds buttons down.
- `CHRONO_ROM_PATH=<rom> tools/selftest.sh` also tests real ROM verification against the given ROM.
- Never test against the real database, `~/Library/Application Support/ChronoLauncherPlus/ChronoLauncherPlus.store`.
- Never copy, ship, upload or download the ROM, any Square Enix / Nintendo art, or code generated from the ROM.

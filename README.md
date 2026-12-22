# Chrono Launcher Plus

> [Version française](README.fr.md)

A native Apple silicon Mac launcher in SwiftUI that installs, updates, and plays
[Egg of Time](https://github.com/power-pudu/egg-of-time) (a native static recompilation of
*Chrono Trigger* for Nintendo DS) from your own `.nds` ROM, keeping saves, settings, and mods
isolated across profiles.

**[Download Chrono Launcher Plus](https://github.com/matguitarist/ChronoLauncherPlus/releases/latest/download/ChronoLauncherPlus.dmg)** · macOS 26 or later, Apple silicon.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/play-dark.webp">
  <img src="docs/screenshots/play-light.webp" alt="Chrono Launcher Plus Play page for Egg of Time">
</picture>

## What it does

- **Verifies your ROM in place** (`.nds`, `.zip`, or `.7z`, USA, Europe, or Japan) without copying or uploading it.
- **Installs and updates Egg of Time** from its official releases, preserving your saves and settings across updates.
- **Profiles & save backups:** keep separate profiles with isolated saves, automatic zipped backups, and per-profile mods and settings.
- **RetroAchievements & game logs:** view achievement progress right on the Play page and inspect run logs when something goes wrong.
- **English & French:** follows macOS or switches in Settings, with Sparkle auto-updates.

## Requirements

- Apple silicon Mac running macOS 26 or later.
- Your own unmodified Nintendo DS dump of *Chrono Trigger* (USA, Europe, or Japan — `.nds`, `.zip`, or `.7z`).

## Build from source

```zsh
./build.sh --open
swift test --scratch-path ~/Library/Developer/ChronoLauncherPlus/test-build
```

## License

MIT. See [LICENSE](LICENSE). Unofficial fan launcher — not affiliated with Square Enix, Nintendo, or
Egg of Time's authors. No ROMs or copyrighted game files are included.

# Chrono Launcher Plus (`ChronoLauncherPlus`)

A native Apple silicon Mac launcher in SwiftUI that installs, updates, and plays
[Egg of Time](https://github.com/power-pudu/egg-of-time) (a native static recompilation of
*Chrono Trigger* for Nintendo DS) from the player's own `.nds` ROM, with isolated profiles,
per-profile settings, mods, save backups, and RetroAchievements.

## Replaces

Manually downloading `EggOfTime-*-macos-arm64.zip`, clearing quarantine with `xattr -cr`, juggling a
single shared `~/Library/Application Support/EggOfTime/` folder, editing `eggoftime.ini` and
`controls.ini` by hand, and backing up `CT.sav` manually.

## Main jobs

1. Pick and verify the player's own *Chrono Trigger* DS ROM (USA `YQUE`, Europe `YQUP`, or Japan
   `YQUJ` — plain `.nds`, `.zip`, or `.7z`) by SHA-1 without copying or uploading it permanently.
2. Download and verify the latest `power-pudu/egg-of-time` macOS arm64 release from GitHub
   (SHA-256 checked via `DownloadKit`), unpack it, and set up isolated portable profiles.
3. Play *Chrono Trigger* with per-profile saves (`CT.sav` & `CT.state`), automatic save backups and
   emulator `.sav`/`.dsv` import, Display/Sound/Controls/Cheats settings (`eggoftime.ini` &
   `controls.ini`), per-profile mods (`cutscenes`, `music`, `sounds`, `translation`, `shaders`,
   `graphics`), update banners, optional game art, and RetroAchievements.

## Platforms

Mac (Apple silicon, macOS 26) — Swift 6, SwiftUI, SwiftPM (`ChronoLauncherPlus` app +
`ChronoLauncherPlusKit` library).

## Look

Native macOS 26 with a Time Gate Azure brand accent (when Mac accent is Multicolor). English and
French throughout.

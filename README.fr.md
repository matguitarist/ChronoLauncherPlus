# Chrono Launcher Plus

> [English version](README.md)

Un lanceur natif en SwiftUI pour Mac Apple Silicon qui installe, met à jour et lance
[Egg of Time](https://github.com/power-pudu/egg-of-time) (une recompilation statique native de
*Chrono Trigger* sur Nintendo DS) à partir de votre propre ROM `.nds`, en gardant sauvegardes,
réglages et mods isolés par profil.

**[Télécharger Chrono Launcher Plus](https://github.com/matguitarist/ChronoLauncherPlus/releases/latest/download/ChronoLauncherPlus.dmg)** · macOS 26 ou plus récent, Apple Silicon.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/play-dark.webp">
  <img src="docs/screenshots/play-light.webp" alt="Page Jouer de Chrono Launcher Plus pour Egg of Time">
</picture>

## Ce qu’il fait

- **Vérifie votre ROM sur place** (`.nds`, `.zip` ou `.7z`, USA, Europe ou Japon) sans jamais la copier ni l’envoyer.
- **Installe et met à jour Egg of Time** depuis ses versions officielles, en conservant vos sauvegardes et réglages.
- **Profils et sauvegardes :** créez plusieurs profils indépendants avec archives de sauvegarde automatiques, mods et réglages par profil.
- **RetroAchievements et journaux :** consultez votre progression directement sur la page Jouer et inspectez le journal en cas de problème.
- **Français et anglais :** suit macOS ou se choisit dans les Réglages, avec mises à jour automatiques Sparkle.

## Prérequis

- Mac Apple Silicon sous macOS 26 ou plus récent.
- Votre propre copie Nintendo DS non modifiée de *Chrono Trigger* (USA, Europe ou Japon — `.nds`, `.zip` ou `.7z`).

## Compiler depuis les sources

```zsh
./build.sh --open
swift test --scratch-path ~/Library/Developer/ChronoLauncherPlus/test-build
```

## Licence

MIT. Voir [LICENSE](LICENSE). Lanceur non officiel — sans lien avec Square Enix, Nintendo ni les
auteurs d’Egg of Time. Aucune ROM ni aucun fichier protégé du jeu n’est inclus.

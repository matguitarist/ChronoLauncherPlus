import ArchiveKit
import Foundation
import ProcessKit

/// Unpacks an Egg of Time macOS release zip and builds or updates a portable profile folder.
///
/// Outside a `.app/Contents/` bundle, Egg of Time treats the executable's directory as both
/// `install_dir` and `data_dir` and resolves its FFmpeg dylibs via `@executable_path/../Frameworks`.
/// Each profile lays out:
///   `<profile>/Frameworks` -> symlink to `<releases>/<version>/Frameworks`
///   `<profile>/game/Egg of Time` -> executable copy
///   `<profile>/game/kit` -> symlink to `<releases>/<version>/kit`
///   `<profile>/game/mods/...` -> per-profile mods (with readmes copied from the release)
///   `<profile>/game/rom/` -> per-profile `CT.sav` & `CT.state` (and temporary `CT.nds` while playing)
///   `<profile>/game/game/` -> recompiled `eggoftime_game.dylib` built on first start
public enum ProfileBuilder {
    public enum Failure: Error, Equatable, Sendable {
        case badArchive(String)
        case missingApp
        case installFailed(String)
    }

    public static let modCategories = ["cutscenes", "music", "sounds", "translation", "shaders", "graphics"]

    /// Unpacks `zip` into `<releases>/<version>/` if not already unpacked, clearing quarantine.
    /// Returns the unpacked release directory containing `Egg of Time`, `Frameworks/`, `kit/`, and `mods/`.
    public static func unpackRelease(zip: URL, version: String, into releasesRoot: URL) async throws(Failure) -> URL {
        let fm = FileManager.default
        let target = releasesRoot.appending(path: version, directoryHint: .isDirectory)
        let executable = target.appending(path: Game.executableName)
        let kit = target.appending(path: "kit", directoryHint: .isDirectory)
        if fm.isExecutableFile(atPath: executable.path), fm.fileExists(atPath: kit.path) {
            return target
        }

        let staging = releasesRoot.appending(path: ".unpack-\(version)-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: staging) }
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            // Use ditto so symlinks, permissions, and Mach-O structure inside Egg of Time.app are preserved faithfully.
            let output = try await Shell.run(
                "/usr/bin/ditto",
                ["-x", "-k", zip.path, staging.path],
                options: Shell.Options(stdout: .discard, stderr: .capture)
            )
            guard output.succeeded else {
                let err = String(decoding: output.stderr, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                throw Failure.badArchive(err)
            }
        } catch let failure as Failure {
            throw failure
        } catch {
            throw .badArchive("\(error)")
        }

        // Find `Egg of Time.app` inside the extracted folder.
        guard let appBundle = findAppBundle(in: staging) else { throw .missingApp }
        let contents = appBundle.appending(path: "Contents", directoryHint: .isDirectory)
        let srcExec = contents.appending(path: "MacOS/\(Game.executableName)")
        let srcFrameworks = contents.appending(path: "Frameworks", directoryHint: .isDirectory)
        let srcResources = contents.appending(path: "Resources", directoryHint: .isDirectory)
        let srcKit = srcResources.appending(path: "kit", directoryHint: .isDirectory)
        guard fm.fileExists(atPath: srcExec.path), fm.fileExists(atPath: srcKit.path) else {
            throw .missingApp
        }

        let assembled = releasesRoot.appending(path: ".stage-\(version)-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: assembled) }
        do {
            try fm.createDirectory(at: assembled, withIntermediateDirectories: true)
            try fm.moveItem(at: srcExec, to: assembled.appending(path: Game.executableName))
            if fm.fileExists(atPath: srcFrameworks.path) {
                try fm.moveItem(at: srcFrameworks, to: assembled.appending(path: "Frameworks", directoryHint: .isDirectory))
            }
            try fm.moveItem(at: srcKit, to: assembled.appending(path: "kit", directoryHint: .isDirectory))
            let srcMods = srcResources.appending(path: "mods", directoryHint: .isDirectory)
            if fm.fileExists(atPath: srcMods.path) {
                try fm.moveItem(at: srcMods, to: assembled.appending(path: "mods", directoryHint: .isDirectory))
            }
            let srcLicense = srcResources.appending(path: "LICENSE.md")
            if fm.fileExists(atPath: srcLicense.path) {
                try fm.moveItem(at: srcLicense, to: assembled.appending(path: "LICENSE.md"))
            }
            // Preserve librashader.dylib for Slang shaders (Egg of Time loads it from rt_install_dir()).
            for candidate in [srcResources.appending(path: "librashader.dylib"), srcFrameworks.appending(path: "librashader.dylib")] {
                if fm.fileExists(atPath: candidate.path) {
                    let dst = assembled.appending(path: "librashader.dylib")
                    if !fm.fileExists(atPath: dst.path) { try fm.copyItem(at: candidate, to: dst) }
                    break
                }
            }

            // Clear macOS quarantine attribute so the downloaded runtime and bundled kit (dsd/zig/python) run smoothly.
            _ = try? await Shell.run("/usr/bin/xattr", ["-cr", assembled.path], options: Shell.Options(stdout: .discard, stderr: .discard))

            if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.moveItem(at: assembled, to: target)
        } catch {
            throw .installFailed("\(error)")
        }

        return target
    }

    /// Creates a brand-new portable profile folder wired to `releaseDir`.
    public static func createProfile(at profileDir: URL, releaseDir: URL) throws(Failure) {
        let fm = FileManager.default
        let gameDir = profileDir.appending(path: "game", directoryHint: .isDirectory)
        do {
            try fm.createDirectory(at: gameDir, withIntermediateDirectories: true)
            try fm.createDirectory(at: gameDir.appending(path: "rom", directoryHint: .isDirectory), withIntermediateDirectories: true)
            try wireRuntime(releaseDir: releaseDir, into: profileDir)
            try ensureModFolders(in: gameDir, releaseDir: releaseDir)
        } catch let failure as Failure {
            try? fm.removeItem(at: profileDir)
            throw failure
        } catch {
            try? fm.removeItem(at: profileDir)
            throw .installFailed("\(error)")
        }
    }

    /// Updates an existing profile in place to `releaseDir`, keeping saves, settings, mods, and logs intact.
    public static func updateProfile(at profileDir: URL, releaseDir: URL) throws(Failure) {
        let gameDir = profileDir.appending(path: "game", directoryHint: .isDirectory)
        do {
            try wireRuntime(releaseDir: releaseDir, into: profileDir)
            try ensureModFolders(in: gameDir, releaseDir: releaseDir)
        } catch let failure as Failure {
            throw failure
        } catch {
            throw .installFailed("\(error)")
        }
    }

    /// Copies the executable into `<profile>/game/Egg of Time` and links `Frameworks` & `game/kit`.
    private static func wireRuntime(releaseDir: URL, into profileDir: URL) throws {
        let fm = FileManager.default
        let gameDir = profileDir.appending(path: "game", directoryHint: .isDirectory)
        try fm.createDirectory(at: gameDir, withIntermediateDirectories: true)

        // Executable must be a real file in `<profile>/game/` so SDL_GetBasePath() returns `<profile>/game/`.
        let dstExec = gameDir.appending(path: Game.executableName)
        if fm.fileExists(atPath: dstExec.path) || isSymlink(dstExec) {
            try fm.removeItem(at: dstExec)
        }
        try fm.copyItem(at: releaseDir.appending(path: Game.executableName), to: dstExec)

        // Frameworks symlink at `<profile>/Frameworks` matches `@executable_path/../Frameworks`.
        let srcFrameworks = releaseDir.appending(path: "Frameworks", directoryHint: .isDirectory)
        let dstFrameworks = profileDir.appending(path: "Frameworks")
        if fm.fileExists(atPath: srcFrameworks.path) {
            if fm.fileExists(atPath: dstFrameworks.path) || isSymlink(dstFrameworks) {
                try fm.removeItem(at: dstFrameworks)
            }
            try fm.createSymbolicLink(at: dstFrameworks, withDestinationURL: srcFrameworks)
        }

        // Kit symlink at `<profile>/game/kit` shares dsd/zig/python without duplicating ~250 MB per profile.
        let srcKit = releaseDir.appending(path: "kit", directoryHint: .isDirectory)
        let dstKit = gameDir.appending(path: "kit")
        if fm.fileExists(atPath: dstKit.path) || isSymlink(dstKit) {
            try fm.removeItem(at: dstKit)
        }
        try fm.createSymbolicLink(at: dstKit, withDestinationURL: srcKit)

        // librashader.dylib symlink at `<profile>/game/librashader.dylib` enables RetroArch Slang shaders.
        let srcLibra = releaseDir.appending(path: "librashader.dylib")
        let dstLibra = gameDir.appending(path: "librashader.dylib")
        if fm.fileExists(atPath: srcLibra.path) {
            if fm.fileExists(atPath: dstLibra.path) || isSymlink(dstLibra) {
                try fm.removeItem(at: dstLibra)
            }
            try fm.createSymbolicLink(at: dstLibra, withDestinationURL: srcLibra)
        }
    }

    private static func ensureModFolders(in gameDir: URL, releaseDir: URL) throws {
        let fm = FileManager.default
        let modsRoot = gameDir.appending(path: "mods", directoryHint: .isDirectory)
        for category in modCategories {
            let dir = modsRoot.appending(path: category, directoryHint: .isDirectory)
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let dstReadme = dir.appending(path: "readme.txt")
            let srcReadme = releaseDir.appending(path: "mods/\(category)/readme.txt")
            if !fm.fileExists(atPath: dstReadme.path), fm.fileExists(atPath: srcReadme.path) {
                try? fm.copyItem(at: srcReadme, to: dstReadme)
            }
        }
        try fm.createDirectory(at: modsRoot.appending(path: "shaders/glsl", directoryHint: .isDirectory), withIntermediateDirectories: true)
        try fm.createDirectory(at: modsRoot.appending(path: "shaders/slang", directoryHint: .isDirectory), withIntermediateDirectories: true)
    }

    private static func findAppBundle(in root: URL) -> URL? {
        let fm = FileManager.default
        let direct = root.appending(path: "Egg of Time.app", directoryHint: .isDirectory)
        if fm.fileExists(atPath: direct.path) { return direct }
        guard let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return nil }
        for item in items {
            if item.pathExtension == "app" { return item }
            let nested = item.appending(path: "Egg of Time.app", directoryHint: .isDirectory)
            if fm.fileExists(atPath: nested.path) { return nested }
        }
        return nil
    }

    private static func isSymlink(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType) == .typeSymbolicLink
    }
}

import CoreGraphics
import Foundation
import LauncherKit
import PictureKit

public typealias GameArt = LauncherKit.GameArt

public extension GameArt {
    static func standardRoots(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        standardRoots(systems: ["nds"], retroArchSystems: ["Nintendo - Nintendo DS"], home: home)
    }

    static func find(romFile: String?, in roots: [URL]) -> GameArt {
        find(
            romFiles: romFile.map { [$0] } ?? [],
            releaseNames: Game.releaseNames,
            in: roots,
            imageExtensions: PictureFile.imageExtensions
        )
    }

    static func image(at url: URL, maxPixels: Int) -> CGImage? {
        Pictures.thumbnail(at: url, maxPixels: maxPixels)
    }
}

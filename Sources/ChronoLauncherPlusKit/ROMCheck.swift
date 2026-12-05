import ArchiveKit
import CryptoKit
import Foundation

/// Checks a `.nds`, `.zip`, or `.7z` file against the supported Chrono Trigger DS ROMs (USA, Europe, Japan).
/// Reads in place; archives are inspected and hashed without leaving a permanent copy behind.
public enum ROMCheck {
    public enum Kind: String, Codable, Equatable, Sendable {
        case file, zip, sevenZip = "7z"
    }

    public struct ROM: Equatable, Sendable {
        public var url: URL
        public var region: RomRegion
        public var kind: Kind
        public var member: String
        public var sha1: String

        public init(url: URL, region: RomRegion, kind: Kind, member: String, sha1: String) {
            self.url = url
            self.region = region
            self.kind = kind
            self.member = member
            self.sha1 = sha1
        }
    }

    public enum Problem: Error, Equatable, Sendable {
        case notROM
        case unreadable
        case archiveWithoutROM
        case archiveWithSeveralROMs
        case wrongSize
        case otherGame(String)
        case patched(RomRegion)
    }

    /// 160 MiB cap for reading a 128 MiB NDS ROM out of an archive.
    static let maxBytes = 160 * 1024 * 1024

    public static func check(_ url: URL) async throws(Problem) -> ROM {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "nds":
            guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { throw .unreadable }
            let (region, sha1) = try verify(data: data)
            return ROM(url: url, region: region, kind: .file, member: "", sha1: sha1)
        case "zip":
            let (member, data) = try await readArchive(url, kind: .zip)
            let (region, sha1) = try verify(data: data)
            return ROM(url: url, region: region, kind: .zip, member: member, sha1: sha1)
        case "7z":
            let (member, data) = try await readArchive(url, kind: .sevenZip)
            let (region, sha1) = try verify(data: data)
            return ROM(url: url, region: region, kind: .sevenZip, member: member, sha1: sha1)
        default:
            throw .notROM
        }
    }

    public static func verify(data: Data) throws(Problem) -> (RomRegion, String) {
        guard data.count == Game.expectedRomSize else { throw .wrongSize }
        let sha1 = Self.sha1(of: data)
        if let exact = RomRegion.matching(sha1: sha1) {
            return (exact, sha1)
        }
        let code = readGameCode(from: data)
        if let region = RomRegion.matching(gameCode: code) {
            throw .patched(region)
        }
        let title = readHeaderTitle(from: data)
        if !title.isEmpty {
            throw .otherGame(title)
        }
        throw .notROM
    }

    /// NDS header title: 12 ASCII bytes at 0x000..<0x00C.
    public static func readHeaderTitle(from data: Data) -> String {
        guard data.count >= 0x10 else { return "" }
        var bytes: [UInt8] = []
        for b in data[0x000..<0x00C] {
            if b == 0 { break }
            if b >= 32 && b <= 126 { bytes.append(b) }
        }
        return String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespaces)
    }

    /// NDS header game code: 4 ASCII bytes at 0x00C..<0x010 (YQUE, YQUP, YQUJ).
    public static func readGameCode(from data: Data) -> String {
        guard data.count >= 0x10 else { return "" }
        let slice = data[0x00C..<0x010]
        guard slice.allSatisfy({ $0 >= 32 && $0 <= 126 }) else { return "" }
        return String(decoding: slice, as: UTF8.self)
    }

    public static func sha1(of data: Data) -> String {
        Insecure.SHA1.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func readMember(_ member: String, in url: URL, kind: Kind) async throws -> Data {
        switch kind {
        case .file: try Data(contentsOf: url, options: .mappedIfSafe)
        case .zip: try await Zip.read(member, from: url, limit: maxBytes)
        case .sevenZip: try await AnyArchive.read(member, from: url, limit: maxBytes)
        }
    }

    private static func readArchive(_ url: URL, kind: Kind) async throws(Problem) -> (String, Data) {
        let entries: [String]
        do {
            entries = kind == .zip ? try Zip.names(url) : try await AnyArchive.names(url)
        } catch {
            throw .unreadable
        }
        let roms = entries.filter {
            let lower = ($0 as NSString).pathExtension.lowercased()
            return lower == "nds" && !$0.hasPrefix("__MACOSX/")
        }
        if roms.isEmpty { throw .archiveWithoutROM }
        if roms.count > 1 { throw .archiveWithSeveralROMs }
        let entry = roms[0]
        do {
            let data = try await readMember(entry, in: url, kind: kind)
            return (entry, data)
        } catch ArchiveError.tooLarge {
            throw .wrongSize
        } catch {
            throw .unreadable
        }
    }
}

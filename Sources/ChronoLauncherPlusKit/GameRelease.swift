import DownloadKit
import Foundation

/// Egg of Time's macOS Apple silicon build from its latest GitHub release (`power-pudu/egg-of-time`).
public struct GameRelease: Equatable, Sendable, Codable {
    public static let owner = "power-pudu"
    public static let repo = "egg-of-time"

    /// "1.7.1", from the tag "v1.7.1".
    public var version: String
    public var tag: String
    public var zipName: String
    public var zipURL: URL
    public var size: Int
    /// SHA-256 checksum from GitHub's asset digest (or empty if the release omits it).
    public var sha256: String
    public var published: Date?

    public init(version: String, tag: String, zipName: String, zipURL: URL, size: Int, sha256: String, published: Date? = nil) {
        self.version = version
        self.tag = tag
        self.zipName = zipName
        self.zipURL = zipURL
        self.size = size
        self.sha256 = sha256
        self.published = published
    }

    public enum Failure: Error, Equatable, Sendable {
        case offline
        case github(Int)
        case badResponse
        case noMacBuild
        case noChecksum
        case damaged
    }

    public static var architecture: String {
        #if arch(arm64)
        "arm64"
        #else
        "x64"
        #endif
    }

    static func options(_ session: URLSession, retry: RetryPolicy = .none) -> DownloadOptions {
        DownloadOptions(session: session, userAgent: "ChronoLauncherPlus", retry: retry)
    }

    /// Reads the latest release and its SHA-256 digest from GitHub.
    public static func latest(architecture: String = architecture, session: URLSession = .shared) async throws(Failure) -> GameRelease {
        let options = options(session)
        let response: GitHubRelease
        do { response = try await GitHubRelease.latest(owner: owner, repo: repo, token: nil, options: options) } catch { throw Failure(error) }
        let (release, asset) = try pick(response, architecture: architecture)
        let hash: String?
        do { hash = try await response.checksum(for: asset, options: options) } catch { throw Failure(error) }
        guard let hash else { throw .noChecksum }
        var verified = release
        verified.sha256 = hash
        return verified
    }

    static func pick(_ response: GitHubRelease, architecture: String) throws(Failure) -> (GameRelease, GitHubRelease.Asset) {
        let suffix = "-macos-\(architecture).zip"
        guard let zip = response.assets.first(where: { $0.name.hasPrefix("EggOfTime-") && $0.name.hasSuffix(suffix) }) else {
            throw .noMacBuild
        }
        let release = GameRelease(version: response.version, tag: response.tag, zipName: zip.name, zipURL: zip.url,
                                  size: Int(zip.size), sha256: "", published: response.published)
        return (release, zip)
    }

    /// Where a release's zip lives: `<downloads>/<version>/<zip name>`.
    public func zipFile(in downloads: URL) -> URL {
        downloads.appending(path: version, directoryHint: .isDirectory).appending(path: zipName)
    }

    public func isDownloaded(in downloads: URL) -> Bool {
        !sha256.isEmpty && (try? SHA256Hex.ofFile(zipFile(in: downloads))) == sha256
    }

    public func download(into downloads: URL, session: URLSession = .shared,
                         progress: (@Sendable (Int, Int) -> Void)? = nil,
                         checking: (@Sendable () -> Void)? = nil) async throws -> URL {
        let final = zipFile(in: downloads)
        let size = size
        do {
            try await Download.file(zipURL, to: final, sha256: sha256, options: Self.options(session, retry: .standard)) { step in
                progress?(Int(step.received), step.total.map(Int.init) ?? size)
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled && Task.isCancelled {
            throw CancellationError()
        } catch let error as DownloadError {
            throw Failure(error)
        } catch let error as URLError {
            throw Failure(error)
        }
        checking?()
        return final
    }
}

extension GameRelease.Failure {
    init(_ error: any Error) {
        switch error {
        case let error as DownloadError where error.status != nil: self = .github(error.status ?? 0)
        case DownloadError.checksumMismatch: self = .damaged
        case DownloadError.badResponse, DownloadError.invalidChecksum, DownloadError.rangesNotSupported: self = .badResponse
        default: self = .offline
        }
    }
}

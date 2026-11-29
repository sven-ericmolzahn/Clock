import Foundation
import Observation

@Observable
final class UpdateChecker {
    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case updateAvailable(latestVersion: String, url: URL)
        case error(String)
    }

    var state: State = .idle

    private let repo: String
    private let session: URLSession
    private let bundle: Bundle

    init(
        repo: String = "sven-ericmolzahn/Clock",
        session: URLSession = .shared,
        bundle: Bundle = .main
    ) {
        self.repo = repo
        self.session = session
        self.bundle = bundle
    }

    var currentVersion: String {
        bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    var releasesURL: URL {
        URL(string: "https://github.com/\(repo)/releases/latest")!
    }

    func reset() {
        state = .idle
    }

    func check() {
        guard state != .checking else { return }
        state = .checking
        Task { await performCheck() }
    }

    private func performCheck() async {
        guard let apiURL = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else {
            state = .error("Invalid URL")
            return
        }

        var request = URLRequest(url: apiURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                state = .error("Couldn't reach GitHub")
                return
            }

            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let pageURL = URL(string: release.htmlURL) ?? releasesURL

            if Self.isNewer(release.tagName, than: currentVersion) {
                state = .updateAvailable(latestVersion: Self.normalize(release.tagName), url: pageURL)
            } else {
                state = .upToDate
            }
        } catch {
            state = .error("Network error")
        }
    }

    /// True when `latest` represents a strictly newer version than `current`.
    /// Strips a leading `v`/`V` so GitHub tag conventions (e.g. `v1.2.3`) compare
    /// against Info.plist values (e.g. `1.2.3`) numerically.
    static func isNewer(_ latest: String, than current: String) -> Bool {
        let a = normalize(latest)
        let b = normalize(current)
        return a.compare(b, options: .numeric) == .orderedDescending
    }

    private static func normalize(_ version: String) -> String {
        var v = version.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = v.first, first == "v" || first == "V" {
            v.removeFirst()
        }
        return v
    }

    private struct GitHubRelease: Decodable {
        let tagName: String
        let htmlURL: String

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
        }
    }
}

import Foundation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Sends a request and returns the body and the HTTP status.
public typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)

/// The GitHub repository where the old app stored its data. It is only ever read.
public struct GitHubRepository: Sendable {
    private struct Info: Decodable {
        var default_branch: String
    }

    struct Tree: Decodable, Sendable {
        struct Item: Decodable, Sendable {
            var path: String
            var type: String
            var sha: String
        }

        var tree: [Item]
        var truncated: Bool
    }

    /// "owner/name"
    public let name: String
    private let token: String
    private let transport: Transport

    /// Returns nil if `name` is not of the form "owner/name".
    public init?(name: String, token: String, transport: @escaping Transport = Self.urlSession) {
        guard name.wholeMatch(of: /[A-Za-z0-9-]+\/[A-Za-z0-9._-]+/) != nil else { return nil }
        self.name = name
        self.token = token
        self.transport = transport
    }

    public static let urlSession: Transport = { request in
        let (data, response) = try await URLSession.shared.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    /// The files on the default branch, or nil if the repository has no commits yet.
    func tree() async throws -> Tree? {
        let info: Info = try await get("")
        do {
            return try await get("/git/trees/\(info.default_branch)?recursive=1")
        } catch ImportError.http(status: 409, _) {
            return nil  // "Git Repository is empty."
        }
    }

    func blob(_ sha: String) async throws -> Data {
        struct Blob: Decodable { var content: String }
        let blob: Blob = try await get("/git/blobs/\(sha)")
        guard let data = Data(base64Encoded: blob.content, options: .ignoreUnknownCharacters) else {
            throw ImportError.unexpectedResponse
        }
        return data
    }

    private struct Failure: Decodable { var message: String }

    private func get<Response: Decodable>(_ path: String) async throws -> Response {
        guard let url = URL(string: "https://api.github.com/repos/\(name)\(path)") else {
            throw ImportError.unexpectedResponse
        }
        var request = URLRequest(url: url)
        // GitHub allows caching for a minute, which would hide a commit made just now.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("syss.la", forHTTPHeaderField: "User-Agent")

        let (data, status) = try await transport(request)
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode(Failure.self, from: data))?.message ?? ""
            throw ImportError.http(status: status, message)
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw ImportError.unexpectedResponse
        }
    }
}

public enum ImportError: Error, Equatable, LocalizedError {
    case http(status: Int, String)
    case unexpectedResponse
    case unreadableFile(path: String, reason: String)
    case tooManyFiles
    case invalidName

    public var errorDescription: String? {
        switch self {
        case .http(status: 401, _):
            "GitHub did not accept the token. It may have expired."
        case .http(status: 404, _):
            "GitHub can't find the repository, or the token has no access to it."
        case .http(status: 403, let message):
            "GitHub refused the request. The token needs read access to Contents. (\(message))"
        case .http(let status, let message):
            "GitHub answered with error \(status). \(message)"
        case .unexpectedResponse:
            "GitHub sent an answer the app doesn't understand."
        case .unreadableFile(let path, let reason):
            "\(path) can't be read: \(reason). Fix the file on GitHub, then import again. Nothing was imported."
        case .tooManyFiles:
            "The repository has too many files to read in one go. Nothing was imported."
        case .invalidName:
            "Write the repository as owner/name, for example jim/hours."
        }
    }
}

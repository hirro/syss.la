import Foundation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Sends a request and returns the body and the HTTP status.
public typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)

/// The GitHub repository that holds the user's data.
public struct GitHubRepository: Sendable {
    public struct Info: Decodable, Sendable {
        public struct Permissions: Decodable, Sendable {
            public var push: Bool
        }

        public var defaultBranch: String
        public var isPrivate: Bool
        public var permissions: Permissions?

        enum CodingKeys: String, CodingKey {
            case defaultBranch = "default_branch"
            case isPrivate = "private"
            case permissions
        }
    }

    struct Tree: Decodable, Sendable {
        struct Item: Decodable, Sendable {
            var path: String
            var type: String
            var sha: String
        }

        var sha: String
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

    public func info() async throws -> Info {
        try await send("GET", "")
    }

    /// The newest commit, or nil if the repository has no commits yet.
    func head(of branch: String) async throws -> String? {
        struct Reference: Decodable {
            struct Object: Decodable { var sha: String }
            var object: Object
        }
        do {
            let reference: Reference = try await send("GET", "/git/ref/heads/\(branch)")
            return reference.object.sha
        } catch SyncError.http(status: 409, _) {
            return nil  // "Git Repository is empty."
        }
    }

    func tree(at commit: String) async throws -> Tree {
        try await send("GET", "/git/trees/\(commit)?recursive=1")
    }

    func blob(_ sha: String) async throws -> Data {
        struct Blob: Decodable { var content: String }
        let blob: Blob = try await send("GET", "/git/blobs/\(sha)")
        guard let data = Data(base64Encoded: blob.content, options: .ignoreUnknownCharacters) else {
            throw SyncError.unexpectedResponse
        }
        return data
    }

    /// Creates the first commit. The calls used by `commit` do not work in an empty repository.
    func createFirstFile(path: String, contents: Data, message: String) async throws {
        struct Body: Encodable { var message: String; var content: String }
        struct Created: Decodable {}
        let _: Created = try await send(
            "PUT", "/contents/\(path)",
            body: Body(message: message, content: contents.base64EncodedString()))
    }

    /// Puts all changes in one commit on top of `parent`. A nil value deletes the file.
    /// Throws `SyncError.conflict` if the branch has moved on from `parent`.
    func commit(
        _ changes: [String: Data?], message: String, branch: String, parent: String, baseTree: String
    ) async throws -> String {
        struct Object: Decodable { var sha: String }
        struct NewTree: Encodable {
            struct Item: Encodable {
                var path: String
                var content: String?

                enum CodingKeys: String, CodingKey { case path, mode, type, content, sha }

                func encode(to encoder: Encoder) throws {
                    var container = encoder.container(keyedBy: CodingKeys.self)
                    try container.encode(path, forKey: .path)
                    try container.encode("100644", forKey: .mode)
                    try container.encode("blob", forKey: .type)
                    if let content {
                        try container.encode(content, forKey: .content)
                    } else {
                        try container.encodeNil(forKey: .sha)  // Deletes the file.
                    }
                }
            }

            var base_tree: String
            var tree: [Item]
        }
        struct NewCommit: Encodable { var message: String; var tree: String; var parents: [String] }
        struct NewReference: Encodable { var sha: String; var force = false }

        let items = changes.sorted { $0.key < $1.key }.map { path, data in
            NewTree.Item(path: path, content: data.map { String(decoding: $0, as: UTF8.self) })
        }
        let tree: Object = try await send(
            "POST", "/git/trees", body: NewTree(base_tree: baseTree, tree: items))
        let commit: Object = try await send(
            "POST", "/git/commits", body: NewCommit(message: message, tree: tree.sha, parents: [parent]))
        do {
            let _: Reference = try await send(
                "PATCH", "/git/refs/heads/\(branch)", body: NewReference(sha: commit.sha))
        } catch SyncError.http(status: 422, let message) where message.contains("fast forward") {
            throw SyncError.conflict
        }
        return commit.sha
    }

    private struct Reference: Decodable {}
    private struct Failure: Decodable { var message: String }

    private func send<Response: Decodable>(
        _ method: String, _ path: String, body: (some Encodable)? = String?.none
    ) async throws -> Response {
        guard let url = URL(string: "https://api.github.com/repos/\(name)\(path)") else {
            throw SyncError.unexpectedResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        // GitHub allows caching for a minute, which would hide a commit made just now.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("syss.la", forHTTPHeaderField: "User-Agent")
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, status) = try await transport(request)
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode(Failure.self, from: data))?.message ?? ""
            throw SyncError.http(status: status, message)
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw SyncError.unexpectedResponse
        }
    }
}

public enum SyncError: Error, Equatable, LocalizedError {
    case http(status: Int, String)
    case unexpectedResponse
    case unreadableFile(path: String, reason: String)
    case tooManyFiles
    case conflict

    public var errorDescription: String? {
        switch self {
        case .http(status: 401, _):
            "GitHub did not accept the token. It may have expired."
        case .http(status: 404, _):
            "GitHub can't find the repository, or the token has no access to it."
        case .http(status: 403, let message):
            "GitHub refused the request. The token needs read and write access to Contents. (\(message))"
        case .http(let status, let message):
            "GitHub answered with error \(status). \(message)"
        case .unexpectedResponse:
            "GitHub sent an answer the app doesn't understand."
        case .unreadableFile(let path, let reason):
            "\(path) can't be read: \(reason). Fix the file on GitHub, then sync again. Nothing was changed."
        case .tooManyFiles:
            "The repository has too many files. Use a repository that only holds your syss.la data."
        case .conflict:
            "The repository kept changing during the sync. Try again."
        }
    }
}

import Foundation

@testable import SysslaCore

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A stand-in for the parts of the GitHub API that the app uses, with one branch, `main`.
actor FakeGitHub {
    private(set) var files: [String: String]
    private(set) var messages: [String] = []
    private(set) var downloads = 0
    private var isEmpty: Bool
    private var head = 1
    private var pendingTrees: [String: [String: String]] = [:]
    private var pendingCommits: [String: (tree: String, message: String, parent: String)] = [:]
    private var beforeNextUpdate: (path: String, contents: String)?

    init(files: [String: String] = [:], isEmpty: Bool = false) {
        self.files = files
        self.isEmpty = isEmpty
    }

    nonisolated var repository: GitHubRepository {
        GitHubRepository(name: "jim/hours", token: "secret") { try await self.respond(to: $0) }!
    }

    /// Someone else's commit.
    func push(_ path: String, _ contents: String?) {
        files[path] = contents
        head += 1
    }

    /// Makes someone else push just before the app's next commit lands.
    func pushDuringNextCommit(_ path: String, _ contents: String) {
        beforeNextUpdate = (path, contents)
    }

    private func respond(to request: URLRequest) throws -> (Data, Int) {
        guard request.value(forHTTPHeaderField: "Authorization") == "Bearer secret" else {
            return try json(["message": "Bad credentials"], 401)
        }
        let path = String(request.url!.path.dropFirst("/repos/jim/hours".count))
        let body =
            try request.httpBody.map { try JSONSerialization.jsonObject(with: $0) as! [String: Any] } ?? [:]
        switch (request.httpMethod!, path) {
        case ("GET", ""):
            return try json(["default_branch": "main", "private": true])
        case ("GET", "/git/ref/heads/main"):
            if isEmpty { return try json(["message": "Git Repository is empty."], 409) }
            return try json(["object": ["sha": "commit\(head)"]])
        case ("GET", "/git/trees/commit\(head)"):
            let items = files.map { ["path": $0, "type": "blob", "sha": Self.sha($1)] }
            return try json(["sha": "tree\(head)", "tree": items, "truncated": false])
        case ("GET", let path) where path.hasPrefix("/git/blobs/"):
            downloads += 1
            let sha = path.dropFirst("/git/blobs/".count)
            let contents = files.values.first { Self.sha($0) == sha }!
            return try json(["content": Data(contents.utf8).base64EncodedString(options: .lineLength64Characters)])
        case ("PUT", let path) where path.hasPrefix("/contents/"):
            let contents = Data(base64Encoded: body["content"] as! String)!
            files[String(path.dropFirst("/contents/".count))] = String(decoding: contents, as: UTF8.self)
            isEmpty = false
            return try json([:], 201)
        case ("POST", "/git/trees"):
            let baseTree = body["base_tree"] as! String
            precondition(baseTree == "tree\(head)")
            var tree = files
            for item in body["tree"] as! [[String: Any]] {
                precondition(item["content"] is String || item["sha"] is NSNull)
                tree[item["path"] as! String] = item["content"] as? String
            }
            let sha = "newtree\(pendingTrees.count)"
            pendingTrees[sha] = tree
            return try json(["sha": sha], 201)
        case ("POST", "/git/commits"):
            let sha = "pending\(pendingCommits.count)"
            pendingCommits[sha] = (
                body["tree"] as! String, body["message"] as! String, (body["parents"] as! [String])[0]
            )
            return try json(["sha": sha], 201)
        case ("PATCH", "/git/refs/heads/main"):
            let force = body["force"] as! Bool
            precondition(!force)
            if let (path, contents) = beforeNextUpdate {
                beforeNextUpdate = nil
                push(path, contents)
            }
            let commit = pendingCommits[body["sha"] as! String]!
            guard commit.parent == "commit\(head)" else {
                return try json(["message": "Update is not a fast forward"], 422)
            }
            files = pendingTrees[commit.tree]!
            messages.append(commit.message)
            head += 1
            return try json(["ref": "refs/heads/main"])
        default:
            return try json(["message": "Not Found"], 404)
        }
    }

    private static func sha(_ contents: String) -> String {
        String(contents.utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) }, radix: 16)
    }

    private func json(_ object: Any, _ status: Int = 200) throws -> (Data, Int) {
        (try JSONSerialization.data(withJSONObject: object), status)
    }
}

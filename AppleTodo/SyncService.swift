import Foundation

/// GitHub 私密 Gist 联网双设备同步
/// 两台设备填相同的 Token + 同步码，即可定位同一个 Gist 并做 LWW 合并
final class SyncService {
    static let shared = SyncService()
    private let fileName = "appletodo.json"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var busy = false

    private func tag(_ code: String) -> String {
        "[AppleTodoSync:\(code.trimmingCharacters(in: .whitespacesAndNewlines))]"
    }

    enum SyncResult {
        case success(String)
        case failure(String)
    }

    /// 执行一次同步：拉取 -> 合并 -> 写回
    func sync(store: Store, completion: @escaping (SyncResult) -> Void) {
        let token = store.settings.syncToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = store.settings.syncCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty, !code.isEmpty else {
            completion(.failure("请先在「我的 → 联网同步」填写 Token 和同步码"))
            return
        }
        guard !busy else { completion(.failure("正在同步中")); return }
        busy = true
        let tag = self.tag(code)
        let queue = DispatchQueue.global(qos: .utility)

        queue.async {
            do {
                // 1. 找已有 gist
                let gistId = try self.findGist(token: token, tag: tag)
                var remoteSnap: AppSnapshot? = nil
                var sha: String? = nil

                if let gid = gistId {
                    let (snap, fileSHA) = try self.fetchGist(token: token, gistId: gid)
                    remoteSnap = snap
                    sha = fileSHA
                }

                // 2. 合并
                let localSnap = store.snapshot()
                if let rs = remoteSnap {
                    DispatchQueue.main.sync { store.merge(rs) }
                }

                // 3. 写回（仅当有远端新数据或本地需要推送时）
                let mergedSnap = store.snapshot()
                let needsPush = (gistId == nil) || (remoteSnap == nil) || (mergedSnap.savedAt > (remoteSnap?.savedAt ?? 0)) || (sha == nil)
                if needsPush {
                    if let gid = gistId {
                        try self.updateGist(token: token, gistId: gid, snap: mergedSnap)
                    } else {
                        _ = try self.createGist(token: token, tag: tag, snap: mergedSnap)
                    }
                }

                DispatchQueue.main.async {
                    self.busy = false
                    completion(.success("同步成功"))
                }
            } catch let err as SyncError {
                DispatchQueue.main.async {
                    self.busy = false
                    completion(.failure(err.message))
                }
            } catch {
                DispatchQueue.main.async {
                    self.busy = false
                    completion(.failure("网络错误：\(error.localizedDescription)"))
                }
            }
        }
    }

    private enum SyncError: Error {
        case message(String)
    }

    private func api(_ path: String, token: String) -> URLRequest {
        var req = URLRequest(url: URL(string: "https://api.github.com\(path)")!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("AppleTodo/1.0", forHTTPHeaderField: "User-Agent")
        return req
    }

    private func findGist(token: String, tag: String) throws -> String? {
        var page = 1
        while page <= 3 {
            var req = api("/gists?per_page=100&page=\(page)", token: token)
            req.httpMethod = "GET"
            let (data, resp) = try URLSession.shared.synchronousDataTask(req)
            guard let http = resp as? HTTPURLResponse else { throw SyncError.message("网络响应异常") }
            if http.statusCode == 401 { throw SyncError.message("Token 无效或权限不足（需勾选 gist 权限）") }
            if http.statusCode != 200 { throw SyncError.message("读取 Gist 失败(\(http.statusCode))") }
            guard let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
            for g in arr {
                if let desc = g["description"] as? String, desc.contains(tag), let gid = g["id"] as? String {
                    return gid
                }
            }
            if arr.count < 100 { break }
            page += 1
        }
        return nil
    }

    private func fetchGist(token: String, gistId: String) throws -> (AppSnapshot?, String?) {
        var req = api("/gists/\(gistId)", token: token)
        req.httpMethod = "GET"
        let (data, resp) = try URLSession.shared.synchronousDataTask(req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw SyncError.message("读取同步数据失败")
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let files = json["files"] as? [String: Any],
              let file = files[fileName] as? [String: Any],
              let content = file["content"] as? String,
              let sha = file["sha"] as? String,
              let raw = content.data(using: .utf8),
              let snap = try? decoder.decode(AppSnapshot.self, from: raw) else {
            return (nil, nil)
        }
        return (snap, sha)
    }

    private func createGist(token: String, tag: String, snap: AppSnapshot) throws -> String {
        let content = String(data: try encoder.encode(snap), encoding: .utf8) ?? "{}"
        let body: [String: Any] = [
            "description": tag + " 苹果todo 双设备同步数据",
            "public": false,
            "files": [fileName: ["content": content]]
        ]
        var req = api("/gists", token: token)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try URLSession.shared.synchronousDataTask(req)
        guard let http = resp as? HTTPURLResponse, (200...201).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let gid = json["id"] as? String else {
            throw SyncError.message("创建同步空间失败，请检查 Token 权限")
        }
        return gid
    }

    private func updateGist(token: String, gistId: String, snap: AppSnapshot) throws {
        let content = String(data: try encoder.encode(snap), encoding: .utf8) ?? "{}"
        let body: [String: Any] = ["files": [fileName: ["content": content]]]
        var req = api("/gists/\(gistId)", token: token)
        req.httpMethod = "PATCH"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (_, resp) = try URLSession.shared.synchronousDataTask(req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw SyncError.message("上传同步数据失败")
        }
    }
}

extension URLSession {
    func synchronousDataTask(_ request: URLRequest) throws -> (Data, URLResponse) {
        let sem = DispatchSemaphore(value: 0)
        var result: (Data?, URLResponse?, Error?) = (nil, nil, nil)
        let task = dataTask(with: request) { d, r, e in
            result = (d, r, e)
            sem.signal()
        }
        task.resume()
        sem.wait()
        if let e = result.2 { throw e }
        return (result.0 ?? Data(), result.1 ?? URLResponse())
    }
}

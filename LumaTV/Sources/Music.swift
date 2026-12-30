import Security
import UIKit

struct Shelf {
  let title: String
  var items: [Media]
  var feed: RecommendationFeed?
  init(_ title: String, _ data: [JSON]) {
    self.title = title
    items = data.map(Media.init)
  }
}
enum Vault {
  static var query: JSON {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "home.luma.tvplayer",
      kSecAttrAccount as String: "current",
    ]
  }
  static func save(_ data: Data) throws {
    var q = query
    q[kSecValueData as String] = data
    q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    var result = SecItemAdd(q as CFDictionary, nil)
    if result == errSecDuplicateItem {
      result = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    }
    guard result == errSecSuccess else { throw Failure("无法保存到本机钥匙串") }
  }
  static func read() -> Data? {
    var q = query
    q[kSecReturnData as String] = true
    var item: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess else { return nil }
    return item as? Data
  }
  static func clear() { SecItemDelete(query as CFDictionary) }
}
struct Music: Codable {
  let base: URL
  let token: String
  static let network = URLSession(configuration: .ephemeral)

  func post(_ path: String, _ args: JSON) async throws -> Any {
    var r = URLRequest(url: base.appendingPathComponent(path))
    r.timeoutInterval = 27
    r.httpMethod = "POST"
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if !token.isEmpty { r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    r.httpBody = try JSONSerialization.data(withJSONObject: args)
    let (data, response) = try await Self.network.data(for: r)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    let obj = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
    if status == 401 { throw Failure("认证失败，请在设置中重新登录") }
    if status == 403 { throw Failure("当前账号无权限或音源仅提供试听") }
    if status == 404 && path.hasPrefix("luma") {
      throw Failure("请确认 NAS 已启用 Luma Bridge，且该曲目来自 QQ 音乐")
    }
    if status == 415 { throw Failure("暂不支持此音频格式") }
    guard (200...299).contains(status), let obj else { throw Failure("服务返回 HTTP \(status)，请检查连接") }
    if let error = (obj as? JSON)?["error_message"] as? String { throw Failure(error) }
    return obj
  }
  func api(_ command: String, _ args: JSON = [:]) async throws -> Any {
    try await post("api", ["command": command, "message_id": UUID().uuidString, "args": args])
  }
  func list(_ command: String, _ args: JSON = [:]) async throws -> [JSON] {
    guard let items = try await api(command, args) as? [JSON] else { throw Failure("未收到有效的音乐列表") }
    return items
  }
  static func login(_ host: String, _ user: String, _ password: String) async throws -> Music {
    guard let base = URL(string: host), ["http", "https"].contains(base.scheme),
      base.host != nil, base.user == nil, base.password == nil, base.query == nil,
      base.fragment == nil
    else { throw Failure("请填写完整的服务器地址") }
    var key = password
    if !user.isEmpty {
      let result =
        try await Music(base: base, token: "").post(
          "auth/login",
          [
            "provider_id": "builtin", "device_name": "LumaTV",
            "credentials": ["username": user, "password": password],
          ]) as? JSON
      guard let token = result?["token"] as? String else { throw Failure("请检查账号和密码") }
      key = token
    }
    let client = Music(base: base, token: key)
    guard !key.isEmpty, let me = try await client.api("auth/me") as? JSON, me["user_id"] != nil
    else { throw Failure("账号验证失败") }
    try Vault.save(JSONEncoder().encode(client))
    return client
  }
  @MainActor private func recommendations(_ source: String, provider: String, seed: [Media] = [])
    -> RecommendationFeed
  {
    RecommendationFeed(seed: seed) { page in
      guard let data = try await post("luma/" + source, ["provider": provider, "page": page]) as? JSON,
        data["page"] as? Int == page, let items = data["items"] as? [JSON],
        let more = data["has_more"] as? Bool
      else { throw Failure("未收到有效的推荐列表") }
      return (items.map(Media.init), more)
    }
  }

  @MainActor func home() async throws -> [Shelf] {
    let rows = try await list("music/recommendations")
    var result = [Shelf]()
    var providers = [String]()
    for row in rows {
      if let provider = row["provider"] as? String, provider.hasPrefix("qqmusic"),
        !providers.contains(provider) { providers.append(provider) }
    }
    for provider in providers {
      var guess = Shelf("猜你喜欢", [])
      let seed = try? await list("music/recommendations/items",
        ["provider": provider, "item_id": "guess_recommend"])
      let feed = recommendations("guess", provider: provider, seed: (seed ?? []).map(Media.init))
      if feed.items.isEmpty { await feed.next() }
      guess.feed = feed
      guess.items = feed.items
      if !guess.items.isEmpty { result.append(guess) }

      let radar = recommendations("radar", provider: provider)
      await radar.next()
      if !radar.items.isEmpty {
        var shelf = Shelf("私人雷达", [])
        shelf.feed = radar
        shelf.items = radar.items
        result.append(shelf)
      }
    }
    for (id, title) in [
      ("new_songs", "新歌推荐"), ("recommended_playlists", "推荐歌单"),
    ] {
      for r in rows where r["item_id"] as? String == id {
        guard let provider = r["provider"] as? String, provider.hasPrefix("qqmusic") else {
          continue
        }
        if let data = try? await list(
          "music/recommendations/items", ["provider": provider, "item_id": id]), !data.isEmpty
        {
          result.append(Shelf(title, data))
        }
      }
    }
    guard !result.isEmpty else { throw Failure("没有可用的 QQ 音乐推荐，请检查音源登录状态") }
    return result
  }
  func library() async throws -> [Shelf] {
    var rows = [Shelf]()
    for (title, kind, liked) in [
      ("我的收藏", "tracks", true), ("歌单", "playlists", false), ("专辑", "albums", false),
      ("歌手", "artists", false), ("歌曲", "tracks", false),
    ] {
      var args: JSON = ["limit": 200]
      if liked { args["favorite"] = true }
      let data = try await list("music/" + kind + "/library_items", args)
      if !data.isEmpty { rows.append(Shelf(title, data)) }
    }
    return rows
  }
  func search(_ query: String) async throws -> [Shelf] {
    let data =
      try await api(
        "music/search",
        [
          "search_query": query, "limit": 40,
          "media_types": ["track", "artist", "album", "playlist"],
        ]) as? JSON
    return [("歌曲", "tracks"), ("歌手", "artists"), ("专辑", "albums"), ("歌单", "playlists")].compactMap {
      guard let items = data?[$0.1] as? [JSON], !items.isEmpty else { return nil }
      return Shelf($0.0, items)
    }
  }
  func open(_ item: Media) async throws -> [Shelf] {
    let path = "music/" + item.kind + "s/" + item.kind + "_tracks"
    let tracks = try await list(
      path,
      [
        "item_id": item.raw["item_id"] ?? "",
        "provider_instance_id_or_domain": item.raw["provider"] ?? "", "limit": 500,
      ])
    return [Shelf(item.name, tracks.filter { $0["media_type"] as? String == "track" })]
  }
  func artwork(_ item: Media, size: Int = 512) async -> UIImage? {
    guard let id = item.cover,
      let url = URL(
        string: "imageproxy/\(id)?size=\(size)&fmt=jpeg",
        relativeTo: base.appendingPathComponent(""))
    else { return nil }
    if let image = Self.images.object(forKey: url as NSURL) { return image }
    guard let (data, _) = try? await Self.network.data(from: url), let image = UIImage(data: data)
    else { return nil }
    Self.images.setObject(
      image, forKey: url as NSURL, cost: Int(image.size.width * image.size.height * 4))
    return image
  }
  static let images: NSCache<NSURL, UIImage> = {
    let c = NSCache<NSURL, UIImage>()
    c.totalCostLimit = 70_000_000
    return c
  }()
}

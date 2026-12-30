import Foundation

/// One cursor per shelf and QQ account. Focus and playback can await the same request.
@MainActor final class RecommendationFeed {
  typealias Page = (items: [Media], more: Bool)
  private let request: (Int) async throws -> Page
  private var page = 1
  private var seen = Set<String>()
  private var pending: Task<Void, Never>?
  private(set) var items = [Media]()
  private(set) var hasMore = true
  var onBrowse: (([Media]) -> Void)?
  var onPlayback: (([Media]) -> Void)?

  init(seed: [Media] = [], request: @escaping (Int) async throws -> Page) {
    self.request = request
    append(seed)
    if !seed.isEmpty { page = 2 }
  }

  private func append(_ candidates: [Media]) {
    let fresh = candidates.filter { item in
      guard item.kind == "track", !item.uri.isEmpty else { return false }
      return seen.insert(item.raw["item_id"] as? String ?? item.uri).inserted
    }
    guard !fresh.isEmpty else { return }
    items += fresh
    onBrowse?(fresh)
    onPlayback?(fresh)
  }

  func prefetch(near index: Int) {
    if index >= items.count - 4, hasMore, pending == nil {
      Task { [weak self] in
        guard let self, index >= self.items.count - 4 else { return }
        await self.next()
      }
    }
  }

  func next() async {
    guard hasMore else { return }
    if let pending { return await pending.value }
    let task = Task {
      defer { pending = nil }
      let start = items.count
      // QQ can return overlapping batches. Bound the work if the source stalls.
      for _ in 0..<3 {
        guard let batch = try? await request(page) else { return } // retry this page on next focus
        page += 1
        hasMore = batch.more
        append(batch.items)
        if items.count > start || !hasMore { return }
      }
      hasMore = false
    }
    pending = task
    await task.value
  }
}

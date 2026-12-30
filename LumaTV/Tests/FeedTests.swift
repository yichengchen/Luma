import Foundation

@main struct FeedTests {
  @MainActor static func main() async {
    func track(_ id: Int) -> Media {
      Media(raw: ["uri": "test://track/\(id)", "item_id": String(id)])
    }
    var requests = [Int]()
    let feed = RecommendationFeed { page in
      requests.append(page)
      try await Task.sleep(nanoseconds: 1_000_000)
      if requests.count == 2 { throw Failure("offline") }
      return ([track(page), track(page+1), track(page+1)], page < 3)
    }
    var shelf = [Media](), queue = [Media]()
    feed.onBrowse = { shelf += $0 }
    feed.onPlayback = { queue += $0 }
    async let first: Void = feed.next()
    async let second: Void = feed.next()
    _ = await (first, second)
    precondition(requests == [1] && shelf.count == 2)
    await feed.next()
    precondition(feed.hasMore && shelf.count == 2)
    await feed.next()
    feed.onPlayback = nil
    await feed.next()
    await feed.next()
    precondition(requests == [1,2,2,3] && !feed.hasMore)
    precondition(shelf.map(\.uri) == (1...4).map { track($0).uri })
    precondition(queue.count == 3)
    var batches = 0
    let repeated = RecommendationFeed(seed: [track(1)]) { _ in
      batches += 1
      return ([track(1)], true)
    }
    await repeated.next()
    precondition(batches == 3 && !repeated.hasMore && repeated.items.count == 1)
    print("Feed tests passed")
  }
}

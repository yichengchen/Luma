import Foundation

@main struct QualityTests {
  static func main() {
    precondition(StreamQuality(format: "FLAC")?.title == "无损 FLAC")
    precondition(StreamQuality(format: "mp3", estimatedBitRate: 320_150)?.title == "MP3 320K")
    precondition(StreamQuality(format: "mpeg", estimatedBitRate: 127_999)?.title == "MP3 128K")
    for rate: Float in [0, .nan, 192_000] {
      precondition(StreamQuality(format: "mp3", estimatedBitRate: rate)?.title == "MP3")
    }
    precondition(StreamQuality(format: nil) == nil)
    print("Quality tests passed")
  }
}

import ActivityKit
import Foundation

@available(iOS 16.1, *)
struct StriderRunAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var seconds: Int
        var distanceKm: Double
        var pace: String?
        var paused: Bool
        var timerStart: Date
    }
    var runID: String
}

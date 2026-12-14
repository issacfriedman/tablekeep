import Foundation

#if canImport(ActivityKit)
import ActivityKit

struct TablekeepTimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date?
        var pausedRemaining: TimeInterval?
        var isFinished: Bool
    }

    var timerID: UUID
    var label: String
    var recipeID: UUID?
}
#endif

#if canImport(AlarmKit)
import AlarmKit

@available(iOS 26.0, *)
struct TablekeepAlarmMetadata: AlarmMetadata {
    let label: String
    let recipeID: UUID?
}
#endif

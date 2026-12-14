import SwiftUI
import WidgetKit

@main
struct TablekeepLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        TablekeepTimerLiveActivity()
        if #available(iOS 26.0, *) {
            TablekeepAlarmLiveActivity()
        }
    }
}

import ActivityKit
import SwiftUI
import WidgetKit
#if canImport(AlarmKit)
import AlarmKit
#endif

private let timerOrange = Color(red: 0.94, green: 0.28, blue: 0.10)

struct TablekeepTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TablekeepTimerActivityAttributes.self) { context in
            TablekeepTimerLockScreen(
                label: context.attributes.label,
                endDate: context.state.endDate,
                pausedRemaining: context.state.pausedRemaining,
                isFinished: context.state.isFinished
            )
            .activityBackgroundTint(Color.black.opacity(0.9))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Tablekeep", systemImage: "timer")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(timerOrange)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    TablekeepTimerValue(
                        endDate: context.state.endDate,
                        pausedRemaining: context.state.pausedRemaining,
                        isFinished: context.state.isFinished,
                        compact: true
                    )
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.label)
                        .font(.headline)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(timerOrange)
            } compactTrailing: {
                TablekeepTimerValue(
                    endDate: context.state.endDate,
                    pausedRemaining: context.state.pausedRemaining,
                    isFinished: context.state.isFinished,
                    compact: true
                )
                .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: context.state.isFinished ? "bell.fill" : "timer")
                    .foregroundStyle(timerOrange)
            }
            .keylineTint(timerOrange)
        }
    }
}

private struct TablekeepTimerLockScreen: View {
    let label: String
    let endDate: Date?
    let pausedRemaining: TimeInterval?
    let isFinished: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isFinished ? "bell.fill" : "timer")
                .font(.title2.weight(.semibold))
                .foregroundStyle(timerOrange)
                .frame(width: 42, height: 42)
                .background(timerOrange.opacity(0.16), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                    .font(.headline)
                    .lineLimit(1)
                Text(isFinished ? "Timer finished" : pausedRemaining == nil ? "Cooking timer" : "Timer paused")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            TablekeepTimerValue(
                endDate: endDate,
                pausedRemaining: pausedRemaining,
                isFinished: isFinished,
                compact: false
            )
        }
        .padding(16)
    }
}

private struct TablekeepTimerValue: View {
    let endDate: Date?
    let pausedRemaining: TimeInterval?
    let isFinished: Bool
    let compact: Bool

    var body: some View {
        Group {
            if isFinished {
                Text("Done")
            } else if let endDate {
                Text(timerInterval: Date.now...endDate, countsDown: true)
            } else if let pausedRemaining {
                Text(Self.duration(pausedRemaining))
            } else {
                Text("--:--")
            }
        }
        .font(compact ? .caption.monospacedDigit().weight(.bold) : .title3.monospacedDigit().weight(.bold))
        .foregroundStyle(isFinished ? timerOrange : .primary)
        .lineLimit(1)
    }

    private static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        if total >= 3_600 {
            return String(format: "%d:%02d:%02d", total / 3_600, (total % 3_600) / 60, total % 60)
        }
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
struct TablekeepAlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<TablekeepAlarmMetadata>.self) { context in
            TablekeepAlarmLockScreen(context: context)
                .activityBackgroundTint(Color.black.opacity(0.9))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Tablekeep", systemImage: "timer")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(timerOrange)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    AlarmTimerValue(mode: context.state.mode, compact: true)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.metadata?.label ?? "Kitchen timer")
                        .font(.headline)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(timerOrange)
            } compactTrailing: {
                AlarmTimerValue(mode: context.state.mode, compact: true)
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: context.state.mode.isAlert ? "bell.fill" : "timer")
                    .foregroundStyle(timerOrange)
            }
            .keylineTint(timerOrange)
        }
    }
}

@available(iOS 26.0, *)
private struct TablekeepAlarmLockScreen: View {
    let context: ActivityViewContext<AlarmAttributes<TablekeepAlarmMetadata>>

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: context.state.mode.isAlert ? "bell.fill" : "timer")
                .font(.title2.weight(.semibold))
                .foregroundStyle(timerOrange)
                .frame(width: 42, height: 42)
                .background(timerOrange.opacity(0.16), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(context.attributes.metadata?.label ?? "Kitchen timer")
                    .font(.headline)
                    .lineLimit(1)
                Text(context.state.mode.statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)
            AlarmTimerValue(mode: context.state.mode, compact: false)
        }
        .padding(16)
    }
}

@available(iOS 26.0, *)
private struct AlarmTimerValue: View {
    let mode: AlarmPresentationState.Mode
    let compact: Bool

    var body: some View {
        Group {
            switch mode {
            case .countdown(let countdown):
                Text(timerInterval: Date.now...countdown.fireDate, countsDown: true)
            case .paused(let paused):
                Text(Self.duration(paused.totalCountdownDuration - paused.previouslyElapsedDuration))
            case .alert:
                Text("Done")
            @unknown default:
                Text("--:--")
            }
        }
        .font(compact ? .caption.monospacedDigit().weight(.bold) : .title3.monospacedDigit().weight(.bold))
        .foregroundStyle(mode.isAlert ? timerOrange : .primary)
        .lineLimit(1)
    }

    private static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        if total >= 3_600 {
            return String(format: "%d:%02d:%02d", total / 3_600, (total % 3_600) / 60, total % 60)
        }
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

@available(iOS 26.0, *)
private extension AlarmPresentationState.Mode {
    var isAlert: Bool {
        if case .alert = self { return true }
        return false
    }

    var statusText: String {
        switch self {
        case .countdown: "Cooking timer"
        case .paused: "Timer paused"
        case .alert: "Timer finished"
        @unknown default: "Cooking timer"
        }
    }
}
#endif

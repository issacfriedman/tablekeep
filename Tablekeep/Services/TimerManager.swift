import Foundation
import Observation
import UserNotifications
import AVFoundation
#if canImport(ActivityKit)
import ActivityKit
#endif
#if canImport(AlarmKit)
import AlarmKit
import SwiftUI
#endif

struct KitchenTimer: Codable, Hashable, Identifiable {
    var id = UUID()
    var label: String
    var originalDuration: TimeInterval
    var endDate: Date?
    var pausedRemaining: TimeInterval?
    var recipeID: UUID?
    var stepID: UUID?
    var createdAt = Date()
    var usesSystemAlarm: Bool?

    var isRunning: Bool { endDate != nil }
    func remaining(at date: Date = Date()) -> TimeInterval {
        if let pausedRemaining { return max(0, pausedRemaining) }
        guard let endDate else { return 0 }
        return max(0, endDate.timeIntervalSince(date))
    }
    func isFinished(at date: Date = Date()) -> Bool { endDate.map { $0 <= date } ?? false }
}

@MainActor @Observable
final class TimerManager {
    static let shared = TimerManager()
    private(set) var timers: [KitchenTimer] = []
    var now = Date()
    var notificationStatus: UNAuthorizationStatus = .notDetermined
    private(set) var ringingTimerIDs: Set<UUID> = []
    private let storageKey = "tablekeep.kitchenTimers"
    private let alarmAudio = KitchenAlarmAudio()

    var ringingTimers: [KitchenTimer] { timers.filter { ringingTimerIDs.contains($0.id) } }
    var isRinging: Bool { !ringingTimerIDs.isEmpty }
    var systemAlarmsAuthorized: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return AlarmManager.shared.authorizationState == .authorized }
        #endif
        return false
    }

    private init() {
        if ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            UserDefaults.standard.removeObject(forKey: storageKey)
        } else if let data = UserDefaults.standard.data(forKey: storageKey), let decoded = try? JSONDecoder().decode([KitchenTimer].self, from: data) {
            timers = decoded
        }
        Task { await refreshNotificationStatus() }
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { Task { await observeSystemAlarms() } }
        #endif
        #if canImport(ActivityKit)
        Task { await reconcileLiveActivities() }
        #endif
    }

    func tick(at date: Date = Date()) {
        now = date
        let newlyFinished = timers.filter {
            $0.isFinished(at: date) && $0.usesSystemAlarm != true
        }.map(\.id)
        if !newlyFinished.isEmpty {
            ringingTimerIDs.formUnion(newlyFinished)
            alarmAudio.start()
            #if canImport(ActivityKit)
            for id in newlyFinished {
                if let timer = timers.first(where: { $0.id == id }) {
                    Task { await updateLiveActivity(for: timer) }
                }
            }
            #endif
        }
    }

    func start(label: String, duration: TimeInterval, recipeID: UUID? = nil, stepID: UUID? = nil) async {
        guard duration > 0 else { return }
        if let stepID, timers.contains(where: { $0.stepID == stepID }) { return }
        let effectiveDuration = testDurationOverride ?? duration
        var timer = KitchenTimer(label: label.isEmpty ? "Kitchen timer" : label, originalDuration: effectiveDuration,
                                 endDate: Date().addingTimeInterval(effectiveDuration), recipeID: recipeID, stepID: stepID)
        timers.append(timer)
        persist()
        let usesSystemAlarm = await schedule(timer)
        if let index = timers.firstIndex(where: { $0.id == timer.id }) {
            timers[index].usesSystemAlarm = usesSystemAlarm
            timer = timers[index]
            persist()
        }
        #if canImport(ActivityKit)
        if !usesSystemAlarm { Task { await startLiveActivity(for: timer) } }
        #endif
        await refreshNotificationStatus()
    }

    func pause(_ id: UUID) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        timers[index].pausedRemaining = timers[index].remaining(at: Date())
        timers[index].endDate = nil
        let timer = timers[index]
        ringingTimerIDs.remove(id)
        if timer.usesSystemAlarm == true {
            #if canImport(AlarmKit)
            if #available(iOS 26.0, *) { try? AlarmManager.shared.pause(id: id) }
            #endif
        } else {
            stopNotification(id)
            #if canImport(ActivityKit)
            Task { await updateLiveActivity(for: timer) }
            #endif
        }
        stopAudioIfPossible()
        persist()
    }

    func resume(_ id: UUID) async {
        guard let index = timers.firstIndex(where: { $0.id == id }), let remaining = timers[index].pausedRemaining, remaining > 0 else { return }
        timers[index].pausedRemaining = nil
        timers[index].endDate = Date().addingTimeInterval(remaining)
        if timers[index].usesSystemAlarm == true {
            #if canImport(AlarmKit)
            if #available(iOS 26.0, *) {
                do {
                    try AlarmManager.shared.resume(id: id)
                } catch {
                    timers[index].usesSystemAlarm = await schedule(timers[index])
                }
            } else {
                timers[index].usesSystemAlarm = await schedule(timers[index])
            }
            #else
            timers[index].usesSystemAlarm = await schedule(timers[index])
            #endif
        } else {
            timers[index].usesSystemAlarm = await schedule(timers[index])
            #if canImport(ActivityKit)
            if timers[index].usesSystemAlarm != true { await updateLiveActivity(for: timers[index]) }
            #endif
        }
        persist()
    }

    func cancel(_ id: UUID) {
        timers.removeAll { $0.id == id }
        ringingTimerIDs.remove(id)
        stopScheduledAlert(id)
        #if canImport(ActivityKit)
        Task { await endLiveActivity(id: id) }
        #endif
        stopAudioIfPossible()
        persist()
    }

    func stopAllRinging() {
        let ids = ringingTimerIDs
        ids.forEach(cancel)
    }

    func ring(_ id: UUID) {
        guard timers.contains(where: { $0.id == id && $0.usesSystemAlarm != true }) else { return }
        ringingTimerIDs.insert(id)
        alarmAudio.start()
    }

    func rename(_ id: UUID, to label: String) async {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        timers[index].label = label
        let timer = timers[index]
        persist()
        if timer.isRunning {
            timers[index].usesSystemAlarm = await schedule(timer)
            persist()
        }
        #if canImport(ActivityKit)
        if timers[index].usesSystemAlarm != true { await updateLiveActivity(for: timers[index]) }
        #endif
    }

    func refreshNotificationStatus() async {
        notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    @discardableResult
    private func schedule(_ timer: KitchenTimer) async -> Bool {
        guard let endDate = timer.endDate else { return false }
        let interval = endDate.timeIntervalSinceNow
        guard interval > 0 else { return false }
        stopScheduledAlert(timer.id)

        #if canImport(AlarmKit)
        if #available(iOS 26.0, *), await scheduleSystemAlarm(timer, endDate: endDate) {
            return true
        }
        #endif

        let settings = await UNUserNotificationCenter.current().notificationSettings()
        if settings.authorizationStatus == .notDetermined,
           !ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        }
        let content = UNMutableNotificationContent()
        content.title = "\(timer.label) is done"
        content.body = "Open Tablekeep to return to your cooking session."
        content.sound = .default
        content.categoryIdentifier = NotificationDelegate.timerCategory
        content.userInfo = [NotificationDelegate.timerIDKey: timer.id.uuidString]
        let request = UNNotificationRequest(identifier: timer.id.uuidString, content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false))
        try? await UNUserNotificationCenter.current().add(request)
        return false
    }

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    private func scheduleSystemAlarm(_ timer: KitchenTimer, endDate: Date) async -> Bool {
        guard !ProcessInfo.processInfo.arguments.contains("-ui-testing") else { return false }
        do {
            let manager = AlarmManager.shared
            let state = manager.authorizationState == .notDetermined
                ? try await manager.requestAuthorization()
                : manager.authorizationState
            guard state == .authorized else { return false }

            let title = LocalizedStringResource(stringLiteral: timer.label)
            let alert: AlarmPresentation.Alert
            if #available(iOS 26.1, *) {
                alert = AlarmPresentation.Alert(title: title)
            } else {
                let stop = AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill")
                alert = AlarmPresentation.Alert(title: title, stopButton: stop)
            }
            let pause = AlarmButton(text: "Pause", textColor: .orange, systemImageName: "pause.fill")
            let resume = AlarmButton(text: "Resume", textColor: .orange, systemImageName: "play.fill")
            let attributes = AlarmAttributes<TablekeepAlarmMetadata>(
                presentation: AlarmPresentation(
                    alert: alert,
                    countdown: AlarmPresentation.Countdown(title: title, pauseButton: pause),
                    paused: AlarmPresentation.Paused(title: "Timer paused", resumeButton: resume)
                ),
                metadata: TablekeepAlarmMetadata(label: timer.label, recipeID: timer.recipeID),
                tintColor: .orange
            )
            let configuration = AlarmManager.AlarmConfiguration<TablekeepAlarmMetadata>.timer(
                duration: endDate.timeIntervalSinceNow,
                attributes: attributes
            )
            _ = try await manager.schedule(id: timer.id, configuration: configuration)
            return true
        } catch {
            return false
        }
    }
    #endif

    private func stopScheduledAlert(_ id: UUID) {
        stopNotification(id)
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            try? AlarmManager.shared.stop(id: id)
            try? AlarmManager.shared.cancel(id: id)
        }
        #endif
    }

    private func stopNotification(_ id: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id.uuidString])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [id.uuidString])
    }

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    private func observeSystemAlarms() async {
        for await alarms in AlarmManager.shared.alarmUpdates {
            let activeIDs = Set(alarms.map(\.id))
            let completedIDs = timers.filter {
                $0.usesSystemAlarm == true && $0.isFinished() && !activeIDs.contains($0.id)
            }.map(\.id)
            guard !completedIDs.isEmpty else { continue }
            timers.removeAll { completedIDs.contains($0.id) }
            persist()
        }
    }
    #endif

    private func stopAudioIfPossible() {
        if ringingTimerIDs.isEmpty { alarmAudio.stop() }
    }

    private func persist() {
        UserDefaults.standard.set(try? JSONEncoder().encode(timers), forKey: storageKey)
    }

    #if canImport(ActivityKit)
    private func reconcileLiveActivities() async {
        let known = Dictionary(uniqueKeysWithValues: timers.map { ($0.id, $0) })
        for activity in Activity<TablekeepTimerActivityAttributes>.activities {
            guard let timer = known[activity.attributes.timerID], timer.usesSystemAlarm != true else {
                await activity.end(nil, dismissalPolicy: .immediate)
                continue
            }
            await updateLiveActivity(for: timer)
        }
        for timer in timers where timer.usesSystemAlarm != true && timer.remaining() > 0 {
            if !Activity<TablekeepTimerActivityAttributes>.activities.contains(where: { $0.attributes.timerID == timer.id }) {
                await startLiveActivity(for: timer)
            }
        }
    }

    private func startLiveActivity(for timer: KitchenTimer) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled,
              !Activity<TablekeepTimerActivityAttributes>.activities.contains(where: { $0.attributes.timerID == timer.id }) else { return }
        let attributes = TablekeepTimerActivityAttributes(timerID: timer.id, label: timer.label, recipeID: timer.recipeID)
        let state = TablekeepTimerActivityAttributes.ContentState(
            endDate: timer.endDate,
            pausedRemaining: timer.pausedRemaining,
            isFinished: timer.isFinished()
        )
        let content = ActivityContent(state: state, staleDate: timer.endDate)
        _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
    }

    private func updateLiveActivity(for timer: KitchenTimer) async {
        guard let activity = Activity<TablekeepTimerActivityAttributes>.activities.first(where: { $0.attributes.timerID == timer.id }) else {
            await startLiveActivity(for: timer)
            return
        }
        let state = TablekeepTimerActivityAttributes.ContentState(
            endDate: timer.endDate,
            pausedRemaining: timer.pausedRemaining,
            isFinished: timer.isFinished()
        )
        await activity.update(ActivityContent(state: state, staleDate: timer.endDate))
    }

    private func endLiveActivity(id: UUID) async {
        guard let activity = Activity<TablekeepTimerActivityAttributes>.activities.first(where: { $0.attributes.timerID == id }) else { return }
        await activity.end(nil, dismissalPolicy: .immediate)
    }
    #endif

    private var testDurationOverride: TimeInterval? {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-ui-testing"),
              let flag = arguments.firstIndex(of: "-timer-duration-override"),
              arguments.indices.contains(flag + 1),
              let value = TimeInterval(arguments[flag + 1]), value > 0 else { return nil }
        return value
    }
}

@MainActor
private final class KitchenAlarmAudio {
    private var player: AVAudioPlayer?

    func start() {
        guard player?.isPlaying != true else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            let player = try AVAudioPlayer(data: Self.alarmWaveData())
            player.numberOfLoops = -1
            player.volume = 1
            player.prepareToPlay()
            player.play()
            self.player = player
        } catch {
            AudioServicesPlayAlertSound(SystemSoundID(1005))
        }
    }

    func stop() {
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private static func alarmWaveData() -> Data {
        let sampleRate = 44_100
        let duration = 1.4
        let frameCount = Int(Double(sampleRate) * duration)
        var samples = [Int16]()
        samples.reserveCapacity(frameCount)
        for frame in 0..<frameCount {
            let time = Double(frame) / Double(sampleRate)
            let pulse = (time < 0.28 || (time > 0.42 && time < 0.70)) ? 1.0 : 0.0
            let envelope = min(1, time * 25) * min(1, max(0, duration - time) * 20)
            let tone = sin(2 * .pi * 880 * time) * 0.72 + sin(2 * .pi * 1320 * time) * 0.22
            samples.append(Int16(max(-1, min(1, tone * pulse * envelope)) * Double(Int16.max)))
        }

        let dataSize = samples.count * MemoryLayout<Int16>.size
        var data = Data()
        func appendASCII(_ value: String) { data.append(contentsOf: value.utf8) }
        func appendUInt32(_ value: UInt32) { var little = value.littleEndian; withUnsafeBytes(of: &little) { data.append(contentsOf: $0) } }
        func appendUInt16(_ value: UInt16) { var little = value.littleEndian; withUnsafeBytes(of: &little) { data.append(contentsOf: $0) } }
        appendASCII("RIFF"); appendUInt32(UInt32(36 + dataSize)); appendASCII("WAVEfmt ")
        appendUInt32(16); appendUInt16(1); appendUInt16(1); appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 2)); appendUInt16(2); appendUInt16(16); appendASCII("data")
        appendUInt32(UInt32(dataSize))
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }
}

extension TimeInterval {
    var clockString: String {
        let value = max(0, Int(self.rounded(.up)))
        let hours = value / 3600
        let minutes = (value % 3600) / 60
        let seconds = value % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, seconds) : String(format: "%02d:%02d", minutes, seconds)
    }
}

import AppIntents
import SwiftData
import WidgetKit
import UserNotifications
import KadaiCore

/// ウィジェットの丸ボタンを押したときに動く処理。アプリを開かずに、その提出物を完了にする。
///
/// App Intent(アプリの外から呼べる「操作」)という仕組みで作っている。
/// iOS 17 から、ウィジェットのボタンにこの操作をつなげられるようになった。
struct CompleteAssignmentIntent: AppIntent {
    static let title: LocalizedStringResource = "提出物を完了にする"
    /// ショートカットアプリには出さない(ウィジェットのボタン専用)
    static let isDiscoverable = false

    @Parameter(title: "提出物の ID")
    var taskID: String

    init() {}

    init(taskID: String) {
        self.taskID = taskID
    }

    func perform() async throws -> some IntentResult {
        guard let container = SharedStore.makeContainer() else { return .result() }
        // ウィジェットとアプリは同じデータベース(App Group の共有フォルダ)を使っている
        let context = ModelContext(container)
        let pending = (try? context.fetch(FetchDescriptor<Assignment>(predicate: #Predicate { $0.isDone == false }))) ?? []
        guard let target = pending.first(where: { $0.key == taskID }) else { return .result() }
        target.isDone = true
        target.completedAt = .now
        try? context.save()

        // この提出物の通知を取り消す(予約中のものと、通知センターに残っているもの)。
        // 毎晩のまとめ通知の文面は、次にアプリを開いたときに作り直される
        let center = UNUserNotificationCenter.current()
        let prefix = NotificationPlanner.individualPrefix + taskID + "-"
        let pendingIDs = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pendingIDs)
        let deliveredIDs = await center.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix(prefix) }
        center.removeDeliveredNotifications(withIdentifiers: deliveredIDs)

        // アイコンの数字を 1 つ減らす(設定でオフなら 0 のまま)
        let badgeEnabled = AppGroup.defaults.object(forKey: "badgeEnabled") as? Bool ?? true
        try? await center.setBadgeCount(badgeEnabled ? pending.count - 1 : 0)

        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

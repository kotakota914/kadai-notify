import Foundation

/// 一覧での分け方。締め切りまでの近さで 5 つに分ける。
/// 「もっと先」は初期状態で畳んでおき、急ぎのものが埋もれないようにする。
public enum ListBucket: Int, CaseIterable, Comparable, Sendable {
    case overdue, today, tomorrow, week, far

    public var title: String {
        switch self {
        case .overdue: return "期限切れ"
        case .today: return "今日"
        case .tomorrow: return "明日"
        case .week: return "7 日以内"
        case .far: return "もっと先"
        }
    }

    public static func < (lhs: ListBucket, rhs: ListBucket) -> Bool { lhs.rawValue < rhs.rawValue }

    /// 締め切りがどの分け方に入るか。明後日〜soonDays 日後までが「7 日以内」、それより先が「もっと先」。
    /// 日数は日付で数える(今日が月曜なら、来週の月曜 23:59 までが 7 日以内)。
    public static func bucket(for due: Date, now: Date, calendar: Calendar, soonDays: Int = 7) -> ListBucket {
        switch DueGroup.group(for: due, now: now, calendar: calendar) {
        case .overdue: return .overdue
        case .today: return .today
        case .tomorrow: return .tomorrow
        case .later:
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                               to: calendar.startOfDay(for: due)).day ?? Int.max
            return days <= soonDays ? .week : .far
        }
    }
}

/// 一覧の並び順
public enum ListOrder: String, CaseIterable, Sendable {
    case deadline   // 締め切りが近い順
    case rank       // ランクが高い順(S → A → B → C → なし)。同じランクなら締め切りが近い順

    public var label: String {
        switch self {
        case .deadline: return "締め切りが近い順"
        case .rank: return "ランクが高い順"
        }
    }

    /// a が b より先に並ぶなら true
    public func areInOrder(rankA: AssignmentRank?, dueA: Date, rankB: AssignmentRank?, dueB: Date) -> Bool {
        if self == .rank, rankA != rankB {
            // ランクを付けていないものは最後
            guard let rankA else { return false }
            guard let rankB else { return true }
            return rankA < rankB
        }
        return dueA < dueB
    }
}

/// サブタスク(提出物を小分けにした作業 1 つ)。例: 「資料集め」「下書き」「提出」
public struct Subtask: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var isDone: Bool

    public init(id: UUID = UUID(), title: String, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }

    /// 進み具合。例: 4 つのうち 2 つ終わっていれば (done: 2, total: 4)
    public static func progress(_ list: [Subtask]) -> (done: Int, total: Int) {
        (list.filter(\.isDone).count, list.count)
    }

    /// 保存する前の整理: 前後の空白を取り、名前が空のものは捨てる
    public static func cleaned(_ list: [Subtask]) -> [Subtask] {
        list.compactMap { item in
            let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return title.isEmpty ? nil : Subtask(id: item.id, title: title, isDone: item.isDone)
        }
    }

    // 保存用(JSON)。1 つもなければ nil にして、項目ごと「なし」にする
    public static func encodeList(_ list: [Subtask]) -> Data? {
        list.isEmpty ? nil : try? JSONEncoder().encode(list)
    }

    public static func decodeList(_ data: Data?) -> [Subtask] {
        guard let data, let list = try? JSONDecoder().decode([Subtask].self, from: data) else { return [] }
        return list
    }
}

/// Web ページのアドレス(提出先の URL など)の確認
public enum WebLink {
    /// 入力された文字が Web ページのアドレスとして使えるなら、前後の空白を除いたものを返す。
    /// 「http://」「https://」で始まり、ホスト名(example.com の部分)があるものだけを通す。
    /// それ以外(アプリを開く特別なアドレスなど)は、思わぬ動きを避けるため受け付けない。
    public static func validURL(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty else { return nil }
        return trimmed
    }
}

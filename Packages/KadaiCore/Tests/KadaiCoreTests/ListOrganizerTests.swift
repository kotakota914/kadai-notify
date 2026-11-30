import XCTest
@testable import KadaiCore

final class ListBucketTests: XCTestCase {
    let now = at(2026, 11, 30, 12, 0)   // 月曜 12:00

    func bucket(_ due: Date) -> ListBucket { ListBucket.bucket(for: due, now: now, calendar: tokyo) }

    func testNearDeadlinesKeepTheirGroups() {
        XCTAssertEqual(bucket(at(2026, 11, 30, 9, 0)), .overdue)
        XCTAssertEqual(bucket(at(2026, 11, 30, 23, 0)), .today)
        XCTAssertEqual(bucket(at(2026, 12, 1, 8, 50)), .tomorrow)
    }

    func testWithinSevenDaysCountsCalendarDays() {
        XCTAssertEqual(bucket(at(2026, 12, 2, 0, 0)), .week)
        // 7 日後(来週の月曜)は、夜遅くでも「7 日以内」
        XCTAssertEqual(bucket(at(2026, 12, 7, 23, 59)), .week)
        // 8 日後からは「もっと先」
        XCTAssertEqual(bucket(at(2026, 12, 8, 0, 0)), .far)
        XCTAssertEqual(bucket(at(2027, 1, 31, 23, 59)), .far)
    }

    func testTitlesAndOrder() {
        XCTAssertEqual(ListBucket.allCases.map(\.title), ["期限切れ", "今日", "明日", "7 日以内", "もっと先"])
        XCTAssertEqual([ListBucket.far, .overdue, .week].sorted(), [.overdue, .week, .far])
    }
}

final class ListOrderTests: XCTestCase {
    let early = at(2026, 12, 1), late = at(2026, 12, 20)

    func testDeadlineOrderIgnoresRank() {
        XCTAssertTrue(ListOrder.deadline.areInOrder(rankA: nil, dueA: early, rankB: .s, dueB: late))
        XCTAssertFalse(ListOrder.deadline.areInOrder(rankA: .s, dueA: late, rankB: nil, dueB: early))
    }

    func testRankOrderPutsHigherRankFirstAndUnrankedLast() {
        XCTAssertTrue(ListOrder.rank.areInOrder(rankA: .s, dueA: late, rankB: .a, dueB: early))
        XCTAssertTrue(ListOrder.rank.areInOrder(rankA: .c, dueA: late, rankB: nil, dueB: early))
        XCTAssertFalse(ListOrder.rank.areInOrder(rankA: nil, dueA: early, rankB: .c, dueB: late))
        // 同じランクなら締め切りが近い順
        XCTAssertTrue(ListOrder.rank.areInOrder(rankA: .a, dueA: early, rankB: .a, dueB: late))
        XCTAssertTrue(ListOrder.rank.areInOrder(rankA: nil, dueA: early, rankB: nil, dueB: late))
    }

    func testSortingWithRankOrder() {
        let items: [(String, AssignmentRank?, Date)] = [("なし早", nil, early), ("B遅", .b, late), ("S遅", .s, late), ("B早", .b, early)]
        let sorted = items.sorted { ListOrder.rank.areInOrder(rankA: $0.1, dueA: $0.2, rankB: $1.1, dueB: $1.2) }
        XCTAssertEqual(sorted.map(\.0), ["S遅", "B早", "B遅", "なし早"])
    }
}

final class SubtaskTests: XCTestCase {
    func testProgress() {
        let list = [Subtask(title: "資料集め", isDone: true), Subtask(title: "下書き", isDone: true), Subtask(title: "提出")]
        XCTAssertEqual(Subtask.progress(list).done, 2)
        XCTAssertEqual(Subtask.progress(list).total, 3)
        XCTAssertEqual(Subtask.progress([]).total, 0)
    }

    func testCleanedDropsBlankTitles() {
        let list = [Subtask(title: "  下書き "), Subtask(title: "   "), Subtask(title: "")]
        XCTAssertEqual(Subtask.cleaned(list).map(\.title), ["下書き"])
    }

    func testEncodeDecodeRoundTrip() {
        let list = [Subtask(title: "資料集め", isDone: true), Subtask(title: "提出")]
        XCTAssertEqual(Subtask.decodeList(Subtask.encodeList(list)), list)
        // 1 つもなければ、保存する値そのものを「なし」にする
        XCTAssertNil(Subtask.encodeList([]))
        XCTAssertEqual(Subtask.decodeList(nil), [])
        XCTAssertEqual(Subtask.decodeList(Data("壊れたデータ".utf8)), [])
    }
}

final class WebLinkTests: XCTestCase {
    func testValidURLAcceptsOnlyWebAddresses() {
        XCTAssertEqual(WebLink.validURL("  https://example.com/submit?id=1 "), "https://example.com/submit?id=1")
        XCTAssertEqual(WebLink.validURL("http://example.com"), "http://example.com")
        XCTAssertNil(WebLink.validURL("example.com"))
        XCTAssertNil(WebLink.validURL("tel:0123456789"))
        XCTAssertNil(WebLink.validURL("javascript:alert(1)"))
        XCTAssertNil(WebLink.validURL("https://"))
        XCTAssertNil(WebLink.validURL(""))
    }
}

final class GanttMarkerTests: XCTestCase {
    func testMarkerOffset() {
        let start = at(2026, 11, 27)
        XCTAssertEqual(GanttLayout.markerOffset(date: at(2026, 11, 30, 12, 0), rangeStart: start, rangeDays: 28), 3.5)
        XCTAssertEqual(GanttLayout.markerOffset(date: start, rangeStart: start, rangeDays: 28), 0)
        // 表示範囲の外は nil
        XCTAssertNil(GanttLayout.markerOffset(date: at(2026, 11, 26), rangeStart: start, rangeDays: 28))
        XCTAssertNil(GanttLayout.markerOffset(date: at(2027, 1, 10), rangeStart: start, rangeDays: 28))
    }
}

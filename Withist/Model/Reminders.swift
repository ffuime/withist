import Observation
import SwiftData
import SwiftUI
import UserNotifications

/// 画面の外から、項目の詳細を開く
@MainActor @Observable
final class Router {
    static let shared = Router()
    var open: UUID?
    /// 招待のリンクから受け取ったコード
    var invite: String?
    /// いま開いている詳細
    @ObservationIgnored var shown: UUID?
    /// 開いている詳細が相手に消されたので、閉じる
    var close = false
}

/// 日付の通知。サーバーは使わず、端末の中で予約する
@MainActor
enum Reminders {
    static let timeKey = "reminder.minutes"
    /// 何も設定していないときは朝9時
    static let defaultTime = 9 * 60
    static let choices = [0, 1, 3, 7, 14, 30]
    /// iOSが予約を受け付けるのは64件まで
    private static let limit = 64
    private static let delegate = Delegate()

    static func label(_ days: Int) -> String {
        switch days {
        case 0: "当日"
        case 7: "1週間前"
        case 14: "2週間前"
        case 30: "30日前"
        default: "\(days)日前"
        }
    }

    static func start() { UNUserNotificationCenter.current().delegate = delegate }

    /// まだ聞いていなければ許可を求める。通知できるなら true
    static func authorize() async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        case .denied: return false
        default: return true
        }
    }

    struct Plan: Hashable {
        let id: UUID, title: String, kind: Kind, date: Date, days: Int, yearly: Bool

        init?(_ item: Item) {
            guard let date = item.date, let days = item.reminderDays, !item.isAchieved else { return nil }
            id = item.id
            title = item.title
            kind = item.kind
            self.date = date
            self.days = days
            yearly = item.repeatsYearly
        }

        /// 次に知らせる時刻と、その日付。もう来ないなら nil
        func next(after now: Date, minutes: Int, calendar: Calendar = .current) -> Date? {
            func fire(_ day: Date) -> Date? {
                calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: day))
                    .flatMap { calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: $0) }
            }
            guard yearly else { return fire(date).flatMap { $0 > now ? $0 : nil } }
            let day = calendar.dateComponents([.month, .day], from: date)
            let year = max(calendar.component(.year, from: now), calendar.component(.year, from: date))
            // 30日前の通知は年をまたぐので、翌々年まで見る
            return (year...year + 2).lazy.compactMap { year -> Date? in
                guard let first = calendar.date(from: DateComponents(year: year, month: day.month, day: 1)),
                      let length = calendar.range(of: .day, in: .month, for: first)?.count else { return nil }
                // 2月29日は、ない年には28日にする
                return calendar.date(byAdding: .day, value: min(day.day ?? 1, length) - 1, to: first).flatMap(fire)
            }.first { $0 > now }
        }

        var message: String {
            switch days {
            case 0: kind == .wish ? "今日が予定日です。" : "今日です。"
            case 1: kind == .wish ? "明日が予定日です。" : "明日です。"
            default: kind == .wish ? "予定日まであと\(days)日です。" : "あと\(days)日です。"
            }
        }
    }

    /// 予約をすべて作り直す
    static func schedule(_ plans: [Plan], minutes: Int) async {
        let center = UNUserNotificationCenter.current()
        let now = Date()
        let coming = plans.compactMap { plan in plan.next(after: now, minutes: minutes).map { (plan, $0) } }
            .sorted { $0.1 < $1.1 }
            .prefix(limit)
        center.removeAllPendingNotificationRequests()
        for (plan, date) in coming {
            let content = UNMutableNotificationContent()
            content.title = plan.title
            content.body = plan.message
            content.sound = .default
            content.userInfo = ["item": plan.id.uuidString]
            // 毎年のものは、アプリを1年開かなくても続くようにくり返す
            let parts: Set<Calendar.Component> = plan.yearly ? [.month, .day, .hour, .minute] : [.year, .month, .day, .hour, .minute]
            let trigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents(parts, from: date), repeats: plan.yearly)
            try? await center.add(UNNotificationRequest(identifier: plan.id.uuidString, content: content, trigger: trigger))
            if Task.isCancelled { return }
        }
    }

    private final class Delegate: NSObject, UNUserNotificationCenterDelegate {
        // async 版は、完了の知らせがメインスレッド以外から届いて落ちることがあるので使わない
        func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                    withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
            done([.banner, .list, .sound])
        }

        func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                    withCompletionHandler done: @escaping () -> Void) {
            let id = (response.notification.request.content.userInfo["item"] as? String).flatMap { UUID(uuidString: $0) }
            Task { @MainActor in Router.shared.open = id }
            done()
        }
    }

    #if DEBUG
    /// 日付の計算を、起動時に見本データと一緒に確かめる
    static func check() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date { calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }
        func next(_ date: Date, _ days: Int, _ yearly: Bool, now: Date) -> Date? {
            let item = Item(kind: .precious, title: "", date: date)
            item.reminderDays = days
            item.repeatsYearly = yearly
            return Plan(item)!.next(after: now, minutes: 540, calendar: calendar)
        }
        precondition(next(at(2027, 3, 10), 0, false, now: at(2027, 3, 10, 8)) == at(2027, 3, 10, 9))
        precondition(next(at(2027, 3, 10), 0, false, now: at(2027, 3, 10, 9)) == nil)
        precondition(next(at(2020, 3, 10), 1, true, now: at(2027, 3, 9, 10)) == at(2028, 3, 9, 9))
        precondition(next(at(2020, 1, 5), 7, true, now: at(2027, 6, 1)) == at(2027, 12, 29, 9))
        precondition(next(at(2020, 1, 5), 7, true, now: at(2027, 12, 30)) == at(2028, 12, 29, 9))
        precondition(next(at(2024, 2, 29), 0, true, now: at(2027, 1, 1)) == at(2027, 2, 28, 9))
        precondition(next(at(2024, 2, 29), 0, true, now: at(2028, 1, 1)) == at(2028, 2, 29, 9))
        precondition(next(at(2030, 5, 1), 0, true, now: at(2027, 1, 1)) == at(2030, 5, 1, 9))
    }
    #endif
}

/// 項目や時刻が変わるたびに、予約を合わせる
struct ReminderSync: View {
    @Query(filter: #Predicate<Item> { $0.reminderDays != nil }) private var items: [Item]
    @AppStorage(Reminders.timeKey) private var minutes = Reminders.defaultTime
    @Environment(\.scenePhase) private var phase

    private struct Key: Hashable { let plans: [Reminders.Plan], minutes: Int, isActive: Bool }

    var body: some View {
        let key = Key(plans: items.compactMap(Reminders.Plan.init), minutes: minutes, isActive: phase == .active)
        Color.clear.task(id: key) {
            guard key.isActive else { return }
            // 相手が日付を入れた項目も知らせられるように、まだなら許可を求める
            if items.contains(where: { $0.authorID != Profile.id }) { _ = await Reminders.authorize() }
            await Reminders.schedule(key.plans, minutes: key.minutes)
        }
    }
}

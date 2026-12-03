import AppKit
import SwiftUI
import UserNotifications
import Newtv1Core

@MainActor
final class AlertStore: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    struct Item: Codable, Identifiable {
        let id: UUID
        var schedule: AlertSchedule
        var snoozedUntil: Date?
        var identifiers: [String] { (0..<7).map { "newtv1.alert.\(id).\($0)" } + ["newtv1.alert.\(id).snooze"] }
    }
    @Published private(set) var items: [Item] = []
    @Published private(set) var message = "Alerts are delivered by macOS notifications."
    private let center = UNUserNotificationCenter.current()
    override init() {
        super.init()
        items = UserDefaults.standard.data(forKey: "newtAlerts").flatMap { try? JSONDecoder().decode([Item].self, from: $0) } ?? []
        center.delegate = self
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
    func perform(_ command: AlertCommand) async throws -> String {
        switch command {
        case .show: return items.isEmpty ? "No Newtv1 alerts saved." : items.map { $0.schedule.summary }.joined(separator: "\n")
        case .cancel(let title):
            let item = try match(title)
            center.removePendingNotificationRequests(withIdentifiers: item.identifiers)
            center.removeDeliveredNotifications(withIdentifiers: item.identifiers)
            items.removeAll { $0.id == item.id }; save()
            return "Cancelled Newtv1 alert “\(item.schedule.title)”."
        case .snooze(let title, let minutes):
            guard (1...1440).contains(minutes) else { throw Newtv1Failure("Snooze must be 1–1440 minutes.") }
            let item = try match(title)
            try await authorize()
            let date = Date().addingTimeInterval(Double(minutes * 60))
            let request = UNNotificationRequest(identifier: "newtv1.alert.\(item.id).snooze", content: content(item.schedule.title), trigger: UNTimeIntervalNotificationTrigger(timeInterval: Double(minutes * 60), repeats: false))
            try await center.add(request)
            center.removeDeliveredNotifications(withIdentifiers: item.identifiers)
            if item.schedule.repetition == .once {
                center.removePendingNotificationRequests(withIdentifiers: Array(item.identifiers.prefix(7)))
            }
            if let index = items.firstIndex(where: { $0.id == item.id }) { items[index].snoozedUntil = date; save() }
            return "Snoozed “\(item.schedule.title)” until \(date.formatted()). Repeating schedules keep their regular time."
        case .create(let schedule):
            guard schedule.date > Date(), schedule.date.timeIntervalSinceNow <= 31_536_000, !schedule.title.isEmpty, schedule.title.count <= 200, TimeZone(identifier: schedule.timeZone) != nil else { throw Newtv1Failure("Choose an alert within the next year with a valid title and time zone.") }
            guard items.count < 10 else { throw Newtv1Failure("Keep up to ten Newtv1 alerts. Cancel an old alert first.") }
            guard !items.contains(where: { $0.schedule.title.localizedCaseInsensitiveCompare(schedule.title) == .orderedSame }) else { throw Newtv1Failure("An alert with this title exists. Cancel it first or choose another title.") }
            try await authorize()
            let item = Item(id: UUID(), schedule: schedule)
            var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: schedule.timeZone)!
            let weekdays: [Int?] = schedule.repetition == .weekdays ? (2...6).map { Optional($0) } : [nil]
            do {
                for (index, weekday) in weekdays.enumerated() {
                    var components = calendar.dateComponents(schedule.repetition == .once ? [.year, .month, .day, .hour, .minute, .second] : [.hour, .minute, .second], from: schedule.date)
                    components.timeZone = calendar.timeZone; components.calendar = calendar; components.weekday = weekday
                    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: schedule.repetition != .once)
                    guard trigger.nextTriggerDate() != nil else { throw Newtv1Failure("macOS could not resolve this notification date.") }
                    try await center.add(UNNotificationRequest(identifier: item.identifiers[index], content: content(schedule.title), trigger: trigger))
                }
                let accepted = Set(await center.pendingNotificationRequests().map(\.identifier))
                guard item.identifiers.prefix(weekdays.count).allSatisfy(accepted.contains) else { throw Newtv1Failure("macOS did not retain every requested notification. No alert was saved; try again after checking Notifications settings.") }
            } catch { center.removePendingNotificationRequests(withIdentifiers: item.identifiers); throw error }
            items.append(item); save()
            return "Scheduled Newtv1 alert: " + schedule.summary
        }
    }
    func nextDate(for item: Item, now: Date = Date()) -> Date? {
        if item.schedule.repetition == .once, let snooze = item.snoozedUntil { return snooze > now ? snooze : nil }
        let dates = [item.schedule.next(after: now), item.snoozedUntil.flatMap { $0 > now ? $0 : nil }].compactMap { $0 }
        return dates.min()
    }
    private func match(_ title: String) throws -> Item {
        let matches = items.filter { $0.schedule.title.localizedCaseInsensitiveCompare(title.trimmingCharacters(in: .whitespaces)) == .orderedSame }
        guard matches.count == 1, let item = matches.first else { throw Newtv1Failure("Name one saved Newtv1 alert exactly. Say “show alerts” to view titles.") }
        return item
    }
    private func authorize() async throws {
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional { return }
        guard settings.authorizationStatus == .notDetermined else {
            throw Newtv1Failure("Allow Newtv1 notifications in System Settings → Notifications before scheduling an alert.")
        }
        guard try await center.requestAuthorization(options: [.alert, .sound]) else { throw Newtv1Failure("Allow Newtv1 notifications in System Settings → Notifications before scheduling an alert.") }
    }
    private func content(_ title: String) -> UNMutableNotificationContent {
        let value = UNMutableNotificationContent(); value.title = title; value.body = "Newtv1 reminder"; value.sound = .default
        return value
    }
    private func save() { if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: "newtAlerts") }; message = "Notifications follow your Mac’s Focus, sound, and sleep settings." }
}

struct AlertListView: View {
    @ObservedObject var store: AlertStore
    @ObservedObject var model: AppModel
    var limit = 10
    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: 10) {
                if !store.items.isEmpty {
                    Text("ALERTS").font(.system(size: 9, weight: .semibold)).tracking(1.5).foregroundStyle(.orange)
                    ForEach(store.items.sorted { (store.nextDate(for: $0, now: context.date) ?? $0.schedule.date) < (store.nextDate(for: $1, now: context.date) ?? $1.schedule.date) }.prefix(limit)) { item in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.schedule.title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                            if let date = store.nextDate(for: item, now: context.date) {
                                Text(date, format: .dateTime.month(.abbreviated).day().hour().minute()).font(.system(size: 10)).foregroundStyle(.secondary)
                            } else { Text("Due · check Notification Center").font(.system(size: 10)).foregroundStyle(.orange) }
                            HStack {
                                Text(item.schedule.repetition.rawValue.capitalized).foregroundStyle(.secondary)
                                Spacer()
                                Button("Snooze 10m") { model.submit("snooze alert \(item.schedule.title) for ten minutes") }
                                Button("Cancel") { model.submit("cancel alert \(item.schedule.title)") }
                            }.font(.system(size: 10)).buttonStyle(.plain).disabled(model.busy || model.pending != nil)
                        }.padding(10).background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                    }
                    Text(store.message).font(.system(size: 9)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

import Foundation
import UserNotifications

// 개인일정(PlanEvent) 로컬 알림 스케줄러.
// event.reminderDate(절대 시각)에 발화. nil이면 알림 없음.
enum NotificationScheduler {
    private static func identifier(for id: UUID) -> String { "planevent.reminder.\(id.uuidString)" }

    private static func fireDate(for event: PlanEvent) -> Date? {
        event.reminderDate
    }

    // 사용자가 알림을 켜는 즉시 권한을 요청한다.
    // (미결정일 때만 시스템 팝업. 이 호출이 있어야 앱이 iOS '설정 → 알림' 목록에 등록된다.)
    static func requestAuthorizationIfNeeded() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
            }
        }
    }

    static func schedule(for event: PlanEvent) {
        let id = identifier(for: event.id)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let fire = fireDate(for: event), fire > Date() else { return }
        // 값 캡처(백그라운드 콜백에서 SwiftData 모델 접근 최소화)
        let title = event.title
        let body = event.note.isEmpty ? event.timeText : event.note
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                addRequest(id: id, fire: fire, title: title, body: body)
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    if granted { addRequest(id: id, fire: fire, title: title, body: body) }
                }
            default: break
            }
        }
    }

    private static func addRequest(id: String, fire: Date, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let interval = max(fire.timeIntervalSinceNow, 1)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func cancel(eventID: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier(for: eventID)])
    }

    static func cancel(eventIDs: [UUID]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: eventIDs.map { identifier(for: $0) })
    }

    // 앱 시작 시 재조정: 알림이 설정된 이벤트를 다시 예약(재설치·재부팅 후 유실 대비)
    static func reconcile(events: [PlanEvent]) {
        for e in events where e.reminderDate != nil { schedule(for: e) }
    }
}

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                 withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}

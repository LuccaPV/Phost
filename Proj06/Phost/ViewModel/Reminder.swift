//
//  Reminder.swift
//  Phost
//

import UserNotifications

/// Lembrete local para quem deixou fotos sem escolher.
enum Reminder {
    private static let id = "phost.reminder.pending-photos"
    private static let delay: TimeInterval = 3 * 24 * 60 * 60 // 3 dias

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, error in
            if let error { print("Erro ao pedir permissão de notificação: \(error.localizedDescription)") }
        }
    }

    /// Agenda o lembrete para daqui a 3 dias, falando do catálogo com mais fotos sem escolher.
    /// Agendar de novo substitui o anterior (mesmo id).
    static func schedule(catalogTitle: String, pendingPhotos: Int) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "“\(catalogTitle)” is waiting for you")
        content.body = String(localized: "\(pendingPhotos) photos still to choose")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}

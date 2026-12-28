import Foundation
import SwiftUI

func widgetDayKey(_ date: Date) -> String {
    let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return String(
        format: "%04d-%02d-%02d",
        components.year ?? 0,
        components.month ?? 0,
        components.day ?? 0
    )
}

enum ScoreRingColor {
    static func color(for score: Double) -> Color {
        let value = min(max(score, 0), 1)

        if value < 0.5 {
            let progress = value / 0.5
            return Color(
                red: 0.95 + 0.05 * progress,
                green: 0.18 + 0.52 * progress,
                blue: 0.12 + 0.02 * progress
            )
        }

        let progress = (value - 0.5) / 0.5
        return Color(
            red: 1.0 - 0.78 * progress,
            green: 0.70 + 0.16 * progress,
            blue: 0.14 + 0.20 * progress
        )
    }
}

struct WidgetSnapshot: Codable {
    var healthEnabled: Bool
    var stepsRemaining: Double
    var caloriesRemaining: Double
    var sleepSeconds: TimeInterval
    var monthScores: [String: Double]
    var updatedAt: Date

    static let empty = WidgetSnapshot(
        healthEnabled: false,
        stepsRemaining: 0,
        caloriesRemaining: 0,
        sleepSeconds: 0,
        monthScores: [:],
        updatedAt: .now
    )
}

enum SharedWidgetData {
    static let appGroup = "group.de.glut.fitness"
    private static let key = "widgetSnapshot"

    static func save(_ snapshot: WidgetSnapshot) throws {
        guard let defaults = UserDefaults(suiteName: appGroup) else {
            throw CocoaError(.fileWriteUnknown)
        }
        defaults.set(try JSONEncoder().encode(snapshot), forKey: key)
    }

    static func load() -> WidgetSnapshot {
        guard
            let defaults = UserDefaults(suiteName: appGroup),
            let data = defaults.data(forKey: key),
            let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        else {
            return .empty
        }
        return snapshot
    }
}

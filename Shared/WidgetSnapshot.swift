import Foundation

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

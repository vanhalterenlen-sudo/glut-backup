import Foundation
import HealthKit
import Observation
import WidgetKit

enum Source: String, Codable, CaseIterable {
    case manual = "Selbst eintragen"
    case steps = "Schritte"
    case kcal = "Aktive Kalorien"
    case minutes = "Trainingsminuten"

    var healthType: HKQuantityTypeIdentifier? {
        switch self {
        case .manual: nil
        case .steps: .stepCount
        case .kcal: .activeEnergyBurned
        case .minutes: .appleExerciseTime
        }
    }

    var healthUnit: HKUnit? {
        switch self {
        case .manual: nil
        case .steps: .count()
        case .kcal: .kilocalorie()
        case .minutes: .minute()
        }
    }
}

struct Goal: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var target: Double
    var unit: String
    var source: Source
}

struct Entry: Codable {
    var value: Double
    var target: Double
}

enum GoalKind {
    case steps, kcal, minutes
}

@MainActor
@Observable
final class Store {
    var goals: [Goal] = load("goals") ?? [
        Goal(name: "Schritte", target: 8000, unit: "Schritte", source: .steps),
        Goal(name: "Kalorien", target: 500, unit: "kcal", source: .kcal),
        Goal(name: "Ausdauer", target: 30, unit: "Min.", source: .minutes)
    ] {
        didSet { save(goals, "goals") }
    }

    var history: [String: [String: Entry]] = load("history") ?? [:] {
        didSet { save(history, "history") }
    }

    var healthEnabled: Bool = load("healthEnabled") ?? false {
        didSet {
            save(healthEnabled, "healthEnabled")
            if !healthEnabled {
                widgetSleepSeconds = 0
                publishWidgetData()
            }
        }
    }

    var healthError: String?
    var widgetDataError: String?
    private var widgetSleepSeconds: TimeInterval = 0
    private let health = HKHealthStore()

    var todayWorkoutMinutes: Int {
        let goal = goals.first(where: { $0.source == .minutes })
        return goal.map { Int(value($0)) } ?? 0
    }

    func value(_ goal: Goal, _ date: Date = .now) -> Double {
        history[dayKey(date)]?[goal.id.uuidString]?.value ?? 0
    }

    func remaining(for kind: GoalKind) -> Double {
        let source: Source = switch kind {
        case .steps: .steps
        case .kcal: .kcal
        case .minutes: .minutes
        }
        guard let goal = goals.first(where: { $0.source == source }) else { return 0 }
        return max(goal.target - value(goal), 0)
    }

    func progress(for kind: GoalKind) -> Double {
        let source: Source = switch kind {
        case .steps: .steps
        case .kcal: .kcal
        case .minutes: .minutes
        }
        guard let goal = goals.first(where: { $0.source == source }) else { return 0 }
        return progress(goal)
    }

    func progress(_ goal: Goal, _ date: Date = .now) -> Double {
        guard goal.target > 0 else { return 0 }
        return min(max(value(goal, date) / goal.target, 0), 1)
    }

    func currentStreak(restDays: Set<Int>, today: Date = .now) -> Int {
        let calendar = Calendar.current
        var date = calendar.startOfDay(for: today)
        var streak = 0

        for _ in 0..<3660 {
            let weekday = calendar.component(.weekday, from: date)
            if !restDays.contains(weekday) {
                let isToday = calendar.isDate(date, inSameDayAs: today)
                let completed = goals.contains { progress($0, date) >= 1 }

                if completed {
                    streak += 1
                } else if !isToday {
                    break
                }
            }

            guard let previousDay = calendar.date(byAdding: .day, value: -1, to: date) else { break }
            date = previousDay
        }

        return streak
    }

    func set(_ goal: Goal, _ newValue: Double, _ date: Date = .now) {
        history[dayKey(date), default: [:]][goal.id.uuidString] = Entry(
            value: max(0, newValue),
            target: goal.target
        )
        publishWidgetData()
    }

    func upsert(_ goal: Goal) {
        if let index = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[index] = goal
        } else {
            goals.append(goal)
        }
        set(goal, value(goal))
        publishWidgetData()
    }

    func delete(_ goal: Goal) {
        goals.removeAll { $0.id == goal.id }
        for key in history.keys {
            history[key]?[goal.id.uuidString] = nil
        }
        publishWidgetData()
    }

    func score(_ date: Date) -> Double? {
        guard let day = history[dayKey(date)], !day.isEmpty else { return nil }

        let trackedGoals = goals.filter { $0.source != .manual && $0.target > 0 }
        guard !trackedGoals.isEmpty else { return nil }

        let total = trackedGoals.reduce(0.0) { partial, goal in
            let value = day[goal.id.uuidString]?.value ?? 0
            return partial + min(max(value / goal.target, 0), 1)
        }

        return total / Double(trackedGoals.count)
    }

    func historyValue(for source: Source, date: Date) -> Double {
        guard let goal = goals.first(where: { $0.source == source }) else { return 0 }
        return history[dayKey(date)]?[goal.id.uuidString]?.value ?? 0
    }

    func requestHealthAccess() async {
        healthError = nil

        guard HKHealthStore.isHealthDataAvailable() else {
            healthError = "Apple Health ist auf diesem Gerät nicht verfügbar."
            return
        }

        do {
            let types = Set(
                Source.allCases.compactMap { source in
                    source.healthType.map { HKQuantityType($0) }
                }
            )
            let extra: Set<HKObjectType> = [HKQuantityType(.distanceWalkingRunning), HKCategoryType(.sleepAnalysis)]
            try await health.requestAuthorization(toShare: [], read: extra.union(types.map { $0 as HKObjectType }))
            healthEnabled = true
            healthError = nil
            await sync()
        } catch {
            healthError = error.localizedDescription
        }
    }

    func syncHealthIfNeeded() async {
        guard healthEnabled else { return }
        await sync()
    }

    func sync() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            healthError = "Apple Health ist auf diesem Gerät nicht verfügbar."
            return
        }

        do {
            let start = Calendar.current.startOfDay(for: daysAgo(34))

            for goal in goals {
                guard
                    let identifier = goal.source.healthType,
                    let unit = goal.source.healthUnit
                else { continue }

                let descriptor = HKStatisticsCollectionQueryDescriptor(
                    predicate: .quantitySample(type: HKQuantityType(identifier)),
                    options: .cumulativeSum,
                    anchorDate: start,
                    intervalComponents: DateComponents(day: 1)
                )

                let result = try await descriptor.result(for: health)

                result.enumerateStatistics(from: start, to: .now) { statistics, _ in
                    guard let quantity = statistics.sumQuantity() else { return }

                    let dateKey = dayKey(statistics.startDate)
                    let previousTarget =
                        self.history[dateKey]?[goal.id.uuidString]?.target ?? goal.target
                    let target = dateKey == dayKey(.now) ? goal.target : previousTarget

                    self.history[dateKey, default: [:]][goal.id.uuidString] = Entry(
                        value: quantity.doubleValue(for: unit),
                        target: target
                    )
                }
            }

            widgetSleepSeconds = try await sleepDuration()
            publishWidgetData()
            healthError = nil
        } catch {
            healthError = "Apple Health konnte nicht synchronisiert werden: \(error.localizedDescription)"
        }
    }

    func publishWidgetData() {
        let calendar = Calendar.current
        var monthScores: [String: Double] = [:]
        if let interval = calendar.dateInterval(of: .month, for: .now) {
            var date = interval.start
            while date < min(interval.end, .now) {
                if let score = score(date) {
                    monthScores[widgetDayKey(date)] = score
                }
                date = calendar.date(byAdding: .day, value: 1, to: date) ?? interval.end
            }
        }

        let snapshot = WidgetSnapshot(
            healthEnabled: healthEnabled,
            stepsRemaining: remaining(for: .steps),
            caloriesRemaining: remaining(for: .kcal),
            sleepSeconds: widgetSleepSeconds,
            monthScores: monthScores,
            updatedAt: .now
        )

        do {
            try SharedWidgetData.save(snapshot)
            widgetDataError = nil
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            widgetDataError = "Widgets konnten nicht aktualisiert werden: \(error.localizedDescription)"
        }
    }

    private func sleepDuration() async throws -> TimeInterval {
        let today = Calendar.current.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(
            withStart: today.addingTimeInterval(-18 * 60 * 60),
            end: .now
        )
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let asleepValues = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        var total: TimeInterval = 0
        var lastEnd = Date.distantPast

        for sample in try await query.result(for: health)
        where asleepValues.contains(sample.value) && sample.endDate > lastEnd {
            let start = max(sample.startDate, lastEnd)
            total += sample.endDate.timeIntervalSince(start)
            lastEnd = sample.endDate
        }

        return total
    }
}

func dayKey(_ date: Date) -> String {
    let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
}

func daysAgo(_ amount: Int) -> Date {
    Calendar.current.date(byAdding: .day, value: -amount, to: .now) ?? .now
}

func load<T: Decodable>(_ key: String) -> T? {
    guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
    return try? JSONDecoder().decode(T.self, from: data)
}

func save<T: Encodable>(_ value: T, _ key: String) {
    guard let data = try? JSONEncoder().encode(value) else { return }
    UserDefaults.standard.set(data, forKey: key)
}

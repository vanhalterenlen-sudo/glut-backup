import ActivityKit
import SwiftUI
import WidgetKit

struct GlutWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct GlutWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlutWidgetEntry {
        GlutWidgetEntry(date: .now, snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (GlutWidgetEntry) -> Void) {
        completion(GlutWidgetEntry(date: .now, snapshot: SharedWidgetData.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlutWidgetEntry>) -> Void) {
        let entry = GlutWidgetEntry(date: .now, snapshot: SharedWidgetData.load())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(60 * 60))))
    }
}

struct GlutGoalsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GlutGoalsWidget", provider: GlutWidgetProvider()) { entry in
            GoalsWidgetView(entry: entry)
        }
        .configurationDisplayName("Tagesziele")
        .description("Noch offene Schritte und aktive Kalorien.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct GlutSleepWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GlutSleepWidget", provider: GlutWidgetProvider()) { entry in
            SleepWidgetView(entry: entry)
        }
        .configurationDisplayName("Schlaf")
        .description("Deine Schlafdauer der letzten Nacht.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct GlutCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GlutCalendarWidget", provider: GlutWidgetProvider()) { entry in
            CalendarWidgetView(entry: entry)
        }
        .configurationDisplayName("Kalender")
        .description("Der aktuelle Monat mit deinen Tageswerten.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct GoalsWidgetView: View {
    let entry: GlutWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Noch heute", systemImage: "target")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.68))

            if entry.snapshot.healthEnabled {
                metric("figure.walk", value: entry.snapshot.stepsRemaining.formatted(.number.precision(.fractionLength(0))), unit: "Schritte")
                metric("flame.fill", value: entry.snapshot.caloriesRemaining.formatted(.number.precision(.fractionLength(0))), unit: "kcal")
            } else {
                Text("Mit Apple Health verbinden")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.72))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding()
        .foregroundStyle(.white)
        .containerBackground(Color(red: 0.10, green: 0.10, blue: 0.12), for: .widget)
    }

    private func metric(_ symbol: String, value: String, unit: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .foregroundStyle(.orange)
                .frame(width: 16)
            Text(value)
                .font(.system(size: family == .systemSmall ? 16 : 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(unit)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.68))
                .lineLimit(1)
        }
    }
}

struct SleepWidgetView: View {
    let entry: GlutWidgetEntry

    private var sleepText: String {
        guard entry.snapshot.sleepSeconds > 0 else { return "–" }
        let totalMinutes = Int(entry.snapshot.sleepSeconds / 60)
        return "\(totalMinutes / 60):" + String(format: "%02d", totalMinutes % 60)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Schlaf", systemImage: "moon.zzz.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.68))

            Text(entry.snapshot.healthEnabled ? sleepText : "–")
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text("letzte Nacht · Std.")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding()
        .foregroundStyle(.white)
        .containerBackground(Color(red: 0.10, green: 0.10, blue: 0.12), for: .widget)
    }
}

struct CalendarWidgetView: View {
    let entry: GlutWidgetEntry
    @Environment(\.widgetFamily) private var family

    private let weekdays = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 1), count: 7)
    private var dayCellHeight: CGFloat { family == .systemMedium ? 12 : 20 }

    var body: some View {
        let days = monthDays(for: entry.date)
        let month = Calendar.current.dateInterval(of: .month, for: entry.date)

        VStack(alignment: .leading, spacing: 8) {
            Text(month?.start.formatted(.dateTime.month(.wide).year()) ?? "Kalender")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)

            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(weekdays, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(maxWidth: .infinity)
                }

                ForEach(days.indices, id: \.self) { index in
                    if let day = days[index] {
                        let score = entry.snapshot.monthScores[String(day)] ?? 0
                        Text("\(day)")
                            .font(.system(
                                size: family == .systemMedium ? 8 : 12,
                                weight: day == Calendar.current.component(.day, from: entry.date) ? .bold : .regular
                            ))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: dayCellHeight)
                            .background {
                                Circle()
                                    .fill(.orange.opacity(score > 0 ? max(0.2, score) : 0))
                            }
                            .overlay {
                                Circle()
                                    .stroke(
                                        day == Calendar.current.component(.day, from: entry.date)
                                            ? .white.opacity(0.8)
                                            : .clear,
                                        lineWidth: 1
                                    )
                            }
                    } else {
                        Color.clear.frame(height: dayCellHeight)
                    }
                }
            }
        }
        .padding(family == .systemMedium ? 8 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(Color(red: 0.10, green: 0.10, blue: 0.12), for: .widget)
    }

    private func monthDays(for date: Date) -> [Int?] {
        let calendar = Calendar.current
        guard
            let interval = calendar.dateInterval(of: .month, for: date),
            let dayRange = calendar.range(of: .day, in: .month, for: date)
        else {
            return []
        }

        let weekday = calendar.component(.weekday, from: interval.start)
        let mondayOffset = (weekday + 5) % 7
        return Array(repeating: nil, count: mondayOffset) + dayRange.map { Optional($0) }
    }
}

struct GlutTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Timer", systemImage: "timer")
                        .font(.headline)
                    Spacer()
                    Text(context.state.endDate, style: .timer)
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                }
                ProgressView(
                    timerInterval: context.state.startedAt...context.state.endDate,
                    countsDown: true
                )
                .tint(.orange)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .activityBackgroundTint(Color(red: 0.10, green: 0.10, blue: 0.12))
            .activitySystemActionForegroundColor(.orange)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Timer", systemImage: "timer")
                        .font(.headline)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(.orange)
            } compactTrailing: {
                EmptyView()
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(.orange)
            }
            .keylineTint(.orange)
        }
    }
}

@main
struct GlutWidgetBundle: WidgetBundle {
    var body: some Widget {
        GlutCalendarWidget()
        GlutGoalsWidget()
        GlutSleepWidget()
        GlutTimerLiveActivity()
    }
}

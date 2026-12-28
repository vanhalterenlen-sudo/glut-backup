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
        .description("Der aktuelle Monat mit farbigen Tagen nach deinem Fortschritt.")
        .supportedFamilies([.systemLarge])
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

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        let days = monthDays(for: entry.date)
        let month = Calendar.current.dateInterval(of: .month, for: entry.date)
        let tileSize: CGFloat = family == .systemLarge ? 34 : 24

        VStack(alignment: .leading, spacing: 16) {
            Text(month?.start.formatted(.dateTime.month(.wide)) ?? "Kalender")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                ForEach(days.indices, id: \.self) { index in
                    if let date = days[index] {
                        dayTile(
                            date,
                            score: entry.snapshot.monthScores[widgetDayKey(date)],
                            size: tileSize
                        )
                    } else {
                        Color.clear
                            .frame(height: tileSize)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(Color(red: 0.10, green: 0.10, blue: 0.12), for: .widget)
    }

    private func dayTile(_ date: Date, score: Double?, size: CGFloat) -> some View {
        let calendar = Calendar.current
        let isToday = calendar.isDateInToday(date)

        return Text("\(calendar.component(.day, from: date))")
            .font(.system(size: size == 34 ? 16 : 12, weight: isToday ? .bold : .medium, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: size)
            .background {
                RoundedRectangle(cornerRadius: 7)
                    .fill(score.map { ScoreRingColor.color(for: $0).opacity(0.9) } ?? .clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .stroke(isToday ? .white.opacity(0.9) : .clear, lineWidth: 1.5)
            }
    }

    private func monthDays(for date: Date) -> [Date?] {
        let calendar = Calendar.current
        guard
            let interval = calendar.dateInterval(of: .month, for: date),
            let firstWeek = calendar.dateInterval(of: .weekOfYear, for: interval.start),
            let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end),
            let lastWeek = calendar.dateInterval(of: .weekOfYear, for: lastDay)
        else {
            return []
        }

        var dates: [Date?] = []
        var current = firstWeek.start
        while current < lastWeek.end {
            dates.append(current >= interval.start && current < interval.end ? current : nil)
            current = calendar.date(byAdding: .day, value: 1, to: current) ?? lastWeek.end
        }

        return dates
    }
}

struct GlutTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(context.attributes.timerName, systemImage: "timer")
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
        } dynamicIsland: { _ in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    EmptyView()
                }
            } compactLeading: {
                EmptyView()
            } compactTrailing: {
                EmptyView()
            } minimal: {
                EmptyView()
            }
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

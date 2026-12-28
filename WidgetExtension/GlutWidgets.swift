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

    var body: some View {
        let week = weekDates(for: entry.date)

        VStack(alignment: .leading, spacing: 10) {
            Text("Diese Woche")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)

            HStack(spacing: 0) {
                ForEach(week, id: \.self) { date in
                    weekDay(date)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(Color(red: 0.10, green: 0.10, blue: 0.12), for: .widget)
    }

    private func weekDay(_ date: Date) -> some View {
        let calendar = Calendar.current
        let isToday = calendar.isDateInToday(date)
        let score = entry.snapshot.weekScores[dayKey(date)] ?? 0

        return VStack(spacing: 6) {
            Text(date.formatted(.dateTime.weekday(.narrow)))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.62))

            ZStack {
                Circle()
                    .stroke(.white.opacity(0.14), lineWidth: 4)

                Circle()
                    .trim(from: 0, to: score)
                    .stroke(ScoreRingColor.color(for: score), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                Text("\(calendar.component(.day, from: date))")
                    .font(.system(size: 13, weight: isToday ? .bold : .medium, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: 38, height: 38)
            .overlay {
                Circle()
                    .stroke(isToday ? .white.opacity(0.7) : .clear, lineWidth: 1)
            }
        }
    }

    private func weekDates(for date: Date) -> [Date] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }

        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: interval.start)
        }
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

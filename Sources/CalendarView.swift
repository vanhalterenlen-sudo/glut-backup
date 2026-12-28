import SwiftUI

struct CalendarView: View {
    @Environment(Store.self) private var store
    @State private var month = Date()
    @State private var selectedDate = Date()

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 16) {
                PageTitle(title: "Kalender")
                    .padding(.top, 56)

                GlassCard {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Button {
                                month = calendar.date(byAdding: .month, value: -1, to: month) ?? month
                                selectedDate = month
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 20, weight: .semibold))
                            }

                            Spacer()

                            Text(month.formatted(.dateTime.month(.wide).year()))
                                .font(.system(size: 19, weight: .bold, design: .serif))

                            Spacer()

                            Button {
                                month = calendar.date(byAdding: .month, value: 1, to: month) ?? month
                                selectedDate = month
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 20, weight: .semibold))
                            }
                        }
                        .foregroundStyle(.blue)

                        HStack(spacing: 0) {
                            ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) {
                                Text($0)
                                    .font(.system(size: 13, weight: .bold, design: .serif))
                                    .frame(maxWidth: .infinity)
                            }
                        }

                        let dates = monthGrid()

                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7),
                            spacing: 10
                        ) {
                            ForEach(Array(dates.enumerated()), id: \.offset) { _, date in
                                if let date {
                                    dayButton(date)
                                } else {
                                    Color.clear.frame(height: 34)
                                }
                            }
                        }
                    }
                }

                selectedDayCard

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .clipped()
        }
        .scrollDisabled(true)
        .scrollBounceBehavior(.never)
    }

    @ViewBuilder
    private func dayButton(_ date: Date) -> some View {
        let isToday = calendar.isDateInToday(date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let score = store.score(date)

        Button {
            selectedDate = date
        } label: {
            Text("\(calendar.component(.day, from: date))")
                .font(.system(size: 14, weight: .bold, design: .serif))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background {
                    Circle()
                        .fill(.white.opacity(isSelected ? 0.10 : 0))
                }
                .overlay {
                    Circle()
                        .stroke(ringColor(score), lineWidth: score == nil ? 0 : 3)
                }
                .overlay {
                    Circle()
                        .stroke(
                            isToday ? .white.opacity(0.95) : .clear,
                            lineWidth: isToday ? 1 : 0
                        )
                }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private var selectedDayCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(selectedDate.formatted(.dateTime.day().month(.wide)))
                        .font(.system(size: 19, weight: .bold, design: .serif))

                    Spacer()

                    if let score = store.score(selectedDate) {
                        Text("\(Int(score * 100))%")
                            .font(.system(size: 16, weight: .bold, design: .serif))
                            .foregroundStyle(ringColor(score))
                    }
                }

                CalendarValueRow(
                    title: "Kalorien",
                    value: "\(Int(store.historyValue(for: .kcal, date: selectedDate))) kcal"
                )
                CalendarValueRow(
                    title: "Schritte",
                    value: "\(Int(store.historyValue(for: .steps, date: selectedDate)))"
                )
                CalendarValueRow(
                    title: "Ausdauer",
                    value: "\(Int(store.historyValue(for: .minutes, date: selectedDate))) Min."
                )
            }
        }
    }

    private func CalendarValueRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
        }
        .font(.system(size: 16, weight: .bold, design: .serif))
    }

    private func ringColor(_ score: Double?) -> Color {
        guard let score else { return .clear }

        let value = min(max(score, 0), 1)

        if value < 0.5 {
            let t = value / 0.5
            return Color(
                red: 0.95 + 0.05 * t,
                green: 0.18 + 0.52 * t,
                blue: 0.12 + 0.02 * t
            )
        } else {
            let t = (value - 0.5) / 0.5
            return Color(
                red: 1.0 - 0.78 * t,
                green: 0.70 + 0.16 * t,
                blue: 0.14 + 0.20 * t
            )
        }
    }

    private func monthGrid() -> [Date?] {
        guard
            let interval = calendar.dateInterval(of: .month, for: month),
            let firstWeek = calendar.dateInterval(of: .weekOfYear, for: interval.start),
            let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end),
            let lastWeek = calendar.dateInterval(of: .weekOfYear, for: lastDay)
        else { return [] }

        var dates: [Date?] = []
        var current = firstWeek.start

        while current < lastWeek.end {
            let isInsideMonth =
                current >= interval.start &&
                current < interval.end

            dates.append(isInsideMonth ? current : nil)
            current = calendar.date(byAdding: .day, value: 1, to: current) ?? lastWeek.end
        }

        return dates
    }
}

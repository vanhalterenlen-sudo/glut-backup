import SwiftUI
import Observation

@main
struct GlutApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .scrollBounceBehavior(.basedOnSize)
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var tab: AppTab = .today
    @AppStorage("healthConnectionPromptShown") private var healthConnectionPromptShown = false
    @State private var showingHealthPrompt = false

    var body: some View {
        ZStack {
            switch tab {
            case .today:
                TodayView()
            case .calendar:
                CalendarView()
            case .settings:
                SettingsView()
            }

            VStack {
                Spacer()
                BottomBar(selection: $tab)
                    .padding(.horizontal, 28)
                    .padding(.bottom, AppLayout.bottomBarBottomPadding)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .scrollDisabled(true)
        .task {
            if !healthConnectionPromptShown && !store.healthEnabled {
                healthConnectionPromptShown = true
                showingHealthPrompt = true
            }
            await store.syncHealthIfNeeded()
            store.publishWidgetData()
        }
        .alert("Mit Apple Health verbinden?", isPresented: $showingHealthPrompt) {
            Button("Jetzt verbinden") {
                Task { await store.requestHealthAccess() }
            }
            Button("Später", role: .cancel) {}
        } message: {
            Text("Glut kann deine Aktivitäts- und Schlafdaten verwenden, um deine Tageswerte anzuzeigen.")
        }
    }
}

enum AppTab: Int {
    case today, calendar, settings
}

enum AppLayout {
    static let bottomBarHeight: CGFloat = 68
    static let bottomBarBottomPadding: CGFloat = 21
    static let settingsToBottomBarGap: CGFloat = 11
    static let settingsBottomInset =
        bottomBarHeight + bottomBarBottomPadding + settingsToBottomBarGap
}

struct BottomBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 0) {
            item(.today, "bolt")
            item(.calendar, "calendar")
            item(.settings, "gearshape")
        }
        .padding(6)
        .frame(height: AppLayout.bottomBarHeight)
        .background(.black.opacity(0.35))
        .overlay(RoundedRectangle(cornerRadius: 34).stroke(.white.opacity(0.35)))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 34))
    }

    private func item(_ tab: AppTab, _ symbol: String) -> some View {
        Button {
            selection = tab
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .semibold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    selection == tab
                    ? Color.white.opacity(0.18)
                    : Color.clear,
                    in: RoundedRectangle(cornerRadius: 29)
                )
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }
}

struct AppBackground: View {
    var body: some View {
        // Die Kreise liegen als Overlay darüber, damit sie das Layout nicht verbreitern
        Color.black
            .overlay {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [.orange.opacity(0.62), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: 220
                            )
                        )
                        .frame(width: 440, height: 620)
                        .offset(x: -155, y: -360)

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color(red: 0.78, green: 0.18, blue: 0.0).opacity(0.48), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: 250
                            )
                        )
                        .frame(width: 520, height: 520)
                        .offset(x: 210, y: 380)

                    Circle()
                        .fill(.orange.opacity(0.16))
                        .frame(width: 180, height: 340)
                        .blur(radius: 55)
                        .offset(x: -150, y: -160)

                    Circle()
                        .fill(.orange.opacity(0.12))
                        .frame(width: 180, height: 320)
                        .blur(radius: 55)
                        .offset(x: 150, y: 330)
                }
            }
            .clipped()
            .ignoresSafeArea()
    }
}

struct GlassCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.20))
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(.white.opacity(0.30), lineWidth: 1)
            )
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
    }
}

struct PageTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 34, weight: .bold, design: .serif))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TodayView: View {
    @Environment(Store.self) private var store
    @State private var editorGoal: Goal?
    @State private var showingNewGoal = false

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                VStack(spacing: 16) {
                    HStack(alignment: .center, spacing: 12) {
                        PageTitle(title: "Heute")
                        StreakBadge()
                    }
                    .padding(.top, 56)

                    GlassCard {
                        VStack(spacing: 12) {
                            MetricRow(
                                title: "Noch: \(Int(max(store.remaining(for: .kcal), 0))) kcal",
                                progress: store.progress(for: .kcal)
                            )
                            MetricRow(
                                title: "Noch: \(Int(max(store.remaining(for: .steps), 0))) Schritte",
                                progress: store.progress(for: .steps)
                            )
                        }
                    }

                    WidgetStack()
                        .frame(maxHeight: 300)
                }
                .padding(.horizontal, 28)

                Spacer(minLength: 0)
            }
            .clipped()
        }
        .sheet(item: $editorGoal) { goal in
            GoalEditor(goal: goal)
        }
        .sheet(isPresented: $showingNewGoal) {
            GoalEditor(goal: Goal(name: "", target: 100, unit: "", source: .manual))
        }
    }
}

struct StreakBadge: View {
    @Environment(Store.self) private var store
    @AppStorage("streakRestDays") private var restDayValues = ""

    private var restDays: Set<Int> {
        Set(restDayValues.split(separator: ",").compactMap { Int($0) })
    }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "flame.fill")
                .foregroundStyle(.orange)
            Text("\(store.currentStreak(restDays: restDays))")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.white.opacity(0.12), in: Capsule())
        .accessibilityLabel("Serie: \(store.currentStreak(restDays: restDays)) Tage")
    }
}

struct MetricRow: View {
    let title: String
    let progress: Double

    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 16, weight: .bold, design: .serif))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 16))

            ProgressView(value: progress)
                .tint(.white.opacity(0.85))
                .scaleEffect(x: 1, y: 1.7)
        }
    }
}

struct GoalCard: View {
    @Environment(Store.self) private var store
    let goal: Goal
    let edit: () -> Void

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(goal.name.isEmpty ? "Ziel" : goal.name)
                        .font(.headline)
                    Spacer()
                    Button("Ändern", action: edit)
                }

                Text("\(Int(store.value(goal))) / \(Int(goal.target)) \(goal.unit)")
                    .font(.system(size: 24, weight: .bold, design: .serif))

                ProgressView(value: store.progress(goal))
                    .tint(.orange)

                if goal.source == .manual {
                    Stepper("Eintragen") {
                        store.set(goal, store.value(goal) + 1)
                    } onDecrement: {
                        store.set(goal, max(store.value(goal) - 1, 0))
                    }
                }
            }
        }
    }
}

struct GoalEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var goal: Goal
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name, target, unit
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $goal.name)
                    .focused($focusedField, equals: .name)
                TextField("Zielwert", value: $goal.target, format: .number)
                    .keyboardType(.decimalPad)
                    .focused($focusedField, equals: .target)
                TextField("Einheit", text: $goal.unit)
                    .focused($focusedField, equals: .unit)

                Picker("Quelle", selection: $goal.source) {
                    ForEach(Source.allCases, id: \.self) {
                        Text($0.rawValue).tag($0)
                    }
                }

                Button("Speichern") {
                    store.upsert(goal)
                    dismiss()
                }
                .disabled(goal.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || goal.target <= 0)

                if store.goals.contains(where: { $0.id == goal.id }) {
                    Button("Ziel löschen", role: .destructive) {
                        store.delete(goal)
                        dismiss()
                    }
                }
            }
            .navigationTitle("Ziel")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { focusedField = nil }
                }
            }
        }
    }
}

import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(Store.self) private var store
    @AppStorage("name") private var name = ""
    @AppStorage("weight") private var weight = ""
    @AppStorage("streakRestDays") private var restDayValues = ""
    @AppStorage("reminder-morning") private var morningReminder = false
    @AppStorage("reminder-gym") private var gymReminder = false
    @AppStorage("reminder-goals") private var goalsReminder = false
    @State private var showingGoals = false
    @State private var showingCloud = false
    @State private var showingWidgets = false
    @State private var healthRequestInProgress = false
    @State private var healthMessage: String?
    @State private var notificationError: String?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name, weight
    }

    private struct RestDayOption: Identifiable {
        let label: String
        let weekday: Int
        var id: Int { weekday }
    }

    private let restDayOptions: [RestDayOption] = [
        .init(label: "Mo", weekday: 2),
        .init(label: "Di", weekday: 3),
        .init(label: "Mi", weekday: 4),
        .init(label: "Do", weekday: 5),
        .init(label: "Fr", weekday: 6),
        .init(label: "Sa", weekday: 7),
        .init(label: "So", weekday: 1)
    ]

    var body: some View {
        ZStack {
            AppBackground()
                .sheet(isPresented: $showingWidgets) { KachelAuswahl() }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    PageTitle(title: "Einstellungen")
                        .padding(.top, 12)

                    settingsSection("Profil") {
                        VStack(spacing: 0) {
                            settingRow("Name") {
                                TextField("Name", text: $name)
                                    .multilineTextAlignment(.trailing)
                                    .foregroundStyle(.white)
                                    .focused($focusedField, equals: .name)
                            }

                            rowDivider

                            settingRow("Gewicht") {
                                HStack(spacing: 4) {
                                    TextField("0", text: $weight)
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .foregroundStyle(.white)
                                        .focused($focusedField, equals: .weight)
                                    Text("kg")
                                        .foregroundStyle(.white.opacity(0.65))
                                }
                            }
                        }
                    }

                    settingsSection("Ziele") {
                        VStack(spacing: 0) {
                            goalRow("Kalorien", source: .kcal)
                            rowDivider
                            goalRow("Schritte", source: .steps)
                            rowDivider
                            goalRow("Ausdauer", source: .minutes)
                            rowDivider

                            Button {
                                showingGoals = true
                            } label: {
                                settingRowLabel("Eigenes Ziel", symbol: "plus")
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    settingsSection("Verbindungen") {
                        VStack(spacing: 0) {
                            Button {
                                showingWidgets = true
                            } label: {
                                settingRowLabel("Widgets", symbol: "chevron.right")
                            }
                            .buttonStyle(.plain)

                            rowDivider

                            Button(action: connectHealth) {
                                HStack(spacing: 10) {
                                    if healthRequestInProgress {
                                        ProgressView()
                                            .tint(.orange)
                                    } else {
                                        Image(systemName: "heart.fill")
                                            .foregroundStyle(.orange)
                                    }

                                    Text(store.healthEnabled
                                         ? "Apple Health synchronisieren"
                                         : "Mit Apple Health verbinden")
                                        .font(.system(size: 14, weight: .semibold))

                                    Spacer(minLength: 0)
                                }
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .padding(.horizontal, 16)
                                .background(.orange.opacity(0.14), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(healthRequestInProgress)
                            .accessibilityLabel("Mit Apple Health verbinden oder synchronisieren")

                            rowDivider

                            HStack(spacing: 10) {
                                Button("Glut-Berechtigungen prüfen") {
                                    if let url = URL(string: UIApplication.openSettingsURLString) {
                                        UIApplication.shared.open(url)
                                    }
                                }
                                .foregroundStyle(.orange)

                                Spacer()

                                Button("Health öffnen") {
                                    if let url = URL(string: "x-apple-health://") {
                                        UIApplication.shared.open(url)
                                    }
                                }
                                .foregroundStyle(.white.opacity(0.88))
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .frame(minHeight: 44)

                            rowDivider

                            Button {
                                showingCloud = true
                            } label: {
                                settingRowLabel("Supabase", symbol: "chevron.right")
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    settingsSection("Streak-Ruhetage") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Ruhetage werden übersprungen und brechen deine Serie nicht.")
                                .font(.system(size: 13))
                                .foregroundStyle(.white.opacity(0.68))

                            LazyVGrid(
                                columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7),
                                spacing: 6
                            ) {
                                ForEach(restDayOptions) { day in
                                    let selected = restDays.contains(day.weekday)
                                    Button {
                                        toggleRestDay(day.weekday)
                                    } label: {
                                        Text(day.label)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(selected ? .black : .white.opacity(0.8))
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 34)
                                            .background(
                                                selected ? Color.orange : Color.white.opacity(0.10),
                                                in: Capsule()
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("\(day.label), Ruhetag \(selected ? "aktiv" : "inaktiv")")
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }

                    settingsSection("Erinnerungen") {
                        VStack(spacing: 0) {
                            reminderToggle(
                                "Morgenmotivation · 08:00",
                                subtitle: "Ein freundlicher Start in den Tag.",
                                value: $morningReminder,
                                kind: .morning
                            )
                            rowDivider
                            reminderToggle(
                                "Gym-Erinnerung · 17:00",
                                subtitle: "Zeit für Bewegung und Training.",
                                value: $gymReminder,
                                kind: .gym
                            )
                            rowDivider
                            reminderToggle(
                                "Tagesziele · 20:00",
                                subtitle: "Ein letzter freundlicher Check-in.",
                                value: $goalsReminder,
                                kind: .goals
                            )
                        }
                    }

                    if let notificationError {
                        Text(notificationError)
                            .font(.footnote)
                            .foregroundStyle(.orange.opacity(0.9))
                            .padding(.horizontal, 20)
                    }

                    if let error = store.healthError ?? store.widgetDataError {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.orange.opacity(0.9))
                            .padding(.horizontal, 20)
                    } else if let healthMessage {
                        Text(healthMessage)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.72))
                            .padding(.horizontal, 20)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, AppLayout.settingsBottomInset)
            }
            .scrollDisabled(false)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { focusedField = nil }
                }
            }
        }
        .sheet(isPresented: $showingGoals) {
            GoalListView()
        }
        .sheet(isPresented: $showingCloud) {
            CloudView()
        }
    }

    private var rowDivider: some View {
        Divider()
            .overlay(.white.opacity(0.12))
    }

    private func connectHealth() {
        guard !healthRequestInProgress else { return }
        healthRequestInProgress = true
        healthMessage = nil

        Task {
            await store.requestHealthAccess()
            healthRequestInProgress = false
            if store.healthError == nil {
                healthMessage = "Health-Anfrage abgeschlossen. Falls Werte fehlen, prüfe in der Health-App unter Datenzugriff & Geräte die Freigabe für Glut."
            }
        }
    }

    private var restDays: Set<Int> {
        Set(restDayValues.split(separator: ",").compactMap { Int($0) })
    }

    private func toggleRestDay(_ weekday: Int) {
        var days = restDays
        if days.contains(weekday) {
            days.remove(weekday)
        } else {
            days.insert(weekday)
        }
        restDayValues = days.sorted().map(String.init).joined(separator: ",")
    }

    private func reminderToggle(
        _ title: String,
        subtitle: String,
        value: Binding<Bool>,
        kind: ReminderKind
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.62))
            }

            Spacer(minLength: 4)

            Toggle(title, isOn: value)
                .labelsHidden()
                .tint(.orange)
                .fixedSize()
                .onChange(of: value.wrappedValue) { _, enabled in
                    Task { await updateReminder(kind, enabled: enabled, binding: value) }
                }
        }
        .frame(minHeight: 58)
    }

    private func updateReminder(
        _ kind: ReminderKind,
        enabled: Bool,
        binding: Binding<Bool>
    ) async {
        notificationError = nil
        do {
            try await ReminderKind.setEnabled(kind, enabled: enabled)
        } catch {
            notificationError = error.localizedDescription
            if enabled {
                binding.wrappedValue = false
            }
        }
    }

    private func settingsSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .serif))
                .foregroundStyle(.white.opacity(0.72))
                .padding(.leading, 20)

            content()
        }
    }

    private func settingRow<Control: View>(
        _ title: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            control()
                .frame(maxWidth: 150, alignment: .trailing)
        }
        .font(.system(size: 16, weight: .bold, design: .serif))
        .frame(minHeight: 46)
    }

    private func settingRowLabel(_ title: String, symbol: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.72))
        }
        .font(.system(size: 16, weight: .bold, design: .serif))
        .frame(minHeight: 46)
    }

    private func goalRow(_ title: String, source: Source) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(goalValue(source))
                .foregroundStyle(.white.opacity(0.9))
        }
        .font(.system(size: 16, weight: .bold, design: .serif))
        .frame(minHeight: 46)
    }

    private func goalValue(_ source: Source) -> String {
        guard let goal = store.goals.first(where: { $0.source == source }) else { return "0" }
        return "\(Int(goal.target)) \(goal.unit)"
    }
}

struct GoalListView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editorGoal: Goal?

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.goals) { goal in
                    Button {
                        editorGoal = goal
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(goal.name)
                                Text("\(Int(goal.target)) \(goal.unit)")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("Ändern")
                        }
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { indexes in
                    indexes.map { store.goals[$0] }.forEach(store.delete)
                }

                Button {
                    editorGoal = Goal(name: "", target: 100, unit: "", source: .manual)
                } label: {
                    Label("Eigenes Ziel hinzufügen", systemImage: "plus")
                }
            }
            .navigationTitle("Ziele")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
        .sheet(item: $editorGoal) { goal in
            GoalEditor(goal: goal)
        }
    }
}

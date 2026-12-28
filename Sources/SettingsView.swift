import SwiftUI

struct SettingsView: View {
    @Environment(Store.self) private var store
    @AppStorage("name") private var name = ""
    @AppStorage("weight") private var weight = ""
    @State private var showingGoals = false
    @State private var showingCloud = false
    @State private var showingWidgets = false
    @State private var healthRequestInProgress = false
    @State private var healthMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name, weight
    }

    var body: some View {
        ZStack {
            AppBackground()
                .sheet(isPresented: $showingWidgets) { KachelAuswahl() }

            ScrollView(showsIndicators: false) {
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

                            Button {
                                showingCloud = true
                            } label: {
                                settingRowLabel("Supabase", symbol: "chevron.right")
                            }
                            .buttonStyle(.plain)
                        }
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

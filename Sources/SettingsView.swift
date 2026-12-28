import SwiftUI

struct SettingsView: View {
    @Environment(Store.self) private var store
    @AppStorage("name") private var name = ""
    @AppStorage("weight") private var weight = ""
    @State private var showingGoals = false
    @State private var showingCloud = false
    @State private var showingWidgets = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name, weight
    }

    var body: some View {
        ZStack {
            AppBackground()
                .sheet(isPresented: $showingWidgets) { KachelAuswahl() }

            GeometryReader { geometry in
                VStack {
                    Spacer(minLength: 0)

                    ScrollView(showsIndicators: false) {
                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                PageTitle(title: "Einstellungen")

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

                                        settingRow("Apple Health") {
                                            Toggle("Apple Health", isOn: Binding(
                                                get: { store.healthEnabled },
                                                set: { enabled in
                                                    if enabled {
                                                        Task { await store.requestHealthAccess() }
                                                    } else {
                                                        store.healthEnabled = false
                                                        store.healthError = nil
                                                    }
                                                }
                                            ))
                                            .labelsHidden()
                                            .tint(.orange)
                                            .fixedSize()
                                        }

                                        rowDivider

                                        Button {
                                            showingCloud = true
                                        } label: {
                                            settingRowLabel("Supabase", symbol: "chevron.right")
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }

                                if let error = store.healthError {
                                    Text(error)
                                        .font(.footnote)
                                        .foregroundStyle(.white.opacity(0.75))
                                        .padding(.horizontal, 20)
                                }
                            }
                        }
                        .padding(.horizontal, 8)
                    }
                    .frame(height: min(351, geometry.size.height))
                    .padding(.bottom, AppLayout.settingsToBottomBarGap)

                    Spacer(minLength: 0)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if focusedField != nil {
                    HStack {
                        Spacer()
                        KeyboardDismissButton { focusedField = nil }
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 8)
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

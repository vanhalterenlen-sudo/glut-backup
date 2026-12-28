import SwiftUI

struct SettingsView: View {
    @Environment(Store.self) private var store
    @AppStorage("name") private var name = ""
    @AppStorage("weight") private var weight = ""
    @State private var showingGoals = false
    @State private var showingCloud = false
    @State private var showingWidgets = false

    var body: some View {
        ZStack {
            AppBackground()
                .sheet(isPresented: $showingWidgets) { KachelAuswahl() }

            VStack(alignment: .leading, spacing: 14) {
                    PageTitle(title: "Einstellungen")
                        .padding(.top, 56)

                    Text("Profil")
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .padding(.leading, 20)

                    GlassCard {
                        VStack(spacing: 0) {
                            settingRow("Name", value: name.isEmpty ? "–" : name) {
                                TextField("Name", text: $name)
                                    .multilineTextAlignment(.trailing)
                                    .foregroundStyle(.white)
                            }

                            Divider().opacity(0.15)

                            settingRow("Gewicht", value: weight.isEmpty ? "0 kg" : "\(weight) kg") {
                                TextField("kg", text: $weight)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .foregroundStyle(.white)
                            }
                        }
                    }

                    Text("Ziele")
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .padding(.leading, 20)
                        .padding(.top, 2)

                    GlassCard {
                        VStack(spacing: 0) {
                            goalRow("Kalorien", source: .kcal)
                            Divider().opacity(0.15)
                            goalRow("Schritte", source: .steps)
                            Divider().opacity(0.15)
                            goalRow("Ausdauer", source: .minutes)
                            Divider().opacity(0.15)

                            Button {
                                showingGoals = true
                            } label: {
                                settingRowLabel("Eigenes Ziel", value: "+")
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("Verbindungen")
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .padding(.leading, 20)
                        .padding(.top, 2)

                    GlassCard {
                        VStack(spacing: 0) {
                            Button {
                                showingWidgets = true
                            } label: {
                                settingRowLabel("Widgets", value: "›")
                            }
                            .buttonStyle(.plain)

                            Divider().opacity(0.15)

                            HStack {
                                Text("Apple Health")
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { store.healthEnabled },
                                    set: { enabled in
                                        if enabled {
                                            Task { await store.requestHealthAccess() }
                                        } else {
                                            store.healthEnabled = false
                                        }
                                    }
                                ))
                                .labelsHidden()
                                .tint(.orange)
                            }
                            .padding(.vertical, 8)

                            Divider().opacity(0.15)

                            Button {
                                showingCloud = true
                            } label: {
                                settingRowLabel("Supabase", value: "›")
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
                .padding(.horizontal, 28)
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .scrollDisabled(true)
        .scrollBounceBehavior(.never)
        .sheet(isPresented: $showingGoals) {
            GoalListView()
        }
        .sheet(isPresented: $showingCloud) {
            CloudView()
        }
    }

    private func settingRow<Control: View>(_ title: String, value: String, @ViewBuilder control: () -> Control) -> some View {
        HStack {
            Text(title)
            Spacer()
            control()
                .frame(width: 140)
        }
        .font(.system(size: 16, weight: .bold, design: .serif))
        .padding(.vertical, 8)
    }

    private func settingRowLabel(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.white.opacity(0.9))
        }
        .font(.system(size: 16, weight: .bold, design: .serif))
        .padding(.vertical, 8)
    }

    private func goalRow(_ title: String, source: Source) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(goalValue(source))
                .foregroundStyle(.white.opacity(0.9))
        }
        .font(.system(size: 16, weight: .bold, design: .serif))
        .padding(.vertical, 8)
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

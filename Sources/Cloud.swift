import SwiftUI

struct Backup: Codable {
    var goals: [Goal]
    var history: [String: [String: Entry]]
    var name: String
    var weight: String
}

enum Cloud {
    static let base = "https://wqgvlsdhtthtttmeljyc.supabase.co"
    static let publishableKey = "sb_publishable_a5z0p4kokliihzPeFIA6pA_3iouxLnN"

    static func call(
        _ path: String,
        method: String = "GET",
        token: String? = nil,
        body: Data? = nil
    ) async throws -> Data {
        guard let url = URL(string: base + path) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("resolution=merge-duplicates", forHTTPHeaderField: "Prefer")

        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let status = response as? HTTPURLResponse, status.statusCode < 300 else {
            throw NSError(
                domain: "Supabase",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: String(decoding: data, as: UTF8.self)]
            )
        }

        return data
    }
}

struct CloudView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    @AppStorage("name") private var name = ""
    @AppStorage("weight") private var weight = ""

    @State private var email = ""
    @State private var password = ""
    @State private var token: String?
    @State private var message = ""
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case email, password
    }

    private struct Session: Decodable {
        let access_token: String
    }

    private struct Row: Codable {
        let user_id: String?
        let data: Backup
    }

    var body: some View {
        NavigationStack {
            Form {
                if let token {
                    Section("Konto") {
                        Text(email)
                            .foregroundStyle(.secondary)

                        Button("Daten sichern") {
                            run {
                                let backup = Backup(
                                    goals: store.goals,
                                    history: store.history,
                                    name: name,
                                    weight: weight
                                )
                                let body = try JSONEncoder().encode(["data": backup])
                                _ = try await Cloud.call(
                                    "/rest/v1/backups",
                                    method: "POST",
                                    token: token,
                                    body: body
                                )
                                message = "Gesichert."
                            }
                        }

                        Button("Sicherung laden") {
                            run {
                                let data = try await Cloud.call(
                                    "/rest/v1/backups?select=data",
                                    token: token
                                )
                                guard let row = try JSONDecoder().decode([Row].self, from: data).first else {
                                    message = "Noch keine Sicherung."
                                    return
                                }

                                store.goals = row.data.goals
                                store.history = row.data.history
                                name = row.data.name
                                weight = row.data.weight
                                store.publishWidgetData()
                                message = "Geladen."
                            }
                        }

                        Button("Abmelden", role: .destructive) {
                            self.token = nil
                            message = ""
                        }
                    }
                } else {
                    Section("Anmelden") {
                        TextField("E-Mail", text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focusedField, equals: .email)

                        SecureField("Passwort", text: $password)
                            .focused($focusedField, equals: .password)

                        Button("Anmelden") {
                            login()
                        }

                        Button("Konto erstellen") {
                            signup()
                        }
                    }
                }

                if !message.isEmpty {
                    Section {
                        Text(message)
                    }
                }
            }
            .navigationTitle("Supabase")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fertig") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { focusedField = nil }
                }
            }
        }
    }

    private func login() {
        run {
            let data = try await Cloud.call(
                "/auth/v1/token?grant_type=password",
                method: "POST",
                body: try JSONEncoder().encode([
                    "email": email,
                    "password": password
                ])
            )
            token = try JSONDecoder().decode(Session.self, from: data).access_token
            message = "Angemeldet."
        }
    }

    private func signup() {
        run {
            _ = try await Cloud.call(
                "/auth/v1/signup",
                method: "POST",
                body: try JSONEncoder().encode([
                    "email": email,
                    "password": password
                ])
            )
            message = "Bitte bestätige zuerst die E-Mail-Adresse und melde dich danach an."
        }
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        Task { @MainActor in
            do {
                try await work()
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

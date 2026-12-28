import SwiftUI
import HealthKit
import ActivityKit
import UserNotifications
import UIKit

enum Kachel: String, CaseIterable, Identifiable {
    case schlaf = "Schlaf", kalorien = "Kalorien", laufen = "Laufen", timer = "Timer"
    var id: String { rawValue }
}

let kachelStandard = "Schlaf,Kalorien,Laufen,Timer"

func kacheln(_ s: String) -> [Kachel] {
    s.split(separator: ",").compactMap { Kachel(rawValue: String($0)) }
}

struct WidgetStack: View {
    @AppStorage("widgets") private var auswahl = kachelStandard
    @State private var top = 0
    @State private var drag: CGFloat = 0
    @State private var auswaehlen = false

    private let cardHeight: CGFloat = 300
    private let pullDistance: CGFloat = 19

    var body: some View {
        let liste = kacheln(auswahl)
        let aktiv = liste.isEmpty ? 0 : top % liste.count
        let naechste = dragDirection > 0
            ? (aktiv - 1 + liste.count) % max(liste.count, 1)
            : (aktiv + 1) % max(liste.count, 1)

        ZStack {
            if liste.isEmpty {
                GlassCard {
                    Button {
                        auswaehlen = true
                    } label: {
                        Label("Widgets auswählen", systemImage: "plus")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                ForEach(0..<min(liste.count, 2), id: \.self) { depth in
                    let index = depth == 0 ? aktiv : naechste
                    KachelKarte(kachel: liste[index])
                        .frame(maxWidth: .infinity)
                        .scaleEffect(depth == 0 ? 1 : 0.96)
                        .offset(
                            y: stackOffset(depth: depth)
                            + (depth == 0 ? drag : 0)
                        )
                        .opacity(depth == 0 ? 1 : 0.62)
                        .zIndex(Double(2 - depth))
                        .allowsHitTesting(depth == 0)
                }
            }
        }
        .frame(height: cardHeight)
        .frame(maxWidth: .infinity)
        .overlay {
            if !liste.isEmpty {
                HStack(spacing: 12) {
                    Spacer(minLength: 0)
                    VStack(spacing: 6) {
                        ForEach(0..<liste.count, id: \.self) { i in
                            Capsule()
                                .fill(.white.opacity(i == aktiv ? 0.95 : 0.32))
                                .frame(width: 4, height: i == aktiv ? 14 : 5)
                        }
                    }
                }
                .padding(.trailing, 2)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .local)
                .onChanged { value in
                    guard abs(value.translation.height) >= abs(value.translation.width) else { return }
                    drag = min(max(value.translation.height, -pullDistance), pullDistance)
                }
                .onEnded { value in
                    guard !liste.isEmpty else { return }

                    let translation = value.translation.height

                    withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.82)) {
                        if translation <= -pullDistance {
                            top = (aktiv + 1) % liste.count
                        } else if translation >= pullDistance {
                            top = (aktiv - 1 + liste.count) % liste.count
                        }
                        drag = 0
                    }
                }
        )
        .onLongPressGesture(minimumDuration: 0.45) {
            auswaehlen = true
        }
        .sheet(isPresented: $auswaehlen) { KachelAuswahl() }
        .animation(.interactiveSpring(response: 0.28, dampingFraction: 0.82), value: top)
    }

    private var dragDirection: CGFloat {
        if drag < -1 { return -1 }
        if drag > 1 { return 1 }
        return 0
    }

    private func stackOffset(depth: Int) -> CGFloat {
        guard depth > 0 else { return 0 }
        let reveal = min(abs(drag) * 0.16, 22)
        return dragDirection > 0 ? -10 + reveal : 10 - reveal
    }
}

struct KachelAuswahl: View {
    @AppStorage("widgets") private var auswahl = kachelStandard
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ForEach(Kachel.allCases) { k in
                    let an = kacheln(auswahl).contains(k)
                    Toggle(k.rawValue, isOn: Binding(get: { an }, set: { neu in
                        var liste = kacheln(auswahl).filter { $0 != k }
                        if neu { liste.append(k) }
                        auswahl = liste.map(\.rawValue).joined(separator: ",")
                    }))
                }
            }
            .navigationTitle("Widgets")
            .toolbar { Button("Fertig") { dismiss() } }
        }
    }
}

struct KachelKarte: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    let kachel: Kachel
    @State private var wert = 0.0
    @State private var timerActivityError: String?
    @AppStorage("timerEnde") private var ende = 0.0
    @AppStorage("timerMinuten") private var minuten = 5
    @AppStorage("timerName") private var timerName = ""
    @FocusState private var timerNameFocused: Bool
    private let timerNotificationID = "glut-timer-finished"

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.orange.opacity(0.9))
                    Text(kachel.rawValue)
                        .font(.system(size: 16, weight: .semibold, design: .serif))
                }
                Spacer(minLength: 14)
                if kachel == .timer {
                    timer
                } else {
                    gesundheit
                }
            }
            .frame(height: 246)
        }
        .foregroundStyle(.white)
        .task(id: "\(store.healthEnabled) \(phase == .active)") {
            guard store.healthEnabled, kachel != .timer else { return }
            do {
                wert = try await lesen()
            } catch {
                store.healthError = "Apple Health konnte die Widget-Daten nicht laden: \(error.localizedDescription)"
            }
        }
    }

    private var symbol: String {
        switch kachel {
        case .schlaf: "moon.zzz"
        case .kalorien: "flame"
        case .laufen: "figure.run"
        case .timer: "timer"
        }
    }

    private func gross(_ s: String) -> some View {
        Text(s)
            .font(.system(size: 46, weight: .bold, design: .serif))
            .monospacedDigit()
    }

    private var gesundheit: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !store.healthEnabled {
                Text("Mit Apple Health verbinden")
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(.white.opacity(0.8))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    switch kachel {
                    case .schlaf:
                        gross("\(Int(wert) / 3600):" + String(format: "%02d", Int(wert) % 3600 / 60))
                        Text("Std.")
                    case .laufen:
                        gross((wert / 1000).formatted(.number.precision(.fractionLength(0...2))))
                        Text("km")
                    case .kalorien:
                        gross("\(Int(wert))")
                        Text("kcal")
                    case .timer:
                        EmptyView()
                    }
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.72))

                Text(kachel == .schlaf ? "Schlaf letzte Nacht" : "Heute")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.58))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var timer: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { zeit in
            let rest = max(0, Int((ende - zeit.date.timeIntervalSince1970).rounded(.up)))
            let zeigen = rest > 0 ? rest : minuten * 60
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Text(String(format: "%02d:%02d", zeigen / 60, zeigen % 60))
                    .font(.system(size: 68, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)

                HStack(spacing: 10) {
                    if rest == 0 {
                        Menu {
                            ForEach([1, 3, 5, 10, 15, 20, 30, 45, 60], id: \.self) { m in
                                Button("\(m) Min.") { minuten = m }
                            }
                        } label: {
                            Label("\(minuten) Min.", systemImage: "clock")
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    TextField("Timername", text: $timerName)
                        .font(.system(size: 14, weight: .medium))
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .focused($timerNameFocused)
                        .onSubmit { timerNameFocused = false }
                        .frame(maxWidth: 88)
                        .accessibilityLabel("Timername")

                    Button {
                        if rest > 0 {
                            stopTimer()
                        } else {
                            startTimer()
                        }
                    } label: {
                        Label(rest > 0 ? "Stopp" : "Start", systemImage: rest > 0 ? "stop.fill" : "play.fill")
                    }
                }
                .font(.system(size: 13, weight: .semibold))
                .buttonStyle(.bordered)
                .tint(.white.opacity(0.85))

                if let timerActivityError {
                    Text(timerActivityError)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .sensoryFeedback(.success, trigger: rest == 0 && ende > 0)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { timerNameFocused = false }
                }
            }
            .onChange(of: rest) { _, newValue in
                if newValue == 0 && ende > 0 {
                    ende = 0
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    cancelTimerNotification()
                    Task { await endTimerActivities() }
                }
            }
        }
    }

    private func startTimer() {
        let startedAt = Date.now
        let endDate = startedAt.addingTimeInterval(Double(minuten * 60))
        ende = endDate.timeIntervalSince1970

        Task {
            await scheduleTimerNotification(endDate: endDate)

            guard abs(ende - endDate.timeIntervalSince1970) < 1 else { return }

            guard ActivityAuthorizationInfo().areActivitiesEnabled else {
                if timerActivityError == nil {
                    timerActivityError = "Live Activities sind in den iPhone-Einstellungen deaktiviert."
                }
                return
            }

            do {
                await endTimerActivities()
                let cleanName = timerName.trimmingCharacters(in: .whitespacesAndNewlines)
                let attributes = TimerActivityAttributes(timerName: cleanName.isEmpty ? "Timer" : cleanName)
                let content = ActivityContent(
                    state: TimerActivityAttributes.ContentState(startedAt: startedAt, endDate: endDate),
                    staleDate: endDate
                )
                let activity = try await Activity<TimerActivityAttributes>.request(
                    attributes: attributes,
                    content: content,
                    pushType: nil
                )
                guard abs(ende - endDate.timeIntervalSince1970) < 1 else {
                    await activity.end(nil, dismissalPolicy: .immediate)
                    return
                }
                timerActivityError = nil
            } catch {
                timerActivityError = "Live Activity konnte nicht gestartet werden: \(error.localizedDescription)"
            }
        }
    }

    private func stopTimer() {
        ende = 0
        cancelTimerNotification()
        Task { await endTimerActivities() }
    }

    private func scheduleTimerNotification(endDate: Date) async {
        let center = UNUserNotificationCenter.current()

        do {
            let settings = await center.notificationSettings()
            let authorized: Bool
            if settings.authorizationStatus == .notDetermined {
                authorized = try await center.requestAuthorization(options: [.alert, .sound])
            } else {
                authorized = settings.authorizationStatus == .authorized
                    || settings.authorizationStatus == .provisional
                    || settings.authorizationStatus == .ephemeral
            }

            guard authorized else {
                timerActivityError = "Mitteilungen erlauben, damit der Timer auf dem Sperrbildschirm signalisiert."
                return
            }

            guard abs(ende - endDate.timeIntervalSince1970) < 1 else { return }

            let content = UNMutableNotificationContent()
            let cleanName = timerName.trimmingCharacters(in: .whitespacesAndNewlines)
            content.title = cleanName.isEmpty ? "Timer abgelaufen" : "\(cleanName) ist abgelaufen"
            content.body = "Dein Timer ist beendet."
            content.sound = .default

            let interval = max(1, endDate.timeIntervalSinceNow)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            let request = UNNotificationRequest(
                identifier: timerNotificationID,
                content: content,
                trigger: trigger
            )
            try await center.add(request)
            timerActivityError = nil
        } catch {
            timerActivityError = "Timer-Mitteilung konnte nicht geplant werden: \(error.localizedDescription)"
        }
    }

    private func cancelTimerNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [timerNotificationID])
        center.removeDeliveredNotifications(withIdentifiers: [timerNotificationID])
    }

    private func endTimerActivities() async {
        for activity in Activity<TimerActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    // Schlaf in Sekunden, Strecke in Metern, Kalorien in kcal
    private func lesen() async throws -> Double {
        let health = HKHealthStore()
        let heute = Calendar.current.startOfDay(for: .now)
        if kachel == .schlaf {
            let zeitraum = HKQuery.predicateForSamples(withStart: heute.addingTimeInterval(-6 * 3600), end: .now)
            let abfrage = HKSampleQueryDescriptor(
                predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: zeitraum)],
                sortDescriptors: [SortDescriptor(\.startDate)])
            let schlafwerte = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
            var summe = 0.0
            var bis = Date.distantPast
            for s in try await abfrage.result(for: health) where schlafwerte.contains(s.value) && s.endDate > bis {
                summe += s.endDate.timeIntervalSince(max(s.startDate, bis))
                bis = s.endDate
            }
            return summe
        }
        guard kachel != .timer else { return 0 }
        let laufen = kachel == .laufen
        let typ = HKQuantityType(laufen ? .distanceWalkingRunning : .activeEnergyBurned)
        let zeitraum = HKQuery.predicateForSamples(withStart: heute, end: .now)
        let abfrage = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: typ, predicate: zeitraum), options: .cumulativeSum)
        let summe = try await abfrage.result(for: health)?.sumQuantity()
        return summe?.doubleValue(for: laufen ? .meter() : .kilocalorie()) ?? 0
    }
}

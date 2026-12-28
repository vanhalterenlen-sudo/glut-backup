import SwiftUI
import HealthKit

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
                    drag = value.translation.height
                }
                .onEnded { value in
                    guard !liste.isEmpty else { return }

                    let translation = value.translation.height
                    let velocity = value.predictedEndTranslation.height - translation
                    let threshold: CGFloat = 45

                    withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.82)) {
                        if translation < -threshold || velocity < -120 {
                            top = (aktiv + 1) % liste.count
                        } else if translation > threshold || velocity > 120 {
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
    @AppStorage("timerEnde") private var ende = 0.0
    @AppStorage("timerMinuten") private var minuten = 5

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
            if store.healthEnabled, kachel != .timer { wert = await lesen() }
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
            VStack(alignment: .leading, spacing: 12) {
                gross(String(format: "%02d:%02d", zeigen / 60, zeigen % 60))
                HStack(spacing: 12) {
                    if rest == 0 {
                        Menu("Dauer") {
                            ForEach([1, 3, 5, 10, 15, 20, 30, 45, 60], id: \.self) { m in
                                Button("\(m) Min.") { minuten = m }
                            }
                        }
                    }
                    Button {
                        ende = rest > 0 ? 0 : Date.now.timeIntervalSince1970 + Double(minuten * 60)
                    } label: {
                        Label(rest > 0 ? "Stopp" : "Start", systemImage: rest > 0 ? "stop.fill" : "play.fill")
                    }
                }
                .font(.system(size: 13, weight: .semibold))
                .buttonStyle(.bordered)
                .tint(.white.opacity(0.85))
            }
            .sensoryFeedback(.success, trigger: rest == 0 && ende > 0)
        }
    }

    // Schlaf in Sekunden, Strecke in Metern, Kalorien in kcal
    private func lesen() async -> Double {
        let health = HKHealthStore()
        let heute = Calendar.current.startOfDay(for: .now)
        do {
            if kachel == .schlaf {
                let zeitraum = HKQuery.predicateForSamples(withStart: heute.addingTimeInterval(-6 * 3600), end: .now)
                let abfrage = HKSampleQueryDescriptor(
                    predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: zeitraum)],
                    sortDescriptors: [SortDescriptor(\.startDate)])
                let schlafwerte = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
                var summe = 0.0
                var bis = Date.distantPast
                // Überlappungen (z. B. Uhr und iPhone) nur einmal zählen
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
        } catch {
            return 0
        }
    }
}

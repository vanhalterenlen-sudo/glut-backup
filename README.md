# Glut Fitness App

SwiftUI iOS-App nach dem vorhandenen Figma-Design.

## Wichtig: kein lokales Xcode nötig

Das Repository ist auf **XcodeGen + GitHub Actions** ausgelegt.

Du brauchst für den normalen Workflow:
1. Repository zu GitHub pushen.
2. In GitHub unter **Actions** den Workflow **Build Glut IPA** starten.
3. Das Artefakt `Glut-unsigned-ipa` herunterladen.

GitHub verwendet dafür einen macOS Runner und installiert XcodeGen automatisch.

> Für eine echte Installation auf einem iPhone bzw. für TestFlight brauchst du anschließend Apple-Code-Signing/Developer-Account. Der Workflow erzeugt absichtlich eine unsignierte IPA.

## Supabase

Die SQL-Datei `supabase.sql` im Supabase SQL Editor ausführen.

Die App nutzt die vorhandene Supabase-URL und den vorhandenen Publishable Key. Niemals einen `service_role` Key in die App einbauen.

## Apple Health

Die App liest:
- Schritte
- aktive Kalorien
- Trainingsminuten

Die Berechtigung wird erst angefragt, wenn Apple Health in den Einstellungen aktiviert wird.

## Projekt erzeugen

Wenn du lokal einen macOS-Rechner verwendest:

```bash
brew install xcodegen
xcodegen generate
```

Danach kann `Glut.xcodeproj` von XcodeGen erzeugt werden. Der eigentliche Quellcode liegt aber vollständig im Repository unter `Sources/`.

## Architektur

- `Sources/App.swift` — App Root, Navigation, Heute
- `Sources/Data.swift` — Datenmodell, HealthKit und lokale Speicherung
- `Sources/CalendarView.swift` — Kalender
- `Sources/SettingsView.swift` — Einstellungen und Zielverwaltung
- `Sources/Cloud.swift` — Supabase Auth + Backup
- `project.yml` — XcodeGen-Projektdefinition
- `.github/workflows/build.yml` — GitHub-Build

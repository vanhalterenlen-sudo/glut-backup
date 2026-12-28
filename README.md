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
- Laufstrecke
- Schlaf

Die Berechtigung wird beim ersten Start angeboten und kann später in den Einstellungen aktiviert werden.

Für Apple Health wird kein API-Key benötigt. Die App benötigt die HealthKit-Berechtigung und eine gültige Signierung für iOS. Die vorhandenen GitHub/Codemagic-Builds erzeugen derzeit eine unsignierte/Ad-hoc-IPA, in der HealthKit unter Umständen nicht freigeschaltet ist. Für Health-Zugriff muss die App mit einem Apple-Developer-Profil, HealthKit-Capability und App-ID signiert auf dem iPhone installiert werden.

## Home-Bildschirm-Widgets und Timer

XcodeGen baut zusätzlich die WidgetKit-Erweiterung `GlutWidgets`. Sie stellt getrennte Widgets für Kalender, Tagesziele und Schlaf sowie eine Live Activity für den Timer bereit. Die Widgets teilen ihren Datenstand über die App Group `group.de.glut.fitness`.

Für eine signierte iPhone-Installation muss diese App Group im Apple Developer Account für die App- und Widget-Bundle-ID aktiviert und in den jeweiligen Provisioning Profiles enthalten sein. Timer-Mitteilungen und Live Activities müssen außerdem in iOS erlaubt sein. Auf Geräten mit Dynamic Island kann iOS die Timer-Live-Activity dort zusätzlich zum Sperrbildschirm anzeigen.

Der Timer erscheint als Live Activity mit Countdown und Fortschritt auf dem Sperrbildschirm; die Dynamic-Island-Bereiche bleiben leer. iOS kann Systemanzeigen trotzdem selbst steuern. Beim Ablauf plant die App eine Mitteilung mit Standardsignal; ob iOS den Bildschirm einschaltet oder vibriert, hängt von Mitteilungs-, Fokus- und Geräteeinstellungen ab. Drittanbieter-Apps können den systemeigenen Clock-Timer nicht starten.

Das Kalender-Widget zeigt den aktuellen Monat als Raster; abgerundete farbige Tagesfelder visualisieren den Fortschritt.

## Streaks und Erinnerungen

Ein Streak-Tag zählt, sobald mindestens ein Ziel erreicht ist. In den Einstellungen können wiederkehrende Ruhetage gewählt werden; diese Tage werden bei der Serie übersprungen. Optionale tägliche Mitteilungen gibt es um 08:00, 17:00 und 20:00 Uhr. Sie werden lokal von iOS geplant und benötigen die Mitteilungsfreigabe.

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
- `WidgetExtension/GlutWidgets.swift` — Home-Bildschirm-Widgets und Timer-Live-Activity
- `Shared/` — gemeinsame Widget- und Live-Activity-Datenmodelle
- `project.yml` — XcodeGen-Projektdefinition
- `.github/workflows/bulid.yml` — GitHub-Build

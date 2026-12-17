# TaktAtlas

[English](README.md)

TaktAtlas ist eine 3D-Schreibtischuhr für macOS. Du kannst sie drehen, um beide Seiten zu sehen, ein Zifferblatt mit Wochentag und Datum wählen und einen einmaligen oder täglichen Wecker stellen.

| Original-Zifferblatt | Zifferblatt mit Datum |
| :---: | :---: |
| <img src="docs/screenshots/original.png" width="300" alt="TaktAtlas mit dem Original-Zifferblatt"> | <img src="docs/screenshots/date.png" width="300" alt="TaktAtlas mit Wochentag und Datum auf drei Uhr"> |

## Funktionen

- Du kannst zwischen dem Original-Zifferblatt und einer Variante mit Wochentag und Datum auf drei Uhr wählen.
- Dreh die Uhr horizontal oder vertikal um volle 360°, um beide Seiten zu sehen. Die Größe kannst du frei einstellen.
- Im Schweizer Modus erreicht der Sekundenzeiger die Zwölf nach 58,5 Sekunden und hält dort 1,5 Sekunden an. Zum Minutenwechsel springt der Minutenzeiger weiter.
- Die Uhr kann auf dem Schreibtisch, auf normaler Fensterebene oder im Vordergrund liegen. Klicks kannst du durchreichen lassen. Das Dock-Symbol ist optional.
- Der Wecker klingelt einmal oder täglich, solange TaktAtlas läuft. Er kann den Mac nicht aufwecken.
- TaktAtlas nutzt die lokale Uhrzeit des Macs und funktioniert offline.

## Aus dem Quellcode bauen

Öffne auf einem Mac mit Apple Silicon die Datei `SwissClock.xcodeproj` in Xcode 26 oder neuer. Wähle das Schema **TaktAtlas** und starte die App mit ⌘R. TaktAtlas setzt macOS 14 oder neuer voraus. Die Darstellungsvarianten des App-Symbols brauchen eine neuere macOS-Version, die sie unterstützt. Xcode verarbeitet die Symboldaten beim Bauen. Für einen lokalen Build brauchst du weder ein Apple-Developer-Team noch zusätzliche Projektabhängigkeiten.

Im Repository-Ordner:

```sh
xcodebuild -project SwissClock.xcodeproj -scheme TaktAtlas -configuration Release -destination 'platform=macOS,arch=arm64' build
```

Der Apple-Silicon-Build wurde mit Xcode 27.3 geprüft. Der Code ließ sich auch für Intel kompilieren, wurde aber nicht auf einem Intel-Mac ausgeführt.

## Download

[TaktAtlas Beta 1](https://github.com/Schrotty74/TaktAtlas/releases/tag/v0.1.0-beta.1) ist für Macs mit Apple Silicon. Öffne die DMG und zieh **TaktAtlas** in den Ordner **Programme**. In der [Prüfsummendatei](https://github.com/Schrotty74/TaktAtlas/releases/download/v0.1.0-beta.1/SHA256SUMS.txt) steht je eine Prüfsumme für die DMG und die ZIP.

## Erster Start unter macOS

Diese Beta ist ad-hoc signiert und nicht notarisiert. Wenn macOS sie blockiert, öffne sie nur, wenn du sie aus diesem Repository geladen hast und ihr vertraust.

1. Versuche einmal, **TaktAtlas** zu öffnen.
2. Öffne **Systemeinstellungen → Datenschutz & Sicherheit** und scrolle zu **Sicherheit**.
3. Klicke bei TaktAtlas auf **Dennoch öffnen** und bestätige mit **Öffnen**. macOS fragt gegebenenfalls nach einer Bestätigung mit Passwort oder Touch ID.

Die Schaltfläche ist nach dem blockierten Start nur eine begrenzte Zeit sichtbar. Falls sie fehlt, versuche die App erneut zu öffnen und kehre zu den Einstellungen zurück. Die Ausnahme gilt nur für TaktAtlas. Gatekeeper bleibt eingeschaltet. Siehe [Apples Anleitung zum sicheren Öffnen von Apps](https://support.apple.com/de-at/102445).

Eigenständig entwickelt von **Schrotty74**. TaktAtlas ist kein Produkt der Schweizerischen Bundesbahnen (SBB). Die Lizenz für den Quellcode gewährt keine Rechte am [Design der SBB-Bahnhofsuhr](https://digital.sbb.ch/de/foundation/brand/watch/).

## Repo-Aktivität

![TaktAtlas-Repository-Aktivität auf GitHub](https://repobeats.axiom.co/api/embed/655d779c90cd5c9db1ab1f65700dcdf7425f50fa.svg)

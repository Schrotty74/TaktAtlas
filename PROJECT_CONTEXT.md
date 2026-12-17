# TaktAtlas weiterentwickeln

## Aufbau

SwiftUI stellt die Einstellungen, AppKit das Fenster und das Menüleistensymbol. Die `WKWebView` lädt die lokale Uhr aus `SwissClock/Resources/Clock.html`. Diese Fassung ist für die App zugeschnitten. Die ursprüngliche Bahnhofsuhr-V2.html bleibt unverändert.

Der Renderer liest die Systemzeit, statt seit Programmstart Sekunden zu zählen. Das ist wichtig nach Ruhezustand und Zeitänderungen. Die native Steuerung übergibt die Anzeigeoptionen an den Renderer. Eine ausgeblendete Uhr soll keine neuen Bilder zeichnen.

Benutzereinstellungen gehören in `UserDefaults`, nicht in die HTML-Datei. Zoom und Ausrichtung sollen auch nach einem Neustart erhalten bleiben. Beim Speichern der Fensterposition die Bildschirmzuordnung mitführen, damit die Uhr nach dem Abziehen eines Monitors erreichbar bleibt.

## Name und Dokumentation

Der sichtbare Name, das Xcode-Ziel und das Schema lauten **TaktAtlas**. Projektordner und Projektdatei behalten ihren bisherigen Namen, damit vorhandene Pfade weiter funktionieren. Die Bundle-ID `de.schrotty74.SwissClock` bleibt unverändert. Damit bleiben auch die bisherigen Einstellungen der App zugeordnet.

`README.md` ist Englisch, `README.de.md` Deutsch. Beide Fassungen verlinken aufeinander. Release Notes erscheinen immer nur auf Englisch, auch für Betas. Der Changelog enthält englische Einträge.

## Fenster und Eingaben

Klickdurchleitung muss sich immer über das Menüleistensymbol ausschalten lassen. Bei Änderungen an der Eingabebehandlung Vorder- und Rückseite, Schräglage, Größenänderung und Positionssperre gemeinsam prüfen. Transparente Bereiche lassen sich nicht allein mit dem rechteckigen Fensterrahmen verlässlich erkennen.

Für den Wechsel der Fensterebene und beim Anschluss eines Monitors sind echte macOS-Tests sinnvoll. Ein Renderer-Test ersetzt weder eine Prüfung der Spaces noch der Anzeige auf mehreren Monitoren.

## Zifferblatt und Wecker

Der Renderer wählt das Original, wenn ältere Einstellungen noch kein Zifferblatt gespeichert haben. Die Datumsanzeige liest den lokalen Kalendertag. Glasreflexionen bleiben ein eigener Schalter.

Weckzeit und Wiederholung stehen in einem separaten `UserDefaults`-Eintrag. Das Abschalten des Uhrfensters pausiert den Renderer, nicht den Wecker. TaktAtlas speichert den verarbeiteten Wecktermin vor der Tonausgabe. So kann etwa das Aufwachen keinen bereits verarbeiteten Termin erneut auslösen. Mehr als fünf Minuten alte Termine überspringt der Wecker.

## Vor einer Freigabe prüfen

- Der Sekundenzeiger erreicht bei 58,5 Sekunden die Zwölf. Ab dem Minutenwechsel läuft er weiter; der Minutenzeiger rückt genau dann vor.
- Eine Drehung um 360 Grad kehrt zur Ausgangsansicht zurück. Auf der Rückseite gibt es ein lesbares Zifferblatt.
- Die Uhr reagiert nach Ruhezustand und Uhrzeitänderung wieder auf die Systemzeit.
- Gewählte Größe, Winkel, Position und Fensterebene bleiben nach einem Neustart erhalten.
- Klickdurchleitung über das Menüleistensymbol aus- und wieder einschalten. Danach Position, Größe und Kontextmenü prüfen.
- Bildrate und Last getrennt für eingeblendete und verborgene Uhr messen. Die eingestellte Bildrate ist eine Obergrenze, keine Zusage gleichmäßiger Darstellung unter Last.
- Bei Bedarf den Anmeldestart auf einem Testsystem kontrollieren. Für den lokalen Build seine Freigabe in den macOS-Einstellungen beachten.

Schreibtisch, Spaces und Lastmessung als getestet ausweisen, wenn der jeweilige Versuch tatsächlich gelaufen ist.

## Grenzen

Die App bleibt offline und verwendet keine externen Abhängigkeiten. Keine Telemetrie, keine Nutzerkennungen. Vor jeder möglichen Veröffentlichung müssen Rechte an Uhrendesign, HTML-Vorlage und Projektname geklärt sein. Der Entwicklername lautet Schrotty74.

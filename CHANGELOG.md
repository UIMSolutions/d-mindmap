# Changelog

Format nach [Keep a Changelog](https://keepachangelog.com/de/1.1.0/), Versionen nach [SemVer](https://semver.org/lang/de/).

## [Unreleased]

### Hinzugefügt
- **Projekte**: anlegen, bearbeiten, löschen; Mindmaps einem Projekt zuordnen (beim Erstellen/Import,
  über die Übersicht oder im Editor), Projektfilter in der Übersicht, Projektseite mit allen Mindmaps
- **Suche**: übergreifend (Kopfzeile, `/search`) und projektspezifisch (Projektseite) über Projekte,
  Mindmap-Titel, Element-Texte, Beschreibungen und zugeordnete Personen; REST `GET /api/v1/search`
- **Personen**: verwalten (Name, E-Mail, Rolle) und Mindmap-Elementen zuordnen; Avatare am Element,
  Personenseite mit allen Zuordnungen
- **Beschreibungen** für jedes Element (mehrzeilig), Tooltip und Marker am Element; Export/Import über
  JSON und OPML (`_note`)
- **Verknüpfte Mindmaps**: Element verweist auf eine andere Mindmap (Pfeil-Marker öffnet sie),
  „Verweise hierher“ (Backlinks); Verknüpfungen auf gelöschte Mindmaps werden entfernt
- Detail-Panel im Editor (Taste `I`), Hilfe-Dialog (`F1`/`?`), Hilfeseite `/help`, Hinweise und Tooltips
- **Sprachen Deutsch und Englisch** (Browsersprache oder Umschalter, Cookie `mm_lang`), inkl.
  übersetzter Fehlermeldungen der API

### Geändert
- Domain-Exceptions tragen Nachrichtenschlüssel statt fertiger Texte (Übersetzung in der Präsentationsschicht)
- Mindmap-Dokumente: Schema-Version 2 (Projekt, Beschreibung, Personen, Verknüpfung); Version-1-Dateien
  werden unverändert gelesen. Projekte/Personen liegen in `projects/` und `persons/` im Datenverzeichnis

## [0.1.0] – 2026-12-06

### Hinzugefügt
- Mindmap-Editor mit SVG-Darstellung, Minimap (Canvas), Zoom/Pan, Tastatursteuerung
- Drag & Drop von Teilbäumen, Umhängen per Shift + Ziehen
- Farben, Formen, Ein-/Ausklappen, Auto-Layout radial und als Baum
- Export: PNG (Optionen für Auflösung und Hintergrund), SVG, Markdown, OPML, FreeMind, JSON
- Import: Markdown/Text, OPML, FreeMind/Freeplane, JSON – als neue Mindmap oder als Teilbaum
- Live-Sync mehrerer Editoren über Server-Sent Events
- Desktop-Modus mit WebView (WebKitGTK), Server-Modus für den Browser
- Konfiguration über Datei, Umgebungsvariablen und CLI; XDG-Verzeichnisse
- Pakete: Flatpak, Docker, AUR, .deb

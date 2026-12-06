# NAF v4 – Architekturbeschreibung „Mindmap“

## C1 – Concepts (Capability-Sicht)

| Capability | Beschreibung |
|---|---|
| C1 Ideen strukturieren | Hierarchische Mindmaps erstellen und bearbeiten |
| C2 Visualisieren | Interaktive Darstellung (SVG), Auto-Layout, Minimap |
| C3 Teilen & Weiterverwenden | Export als PNG, SVG, Markdown, OPML, FreeMind, JSON |
| C6 Übernehmen | Import aus Markdown/Text, OPML, FreeMind, JSON – neu oder als Teilbaum |
| C4 Zusammenarbeiten | Live-Aktualisierung mehrerer offener Editoren |
| C5 Betreiben | Konfiguration, Logging, Metriken, Health-Check, TLS |

## S – Service Specifications

| Service | Schnittstelle | Port |
|---|---|---|
| Mindmap-Abfragen | REST GET `/api/v1/mindmaps[/:id]` | `IMindmapQueries` |
| Mindmap-Kommandos | REST POST/PUT/PATCH/DELETE `/api/v1/...` | `IMindmapCommands` |
| Export | GET `/mindmaps/:id/export.{md,opml,mm,json}`, POST `/api/v1/mindmaps/:id/exports` | `IMindmapExportService` |
| Import | POST `/api/v1/mindmaps/import`, `/api/v1/mindmaps/:id/import`, `/mindmaps/import` (Upload) | `IMindmapImportService` |
| Änderungsbenachrichtigung | SSE `/api/v1/mindmaps/:id/events` | `IMindmapEventPublisher` |
| Betrieb | `/health`, `/api/v1/metrics` | – |

## L – Logical Specifications

- **L2 Logical Scenario:** Benutzer → Editor (Browser/WebView) → REST-Adapter → Interactor
  → Domain (Mindmap-Aggregat) → Repository-Port → Datei-/Memory-Adapter; Event-Bus → SSE → andere Editoren.
- **L4 Logical Activities:** Laden → Mutieren (Aggregat prüft Invarianten) → Speichern → Event publizieren → DTO zurück.
- **L7 Logical Data Model:** `Mindmap(id, title, createdAt, updatedAt)` 1—* `MindmapNode(id, parentId, text, position, color, shape, collapsed)`.
  Invarianten: genau ein Wurzelknoten, keine Zyklen, Text 1–1000 Zeichen, max. 5000 Knoten.

## P – Physical Resource Specifications

| Ressource | Ausprägung |
|---|---|
| P1 Server-Prozess | `mindmap` (vibe.d 0.10.7, Event-Loop, Fibers), Port 8090 |
| P1 Desktop-Prozess | `mindmap-desktop`: vibe.d auf Hintergrund-Thread + WebView (WebKitGTK / WebView2 / WKWebView) auf Main-Thread |
| P2 Speicher | `data/mindmaps/<uuid>.json` (atomares Schreiben via Temp-Datei + rename) |
| P2 Exportverzeichnis | `MINDMAP_EXPORT_DIR` / `~/Downloads` (Desktop-Exporte, nie überschreibend) |
| P3 Client | Browser / WebView: tabler.io, htmx, Vanilla-JS-Editor (SVG + Canvas) |
| P4 Konfiguration | `config/default.json`, `MINDMAP_*`-Umgebungsvariablen, CLI |

## A – Architecture Meta-Data

| Feld | Wert |
|---|---|
| Architekturstil | Clean / Hexagonal Architecture (Ports & Adapters) |
| Sprache / Framework | D, vibe.d 0.10.7, Diet-Templates |
| Frontend | tabler.io 1.0, htmx 2, SVG, HTML5 Canvas |
| Stand | 2026-12-06 |

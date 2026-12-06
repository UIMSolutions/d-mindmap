# Mindmap – vibe.d + SVG/Canvas + WebView

Mindmap-Anwendung mit einem **D/vibe.d 0.10.7**-Backend in **Clean-/Hexagonal-Architektur**
und einem Editor auf Basis von **SVG** (Knoten & Kanten), **HTML5 Canvas** (Textmessung,
Minimap, PNG-Export) sowie **tabler.io + htmx** für die serverseitig gerenderten Seiten.
Läuft als Webserver im Browser oder als Desktop-App in einem nativen **WebView**-Fenster.

## Funktionen

- Mindmaps anlegen, umbenennen, löschen (Übersicht mit tabler-Cards, Löschen per htmx)
- Editor: Knoten hinzufügen (Kind/Geschwister), inline bearbeiten, löschen, ein-/ausklappen
- Drag & Drop ganzer Teilbäume, **Shift + Ziehen** auf einen Knoten hängt um (zyklensicher)
- Farben (optional für den ganzen Ast), Formen (abgerundet, Rechteck, Pille, Ellipse)
- Auto-Layout **radial** oder **Baum** (Domain-Service im Backend)
- Zoom (Mausrad, `+`/`-`/`0`), Pan, Minimap mit Klick-Navigation
- Export: **PNG** (Canvas, 1×–4×, weiß/hellgrau/transparent, optional mit Raster), **SVG**,
  **Markdown**, **OPML**, **FreeMind** (`.mm`), **JSON** (verlustfrei, wieder importierbar) –
  im Editor und direkt aus der Übersicht
- Import: **Markdown/Text** (Überschriften, Listen, Einrückung), **OPML**, **FreeMind/Freeplane**,
  **JSON** – als neue Mindmap (Übersicht: Datei oder eingefügter Text) oder als Teilbaum unter dem
  ausgewählten Knoten (Editor → „Import“); Format wird automatisch erkannt
- Desktop-Modus: Da das WebView keine Downloads kann, speichert der Server Exporte im
  Exportverzeichnis (Standard `~/Downloads`) und meldet den Pfad
- Live-Sync zwischen mehreren offenen Editoren über Server-Sent Events
- Speicher: JSON-Dateien (`data/mindmaps/`) oder In-Memory

### Tastatur

| Taste | Aktion |
|---|---|
| `Tab` | Kind hinzufügen |
| `Enter` | Geschwister hinzufügen |
| `F2` / Doppelklick | Text bearbeiten |
| `Entf` / `Backspace` | Knoten (mit Teilbaum) löschen |
| `Leertaste` | Ein-/Ausklappen |
| Pfeiltasten | Navigation |
| `+` `-` `0` | Zoom / Einpassen |
| Doppelklick auf Hintergrund | neuer Knoten an dieser Stelle |

## Start

Voraussetzungen: `dmd` oder `ldc2`, `dub`.

```bash
# Server-Modus (Browser)
dub run -- --open              # http://127.0.0.1:8090
dub run -- --port 9000 --storage memory

# Desktop-Modus (WebView, Linux benötigt WebKitGTK-Header)
sudo apt install libgtk-3-dev libwebkit2gtk-4.1-dev
dub run -c desktop

# Tests
dub test
```

Die Binaries landen in `build/bin/`. Beim Start aus dem Projektverzeichnis werden
`config/`, `public/` und `data/` relativ gefunden.

> Die Seiten laden tabler.io, Tabler Icons und htmx vom CDN (jsdelivr/unpkg).
> Für vollständig offline nutzbare Desktop-Builds die Dateien nach `public/vendor/` legen
> und die Links in `views/layout.dt` anpassen.

## Konfiguration

Reihenfolge (niedrig → hoch): Defaults im Code → `config/default.json` → Umgebungsvariablen → CLI.

| Variable | CLI | Bedeutung | Default |
|---|---|---|---|
| `MINDMAP_CONFIG` | `--config` | Pfad der Config-Datei | `config/default.json` |
| `MINDMAP_HOST` | `--host` | Bind-Adresse | `127.0.0.1` |
| `MINDMAP_PORT` | `--port` | Port | `8090` |
| `MINDMAP_STORAGE` | `--storage` | `file` \| `memory` | `file` |
| `MINDMAP_DATA_DIR` | `--data-dir` | Ablage der JSON-Dateien | `data/mindmaps` |
| `MINDMAP_LOG_LEVEL` | `--log-level` | `trace`…`error` | `info` |
| `MINDMAP_EXPORT_DIR` | – | Ziel für serverseitige Exporte (Desktop) | `$XDG_DOWNLOAD_DIR`, `~/Downloads`, sonst `data/exports` |
| `MINDMAP_TLS_CERT` + `MINDMAP_TLS_KEY` | – | aktiviert HTTPS | aus |

## REST-API (`/api/v1`)

| Methode | Pfad | Body |
|---|---|---|
| GET | `/mindmaps` | – |
| POST | `/mindmaps` | `{title}` |
| GET / PUT / DELETE | `/mindmaps/:id` | PUT: `{title}` |
| POST | `/mindmaps/:id/nodes` | `{parentId, text, x, y}` |
| PATCH | `/mindmaps/:id/nodes/:nodeId` | optional: `text, color, colorWholeBranch, shape, collapsed, x, y` |
| DELETE | `/mindmaps/:id/nodes/:nodeId` | – |
| POST | `/mindmaps/:id/nodes/:nodeId/reparent` | `{parentId}` |
| POST | `/mindmaps/:id/moves` | `{moves:[{nodeId,x,y}]}` |
| POST | `/mindmaps/:id/layout` | `{kind: "radial" \| "tree"}` |
| POST | `/mindmaps/import` | `{content, format?: "auto"\|"markdown"\|"opml"\|"freemind"\|"json", fileName?, title?}` |
| POST | `/mindmaps/:id/import` | `{parentId, content, format?, fileName?}` – als Teilbaum einhängen |
| POST | `/mindmaps/:id/exports` | `{format: "md"\|"opml"\|"json"\|"mm"}` oder `{format: "png"\|"svg", data: <Base64/Data-URL>}` → `{path, fileName, bytes}` |
| GET | `/mindmaps/:id/events` | SSE-Stream |
| GET | `/health`, `/api/v1/metrics` | – |

Alle Kommandos liefern den vollständigen neuen Zustand der Mindmap. Fehler:
`400` Validierung, `404` nicht gefunden, `409` unzulässige Operation – jeweils `{error, status}`.

Webseiten: `/` (Übersicht), `/mindmaps/:id` (Editor, `?export=png|svg|md|opml|mm|json` exportiert direkt),
`/mindmaps/:id/export.{md,opml,mm,json}` (Download), `POST /mindmaps/import` (Multipart-Upload, htmx).

### Importformate

| Format | Erkennung | Abbildung |
|---|---|---|
| Markdown / Text | `.md`, `.markdown`, `.txt`, sonst Standard | `#` = Wurzel, `##`… = Ebenen, Listen (`-`, `*`, `+`, `1.`, `[ ]`) und eingerückte Zeilen nach Einrückung |
| OPML | `.opml` oder `<opml` | `<outline text>`; mehrere Top-Level-Outlines → Wurzel = `<head><title>` |
| FreeMind / Freeplane | `.mm` oder `<map` | `<node TEXT COLOR FOLDED>`, Rich-Content als Text |
| JSON | `.json` oder `{` | nativer Export (Positionen, Farben, Formen bleiben erhalten) oder verschachtelt `{text, children}` |

Texte werden auf 1000 Zeichen gekürzt, maximal 5000 Knoten pro Mindmap.

## Architektur

```
source/
  app.d                          Einstiegspunkt
  uim/mindmap/
    bootstrap.d                  Composition Root (Verdrahtung)
    domain/                      Mindmap (Aggregate Root), MindmapNode, Value Objects,
                                 Enums, Layout-Service, Exceptions – ohne Framework-Abhängigkeit
    ports/                       usecases (IMindmapCommands/Queries), services (Export),
                                 repositories, storages, messaging
    application/                 Interactors, Export-/Import-Service, Importer (Markdown, OPML,
                                 FreeMind, JSON → Outline), DTOs
    infrastructure/              configuration, logging, monitoring, security (TLS/Header),
                                 workers (Event-Bus), clients (Browser öffnen)
    persistence/                 records, mappers, storages (Datei/Memory, Export-Verzeichnis), repositories
    presentation/                rest, http (Server, SSE, Health), web (Diet), cli, webview
views/                           Diet-Templates (tabler.io, htmx)
public/                          Editor-JS (SVG/Canvas), CSS, Favicon
config/  data/  docs/  tests/  build/
```

Abhängigkeiten zeigen nur nach innen: `presentation → ports ← application → domain`,
`persistence → ports/domain`. Details: [docs/naf.md](docs/naf.md), [docs/uml.md](docs/uml.md).

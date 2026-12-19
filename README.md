# D-Mindmap

[![CI](https://github.com/UIMSolutions/d-mindmap/actions/workflows/ci.yml/badge.svg)](https://github.com/UIMSolutions/d-mindmap/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

Schnelle, tastaturfreundliche Mindmap-Anwendung für Linux – als Desktop-App (WebView) oder
als Webserver im Browser. Backend in **D/vibe.d 0.10.7** mit **Clean-/Hexagonal-Architektur**,
Editor mit **SVG** (Knoten & Kanten) und **HTML5 Canvas** (Textmessung, Minimap, PNG-Export),
Oberfläche mit **tabler.io + htmx** (lokal mitgeliefert, funktioniert offline).

![Editor](docs/screenshots/editor.png)

## Installation

| Weg | Befehl |
|---|---|
| Flatpak (Flathub) | `flatpak install flathub io.github.UIMSolutions.DMindmap` |
| Flatpak-Bundle (Release) | `flatpak install --user d-mindmap.flatpak` |
| Debian/Ubuntu | `sudo apt install ./d-mindmap_<version>_amd64.deb` |
| Arch (AUR) | `yay -S d-mindmap` |
| Docker (Server) | `docker run -p 8090:8090 -v d-mindmap:/data ghcr.io/uimsolutions/d-mindmap` |
| Aus den Quellen | siehe [Start](#start) und `build/scripts/install.sh` |

Daten liegen unter `~/.local/share/d-mindmap/mindmaps/` (Flatpak: `~/.var/app/io.github.UIMSolutions.DMindmap/data/…`),
eigene Einstellungen optional in `~/.config/d-mindmap/config.json`.

## Funktionen

- Mindmaps anlegen, umbenennen, löschen (Übersicht mit tabler-Cards, Löschen per htmx)
- **Projekte** anlegen und verwalten, Mindmaps Projekten zuordnen, nach Projekt filtern
- **Suche** übergreifend und projektspezifisch (Titel, Elemente, Beschreibungen, Personen)
- **Personen** verwalten und Mindmap-Elementen zuordnen (Avatare am Element)
- **Beschreibung** für jedes Element, **Verknüpfung** von Elementen mit anderen Mindmaps inkl. Rückverweisen
- Oberfläche auf **Deutsch und Englisch**, Hilfeseite (`/help`), Editor-Hilfe (`F1`) und Hinweise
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
| `I` | Detail-Panel (Beschreibung, Personen, Verknüpfung, Projekt) |
| `F1` / `?` | Hilfe |

## Start

Voraussetzungen: `ldc2` oder `dmd`, `dub`, `libssl-dev`.

```bash
# Server-Modus (Browser)
dub run -- --open              # http://127.0.0.1:8090
dub run -- --port 9000 --storage memory

# Desktop-Modus (WebView, benötigt WebKitGTK-Header)
sudo apt install libgtk-3-dev libwebkit2gtk-4.1-dev
dub run -c desktop             # wählt automatisch einen freien lokalen Port

# Tests
dub test

# Installation (Binaries aus build/bin, Ressourcen nach PREFIX/share/d-mindmap)
dub build -b release -c server && dub build -b release -c desktop
sudo build/scripts/install.sh /usr/local
```

Ressourcen (`public/`, `config/`) werden gesucht in `$MINDMAP_RESOURCE_DIR`,
`<bin>/../share/d-mindmap` und – im Quellbaum – `<bin>/../..`.

## Pakete bauen

| Ziel | Dateien |
|---|---|
| Flatpak | `build/flatpak/` – Manifest (GNOME 51), `build.sh`, `dub-sources.json` (Offline-Quellen, mit `generate-dub-sources.py` neu erzeugen) |
| Flathub-Einreichung | `build/flathub/` – [SUBMISSION.md](build/flathub/SUBMISSION.md), `prepare-submission.py vX.Y.Z` |
| Docker | `build/docker/Dockerfile` |
| AUR | `build/aur/PKGBUILD` |
| .deb / Tarball / Flatpak-Bundle / Docker-Image | automatisch per `.github/workflows/release.yml` bei Tags `v*` |
| Desktop-Integration | `build/linux/` – `.desktop`, AppStream-`metainfo.xml`, Icon |

```bash
flatpak-builder --user --install --force-clean .flatpak-build build/flatpak/io.github.UIMSolutions.DMindmap.yml
flatpak run io.github.UIMSolutions.DMindmap
```

## Konfiguration

Reihenfolge (niedrig → hoch): Defaults im Code → mitgeliefertes `config/default.json` →
`~/.config/d-mindmap/config.json` → Umgebungsvariablen → CLI.

| Variable | CLI | Bedeutung | Default |
|---|---|---|---|
| `MINDMAP_CONFIG` | `--config` | genau diese Config-Datei verwenden | mitgelieferte Defaults + User-Datei |
| `MINDMAP_HOST` | `--host` | Bind-Adresse | `127.0.0.1` |
| `MINDMAP_PORT` | `--port` | Port | `8090` |
| `MINDMAP_STORAGE` | `--storage` | `file` \| `memory` | `file` |
| `MINDMAP_DATA_DIR` | `--data-dir` | Ablage der JSON-Dateien | `$XDG_DATA_HOME/d-mindmap/mindmaps` |
| `MINDMAP_LOG_LEVEL` | `--log-level` | `trace`…`error` | `info` |
| `MINDMAP_EXPORT_DIR` | – | Ziel für serverseitige Exporte (Desktop) | `$XDG_DOWNLOAD_DIR`, `~/Downloads`, sonst `$XDG_DATA_HOME/d-mindmap/exports` |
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
public/                          Editor-JS (SVG/Canvas), CSS, Icons, vendor/ (tabler, htmx)
build/                           linux/ flatpak/ docker/ aur/ scripts/
config/  data/  docs/  tests/
```

Abhängigkeiten zeigen nur nach innen: `presentation → ports ← application → domain`,
`persistence → ports/domain`. Details: [docs/naf.md](docs/naf.md), [docs/uml.md](docs/uml.md).

## Mitmachen & Lizenz

Beiträge sind willkommen – siehe [CONTRIBUTING.md](CONTRIBUTING.md) und [CHANGELOG.md](CHANGELOG.md).

D-Mindmap steht unter der [Apache License 2.0](LICENSE). Mitgelieferte Drittkomponenten
(tabler.io, Tabler Icons – MIT; htmx – 0BSD) sind in [NOTICE](NOTICE) aufgeführt.

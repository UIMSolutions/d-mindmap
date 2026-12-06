# Mitmachen bei D-Mindmap

Danke für dein Interesse! Fehlerberichte, Ideen und Pull Requests sind willkommen.

## Entwicklung

```bash
sudo apt install ldc dub libssl-dev libgtk-3-dev libwebkit2gtk-4.1-dev
dub test                 # Unit-Tests
dub run -- --storage memory --open
dub run -c desktop
```

## Architektur-Regeln

Das Projekt folgt einer Clean-/Hexagonal-Architektur (siehe [README](README.md#architektur),
[docs/uml.md](docs/uml.md)):

- `domain/` kennt kein vibe.d und keine anderen Schichten.
- Use Cases und Services sprechen nur über Interfaces in `ports/` mit Adaptern.
- Neue Adapter (Speicher, Formate, Oberflächen) kommen nach `persistence/`, `infrastructure/`
  oder `presentation/` und werden in `bootstrap.d` verdrahtet.
- Neue Import-Formate: Parser nach `application/services/importers/`, liefert einen `OutlineNode`-Baum.

## Pull Requests

1. Issue anlegen oder kommentieren, bevor größere Änderungen starten.
2. Kleine, fokussierte Commits; `dub test` muss grün sein.
3. Neue Logik mit `unittest`-Blöcken absichern.
4. Bei Änderungen an Abhängigkeiten `build/flatpak/generate-dub-sources.py` ausführen.
5. Nutzersichtbare Änderungen in `CHANGELOG.md` unter „Unreleased“ eintragen.

## Release

1. Version in `CHANGELOG.md`, `build/linux/*.metainfo.xml` (`<release>`) und `build/aur/PKGBUILD` setzen.
2. Tag `vX.Y.Z` pushen – `release.yml` baut Tarball, .deb, Flatpak-Bundle und Docker-Image.
3. Flathub: `build/flathub/prepare-submission.py vX.Y.Z` und das Ergebnis ins Repo
   `flathub/io.github.UIMSolutions.DMindmap` übernehmen (Erst-Einreichung: [SUBMISSION.md](build/flathub/SUBMISSION.md)).

Mit dem Einreichen eines Beitrags stimmst du zu, dass er unter der Apache License 2.0 steht.

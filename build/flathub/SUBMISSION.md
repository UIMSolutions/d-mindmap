# D-Mindmap auf Flathub einreichen

App-ID: `io.github.UIMSolutions.DMindmap` – die Domain `io.github.UIMSolutions` wird über
das GitHub-Konto bzw. die Organisation **UIMSolutions** verifiziert.

## 1. Release vorbereiten

```bash
# Abhängigkeiten geändert? Dann Offline-Quellen neu erzeugen
build/flatpak/generate-dub-sources.py

# lokal bauen und prüfen (GNOME 51 SDK + ldc//26.08 + llvm22//26.08 werden bei Bedarf installiert)
flatpak-builder --user --install-deps-from=flathub --force-clean .flatpak-build \
    build/flatpak/io.github.UIMSolutions.DMindmap.yml
flatpak run --command=flatpak-builder-lint org.flatpak.Builder manifest build/flatpak/io.github.UIMSolutions.DMindmap.yml
flatpak run --command=flatpak-builder-lint org.flatpak.Builder appstream build/linux/io.github.UIMSolutions.DMindmap.metainfo.xml

git tag -a v0.1.0 -m "D-Mindmap 0.1.0"
git push origin main v0.1.0
```

Die Screenshot-URLs in der Metainfo zeigen auf den Tag (`…/v0.1.0/docs/screenshots/…`) –
sie funktionieren erst, wenn der Tag gepusht ist.

## 2. Einreichungs-Manifest erzeugen

```bash
build/flathub/prepare-submission.py v0.1.0
# → build/flathub/out/io.github.UIMSolutions.DMindmap.yml (git-Quelle mit tag + commit)
# → build/flathub/out/dub-sources.json
```

## 3. Pull Request an Flathub

```bash
gh repo fork flathub/flathub --clone --remote -- --branch new-pr --single-branch
cd flathub
git checkout -b io.github.UIMSolutions.DMindmap new-pr
cp ../d-mindmap/build/flathub/out/* .
git add . && git commit -m "Add io.github.UIMSolutions.DMindmap"
git push -u origin io.github.UIMSolutions.DMindmap
gh pr create --repo flathub/flathub --base new-pr \
    --title "Add io.github.UIMSolutions.DMindmap" \
    --body "D-Mindmap – mind mapping app (D/vibe.d backend, WebKitGTK frontend). Upstream: https://github.com/UIMSolutions/d-mindmap"
```

Im PR kann mit dem Kommentar `bot, build` ein Testbuild ausgelöst werden. Nach der Annahme
legt Flathub das Repo `flathub/io.github.UIMSolutions.DMindmap` an; spätere Versionen werden
dort aktualisiert (der `x-checker-data`-Eintrag lässt den Flathub-Bot neue Tags automatisch
als PR vorschlagen – `dub-sources.json` muss bei Abhängigkeitsänderungen manuell nachgezogen werden).

## Checkliste der Flathub-Anforderungen

- [x] Lizenz (Apache-2.0) und `project_license` in der Metainfo
- [x] Desktop-Datei, Icon (SVG, scalable), Metainfo mit Screenshots, `content_rating`, Release, Branding
- [x] Offline-Build: alle dub-Pakete als Quellen mit sha256, `--skip-registry=all`
- [x] Keine Netzwerk-Berechtigung (Server nur auf Loopback in der Sandbox)
- [x] Minimale Dateizugriffe: nur `xdg-download` für Exporte
- [x] Aktuelle Laufzeit: GNOME 51 (Basis 26.08)
- [ ] Tag gepusht, Screenshots unter der Tag-URL erreichbar
- [ ] `flatpak-builder-lint` ohne Fehler
- [ ] Testbuild im PR (`bot, build`) grün

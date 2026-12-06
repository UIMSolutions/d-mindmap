#!/usr/bin/env python3
"""Generates flatpak-builder sources for all dub dependencies (offline build).

Reads dub.selections.json, downloads every package archive from code.dlang.org
once to compute its sha256 and writes dub-sources.json next to this script.
Each package is unpacked to dub-packages/<name>-<version> and registered with
`dub add-local` by the generated shell source dub-register.sh.

Usage: build/flatpak/generate-dub-sources.py [path/to/dub.selections.json]
"""
import hashlib
import json
import pathlib
import sys
import time
import urllib.parse
import urllib.request


def fetch(url, attempts=4):
    """Downloads url (following redirects) with timeout and retries; returns (bytes, final_url)."""
    req = urllib.request.Request(url, headers={"User-Agent": "flatpak-dub-sources-generator"})
    for attempt in range(1, attempts + 1):
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                return resp.read(), resp.geturl()
        except OSError as e:
            if attempt == attempts:
                raise
            print(f"  retry {attempt} for {url}: {e}", file=sys.stderr)
            time.sleep(2 * attempt)

HERE = pathlib.Path(__file__).resolve().parent
selections = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent.parent / "dub.selections.json"
versions = json.loads(selections.read_text())["versions"]

sources, register = [], ["#!/bin/sh", "set -eu"]
for name, version in sorted(versions.items()):
    if isinstance(version, dict):  # path or repository based selection
        sys.exit(f"{name}: only registry versions are supported, got {version}")
    url = f"https://code.dlang.org/packages/{name}/{urllib.parse.quote(version, safe='')}.zip"
    data, final_url = fetch(url)
    sha = hashlib.sha256(data).hexdigest()
    dest = f"dub-packages/{name}-{version}"
    sources.append({"type": "archive", "archive-type": "zip", "url": final_url,
                    "sha256": sha, "dest": dest})
    register.append(f'dub add-local "{dest}" "{version}"')
    print(f"{name} {version} {sha[:12]}", file=sys.stderr)

sources.append({"type": "script", "dest-filename": "dub-register.sh", "commands": register[2:]})
(HERE / "dub-sources.json").write_text(json.dumps(sources, indent=2) + "\n")
print(f"wrote {HERE / 'dub-sources.json'} ({len(versions)} packages)", file=sys.stderr)

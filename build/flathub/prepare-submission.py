#!/usr/bin/env python3
"""Prepares the Flathub submission for D-Mindmap.

Takes the local manifest (build/flatpak/...yml, which builds the working tree via a
`type: dir` source) and writes a Flathub manifest that builds a pushed git tag:

    build/flathub/prepare-submission.py v0.1.0
    build/flathub/prepare-submission.py v0.1.0 --commit <sha> [--out DIR]   # dry run

Output: build/flathub/out/{io.github.UIMSolutions.DMindmap.yml, dub-sources.json}
Copy both files into your fork of flathub/flathub (branch from `new-pr`).
The tag must already be pushed to origin; its commit is pinned in the manifest.
"""
import argparse
import pathlib
import re
import shutil
import subprocess
import sys

APP_ID = "io.github.UIMSolutions.DMindmap"
REPO_URL = "https://github.com/UIMSolutions/d-mindmap.git"
ROOT = pathlib.Path(__file__).resolve().parents[2]
LOCAL = ROOT / "build" / "flatpak" / f"{APP_ID}.yml"

parser = argparse.ArgumentParser(description="Prepare the Flathub submission")
parser.add_argument("tag", help="release tag, e.g. v0.1.0")
parser.add_argument("--commit", help="pin this commit instead of looking the tag up on origin")
parser.add_argument("--out", default=str(ROOT / "build" / "flathub" / "out"), help="output directory")
args = parser.parse_args()
if not re.fullmatch(r"v\d+\.\d+\.\d+", args.tag):
    sys.exit("tag must look like vX.Y.Z")
tag, OUT = args.tag, pathlib.Path(args.out)

commit = args.commit
if not commit:
    # commit the tag points to on the remote (annotated tags are peeled with ^{})
    refs = subprocess.run(["git", "ls-remote", "origin", f"refs/tags/{tag}", f"refs/tags/{tag}^{{}}"],
                          cwd=ROOT, check=True, capture_output=True, text=True).stdout.split("\n")
    commits = {line.split("\t")[1]: line.split("\t")[0] for line in refs if line}
    commit = commits.get(f"refs/tags/{tag}^{{}}") or commits.get(f"refs/tags/{tag}")
    if not commit:
        sys.exit(f"tag {tag} not found on origin – push it first: git push origin {tag}")
if not re.fullmatch(r"[0-9a-f]{40}", commit):
    sys.exit("commit must be a full 40-character sha")

manifest = LOCAL.read_text()
# drop the local-build comments at the top
manifest = re.sub(r"\A(#[^\n]*\n)+", "", manifest)
dir_source = re.search(r"      - type: dir\n(?:        [^\n]*\n|          [^\n]*\n)+", manifest)
if not dir_source:
    sys.exit("could not find the `type: dir` source in the local manifest")
git_source = (
    "      - type: git\n"
    f"        url: {REPO_URL}\n"
    f"        tag: {tag}\n"
    f"        commit: {commit}\n"
    "        x-checker-data:\n"
    "          type: git\n"
    "          tag-pattern: ^v([\\d.]+)$\n"
)
manifest = manifest.replace(dir_source.group(0), git_source)

OUT.mkdir(parents=True, exist_ok=True)
(OUT / f"{APP_ID}.yml").write_text(manifest)
shutil.copy(ROOT / "build" / "flatpak" / "dub-sources.json", OUT / "dub-sources.json")
print(f"wrote {OUT}/ for {tag} ({commit[:12]})")

#!/usr/bin/env python3
"""Add missing entries from a brew bundle dump, preserving existing lines."""

import re
import sys
from pathlib import Path


ENTRY = re.compile(
    r"^\s*(tap|brew|cask|mas|vscode|go|cargo|uv|krew|npm)\s+"
    r'''(["'])(.*?)\2'''
)


def key(line):
    match = ENTRY.match(line)
    return (match.group(1), match.group(3)) if match else None


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: merge-brewfile.py BREWFILE DUMP")
    destination, dump = map(Path, sys.argv[1:])
    existing = destination.read_text() if destination.exists() else ""
    generated = dump.read_text().splitlines()
    known = {entry for line in existing.splitlines() if (entry := key(line))}
    additions = []
    for line in generated:
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        entry = key(line)
        if entry is None:
            raise SystemExit(f"Unrecognized dump entry; Brewfile unchanged: {line}")
        if entry not in known:
            additions.append(line)
            known.add(entry)
    if additions:
        separator = "\n" if existing and not existing.endswith("\n") else ""
        with destination.open("a") as output:
            output.write(separator + "\n".join(additions) + "\n")
    print(f"Added {len(additions)} entries; existing entries preserved.")


if __name__ == "__main__":
    main()

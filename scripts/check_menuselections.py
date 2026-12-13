#!/usr/bin/env python3
# Copyright (c) 2026 OSGeoLive Developers
"""Compare menu name substitutions between the docs and menuselections.conf.

The docs use substitutions such as ``|menu_grass82|``. Each one must be
defined in ``menuselections.conf`` or the Sphinx build fails.

This tool only reports the differences. It never changes any file.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DOCS = ROOT / "doc"
DEFAULT_CONF = ROOT / "menuselections.conf"

# |menu_something| used in a document.
MENU_REF_RE = re.compile(r"\|(menu_[^|]+)\|")
# .. |menu_something| replace:: ...
MENU_DEF_RE = re.compile(r"^\s*\.\.\s+\|(menu_[^|]+)\|\s+replace::\s*(.*)$")


def parse_definitions(text: str) -> tuple[dict[str, str], list[str]]:
    """Return ``{name: replacement}`` and the names defined more than once."""
    definitions: dict[str, str] = {}
    duplicates: list[str] = []
    for line in text.splitlines():
        match = MENU_DEF_RE.match(line)
        if not match:
            continue
        name = match.group(1).strip()
        if name in definitions:
            duplicates.append(name)
        definitions[name] = match.group(2).strip()
    return definitions, duplicates


def load_definitions(path: Path) -> tuple[dict[str, str], list[str]]:
    return parse_definitions(path.read_text(encoding="utf-8"))


def load_references(docs: Path) -> dict[str, set[Path]]:
    """Return ``{name: files that use it}`` for every menu name in the docs."""
    references: dict[str, set[Path]] = {}
    for path in sorted(docs.rglob("*.rst")):
        text = path.read_text(encoding="utf-8")
        for match in MENU_REF_RE.finditer(text):
            name = match.group(1).strip()
            references.setdefault(name, set()).add(path)
    return references


def is_template_file(path: Path) -> bool:
    """Templates are not rendered on their own, so placeholders in them are fine."""
    return path.name.startswith("_") or "template" in path.name.lower()


def display_path(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def print_list(title: str, names: list[str]) -> None:
    print()
    print(f"{title} ({len(names)}):")
    if names:
        for name in names:
            print(name)
    else:
        print("(none)")


def main() -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Compare |menu_...| names used by the docs with the names defined "
            "in menuselections.conf. Report-only: never changes files."
        )
    )
    parser.add_argument(
        "--docs",
        type=Path,
        default=DEFAULT_DOCS,
        help=f"documentation directory (default: {display_path(DEFAULT_DOCS)})",
    )
    parser.add_argument(
        "--conf",
        type=Path,
        default=DEFAULT_CONF,
        help=f"menu definitions file (default: {display_path(DEFAULT_CONF)})",
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="also report placeholders that only appear in template files",
    )
    args = parser.parse_args()

    if not args.conf.is_file():
        print(f"Error: file not found: {args.conf}", file=sys.stderr)
        return 2
    if not args.docs.is_dir():
        print(f"Error: directory not found: {args.docs}", file=sys.stderr)
        return 2

    definitions, duplicates = load_definitions(args.conf)
    references = load_references(args.docs)

    # Split references into real names and template-only placeholders.
    real_names = {
        name
        for name, paths in references.items()
        if not all(is_template_file(path) for path in paths)
    }
    template_names = set(references) - real_names

    missing = sorted(real_names - set(definitions))
    template_missing = sorted(template_names - set(definitions))
    if args.strict:
        missing = sorted(set(missing) | set(template_missing))
        template_missing = []
    unused = sorted(set(definitions) - set(references))

    print("Menu substitution check")
    print("=======================")
    print()
    print(f"Definitions: {display_path(args.conf)} ({len(definitions)} names)")
    print(f"Docs:        {display_path(args.docs)} ({len(references)} names used)")

    print_list(
        "Defined in menuselections.conf but not used by the docs", unused
    )
    print_list(
        "Used by the docs but not defined in menuselections.conf", missing
    )
    if template_missing:
        print_list("Template placeholders ignored (not defined)", template_missing)

    if duplicates:
        print()
        unique_dupes = sorted(set(duplicates))
        print(f"Warning: defined more than once ({len(unique_dupes)}):")
        for name in unique_dupes:
            print(name)

    return 1 if missing else 0


if __name__ == "__main__":
    raise SystemExit(main())

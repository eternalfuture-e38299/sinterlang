#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
"""Materialize the shared Sinter scaffolding and TextMate bundle.

The templates live here once, in templates.json.  The CLion plugin calls this
script from Gradle to write its resource tree; VS Code and Kate use the same
five template ids in their own creators.  Nothing in this script parses Sinter
source: it only copies JSON/file content and the canonical grammar.
"""

from __future__ import annotations

import argparse
import json
import pathlib
import shutil


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True, help="resource output directory")
    ap.add_argument("--sinter", required=True, help="Sinter repository root")
    args = ap.parse_args()

    out = pathlib.Path(args.out).resolve()
    sinter = pathlib.Path(args.sinter).resolve()
    data = json.loads((pathlib.Path(__file__).parent / "templates.json").read_text())
    if data.get("version") != (sinter / "VERSION").read_text().strip():
        raise SystemExit("tools/scaffold/templates.json version is stale")

    for tpl in data["templates"]:
        root = out / "projectTemplates" / tpl["id"]
        for name, content in tpl["files"].items():
            dest = root / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_text(content)

    grammar = sinter / "tmlanguage.json"
    dest = out / "textmate" / "sinter" / "syntaxes" / "sinter.tmLanguage.json"
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(grammar, dest)
    print(f"scaffold: {len(data['templates'])} templates -> {out}")
    print(f"grammar: {grammar} -> {dest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

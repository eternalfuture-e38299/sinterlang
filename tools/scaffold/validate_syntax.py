#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
"""Build-time three-source syntax validation.

Canonical source: Sinter/tmlanguage.json.
Kate source:      ../kate-plugin/syntax/sinter.xml.
CLion source:     generated TextMate bundle grammar (must equal canonical).

The keyword/type allowlists below must be present in all three.  A drift fails
the Gradle build instead of shipping silently different highlighting.
"""

from __future__ import annotations

import argparse
import pathlib
import sys

KEYWORDS = [
    "async",
    "await",
    "fun",
    "class",
    "module",
    "import",
    "embed",
    "when",
    "defer",
    "errdefer",
    "with",
    "specialize",
    "comptime",
]
DIRECTIVES = ["if::not", "if::comp"]
TYPES = [
    "bytes",
    "str",
    "i64",
    "u8",
    "bool",
    "Image",
    "Pcm",
    "Future",
    "f32",
    "f64",
    "ptr",
    "cstr",
    "ImageView",
    "PcmView",
]
FORBIDDEN_PLUGIN_EXTENSIONS = [
    "parserDefinition",
    "syntaxHighlighterFactory",
    "annotator",
    "completion.contributor",
    "inlayProvider",
    "localInspection",
    "multiHostInjector",
    "projectService",
    "psi.referenceContributor",
    "codeInsight.lookupManagerListener",
]


def fail(msg: str) -> None:
    print(f"syntax validation failed: {msg}", file=sys.stderr)
    raise SystemExit(1)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sinter", required=True)
    ap.add_argument("--bundle", required=True, help="generated TextMate grammar")
    ap.add_argument("--plugin", required=True, help="clion-plugin resource root")
    args = ap.parse_args()

    sinter = pathlib.Path(args.sinter).resolve()
    canonical = (sinter / "tmlanguage.json").read_text()
    bundle = pathlib.Path(args.bundle)
    if not bundle.is_file():
        fail(f"missing generated grammar: {bundle}")
    if bundle.read_text() != canonical:
        fail("generated TextMate grammar differs from Sinter/tmlanguage.json")

    kate = sinter.parent / "kate-plugin" / "syntax" / "sinter.xml"
    if not kate.is_file():
        fail(f"missing Kate syntax: {kate}")
    kate_text = kate.read_text()

    for word in KEYWORDS + TYPES:
        if word not in canonical:
            fail(f"{word!r} missing from canonical tmlanguage.json")
        if word not in kate_text:
            fail(f"{word!r} missing from kate-plugin syntax/sinter.xml")
    # The canonical grammar expresses directives as one regex, not as the
    # literal `if::not` strings used by KSyntaxHighlighting.
    if "::(?:not::)?" not in canonical or "compilation|comp" not in canonical:
        fail("directive pattern missing from canonical tmlanguage.json")
    for word in DIRECTIVES:
        if word not in kate_text:
            fail(f"{word!r} missing from kate-plugin syntax/sinter.xml")

    plugin_xml = pathlib.Path(args.plugin) / "META-INF" / "plugin.xml"
    if not plugin_xml.is_file():
        fail(f"missing plugin.xml: {plugin_xml}")
    xml = plugin_xml.read_text()
    for ext in FORBIDDEN_PLUGIN_EXTENSIONS:
        if f'"{ext}"' in xml or f"<{ext}" in xml:
            fail(f"forbidden local-analysis extension registered: {ext}")
    if "org.jetbrains.plugins.textmate" not in xml:
        fail("plugin.xml must depend on the TextMate plugin")
    if "textmate.bundleProvider" not in xml and not (
        'defaultExtensionNs="org.jetbrains.plugins.textmate"' in xml
        and "<bundleProvider" in xml
    ):
        fail("plugin.xml must register the TextMate bundle provider")

    print(
        f"syntax validation: {len(KEYWORDS) + len(DIRECTIVES)} keywords/directives, "
        f"{len(TYPES)} types aligned across 3 sources"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

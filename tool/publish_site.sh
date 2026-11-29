#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Publish the static site in site/ to the `gh-pages` branch, which GitHub Pages
# serves for https://sinterlang.dev.
#
# The repository uses branch deployment (no Actions workflow): the site/ folder
# is the source of truth in `main`, and this script mirrors exactly what is on
# disk — including uncommitted edits — into a single commit on `gh-pages`.
#
# Usage:
#   tool/publish_site.sh                 # push to the `origin` remote
#   SITE_REMOTE=url tool/publish_site.sh # push to an explicit URL or remote
#
# With SSH credentials:
#   GIT_SSH_COMMAND='ssh -i ~/.ssh/id_ed25519' tool/publish_site.sh
#
# Publishing is a force push: gh-pages is generated output, never edited by hand.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SITE="$ROOT/site"
REMOTE=${SITE_REMOTE:-origin}
BRANCH=${SITE_BRANCH:-gh-pages}

[ -d "$SITE" ] || { echo "error: no site/ directory" >&2; exit 1; }
[ -f "$SITE/index.html" ] || { echo "error: site/index.html missing" >&2; exit 1; }
[ -f "$SITE/CNAME" ] || echo "warning: site/CNAME is missing; no custom domain will be set" >&2

URL=$(git -C "$ROOT" remote get-url "$REMOTE" 2>/dev/null || printf '%s' "$REMOTE")
echo "==> publishing $SITE to $URL ($BRANCH)"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/sinter-site.XXXXXX")
trap 'rm -rf "$WORK"' EXIT INT TERM

cp -R "$SITE/." "$WORK/"
cd "$WORK"

git init -q
git checkout -q -b "$BRANCH" 2>/dev/null || git symbolic-ref HEAD "refs/heads/$BRANCH"
git add -A
git -c user.name="Sinter publish" -c user.email="sinter@localhost" \
    commit -q -m "Publish site ($(date -u +%Y-%m-%dT%H:%M:%SZ))"

git push -f "$URL" "HEAD:$BRANCH"

echo "==> done. GitHub Pages serves the $BRANCH branch."
echo "    Set Settings > Pages > Source to: Deploy from a branch / $BRANCH / (root)"
echo "    DNS: CNAME $(tr -d '[:space:]' < "$SITE/CNAME") -> <user>.github.io"

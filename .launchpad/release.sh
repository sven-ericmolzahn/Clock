#!/usr/bin/env bash
set -euo pipefail

# Launchpad deploy step: compute the next version from the latest v* tag and
# $LP_VERSION_BUMP (major|minor|patch, chosen per task), push main, push the
# tag. The actual release — sign, notarize, DMG, GitHub Release, Homebrew
# tap — runs in GitHub Actions on the tag push (.github/workflows/release.yml).

latest=$(git tag --list 'v*' --sort=-v:refname | head -1)
latest=${latest:-v0.0.0}
IFS=. read -r major minor patch <<< "${latest#v}"

case "${LP_VERSION_BUMP:-patch}" in
  major) next="v$((major + 1)).0.0" ;;
  minor) next="v${major}.$((minor + 1)).0" ;;
  *)     next="v${major}.${minor}.$((patch + 1))" ;;
esac

echo "Latest tag: $latest — bump: ${LP_VERSION_BUMP:-patch} — next: $next"

git push origin main
git tag "$next"
git push origin "$next"

echo "Released $next"

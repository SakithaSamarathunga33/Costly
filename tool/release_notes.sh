#!/usr/bin/env bash
# Prints Markdown release notes for TAG from the commit subjects since the
# previous tag. Used by .github/workflows/github_release_on_tag.yml; run it
# locally to preview: bash tool/release_notes.sh v4.0.1 OWNER/REPO
#
# Conventional commits are grouped: feat -> New, fix -> Fixes, perf -> Faster,
# refactor -> Improvements. docs / ci / chore / test / style / build and merge
# commits are left out: they do not change the app people download.
set -euo pipefail

TAG="$1"
REPO="${2:-}"
PREV="$(git describe --tags --abbrev=0 "${TAG}^" 2>/dev/null || true)"
RANGE="${PREV:+${PREV}..}${TAG}"

section() { # $1 = heading, $2 = commit type regex
  local lines
  lines="$(git log --no-merges --format='%s' "$RANGE" |
    sed -nE "s/^(${2})(\([^)]*\))?!?: *(.+)$/\3/p" |
    sed -E 's/^(.)/\U\1/; s/^/- /')"
  if [ -n "$lines" ]; then
    printf '### %s\n\n%s\n\n' "$1" "$lines"
  fi
}

# One capture for all sections: $(...) strips trailing newlines, which would
# glue separately captured sections together.
BODY="$(
  section 'New' 'feat'
  section 'Fixes' 'fix'
  section 'Faster' 'perf'
  section 'Improvements' 'refactor'
)"

echo "## What's changed"
echo
if [ -n "$BODY" ]; then
  printf '%s\n\n' "$BODY"
else
  echo "Maintenance release: no changes to the app itself."
  echo
fi
echo "## Install"
echo
echo "- **Android phone:** download \`Costly-${TAG#v}.apk\` below and open it (64-bit phones)."
echo "- Switching between this APK and the Play Store version needs an uninstall, so back up first (Profile → Your data → Back up data) and restore after."
if [ -n "$PREV" ] && [ -n "$REPO" ]; then
  echo
  echo "**Full changelog:** https://github.com/${REPO}/compare/${PREV}...${TAG}"
fi

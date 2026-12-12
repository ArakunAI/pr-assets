#!/usr/bin/env bash
# Packs upload folders into one .tar.gz and attaches it to a GitHub release,
# so they can be restored after tools/cleanup.sh deletes them.
#
#   tools/archive.sh FOLDER...            # upload to release archive-YYYY-MM-DD
#   tools/archive.sh --dry-run FOLDER...  # build the tarball, upload nothing
#   tools/cleanup.sh --list | tools/archive.sh   # folder names on stdin
#
# Runs of the same UTC day share one release; each run adds its own
# pr-assets-<UTC YYYYMMDDHHMMSS>.tar.gz and appends its folders to the release
# notes, so searching the releases for a folder name finds its tarball.
# ARCHIVE_TAG overrides the tag. Exits non-zero unless the asset is on the
# release with the size of the local file, so a caller can delete afterwards.
# Needs gh signed in; GH_TOKEN with contents: write works in Actions.
set -euo pipefail
export LC_ALL=C

dry_run=false
if [ "${1:-}" = --dry-run ]; then
  dry_run=true
  shift
fi

folders=()
if [ $# -gt 0 ]; then
  folders=("$@")
else
  while IFS= read -r line; do
    [ -n "$line" ] && folders+=("$line")
  done
fi

if [ ${#folders[@]} -eq 0 ]; then
  echo "archive: no folders given, nothing to do"
  exit 0
fi

cd "$(git rev-parse --show-toplevel)"

for folder in "${folders[@]}"; do
  # Plain top-level folder names only: no paths or hidden folders. A name may
  # start with "-" (an upload with an empty branch name), hence the ./ below.
  if ! [[ $folder =~ ^[A-Za-z0-9_-][A-Za-z0-9._-]*$ ]] || [ ! -d "$folder" ]; then
    echo "archive: not an upload folder: $folder" >&2
    exit 2
  fi
done

stamp=$(date -u +%Y%m%d%H%M%S)
tag=${ARCHIVE_TAG:-archive-$(date -u +%Y-%m-%d)}
name="pr-assets-$stamp.tar.gz"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tarball="$work/$name"

tar -czf "$tarball" "${folders[@]/#/./}"
size=$(wc -c <"$tarball" | tr -d ' ')
echo "archive: packed ${#folders[@]} folder(s) into $name ($size bytes)"

if [ "$dry_run" = true ]; then
  tar -tzf "$tarball" | sed 's|^\./||; s|/.*||' | sort -u
  echo "archive: dry run, nothing uploaded"
  exit 0
fi

{
  echo "### $name"
  echo
  # shellcheck disable=SC2016 # literal backticks for Markdown
  printf -- '- `%s`\n' "${folders[@]}"
} >"$work/notes.md"

if gh release view "$tag" >/dev/null 2>&1; then
  gh release upload "$tag" "$tarball"
  {
    gh release view "$tag" --json body --jq .body
    echo
    cat "$work/notes.md"
  } >"$work/all-notes.md"
  gh release edit "$tag" --notes-file "$work/all-notes.md" >/dev/null
else
  {
    echo "Upload folders deleted from main by the cleanup workflow."
    echo "Restore with \`gh release download $tag -R ArakunHQ/pr-assets\`"
    echo "and \`tar -xzf <file>\`."
    echo
    cat "$work/notes.md"
  } >"$work/all-notes.md"
  gh release create "$tag" "$tarball" \
    --title "Archive $tag" --notes-file "$work/all-notes.md" --latest=false
fi

uploaded=$(gh release view "$tag" --json assets \
  --jq ".assets[] | select(.name == \"$name\") | .size")
if [ "$uploaded" != "$size" ]; then
  echo "archive: $name on release $tag is '${uploaded:-missing}' bytes," \
    "expected $size" >&2
  exit 1
fi
echo "archive: uploaded $name to release $tag"

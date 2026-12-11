#!/usr/bin/env bash

# Tests merge-keep-both-additions by merging branches in a scratch repository
# that uses it as the merge driver for CHANGELOG.md.

set -euo pipefail

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)"
DRIVER="$SCRIPT_DIR/../../merge-keep-both-additions"

repo=$(mktemp -d)
trap 'rm -rf "$repo"' EXIT

failures=0

# Report a failure if the file $repo/CHANGELOG.md differs from standard input.
# The argument is the name of the test case; used for diagnostics.
expect_changelog() {
  if ! diff -u - "$repo/CHANGELOG.md"; then
    echo "FAILURE: $1: CHANGELOG.md differs from the expected contents" >&2
    failures=$((failures + 1))
  fi
}

git -C "$repo" init -q -b main
git -C "$repo" config user.name "Test"
git -C "$repo" config user.email "test@example.com"
git -C "$repo" config merge.keep-both-additions.driver "$DRIVER %O %A %B %L %P"
echo 'CHANGELOG.md merge=keep-both-additions' > "$repo/.git/info/attributes"

printf '# Changelog\n\n## Unreleased\n\n- old entry\n' > "$repo/CHANGELOG.md"
git -C "$repo" add CHANGELOG.md
git -C "$repo" commit -q -m base

## Both sides add an entry at the same place:  the merge keeps both.

git -C "$repo" switch -q -c add-a
sed -i.bak 's/^- old entry/- entry from add-a\n- old entry/' "$repo/CHANGELOG.md"
git -C "$repo" commit -q -a -m add-a
git -C "$repo" switch -q main
sed -i.bak 's/^- old entry/- entry from main\n- old entry/' "$repo/CHANGELOG.md"
git -C "$repo" commit -q -a -m add-main

if ! git -C "$repo" merge -q -m merge-add-a add-a; then
  echo "FAILURE: additions: the merge failed" >&2
  failures=$((failures + 1))
fi
expect_changelog additions << 'EOF'
# Changelog

## Unreleased

- entry from main
- entry from add-a
- old entry
EOF

## Both sides edit the same entry:  the merge leaves the conflict.

git -C "$repo" switch -q -c edit-b
sed -i.bak 's/^- old entry/- old entry, edited by edit-b/' "$repo/CHANGELOG.md"
git -C "$repo" commit -q -a -m edit-b
git -C "$repo" switch -q main
sed -i.bak 's/^- old entry/- old entry, edited by main/' "$repo/CHANGELOG.md"
git -C "$repo" commit -q -a -m edit-main

if git -C "$repo" merge -q -m merge-edit-b edit-b > /dev/null 2>&1; then
  echo "FAILURE: edits: the merge succeeded" >&2
  failures=$((failures + 1))
fi
expect_changelog edits << 'EOF'
# Changelog

## Unreleased

- entry from main
- entry from add-a
<<<<<<< CHANGELOG.md
- old entry, edited by main
||||||| base
- old entry
=======
- old entry, edited by edit-b
>>>>>>> theirs
EOF

if [ "$failures" -ne 0 ]; then
  echo "$failures test failure(s)" >&2
  exit 1
fi
echo "merge-keep-both-additions tests passed"

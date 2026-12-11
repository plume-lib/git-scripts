#!/usr/bin/env bash

# Tests merge-keep-both-additions by merging branches in a scratch repository
# that uses it as the merge driver for CHANGELOG.md, and by running it directly
# on files.

set -euo pipefail

# Ignore the user's and the system's git configuration, such as
# `commit.gpgsign`, which could make the git commands below fail.
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM=1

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
git -C "$repo" config merge.keep-both-additions.driver "$DRIVER %O %A %B %L %P %S %X %Y"
echo 'CHANGELOG.md merge=keep-both-additions' > "$repo/.git/info/attributes"

printf '# Changelog\n\n## Unreleased\n\n- old entry\n' > "$repo/CHANGELOG.md"
git -C "$repo" add CHANGELOG.md
git -C "$repo" commit -q -m base

## Both sides add an entry at the same place:  the merge keeps both.

git -C "$repo" switch -q -c add-a
printf '# Changelog\n\n## Unreleased\n\n- entry from add-a\n- old entry\n' > "$repo/CHANGELOG.md"
git -C "$repo" commit -q -a -m add-a
git -C "$repo" switch -q main
printf '# Changelog\n\n## Unreleased\n\n- entry from main\n- old entry\n' > "$repo/CHANGELOG.md"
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
printf '# Changelog\n\n## Unreleased\n\n- entry from main\n- entry from add-a\n- old entry, edited by edit-b\n' > "$repo/CHANGELOG.md"
git -C "$repo" commit -q -a -m edit-b
git -C "$repo" switch -q main
printf '# Changelog\n\n## Unreleased\n\n- entry from main\n- entry from add-a\n- old entry, edited by main\n' > "$repo/CHANGELOG.md"
git -C "$repo" commit -q -a -m edit-main

# The label that git gives the base version in the conflict markers.
base_commit=$(git -C "$repo" rev-parse --short "$(git -C "$repo" merge-base main edit-b)")
if git -C "$repo" merge -q -m merge-edit-b edit-b > /dev/null 2>&1; then
  echo "FAILURE: edits: the merge succeeded" >&2
  failures=$((failures + 1))
fi
expect_changelog edits << EOF
# Changelog

## Unreleased

- entry from main
- entry from add-a
<<<<<<< HEAD
- old entry, edited by main
||||||| $base_commit
- old entry
=======
- old entry, edited by edit-b
>>>>>>> edit-b
EOF

## Run the driver directly on files.

dir=$(mktemp -d)
trap 'rm -rf "$repo" "$dir"' EXIT

# Run the driver on three files, and report a failure unless it exits with
# status $5 and writes the contents $6 to the OURS file.  Each of $2 (the base
# version), $3 (our version), $4 (their version), and $6 is a string in which
# printf's %b interprets backslash escapes such as \n and \r.  $1 is the name
# of the test case; used for diagnostics.
expect_driver() {
  printf '%b' "$2" > "$dir/base"
  printf '%b' "$3" > "$dir/ours"
  printf '%b' "$4" > "$dir/theirs"
  printf '%b' "$6" > "$dir/expected"
  status=0
  "$DRIVER" "$dir/base" "$dir/ours" "$dir/theirs" 7 CHANGELOG.md base ours theirs || status=$?
  if [ "$status" -ne "$5" ]; then
    echo "FAILURE: $1: the driver exited with status $status, not $5" >&2
    failures=$((failures + 1))
  fi
  if ! cmp -s "$dir/expected" "$dir/ours"; then
    echo "FAILURE: $1: the result differs from the expected contents" >&2
    od -c "$dir/ours" >&2
    failures=$((failures + 1))
  fi
}

# With CRLF line endings, the driver keeps both additions.
expect_driver crlf \
  'a\r\nb\r\n' \
  'a\r\nX\r\nb\r\n' \
  'a\r\nY\r\nb\r\nc\r\n' \
  0 \
  'a\r\nX\r\nY\r\nb\r\nc\r\n'

# A base line that looks like a conflict separator, such as a Markdown heading
# underline, does not make an edit conflict look like an addition conflict.
expect_driver separator-in-base \
  'Release\n=======\n\nx\n' \
  'Release\n========\n\nx\n' \
  'Release\n---\n\nx\n' \
  1 \
  'Release\n<<<<<<< ours\n========\n||||||| base\n=======\n=======\n---\n>>>>>>> theirs\n\nx\n'

# A merge without conflicts keeps a file that lacks a final newline as it is.
expect_driver no-final-newline \
  'a\nb\nc' \
  'A\nb\nc' \
  'a\nb\nC' \
  0 \
  'A\nb\nC'

if [ "$failures" -ne 0 ]; then
  echo "$failures test failure(s)" >&2
  exit 1
fi
echo "merge-keep-both-additions tests passed"

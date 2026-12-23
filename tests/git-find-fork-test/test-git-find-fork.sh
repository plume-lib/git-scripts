#!/bin/sh

# Test git-find-fork, and test how git-clone-related handles its failure.
# These tests do not use the network.

set -eu

TEST_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
GIT_SCRIPTS=$(CDPATH='' cd -- "$TEST_DIR/../.." && pwd)

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/test-git-find-fork-XXXXXX")
trap 'rm -rf "$WORK_DIR"' EXIT

MOCK_LOG="$WORK_DIR/log"
export MOCK_LOG

# Create a program that does nothing but exit.
# Arguments: the file to create, and the exit status of the program.
make_mock() {
  printf '#!/bin/sh\nexit %s\n' "$2" > "$1"
  chmod +x "$1"
}

# Each of these directories contains only one download program, so
# git-find-fork must use that program.
for program in wget curl; do
  mkdir "$WORK_DIR/$program-bin"
  ln -s "$TEST_DIR/mock-bin/mock-download" "$WORK_DIR/$program-bin/$program"
  # Make each delay between attempts instantaneous.
  make_mock "$WORK_DIR/$program-bin/sleep" 0
done

FORK_URL=https://github.com/my-org/my-repo.git
UPSTREAM_URL=https://github.com/upstream-org/my-repo.git

fail() {
  echo "error: test-git-find-fork.sh: $*" >&2
  exit 1
}

# Exit with an error message if git-find-fork does not behave as expected.
# Arguments:
#  1: the download program to use:  "wget" or "curl"
#  2: the exit status of each attempt to download, separated by spaces;
#     git-find-fork must make exactly this many attempts
#  3: the expected output, or "" if git-find-fork should fail with a diagnostic
check_result() {
  program=$1
  statuses=$2
  expected=$3
  description="$program with statuses $statuses"

  : > "$MOCK_LOG"
  exit_status=0
  result=$(MOCK_STATUSES="$statuses" PATH="$WORK_DIR/$program-bin" \
    "$GIT_SCRIPTS/git-find-fork" my-org upstream-org my-repo 2> "$WORK_DIR/stderr") || exit_status=$?

  if [ "$result" != "$expected" ]; then
    fail "$description: expected output '$expected', got '$result'"
  fi
  if [ -n "$expected" ]; then
    [ "$exit_status" -eq 0 ] || fail "$description: exit status $exit_status"
  else
    [ "$exit_status" -ne 0 ] || fail "$description: expected failure, got exit status 0"
    grep -q "$FORK_URL" "$WORK_DIR/stderr" || fail "$description: no diagnostic"
  fi

  # shellcheck disable=SC2086  # split ${statuses} into words
  set -- $statuses
  attempts=$(grep -c '' "$MOCK_LOG")
  [ "$attempts" -eq "$#" ] || fail "$description: expected $# attempts, got $attempts"
  # `curl --retry` can wait for as long as the server's "Retry-After" header says.
  if grep -q -e '--retry' "$MOCK_LOG"; then
    fail "$description: passed --retry"
  fi
}

# The fork exists.
check_result wget "0" "$FORK_URL"
check_result curl "0" "$FORK_URL"

# The server responds that the fork does not exist.
check_result wget "8" "$UPSTREAM_URL"
check_result curl "22" "$UPSTREAM_URL"

# A connection fails, then a later attempt succeeds.
check_result wget "4 5 0" "$FORK_URL"
check_result curl "28 35 0" "$FORK_URL"
check_result wget "4 8" "$UPSTREAM_URL"
check_result curl "28 22" "$UPSTREAM_URL"

# Every connection fails.
check_result wget "4 4 4" ""
check_result curl "28 28 28" ""

# When git-find-fork fails, git-clone-related fails without cloning.
SCRIPTS_COPY="$WORK_DIR/git-scripts"
mkdir -p "$SCRIPTS_COPY/.plume-scripts" "$WORK_DIR/clone-bin"
cp -p "$GIT_SCRIPTS/git-clone-related" "$GIT_SCRIPTS/git-find-branch" "$SCRIPTS_COPY"
echo 'CI_ORGANIZATION=my-org CI_BRANCH=my-branch' > "$SCRIPTS_COPY/.plume-scripts/set-ci-org-and-branch"
make_mock "$SCRIPTS_COPY/git-find-fork" 3
# Prevent git-clone-related from using the network or waiting.
make_mock "$WORK_DIR/clone-bin/git" 1
make_mock "$WORK_DIR/clone-bin/sleep" 0
if PATH="$WORK_DIR/clone-bin:$PATH" "$SCRIPTS_COPY/git-clone-related" \
  upstream-org my-repo "$WORK_DIR/destination" > "$WORK_DIR/output" 2>&1; then
  fail "git-clone-related succeeded although git-find-fork failed"
fi
if grep "About to run: git clone" "$WORK_DIR/output" >&2; then
  fail "git-clone-related tried to clone although git-find-fork failed"
fi
grep -q "git-find-fork failed" "$WORK_DIR/output" || fail "git-clone-related issued no diagnostic"

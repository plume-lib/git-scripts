#!/bin/sh

set -eu

TEST_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
GIT_SCRIPTS=$(CDPATH='' cd -- "$TEST_DIR/../.." && pwd)

# Exit with an error message if pr-number does not print the expected output.
# Arguments: a scenario that mock-bin/gh defines, the expected output, and
# options for pr-number.
check_result() {
  scenario=$1
  expected=$2
  shift 2
  result=$(PR_NUMBER_TEST_SCENARIO="$scenario" PATH="$TEST_DIR/mock-bin:$PATH" "$GIT_SCRIPTS/pr-number" "$@")

  if [ "$result" != "$expected" ]; then
    echo "error: $scenario: expected PR $expected, got: $result" >&2
    exit 1
  fi
}

# Exit with an error message if pr-number succeeds, or if it does not print the
# expected text to standard error.
# Arguments: a scenario that mock-bin/gh defines, and the expected text.
check_failure() {
  scenario=$1
  expected=$2
  if result=$(PR_NUMBER_TEST_SCENARIO="$scenario" PATH="$TEST_DIR/mock-bin:$PATH" "$GIT_SCRIPTS/pr-number" 2>&1); then
    echo "error: $scenario: expected failure, got: $result" >&2
    exit 1
  fi

  if [ "$result" != "$expected" ]; then
    echo "error: $scenario: expected: $expected" >&2
    echo "got: $result" >&2
    exit 1
  fi
}

check_result prefer-open 8342
check_result fallback-to-non-open 39
check_result prefer-cross-repository 8342
check_result prefer-cross-repository-in-one-response 8347
check_result prefer-tracked-owner 41
check_result fallback-ignores-cross-repository 39
check_result cross-repository-null 41
check_result fallback-prefers-recently-closed 8342
check_result fallback-prefers-tracked-owner 8300
check_result prefer-cross-repository https://github.com/typetools/checker-framework/pull/8342 --url
# A successful "gh repo view" command can also write to standard error, such as
# when the environment variable GH_DEBUG is set.
check_result repo-view-warns 8342

gh_error='pr-number: "gh repo view" failed for remote origin:
error connecting to api.github.com
check your internet connection or https://githubstatus.com'
check_failure repo-view-fails "pr-number: no GitHub repository found among this clone's remotes
$gh_error"
check_failure repo-view-fails-for-one-remote "pr-number: no pull request found for branch issue8340 in typetools/checker-framework
$gh_error"

# Git-Scripts:  Scripts for git, such as automatically resolving merge conflicts

These scripts automate various Git tasks.

Also see <https://github.com/plume-lib/manage-git-branches>
and <https://github.com/plume-lib/plume-scripts>.

## Installation

To install, run the following (or put it at the top of a script).
Then, the scripts are available at `/tmp/$USER/git-scripts`.

```sh
if [ -d /tmp/$USER/git-scripts ] ; then
  git -C /tmp/$USER/git-scripts pull -q > /dev/null 2>&1
else
  mkdir -p /tmp/$USER && git -C /tmp/$USER clone --depth 1 -q https://github.com/plume-lib/git-scripts.git
fi
```

If you want to use a specific version of `git-scripts` rather than the
bleeding-edge HEAD, you can run `git checkout _SHA_` after the `git clone`
command.

Most of the scripts use `sh` or `bash`,
but some of the scripts use `python`.

## Git version control scripts

### ediff-merge-script

A script for use as a git mergetool; runs Emacs ediff as the mergetool.
[Documentation](ediff-merge-script) at top of file.

### git-authors

Lists all the authors of commits in a git repository.
[Documentation](git-authors) at top of file.

### git-clone-or-pull

Either clones a repository, or pulls it if it is already cloned.
[Documentation](git-clone-or-pull) at top of file.

### git-clone-related

Clones a repository related to the one where this script is called, trying
to match the fork and branch.
Works for Azure Pipelines, CircleCI, GitHub Actions, and Travis CI.
[Documentation](git-clone-related) at top of file.

Suppose you have two related Git repositories:\
  *MY-ORG*`/`*MY-REPO*\
  *MY-ORG*`/`*MY-OTHER-REPO*

In a CI job that is testing branch BR in fork F of *MY-REPO*,
you would like to use fork F of *MY-OTHER-REPO* if it exists,
and you would like to use branch BR if it exists.
Here is how to accomplish that:

```sh
if [ -d "/tmp/$USER/git-scripts" ] ; then
  git -C /tmp/$USER/git-scripts pull -q > /dev/null 2>&1
else
  mkdir -p /tmp/$USER && git -C /tmp/$USER clone --depth 1 -q https://github.com/plume-lib/git-scripts.git
fi
/tmp/$USER/git-scripts/git-clone-related codespecs fjalar
```

### git-find-fork

Finds a fork of a GitHub repository, or returns the upstream repository
if the fork does not exist.
[Documentation](git-find-fork) at top of file.

### git-find-branch

Tests whether any of the given branches exists in a Git repository;
prints the first branch that exists, or the repository's default branch
(often "main" or "master") if none of the given branches exists.
[Documentation](git-find-branch) at top of file.

### pr-number

Print the number of the GitHub pull request whose head is the current branch.
Works whether the pull request is within one repository or is from a fork to
the fork's parent repository, and whether or not the branch that the pull
request was made from is the one that the local branch tracks.
[Documentation](pr-number) at top of file.

### pr-url

Print the URL of the GitHub pull request whose head is the current branch,
and also open it in a web browser if one is already running.
[Documentation](pr-url) at top of file.

## Merging and conflicts

### git-test-mergetool

Creates a scratch repository containing a merge conflict, then runs
`git mergetool` on it, so that you can test your Git mergetool.
[Documentation](git-test-mergetool) at top of file.

### merge-keep-both-additions

A git merge driver that resolves each conflict in which both sides only added
lines, by keeping both sides' lines.  It is useful for a file to which each
branch adds entries at the same place, such as a changelog.
[Documentation](merge-keep-both-additions) at top of file.

### resolve-adjacent-conflicts

Edits files in place to resolve git conflicts that arise from edits to
adjacent lines.
[Documentation](resolve-adjacent-conflicts) at top of file.

### resolve-blank-lines

Edits files in place to resolve git conflicts that arise from differences in
blank lines and whitespace.
[Documentation](resolve-blank-lines) at top of file.

### resolve-import-conflicts

Edits files in place to resolve git conflicts that arise from Java `import`
statements.
[Documentation](resolve-import-conflicts) at top of file.

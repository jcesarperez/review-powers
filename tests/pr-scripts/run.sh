#!/usr/bin/env bash
# Deterministic tests for the review-pr and review-pr-feedback scripts
# (fetch-pr.sh, checkout-pr.sh, feeds.sh, reply.sh, lib/feeds.sh): fake gh,
# local git repos standing in for GitHub, golden outputs. No network, no model.
#
# Usage: tests/pr-scripts/run.sh            run; diffs on failure
#        tests/pr-scripts/run.sh --update   rewrite expected/ from this run
#                                           (review the diff before committing)

set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd -P)"
PR="$ROOT/skills/review-pr/scripts"
FB="$ROOT/skills/review-pr-feedback/scripts"
UPDATE="${1:-}"

T="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/pr-scripts-test.XXXXXX")" && pwd -P)"
trap 'rm -rf "$T"' EXIT

export PATH="$HERE/bin:$PATH"
export FAKE_GH_FIXTURES="$T/fixtures" FAKE_GH_LOG="$T/gh.log"
export REVIEW_POWERS_SCRATCH="$T/scratch"
unset FAKE_GH_CURRENT
# Fixed identities and dates make commit SHAs stable; the user's git config stays out.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
export GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z

PASS=0 FAIL=0
ok() { PASS=$((PASS + 1)); echo "ok   $1"; }
ko() { FAIL=$((FAIL + 1)); echo "FAIL $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/     /'; }

# golden <name> <actual file>: compare with expected/<name>, normalized.
golden() {
  local exp="$HERE/expected/$1"
  norm "$2" >"$T/actual"
  if [ "$UPDATE" = --update ]; then cp "$T/actual" "$exp"; ok "$1 (updated)"; return; fi
  if [ -f "$exp" ] && diff -u "$exp" "$T/actual" >"$T/diff"; then ok "$1"
  else ko "$1" "$(cat "$T/diff" 2>/dev/null || echo "missing $exp; run with --update")"; fi
}

# assert <name> <command...>
assert() {
  local name="$1"; shift
  if "$@" >"$T/assert.out" 2>&1; then ok "$name"; else ko "$name" "$(cat "$T/assert.out")"; fi
}

# fails <name> <expected stderr text> <command...>: exits non-zero, saying so.
fails() {
  local name="$1" want="$2"; shift 2
  if "$@" >"$T/fails.out" 2>&1; then ko "$name" "exited 0: $(cat "$T/fails.out")"
  elif grep -qF -- "$want" "$T/fails.out"; then ok "$name"
  else ko "$name" "expected '$want' in: $(cat "$T/fails.out")"; fi
}

# --- repos standing in for GitHub ---------------------------------------------
# remotes/acme/hotel-api.git is "GitHub", with PR 7's head at refs/pull/7/head.
# The user's clone has origin at a fork and upstream at acme, sits on a branch
# of its own with uncommitted work, which nothing may touch.
git init -q -b main "$T/src"
mkdir -p "$T/src/src/rates"
echo "export const rate = 1;" >"$T/src/src/rates/rate.ts"
git -C "$T/src" add -A && git -C "$T/src" commit -q -m initial
mkdir -p "$T/remotes/acme" "$T/remotes/me"
git clone -q --bare "$T/src" "$T/remotes/acme/hotel-api.git"
git clone -q --bare "$T/src" "$T/remotes/me/hotel-api.git"
git -C "$T/src" checkout -q -b pr7
echo "export const rate = 2;" >"$T/src/src/rates/rate.ts"
git -C "$T/src" commit -q -am "group discount"
PR_SHA="$(git -C "$T/src" rev-parse HEAD)"
git -C "$T/src" push -q "$T/remotes/acme/hotel-api.git" "pr7:refs/pull/7/head"

CLONE="$T/workspace/hotel-api"
git clone -q "$T/remotes/me/hotel-api.git" "$CLONE"
git -C "$CLONE" remote add upstream "$T/remotes/acme/hotel-api.git"
git -C "$CLONE" checkout -q -b my-work
echo "work in progress" >"$CLONE/wip.txt"
refs_before="$(git -C "$CLONE" for-each-ref --format='%(refname)' refs/heads)"

# PR 7's head is the commit just built.
cp -R "$HERE/fixtures" "$T/fixtures"
jq --arg s "$PR_SHA" '.headRefOid = $s' "$HERE/fixtures/pr/acme-hotel-api-7.json" >"$T/fixtures/pr/acme-hotel-api-7.json"

# Paths and SHAs vary per run; goldens hold placeholders.
norm() { sed -e "s#$T#<tmp>#g" -e "s#$ROOT#<root>#g" -e "s/$PR_SHA/<pr7-sha>/g" -e "s/${PR_SHA:0:7}/<pr7>/g" "$@"; }

# --- resolve_pr -----------------------------------------------------------------
# resolve <arg>: OWNER REPO NUMBER, or the error.
resolve() { bash -c 'set -euo pipefail; . "$1"; ERRF=/dev/null; resolve_pr "$2"; echo "$OWNER $REPO $NUMBER"' _ "$PR/lib/feeds.sh" "$1" 2>&1; }
assert "resolve_pr: a PR URL" test "$(resolve https://github.com/acme/hotel-api/pull/7)" = "acme hotel-api 7"
assert "resolve_pr: a PR URL with a path after the number" \
  test "$(resolve 'https://github.com/acme/hotel-api/pull/7/files#diff-1')" = "acme hotel-api 7"
assert "resolve_pr: owner/repo#N" test "$(resolve acme/hotel-api#7)" = "acme hotel-api 7"
assert "resolve_pr: a bare number takes the current repo" \
  test "$(FAKE_GH_CURRENT=acme/hotel-api resolve 7)" = "acme hotel-api 7"
fails "resolve_pr: a bare number outside a repo" "pass the full PR URL" resolve 7
fails "resolve_pr: not a PR" "not a PR URL or number" resolve acme/hotel-api
fails "resolve_pr: no number" "missing PR" resolve ""

# --- fetch-pr.sh ------------------------------------------------------------------
OUT7="$T/scratch/review-pr/hotel-api-7"
"$PR/fetch-pr.sh" acme/hotel-api#7 >"$T/fetch7.txt" 2>"$T/stderr" || ko "fetch-pr 7 exits 0" "$(cat "$T/stderr")"
golden fetch-pr-7.txt "$T/fetch7.txt"
golden fetch-pr-7/meta.json "$OUT7/meta.json"
golden fetch-pr-7/description.md "$OUT7/description.md"
golden fetch-pr-7/diff.patch "$OUT7/diff.patch"
golden fetch-pr-7/generated.patch "$OUT7/generated.patch"
golden fetch-pr-7/omitted.txt "$OUT7/omitted.txt"
golden fetch-pr-7/feeds.md "$OUT7/feeds.md"
golden fetch-pr-7/inline.json "$OUT7/inline.json"
assert "fetch-pr: CI checks are read though gh exits non-zero" test "$(jq length "$OUT7/ci.json")" = 4

OUT8="$T/pr8-out"
"$PR/fetch-pr.sh" https://github.com/acme/hotel-api/pull/8 "$OUT8" >"$T/fetch8.txt" 2>"$T/stderr" ||
  ko "fetch-pr 8 exits 0" "$(cat "$T/stderr")"
golden fetch-pr-8.txt "$T/fetch8.txt"
golden fetch-pr-8/diff.patch "$OUT8/diff.patch"
golden fetch-pr-8/omitted.txt "$OUT8/omitted.txt"
golden fetch-pr-8/feeds.md "$OUT8/feeds.md"
assert "fetch-pr: an explicit scratch dir is used" test -f "$OUT8/meta.json"
assert "fetch-pr: a PR without a body gets a description with its title" \
  test "$(head -n 1 "$OUT8/description.md")" = "# Child change"
fails "fetch-pr: an unknown PR stops it" "cannot read PR acme/hotel-api#99" "$PR/fetch-pr.sh" acme/hotel-api#99 "$T/pr99"

# --- feeds.sh ---------------------------------------------------------------------
# In the clone (another commit), in no repo, and in a checkout of the PR head.
(cd "$CLONE" && "$FB/feeds.sh" acme/hotel-api#7) >"$T/feeds7.txt" 2>"$T/stderr" || ko "feeds.sh 7 exits 0" "$(cat "$T/stderr")"
golden feeds-7.txt "$T/feeds7.txt"
OUTF7="$T/scratch/review-pr-feedback/hotel-api-7"
assert "feeds.sh: the same feeds as fetch-pr" cmp "$OUT7/feeds.md" "$OUTF7/feeds.md"
assert "feeds.sh: another commit is a mismatch" jq -e '.head_matches == false and .local_branch == "my-work"' "$OUTF7/head.json"
mkdir -p "$T/norepo"
(cd "$T/norepo" && GIT_CEILING_DIRECTORIES="$T" "$FB/feeds.sh" acme/hotel-api#8) >"$T/feeds8.txt" 2>"$T/stderr" ||
  ko "feeds.sh 8 exits 0" "$(cat "$T/stderr")"
golden feeds-8.txt "$T/feeds8.txt"
assert "feeds.sh: no repo, nothing to compare" \
  jq -e '.head_matches == null and .local_head_sha == null' "$T/scratch/review-pr-feedback/hotel-api-8/head.json"

# --- checkout-pr.sh ---------------------------------------------------------------
WT="$OUT7/worktree"
(cd "$CLONE" && "$PR/checkout-pr.sh" https://github.com/acme/hotel-api/pull/7) >"$T/checkout.txt" 2>"$T/stderr" ||
  ko "checkout-pr exits 0" "$(cat "$T/stderr")"
golden checkout-pr-7.txt "$T/checkout.txt"
assert "checkout-pr: the worktree is on the PR head, detached" \
  sh -c "[ \"\$(git -C '$WT' rev-parse HEAD)\" = '$PR_SHA' ] && ! git -C '$WT' symbolic-ref -q HEAD"
assert "checkout-pr: fetched from upstream, the PR's repo; origin (a fork) has no PR refs" \
  sh -c "! git --git-dir='$T/remotes/me/hotel-api.git' show-ref | grep -q refs/pull"
(cd "$WT" && "$FB/feeds.sh" acme/hotel-api#7 "$T/feeds-in-wt") >/dev/null 2>"$T/stderr" || ko "feeds.sh in the worktree" "$(cat "$T/stderr")"
assert "feeds.sh: the PR head checked out is a match" jq -e '.head_matches == true' "$T/feeds-in-wt/head.json"
(cd "$CLONE" && "$PR/checkout-pr.sh" acme/hotel-api#7) >/dev/null 2>"$T/stderr" || ko "checkout-pr again replaces it" "$(cat "$T/stderr")"
assert "checkout-pr: the clone keeps its branch, its work and no new branch" \
  sh -c "[ \"\$(git -C '$CLONE' branch --show-current)\" = my-work ] && [ -f '$CLONE/wip.txt' ] &&
         [ \"\$(git -C '$CLONE' for-each-ref --format='%(refname)' refs/heads)\" = '$refs_before' ]"
(cd "$T" && "$PR/checkout-pr.sh" acme/hotel-api#7 --cleanup) >/dev/null 2>"$T/stderr" || ko "cleanup from outside the repo" "$(cat "$T/stderr")"
assert "checkout-pr --cleanup: the worktree is gone and unregistered" \
  sh -c "[ ! -e '$WT' ] && [ \"\$(git -C '$CLONE' worktree list | wc -l | tr -d ' ')\" = 1 ]"
assert "checkout-pr --cleanup: safe to repeat" sh -c "cd '$T' && '$PR/checkout-pr.sh' acme/hotel-api#7 --cleanup"
fails "checkout-pr: outside a repo" "not inside a git repository" \
  sh -c "cd '$T/norepo' && GIT_CEILING_DIRECTORIES='$T' '$PR/checkout-pr.sh' acme/hotel-api#7"
fails "checkout-pr: a PR the remote lacks" "cannot fetch pull/99/head" sh -c "cd '$CLONE' && '$PR/checkout-pr.sh' acme/hotel-api#99"
fails "checkout-pr: an unknown option" "unknown option" "$PR/checkout-pr.sh" acme/hotel-api#7 --force

# --- reply.sh ---------------------------------------------------------------------
: >"$T/gh.log"
printf 'Fixed in `abc1234`: "zero" now skips it.\n' >"$T/body.md"
: >"$T/empty.md"
{
  "$FB/reply.sh" inline acme/hotel-api#7 101 "$T/body.md"
  echo 'Thanks, all addressed.' | "$FB/reply.sh" comment acme/hotel-api#7 -
  "$FB/reply.sh" resolve PRRT_aaa
  "$FB/reply.sh" rereview acme/hotel-api#7 bob carol
  "$FB/reply.sh" describe https://github.com/acme/hotel-api/pull/7 "$T/body.md"
} >"$T/reply.txt" 2>"$T/stderr" || ko "reply.sh commands exit 0" "$(cat "$T/stderr")"
golden reply.txt "$T/reply.txt"
grep '^WRITE\|^  |' "$T/gh.log" >"$T/writes.txt" || true
golden reply-writes.txt "$T/writes.txt"

: >"$T/gh.log"
fails "reply.sh: a bot is not re-requested" "is a bot" "$FB/reply.sh" rereview acme/hotel-api#7 bob "coderabbitai[bot]"
fails "reply.sh: a comment id must be a number" "comment id must be a number" "$FB/reply.sh" inline acme/hotel-api#7 PRRT_aaa "$T/body.md"
fails "reply.sh: a thread id looks like PRRT_" "thread id should look like PRRT_" "$FB/reply.sh" resolve 101
fails "reply.sh: an empty body is refused" "body file is missing or empty" "$FB/reply.sh" comment acme/hotel-api#7 "$T/empty.md"
fails "reply.sh: no command prints the usage" "Usage:" "$FB/reply.sh"
assert "reply.sh: a refused command writes nothing" sh -c "! grep -q '^WRITE' '$T/gh.log'"

# --- a missing tool -----------------------------------------------------------------
# Without gh or jq every script stops before doing anything, naming the tool:
# that message is what sends the agent to the SKILL.md fallback.
# path_without <tool>: this PATH, each dir holding <tool> swapped for a copy of it
# (symlinks) without <tool>.
path_without() {
  local tool="$1" out="" d f i=0 sd
  local IFS=:
  for d in $PATH; do
    [ -d "$d" ] || continue
    if [ -e "$d/$tool" ]; then
      i=$((i + 1)); sd="$T/no-$tool/$i"; mkdir -p "$sd"
      for f in "$d"/*; do [ "${f##*/}" = "$tool" ] || ln -s "$f" "$sd/${f##*/}"; done
      out="$out:$sd"
    else out="$out:$d"; fi
  done
  echo "${out#:}"
}
mkdir -p "$T/tmpdir" "$T/scratch"
for tool in gh jq; do
  P="$(path_without "$tool")"
  scratch_before="$(ls -R "$T/scratch")"
  for cmd in "$PR/fetch-pr.sh acme/hotel-api#7" "$PR/checkout-pr.sh acme/hotel-api#7" \
             "$FB/feeds.sh acme/hotel-api#7" "$FB/reply.sh resolve PRRT_aaa"; do
    script="${cmd%% *}"
    fails "${script##*/}: without $tool, says so" "$tool is not installed" \
      env PATH="$P" TMPDIR="$T/tmpdir" /bin/bash -c "cd '$CLONE' && $cmd"
  done
  assert "without $tool: nothing written to the scratch dir" test "$(ls -R "$T/scratch")" = "$scratch_before"
  assert "without $tool: no temp dir left" test -z "$(ls -A "$T/tmpdir")"
done
assert "without gh or jq: nothing posted, the user's checkout untouched" sh -c \
  "! grep -q '^WRITE' '$T/gh.log' && [ \"\$(git -C '$CLONE' for-each-ref --format='%(refname)' refs/heads)\" = '$refs_before' ] && [ -f '$CLONE/wip.txt' ]"

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

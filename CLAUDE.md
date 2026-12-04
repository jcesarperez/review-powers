# review-powers

Skills that turn AI code reviews into decision reports: the user reviews the review, then decides. The skills are the product; everything else supports them. Pitch and install paths: `README.md`.

## Skills

- **`review-pr`:** reviews someone's PR → numbered findings, each with a recommendation.
- **`review-pr-feedback`:** verdict per review comment on your PR → fixes what the user picks, replies to every comment.
- **`review-ticket`:** a finished Jira ticket as one change, across its subtasks, PRs and repos → findings, what's owed, design calls; files the chosen ones as one follow-up Task.

## Editing skills

- **Gate:** stopping for the user's decision is the point of every skill; every change keeps it.
- **Judgement over rules:** a skill is prose that shapes judgement. Prefer a principle with its reason to a new rule.
- **Short:** schematic beats prose: a trigger and a list, not paragraphs of reasoning. An edit that grows a section needs a reason.
- **Evidence:** change a skill in response to an observed failure, and say how you'd check it: a script test, or a real PR (or ticket) to try it on.
- **Repeated corrections:** when the user corrects the same behaviour twice, it becomes a test when a script causes it; otherwise the commit that changes the skill names both corrections.
- **Shared parts:** each folder installs on its own, so some things are identical across skills; edit all of them. "Explain it to someone who doesn't know the code" up to "don't overwhelm the user" (all three); the order-and-tag paragraph of the gate (`review-pr` and `review-ticket` word for word; `review-pr-feedback` adds "not in the reviewer's order"); and `scripts/lib/feeds.sh`, the feed-fetching code that `fetch-pr.sh` and `feeds.sh` source (`review-pr` and `review-pr-feedback`; check with `cmp skills/review-pr/scripts/lib/feeds.sh skills/review-pr-feedback/scripts/lib/feeds.sh`). `review-ticket`'s `gather.py` has its own port of it: a change to how feeds are fetched or written belongs in both, or say why not.
- **Scripts:** mechanics (fetching, filtering, replying) live in `skills/<name>/scripts/`; `SKILL.md` says when to run them and keeps the judgement. Bash 3.2, `gh` and `jq` only, except `review-ticket`: `gather.py` is Python 3 (stdlib only), with `gh`, `git` and `acli`, because bash 3.2 crashed (SIGBUS) resolving a large repo's context (#13); its `md2adf.sh` stays bash.
- **Tests:** every script has deterministic tests (free, seconds, no network): `tests/review-ticket/run.sh` for `gather.py` and `md2adf.sh`, `tests/pr-scripts/run.sh` for the `review-pr` and `review-pr-feedback` scripts. Run the suite a change touches (CI runs both). `--update` rewrites the goldens in `expected/`; read that diff before committing, since the goldens are the spec. A new `gh` or `acli` call needs a fixture in that suite's `fixtures/`, or the fake fails loudly.

## Workflow

- **Two branches:** single author, no PRs. `main` is the default branch and holds only the latest release: everything users install (`/plugin`, `npx skills add`, manual copy) clones it. Work happens on `develop`: commit straight to it and push. A commit that finishes an issue says `Closes #<n>`.
- **Release:** bump `version` in `.claude-plugin/plugin.json`, move `[Unreleased]` in `CHANGELOG.md` under `## [X.Y.Z] - <date>`, push `develop`, wait for CI, then `scripts/release.sh X.Y.Z` (`--dry-run` first). It fast-forwards `main` to `develop`, tags `vX.Y.Z` and creates the GitHub Release. Never push to `main` by hand, never release unasked.
- **Local use:** `~/.claude/skills/<name>` symlinks to `skills/<name>` in this checkout, which stays on `develop`; the release script never checks out another branch. Don't also install the plugin on this machine, or skills appear twice.
- **CI:** `.github/workflows/ci.yml` runs on `develop`, `main` and PRs: manifests, skill names, the two `lib/feeds.sh` copies, both test suites. On `main` it also checks that `plugin.json`, `CHANGELOG.md` and the tag agree.

## Layout

```text
skills/<name>/SKILL.md      the skills
skills/<name>/scripts/      what the skills run: fetch-pr.sh; feeds.sh, reply.sh (lib/feeds.sh in both); gather.py, md2adf.sh
.claude-plugin/             plugin + marketplace manifests (version lives in plugin.json)
tests/review-ticket/        run.sh, fake gh + acli (bin/), fixtures/, goldens (expected/)
tests/pr-scripts/           the same for fetch-pr.sh, checkout-pr.sh, feeds.sh, reply.sh
evals/                      retired eval cases, kept as a record
CHANGELOG.md                Keep a Changelog, semver
```

## Evals

- **Retired** (2026-12-04): they cost more than they told us. `evals/` stays as a record: don't run, extend or re-record it. Script regressions go to the tests; skill wording is judged on real PRs and tickets.

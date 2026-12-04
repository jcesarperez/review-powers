# Changelog

## [Unreleased]

## [1.6.0] - 2026-12-04

### Added

- Deterministic tests for the `review-pr` and `review-pr-feedback` scripts (`tests/pr-scripts/run.sh`), run in CI. The evals are retired.

### Changed

- `review-pr` and `review-pr-feedback` run without `gh` or `jq`: they read the same feeds and diff, and post the replies, with the agent's own GitHub tools, and report what those tools can't read (such as whether a thread is resolved) as unknown. The README marks `gh`, `jq` and bash as recommended: the scripts make a review faster, cheaper and deterministic.
- `review-ticket`'s fallback without the script also covers tickets outside Jira: it gathers with the tracker's and code host's tools, maps story, subtask and parent to the tracker's equivalents, and files the Task with the tracker's own tool, in Markdown where it takes it.

### Fixed

- Windows: `review-ticket`'s `gather.py` reads and writes UTF-8 instead of the locale code page, which crashed on a ticket or diff with an emoji or "č"; `.gitattributes` keeps LF line endings, so bash doesn't fail on scripts checked out with CRLF.
- `review-ticket` finds PRs whose branch starts with the key (`feature/KEY-…`) even when the key appears nowhere else; before, the branch was only checked on PRs the text search had already returned.
- `review-ticket` says when Jira returned only some of a ticket's comments, in the ticket file and in the failures list.
- `review-ticket` fetches the PR diff when a repo's code can't be checked out, so the review still has something to read.

## [1.5.1] - 2026-11-26

### Changed

- `review-pr`, `review-pr-feedback` and `review-ticket` no longer leave an open question in "What I'd do": the plan is the recommendation and the answer is the decision. Each plan ends with one line inviting a change by finding number ("Go ahead, or tell me what to post instead").
- `review-pr-feedback`'s plan is one bullet per step.

## [1.5.0] - 2026-11-26

### Added

- `review-pr` shows one Mermaid diagram under the line on what the PR does, when it applies: an ER diagram of the tables a migration creates or changes, otherwise a sequence diagram when the PR adds or changes a flow across three services or components or more. Never more than one.

### Changed

- `review-pr` findings are a headline and three bullets (`Case`, `Fix`, `Cost`), the last ending in what it'd do with its value (`→ comment (what it prevents)`, `→ ignore (why it's safe to skip)`), instead of a paragraph.
- `review-pr` "What I'd do" is the verdict and one bullet per step; an open question is the last bullet.
- `review-pr` no longer lists a sequence diagram among the per-finding views; the one under the title replaces it.

## [1.4.0] - 2026-11-25

### Changed

- `review-pr` opens with the PR's linked title and one line on what it does, ends each finding with what it'd do (`→ comment`, `→ ignore`), and closes with "What I'd do": the verdict in one sentence and a plan the user can accept with "go ahead".
- `review-pr-feedback` has the same shape: linked title and one line, a line on what it read, each finding ending with `→ take`, `→ reject` or `→ partly`, and "What I'd do" closing with the verdict and a plan of one line per step. An open decision goes in the plan, not in a second question.
- `review-ticket` moves its verdict to the end: "What I read" comes second, and "What I'd do" closes with the verdict in one sentence and what it'd file, before the next step.
- `review-ticket` shows contract drift as a `diff` of the shape each side expects.
- README: the example reports have the new shape.

### Fixed

- All three skills again show a case that unfolds in steps (a rollout, retries, a race) as a few lines in `text`. Since 1.1, reports had dropped views almost entirely.

## [1.3.0] - 2026-11-19

### Added

- `review-ticket` shows how the feature works: when the opening sentences can't, "What it is" adds one Mermaid diagram per main action of the feature (a sequence, or a state diagram for a lifecycle), plus an ER diagram when the stored data that changed involves three entities or more, carried into the follow-up Task as code blocks. The gate ends offering the whole report as a standalone HTML file with the diagrams rendered.

### Changed

- `review-ticket` no longer needs its script's tools. Where Python 3, `gh`, `git` and `acli` are set up it runs `gather.py` as before; otherwise it gathers the same with whatever Jira and GitHub tools the agent has (connectors, other CLIs, local clones) and lays it out as `layout.md` describes, so the review reads the same either way. The ticket and the PRs' changes are required; anything else missing is named in the verdict. The follow-up Task is filed with `acli` or any other Jira tool.
- `tests/review-ticket/check-layout.py` checks a gather dir against `layout.md`; `run.sh` runs it on the script's output. New eval case `review-ticket/no-script`.
- README: the example reports match what the skills produce now (finding tags, the ticket chain, the reply plan, the feature's diagrams and the next step), and all use an online shop.

### Fixed

- `review-ticket` no longer shows the follow-up Task's draft by default. Once the user has chosen, it asks one question, create the Task or see the draft first, with create first. When the user has already said to create it, it creates it without asking.

## [1.2.0] - 2026-11-13

### Added

- Release flow: `main` holds only the latest release and `develop` the work in progress; `scripts/release.sh` publishes, and CI checks every push.
- `review-ticket` (beta): reviews a finished Jira ticket as one change, across all its subtasks, PRs and repos, and files the improvements you pick as one follow-up Task. Needs `gh`, `jq`, `git`, `acli` and Python 3.
- `review-ticket` runs `gather.py` first: the ticket and its subtasks, every PR whose title or branch names one of their keys (searched as an exact phrase; mentions from unrelated owners dropped and counted), each PR's comment feeds, and per repo the code at its default branch in a detached worktree of your clone, or a fresh clone when you have none. `--cleanup` removes the trees. It rewrites `index.md` after every step, so a run in the background can be read as it fills; a repo still being set up shows as `PENDING`, so a killed run says how far it got. Code-coverage tables and "review has started" notices from bots collapse to one line each in `feeds.md`, counted in the index; their full text stays in the JSON.
- `review-ticket` reads each repo with its own AI context, wherever you run it from: per repo, `gather.py` lists the `CLAUDE.md` and `AGENTS.md` at the root and above every touched file, the `.claude/rules` whose `paths:` match a touched file (globs as Claude Code documents them: `*.md` at any depth, `/*.md` at the root only, `*` within one folder), and what they import with `@`, each with why it applies. An import that only resolves from the repo root, as in rule stubs that import `@.agents/rules/…`, is listed and marked so. `context.md` splits them in two, each entry and group with its length in lines: always read (the root files, nested `CLAUDE.md`/`AGENTS.md`, and rules whose paths name a directory), and broad (rules for a file type or for every file), read when judging the repo's conventions. An import joins its importer's group, and a rule that only imports one file is listed as that file. Each rule's example match is a hand-written file when there is one, not a generated one.
- `review-ticket` files the Task through `md2adf.sh`, which turns the Markdown draft into Atlassian Document Format so checkboxes stay checkboxes.
- Deterministic tests for `review-ticket`'s scripts: `tests/review-ticket/run.sh`, with a fake `gh` and `acli`, local git repos and golden outputs.

### Changed

- `review-pr`, `review-pr-feedback` and `review-ticket` add Nit to their finding tags.

- `review-pr` and `review-pr-feedback` order findings by what ignoring each would cost, worst first (`review-pr-feedback` no longer follows the reviewer's order), and tag each with what it is about: Bug, Product, Tests, Design, Docs, Security, Deploy, Conventions, Localization, Scope, or a better word when none fits.

## [1.1.0] - 2026-11-07

### Added

- `review-pr` runs `fetch-pr.sh` first: one call saves the description, CI per check, every comment feed (inline, conversation, review bodies), whether the PR is stacked, ticket keys, and the diff without generated files (lockfiles, generated clients, OpenAPI specs, anything marked `linguist-generated`). It prints counts and paths; the left-out files are listed with their size and kept in a separate patch.
- `review-pr-feedback` runs `feeds.sh` first: every feed with thread state (resolved, outdated, replies, bot or human), bot markup stripped, a count per feed including zero, and a check that your checkout is the PR's head commit.
- `review-pr-feedback` posts through `reply.sh`: inline replies, conversation comments, resolving threads and updating the PR description.
- `review-pr` reads a PR's code in a detached worktree in its scratch directory, made by `checkout-pr.sh` and removed with `--cleanup` when the reading is done. Your own branch and checkout stay as they are, and no `pr-<n>` branch or stray `<repo>-pr<n>` folder is left behind.
- `review-pr-feedback` closes the loop after replying: it resolves the threads your pushed fixes settle, leaves rejected findings open for the reviewer to answer, and asks each reviewer whose findings it acted on to review again. A person gets GitHub's re-request (`reply.sh rereview`); an automated reviewer gets the trigger your repo documents, and if none is documented the run says so instead of guessing. The plan at the gate names these steps, so one go-ahead covers them.
- `review-pr` reads the ticket chain: the PR's ticket, its parent, each with its comments, and any sibling the ticket references, through whatever issue-tracker tool your environment has. A PR that satisfies its subtask but breaks a decision recorded on the parent story is flagged, and the report says whether the tickets were read.

### Changed

- `review-pr` and `review-pr-feedback` explain what goes wrong and why in plain words, leading each finding with a concrete case (with numbers when the point is abstract) and then why it happens. `file:line` stays where it places an inline comment, not in the explanation.
- A view only where prose would leave the reader rebuilding a shape or a flow, next to the sentence it supports: a `diff` for a changed shape or a proposed fix, a call tree for control flow, a sequence diagram for cross-service interactions.
- Both reports open with the verdict.

## [1.0.0] - 2026-10-23

### Added

- `review-pr`: reviews someone's PR and gives you a numbered list of findings to act on, each with a recommendation.
- `review-pr-feedback`: gives a verdict on each review comment on your PR, fixes what you pick and replies to every comment.
- Install with the skills CLI (project or global), as a Claude Code plugin, or by copying the folders.

[1.4.0]: https://github.com/jcesarperez/review-powers/releases/tag/v1.4.0
[1.3.0]: https://github.com/jcesarperez/review-powers/releases/tag/v1.3.0
[1.2.0]: https://github.com/jcesarperez/review-powers/releases/tag/v1.2.0
[1.1.0]: https://github.com/jcesarperez/review-powers/releases/tag/v1.1.0
[1.0.0]: https://github.com/jcesarperez/review-powers/releases/tag/v1.0.0

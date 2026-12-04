# review-powers

Review PRs faster. Focus on what matters. Make the call.

The bottleneck has moved from writing code to reviewing it. If AI writes code better than we do, AI can also review code better than we do.

So a while ago I stopped reviewing code and started reviewing the reviews the AI does. That's where I decide what changes and what doesn't. On my teammates' PRs, and on the feedback they leave on mine.

These are the skills I use every day to do that.

The third one goes a step further: it reviews a whole story or ticket at once, with all its PRs, even across repos. That's one review instead of many, and it catches what slips through when you look at each PR on its own: a backend and a frontend that disagree on a field, an AC that every PR assumed another one covered, scaffolding a later PR made obsolete.

## The skills

| Skill | When | What you get |
|---|---|---|
| `review-pr` | You have to review someone's PR | What could break at deploy, real bugs, design calls you should check yourself, tests, simplicity. Then a numbered list of findings with a recommendation for each. |
| `review-pr-feedback` | You got review comments on your PR | A verdict per comment: is it right, and is it worth doing? Then it fixes what you pick and replies to every comment. |
| `review-ticket` (beta) | A Jira story or ticket is done: all its PRs merged, maybe across repos | The ticket reviewed as one change, opening with how the feature works as diagrams. What no single PR review could see: contracts that drifted between repos, ACs nobody covered, leftovers, what's still owed at deploy. Then it files the improvements you pick as one follow-up Task, and can save the whole report as an HTML page. |

All three stop and wait for you. Nothing gets commented, committed, pushed or filed until you decide.

`review-ticket` is in beta: I use it on real tickets, but its report and the follow-up Task are still changing.

They don't teach your agent how to code. Your code and architecture conventions belong in your own setup (`CLAUDE.md`, `AGENTS.md`...). These skills only decide what lands on your desk and how.

## Install

```bash
npx skills add jcesarperez/review-powers
```

That installs them in the current project. Add `-g` to install them for all your projects.

It works with Claude Code, Codex, Cursor, Copilot, Gemini CLI and other agents that support skills ([skills CLI](https://github.com/vercel-labs/skills)).

### Claude Code plugin

```
/plugin marketplace add jcesarperez/review-powers
/plugin install review-powers@review-powers
```

### Latest development version

`main` is always the latest release. To try what is coming next:

```bash
npx skills add jcesarperez/review-powers#develop
```

### Manual

Copy the folders in `skills/` into `.claude/skills/` (project) or `~/.claude/skills/` (global), or into your agent's skills folder.

## Use

```
/review-pr https://github.com/acme/shop/pull/1234
/review-pr-feedback https://github.com/acme/shop/pull/1234
/review-ticket https://acme.atlassian.net/browse/ABC-123
```

With the plugin they are `/review-powers:review-pr`, `/review-powers:review-pr-feedback` and `/review-powers:review-ticket`.

They only run when you call them. The agent never loads them on its own, so they cost no context until you need them. This is set with `disable-model-invocation: true`, which is confirmed in Claude Code. Other agents may ignore it.

## Requirements

| | `review-pr` | `review-pr-feedback` | `review-ticket` |
|---|:-:|:-:|:-:|
| `git` | recommended | ✓ | recommended |
| bash | recommended | recommended | recommended |
| [GitHub CLI](https://cli.github.com) (`gh`), logged in | recommended | recommended | recommended |
| [`jq`](https://jqlang.github.io/jq) | recommended | recommended | recommended |
| [Atlassian CLI](https://developer.atlassian.com/cloud/acli) (`acli`), logged in to your Jira site | | | recommended |
| Python 3.8+ (standard library only) | | | recommended |

The recommended tools are what the skills' scripts run on. Without them, each skill does the same work with whatever GitHub and Jira tools your agent has (an MCP server, the API), following the steps its `SKILL.md` describes. Install them anyway: a script fetches everything in one pass and does it the same way every time, so the review is faster and cheaper, and it reads exactly what it says it read. On Windows: `winget install GitHub.cli jqlang.jq`.

- **`review-pr`** reads the PR, its diff, CI and comments through `gh`. It uses `git` to check the PR out in a separate worktree when the diff alone isn't enough. It reads the ticket through whatever Jira tool your agent has, if any.
- **`review-pr-feedback`** reads the comments and posts the replies through `gh`. It works in your own checkout of the PR's branch, and uses `git` to check that it's at the PR's latest commit. Without `gh`, what your agent's tools can't post (often resolving a thread) it lists for you to do by hand.
- **`review-ticket`** reads Jira through `acli`, and the PRs through `gh`. It reads each repo's code and its own `CLAUDE.md`, `AGENTS.md` and rules from a worktree of your local clone, or a fresh clone when you have none. It also files the follow-up Task through `acli`, after a bash and `jq` script turns the Markdown into Jira's format. Without these tools, or with a tracker other than Jira, it stops only if it can't read the ticket or the PRs' changes.

## What a report looks like

Shortened and made-up, but in the shape the skills actually produce. Unfold one to read it.

Every report opens with the linked title, one line on what changes, and a diagram when there is a flow or a migration to follow. Each finding is a headline with its tag (Bug, Deploy, Product, Design...), worst first, so you can stop reading anywhere. Under it, a concrete case you can judge without opening the code, the fix, and what it costs weighed against what it prevents, ending in what it would do. The report closes with what it would do as a whole: a plan you can accept with "go ahead", or change by finding number.

<details>
<summary><b><code>review-pr</code></b>: a PR with a migration</summary>

> **[Drop the old order status](https://github.com/example/shop-api/pull/130)**
> Orders stop storing a separate status; it is now worked out from the shipments.
>
> ```mermaid
> erDiagram
>   ORDER ||--o{ SHIPMENT : "ships in"
>   ORDER {
>     uuid id
>     decimal total
>   }
>   SHIPMENT {
>     uuid orderId
>     string status
>   }
> ```
>
> **What I read:** the description, the ticket ABC-130 and its parent story, the full diff, CI (green), two earlier reviews, and every caller of `OrderRepository.Find`. Not stacked on another PR.
>
> **Looked at, nothing found:** business logic, tests, patterns. **Not examined:** frontend (none in this PR).
>
> 1. **Deploy**: the migration drops `orders.status` while old pods still read it (`migrations/0042_drop_status.sql:3`, `OrderRepository.cs:88`)
>    - Case: during the rollout an old pod selects the column and every order read returns a 500.
>    - Fix: stop reading it now, drop it next release.
>    - Cost: two releases instead of one, a small price → comment (an outage at deploy).
>
> 2. **Product**: refunds are now allowed on orders that haven't shipped (`RefundPolicy.cs:21`)
>    - Case: a refund on a packed order used to be rejected; now it goes through and the warehouse still ships it.
>    - Fix: neither the ticket nor its story says which is intended, so this is your call, not mine.
>    - Cost: one question to the author, cheap to check and expensive to get wrong → comment, as a question.
>
> 3. **Design**: `PriceFormatter` duplicates `Money.Format` (`PriceFormatter.cs:12`, `Money.cs:40`)
>    - Case: a rounding fix in one leaves the other wrong.
>    - Fix: call `Money.Format` and delete the copy.
>    - Cost: a few lines → ignore (it works today and nothing blocks on it).
>
> **What I'd do:** request changes, for 1.
> - Post 1 on `0042_drop_status.sql:3` and 2 on `RefundPolicy.cs:21`, as a question.
> - Skip 3.
> - Submit the review as "Request changes".
>
> Go ahead, or tell me what to post instead (by finding number).

</details>

<details>
<summary><b><code>review-pr-feedback</code></b>: review comments on your PR</summary>

> **[Show each line's discount in the cart](https://github.com/example/web/pull/88)**
> The cart shows the discount next to each line instead of only in the total.
>
> I read the 3 inline comments, 2 review bodies and the conversation (empty). Your checkout is at the PR's latest commit.
>
> 1. **Bug: removing a line keeps its discount (reviewer). Correct, and worse than stated.**
>    - **Case:** Ana adds a shirt and a pair of shoes. One request returns the discounts for both and every line keeps that list. She removes the shoes, and the shirt still shows "Shoes -10%". The checkout charges it.
>    - **Verified:** by reading `useCartPrices.ts:97`. I didn't run it, and no test covers removal.
>    - **Counterpoint:** the reviewer's fix (ask the API which line each discount belongs to) is the right one, but it needs a backend change.
>    - **Cost:** refetching on removal is about 20 lines and one test. The backend fix is a separate ticket.
>    - → partly: refetch in this PR, open a ticket for the backend.
>
> 2. **Scope: move the cart into a shared store (bot). Right in principle, not in this PR.** It touches 9 files this PR doesn't.
>    → reject, saying why.
>
> 3. **Nit: `calc` should be `calculateTotal` (bot).** One rename, cheaper to do than to argue.
>    → take.
>
> **What I'd do:** all three hold, but only 1 needs fixing now, and it's worse than the reviewer said.
> - Fix 1 and 3, a commit each.
> - Reply to all three; resolve 1 and 3, leave 2 open.
> - Re-request review from the reviewer; trigger the bot as `CONTRIBUTING.md` says.
>
> Go ahead, or tell me what to do instead (by finding number).

</details>

<details>
<summary><b><code>review-ticket</code></b> (beta): a finished ticket, across PRs and repos</summary>

> **[ABC-123](https://example.atlassian.net/browse/ABC-123): Show the shipping cost at checkout**
> When a customer checks out, the page shows the shipping options with their price and adds the chosen one to the total.
> 4 PRs in shop-api and 2 in web, last merged 11-06, no feature flag.
>
> **Checking out**: the customer sees what shipping costs
>
> ```mermaid
> sequenceDiagram
>   actor Customer
>   participant Web as Checkout page
>   participant API as Shop API
>   participant Shipping
>   Customer->>Web: goes to checkout
>   Web->>API: get the shipping options
>   API->>Shipping: quote each package
>   Shipping-->>API: standard €4.90, express €9.90
>   API-->>Web: the options with their price
>   Web-->>Customer: "Standard, €4.90"
> ```
>
> **Stored data**: how an order ships
>
> ```mermaid
> erDiagram
>   ORDER ||--o{ SHIPMENT : "ships in"
>   SHIPPING_METHOD ||--o{ SHIPMENT : "used by"
>   ORDER {
>     uuid id
>     decimal total
>   }
>   SHIPMENT {
>     uuid orderId
>     uuid shippingMethodId
>     decimal cost
>   }
>   SHIPPING_METHOD {
>     uuid id
>     string name
>   }
> ```
>
> **What I read:** the ticket, its 5 subtasks, all 6 PRs with their reviews, and each repo's `CLAUDE.md` and rules.
>
> 1. **Bug: an order with nothing to ship breaks the checkout page.**
>    ```diff
>     GET /api/v1/orders/{orderId}/shipping-options
>       response ShippingOptions
>    -    options: ShippingOption[]   (what web expects)
>    +    options: ShippingOption[]?  (what shop-api sends: null when nothing ships)
>    ```
>    An order with only a gift card sends `null`, and `ShippingOptions.tsx:41` calls `.map` on it, so the page goes blank. Each PR's tests used physical products, so neither review could see it.
>    `ShippingOptionsDto.cs:18` (shop-api#212), `ShippingOptions.tsx:41` (web#88)
>    **Recommendation:** send an empty list from the backend. One line and one test.
>
> 2. **Product: AC 3 ("shipping is charged per package") has no code.** Subtask ABC-125 says ABC-127 covers it, and ABC-127 says the opposite. Today an order split into 3 packages shows the shipping cost once, and the total charges it 3 times.
>    **Recommendation:** file it. It's the one AC the customer sees wrong.
>
> 3. **Design: the shipping cost is calculated twice,** in shop-api (`ShippingPricing.cs`) and again in web (`useShippingTotal.ts`). They agree today, but a change to one will make them drift.
>    **Recommendation:** use the backend's total in web and delete the hook. About 40 lines removed.
>
> **Owed, not code:**
> - The ticket asks for QA evidence on mobile; none is attached.
>
> **Design calls:**
> - The shipping method is per order, not per package: two packages in the same order can't ship differently. That matches the ticket, but check it's what product wants.
>
> **What I'd do:** it works for the common case, but backend and frontend disagree on one field, and one AC has no code. File 1 and 2, plus the QA check; 3 can wait.
>
> Go ahead, or tell me what to file instead (by finding number).
>
> Then the next step:
> 1. Create the Task.
> 2. Generate the HTML report.
> 3. See the draft first.

</details>

## License

MIT

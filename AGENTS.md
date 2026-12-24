# Project instructions

Read [the project guide](CLAUDE.md) before editing. It owns project architecture, development commands and applicable checks. For affected app changes use the repository verification scripts, including `node scripts/verify-app.js`. Also read [ops-hub WORKSPACE_OPERATING_RULES.md](https://github.com/DaveHomeAssist/ops-hub/blob/main/90-governance/WORKSPACE_OPERATING_RULES.md) for authorization, checkout ownership, tested fast-forward delivery and closeout.

Delivery: push tested work straight to main when CI is green; leave no pull requests open.

## Task Queue
Active cross-agent work lives in [QUEUE.md](QUEUE.md) on `main`. Claim an `open` task via git commit+push (`queue: claim Q-XXX (<agent>)`) before starting work, and follow its "How to Claim" rules. Each task is also a row in `DB | Agent Work Queue` in Dave's Notion, the one task list for every agent: add, claim and close the row to match, with the date, the result and a commit or PR link.

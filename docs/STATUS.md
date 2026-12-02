# Project status

Snapshot of 2026-11-29. This file is replaced, not extended: a round's end adds its row
at the top of the table, drops the oldest row and replaces the lines that changed. Check the live state with `git status -sb`,
`git log --oneline -5` and `git tag -l`. History through Round 79 is in the
[archive](archive/status-through-round-79.md).

## Now

- **Game:** 0.89.0 and 0.89.1 (Round 89 and 89.1, both **migrate**), squash commits
  `1738af89` and `6a52b1d5`, tags `round-89` and `round-89.1`, pushed on 2026-11-28 and
  2026-11-29; 0.89.1 is synced to the user's game. 0.89.2 (Round 89.2, **compatible**: the
  Expedition bosses reworked) is built on the local branch `round89.2`, not landed.
- **Production:** 0.87.0 on the map of 0.86.0 (the user, 2026-11-28).
- **Last change besides rounds:** the read-only code audit of 2026-11
  ([audit](audit-2026-11/README.md)), whose findings Rounds 81 and 82 fixed or left as
  carry-overs.
- **Next:** the user's test of 0.89.2, then its landing, before Round 90's 0.90.0.
  Leftovers: [89.2](planning/round89.2-plan.md#carry-overs),
  [89](planning/round89-plan.md#carry-overs). Road selection and home preservation:
  [Round 87](planning/round87-plan.md#carry-overs), [BACKLOG](../BACKLOG.md); the
  platform follow-ups of Rounds 80, 80.1 and 83 remain in their Completions.
- **Other branches:** `round89.2` with its lanes and `bosses-draft` (worktrees);
  `round89.1`, `round89`, `round88` (local); `town-viewer` (the three.js town viewer);
  two unmerged `study-*` branches of 2026-11-11.
- **GUI acceptance is not tracked** (the user, 2026-11-16): an agent proposes a human test
  when it is unsure that something works as planned.

## Open for the user

- The end-to-end account test on the rehearsal realm once the platform side is ready
  (Round 79; [contract §9](technical/web-accounts.md#9-testing)).
- Moving production (or the user's local world) to 0.89.0 or 0.89.1 means running the
  migration tool once on the stopped world before the start ([CHANGELOG](../CHANGELOG.md),
  0.89.0 and 0.89.1).

## Last five rounds

| Round | Version | Upgrade | Pushed | Completion |
|---|---|---|---|---|
| 89 | 0.89.0–0.89.2 | migrate; 0.89.2 compatible | 0.89.0–0.89.1 yes | [Round 89](planning/round89-plan.md#completion-2026-11-28), [89.1](planning/round89-plan.md#follow-up-0891-2026-11-29), [89.2](planning/round89.2-plan.md#completion-2026-11-29) |
| 88 | 0.88.0 | compatible | yes | [Round 88](planning/round88-plan.md#completion-2026-11-27) |
| 87 | 0.87.0 | compatible | yes | [Round 87](planning/round87-plan.md#completion-2026-11-22) |
| 86 | 0.86.0–0.86.1 | map reset | yes | [Round 86](planning/round86-plan.md#completion-2026-11-22), [86.1](planning/round86-plan.md#follow-up-0861-2026-11-22) |
| 85 | 0.85.0 | map reset | yes | [Round 85](planning/round85-plan.md#completion-2026-11-22) |

Round 77 (a keep-claims map reset) was discarded; the number is not reused. The upgrade
kinds come from `tools/web_data/upgrade.json` and the
[upgrade contract](technical/upgrade-contract.md).

## Where things are

- What shipped: [CHANGELOG](../CHANGELOG.md).
- Open work: [BACKLOG](../BACKLOG.md).
- Goals: [ROADMAP](../ROADMAP.md).
- Round history, production deploys and push claims through Round 79:
  [archive](archive/status-through-round-79.md).

# Project status

Snapshot of 2026-12-17, replaced, not extended: a round's end adds its row at the top of
the table, drops the oldest and replaces the lines that changed. Check the live state with
`git status -sb`, `git log --oneline -5` and `git tag -l`.

## Now

- **Game:** 0.91.0 on main: Rounds 89.2 (0.89.2, compatible, squash commit `87fe969a`, tag
  `round-89.2`), 90 (0.90.0, Nether reset, `b04a95e8`, `round-90`) and 91 (0.91.0, Nether
  reset, `da54094a`, `round-91`), tested together and pushed on 2026-12-02; synced to the
  user's game from main that day (without the test probes; a fresh world is needed).
- **Round 91.1:** 0.91.1 (**Nether reset**, fixes after the Nether's release) is complete
  on the branch `round91.1` and awaits the user's test and release; no squash commit or
  tag yet.
- **Production:** 0.91.0 with the Nether (the user, 2026-12-16); 0.91.1 needs a Nether
  reset there.
- **Last change besides rounds:** the code audit of 2026-11
  ([audit](audit-2026-11/README.md)), fixed or carried over in Rounds 81 and 82.
- **Next:** Round 92 completes the Nether (the demonic material and armour). Leftovers:
  [91.1](planning/round91.1-plan.md#carry-overs), [91](planning/round91-plan.md#carry-overs), [90](planning/round90-plan.md#carry-overs),
  [89.2](planning/round89.2-plan.md#carry-overs), [89](planning/round89-plan.md#carry-overs),
  [87](planning/round87-plan.md#carry-overs), [BACKLOG](../BACKLOG.md); the platform's follow-ups of Rounds 80, 80.1 and 83 are in their
  Completions.
- **Other branches:** `round91.1`, `round91`, `round90`, `round89.2` (with worktrees), `round89.1`,
  `round89`, `round88`, `town-viewer`, two `study-*` (local).
- **GUI acceptance is not tracked** (the user, 2026-11-16): an agent unsure that something
  works proposes a human test.

## Open for the user

- The end-to-end account test on the rehearsal realm once the platform side is ready
  (Round 79; [contract §9](technical/web-accounts.md#9-testing)).

## Last five rounds

| Round | Version | Upgrade | Pushed | Completion |
|---|---|---|---|---|
| 91 | 0.91.0–0.91.1 | Nether reset | 0.91.0 yes; 0.91.1 no | [Round 91](planning/round91-plan.md#completion-2026-12-01), [91.1](planning/round91.1-plan.md#completion-2026-12-17) |
| 90 | 0.90.0 | Nether reset | yes | [Round 90](planning/round90-plan.md#completion-2026-12-01) |
| 89 | 0.89.0–0.89.2 | migrate; 0.89.2 compatible | yes | [Round 89](planning/round89-plan.md#completion-2026-11-28), [89.1](planning/round89-plan.md#follow-up-0891-2026-11-29), [89.2](planning/round89.2-plan.md#completion-2026-11-29) |
| 88 | 0.88.0 | compatible | yes | [Round 88](planning/round88-plan.md#completion-2026-11-27) |
| 87 | 0.87.0 | compatible | yes | [Round 87](planning/round87-plan.md#completion-2026-11-22) |

The upgrade kinds come from `tools/web_data/upgrade.json` and the
[upgrade contract](technical/upgrade-contract.md).

## Where things are

What shipped: [CHANGELOG](../CHANGELOG.md); open work: [BACKLOG](../BACKLOG.md); goals:
[ROADMAP](../ROADMAP.md); history, deploys and pushes through Round 79:
[archive](archive/status-through-round-79.md).

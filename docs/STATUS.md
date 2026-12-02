# Project status

Snapshot of 2026-12-01, replaced, not extended: a round's end adds its row at the top of
the table, drops the oldest and replaces the lines that changed. Check the live state with
`git status -sb`, `git log --oneline -5` and `git tag -l`.

## Now

- **Game:** 0.89.0 and 0.89.1 (Rounds 89 and 89.1, **migrate**; squash commits `1738af89`,
  `6a52b1d5`, tags `round-89`, `round-89.1`), pushed on 2026-11-28 and 2026-11-29; the
  user's game holds a sync of the
  branch `round91` (0.91.0, `08451388`, 2026-12-01, with both test probes) for the joint
  test of Rounds 90 and 91. Built on local branches,
  none landed: 0.89.2 (**compatible**, the Expedition bosses) on `round89.2`, merged into
  `round90`; 0.90.0 (**Nether reset**, the Nether's first version) on `round90`; 0.91.0
  (**Nether reset**, the places, families, mini-bosses and Yokehorn) on `round91`.
- **Production:** 0.87.0 on the map of 0.86.0 (the user, 2026-11-28).
- **Last change besides rounds:** the code audit of 2026-11
  ([audit](audit-2026-11/README.md)), fixed or carried over in Rounds 81 and 82.
- **Next:** the user's joint test of Rounds 90 and 91
  ([its list](planning/round91-plan.md#human-tests-rounds-90-and-91)); 0.89.2 lands before
  0.90.0 or with it, 0.91.0 after it. Round 92 completes the Nether, which reaches
  production only once all three are accepted. Leftovers:
  [91](planning/round91-plan.md#carry-overs), [90](planning/round90-plan.md#carry-overs),
  [89.2](planning/round89.2-plan.md#carry-overs), [89](planning/round89-plan.md#carry-overs),
  [87](planning/round87-plan.md#carry-overs), [BACKLOG](../BACKLOG.md); the platform's follow-ups of Rounds 80, 80.1 and 83 are in their
  Completions.
- **Other branches:** `round91`, `round90`, `round89.2` (with worktrees), `round89.1`,
  `round89`, `round88`, `town-viewer`, two `study-*` (local).
- **GUI acceptance is not tracked** (the user, 2026-11-16): an agent unsure that something
  works proposes a human test.

## Open for the user

- The end-to-end account test on the rehearsal realm once the platform side is ready
  (Round 79; [contract §9](technical/web-accounts.md#9-testing)).
- Moving production or the local world to 0.89.0 or 0.89.1: the migration tool runs once
  on the stopped world first ([CHANGELOG](../CHANGELOG.md) 0.89.0, 0.89.1).

## Last five rounds

| Round | Version | Upgrade | Pushed | Completion |
|---|---|---|---|---|
| 91 | 0.91.0 | Nether reset | no | [Round 91](planning/round91-plan.md#completion-2026-12-01) |
| 90 | 0.90.0 | Nether reset | no | [Round 90](planning/round90-plan.md#completion-2026-12-01) |
| 89 | 0.89.0–0.89.2 | migrate; 0.89.2 compatible | 0.89.0–0.89.1 yes | [Round 89](planning/round89-plan.md#completion-2026-11-28), [89.1](planning/round89-plan.md#follow-up-0891-2026-11-29), [89.2](planning/round89.2-plan.md#completion-2026-11-29) |
| 88 | 0.88.0 | compatible | yes | [Round 88](planning/round88-plan.md#completion-2026-11-27) |
| 87 | 0.87.0 | compatible | yes | [Round 87](planning/round87-plan.md#completion-2026-11-22) |

The upgrade kinds come from `tools/web_data/upgrade.json` and the
[upgrade contract](technical/upgrade-contract.md).

## Where things are

What shipped: [CHANGELOG](../CHANGELOG.md); open work: [BACKLOG](../BACKLOG.md); goals:
[ROADMAP](../ROADMAP.md); history, deploys and pushes through Round 79:
[archive](archive/status-through-round-79.md).

# Ticket tracker — Kanboard (unipi-kanboard)

Tickets for manc live on a local **Kanboard** board, not GitHub/Jira/Linear.

- Project slug: `manc-4317a6`
- Ticket ids: `MAN-<n>` (e.g. `MAN-5`)
- Storage: `~/.unipi/kanboard/projects/manc-4317a6/tasks/MAN-<n>.md` (read-only for you; never edit by hand)
- Skill: load the `kanboard` skill before touching the board.

## Get a ticket

```sh
unipi-kanboard --actor agent --project manc-4317a6 list          # active tasks
unipi-kanboard --actor agent --project manc-4317a6 show MAN-5    # full ticket
unipi-kanboard --actor agent --project manc-4317a6 chain MAN-5   # dependencies
```

If `unipi-kanboard` is not on `PATH`, locate the binary via the kanboard skill. Read `~/.unipi/kanboard/projects/manc-4317a6/tasks/MAN-<n>.md` directly as a fallback.

## Workflow rules

- Always `--actor agent`; never `--actor user`.
- `start MAN-n` before the first edit; `finish MAN-n --comment "<report>"` when done (moves to In Review).
- Never move to `done`, never cancel (block with `suggest cancel: <why>`).
- Record assumptions with `note MAN-n "assumed: ..."`; follow-up work goes to Backlog via `add "<title>"`.
- Only the lead session writes to the board; subagents are read-only.

## Referencing tickets in the repo

Task artifacts live in `docs/superpowers/tasks/<date>-man-<n>-<slug>/`. Spec header format: `**Ticket:** kanboard manc-4317a6 / MAN-<n>`.

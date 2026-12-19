# Verification scenarios — reduce-menubar-cpu

5 scenarios

| ID | Title | Priority | Layer | Covers |
|---|---|---|---|---|
| reduce-menubar-cpu_TC_001 | Release build and full test suite pass | P1 | e2e_cli | AC1, AC2, AC3, AC4, AC5, AC6, AC9 |
| reduce-menubar-cpu_TC_002 | CPUMonitor API cleanups present in source | P2 | e2e_cli | AC8 |
| reduce-menubar-cpu_TC_003 | Freshly built menu bar binary launches and keeps running | P1 | e2e_cli |  |
| reduce-menubar-cpu_TC_004 | Idle CPU of the new build over 30 s is low | P2 | e2e_cli |  |
| reduce-menubar-cpu_TC_005 | Sampling stops on screen sleep or session resign and resumes on wake | P2 | e2e_ui | AC7 |

### reduce-menubar-cpu_TC_001 — Release build and full test suite pass

**Preconditions**

- clean checkout at HEAD

1. run swift build -c release → exit 0
2. run swift test → exit 0, no failing tests (incl. detector, gate, width, start/stop)

- Verification: exit codes and test summary
- Disposition: automate — gates AC1-AC6 and AC9 in one run

### reduce-menubar-cpu_TC_002 — CPUMonitor API cleanups present in source

1. inspect CPUMonitor.swift → total is public private(set), no MainActor.run, tolerance default 200 ms

- Verification: grep the source
- Disposition: automate — static property of the code

### reduce-menubar-cpu_TC_003 — Freshly built menu bar binary launches and keeps running

**Preconditions**

- built .build product, not the installed app

1. start the built manc binary in background → process alive
2. wait 10 s → still alive, no crash output in log

- Verification: process liveness and log
- Disposition: automate — controller wiring (observers, fixed width) has no unit tests

### reduce-menubar-cpu_TC_004 — Idle CPU of the new build over 30 s is low

**Preconditions**

- scenario 3 binary running

1. sample ps %cpu every 1 s for 30 s → mean below 3 percent of one core

- Verification: ps samples averaged; absolute figure only, pre-change code is never run
- Disposition: automate — the feature goal is lower CPU; the spec leaves it unmeasured

### reduce-menubar-cpu_TC_005 — Sampling stops on screen sleep or session resign and resumes on wake

1. sleep the display / switch user session → CPU sampling stops; resumes on wake

- Verification: needs real display sleep, which would disturb the user's machine
- Disposition: skip — no executor for this surface without sleeping the developer's display; gate logic covered by unit tests


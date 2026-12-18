# Verification scenarios — man-5-menubar-app

2 scenarios

| ID | Title | Priority | Layer | Covers |
|---|---|---|---|---|
| man-5-menubar-app_TC_001 | Clean build has no warnings | P1 | e2e_cli | 1. swift build succeeds with no Swift 6 concurrency warnings |
| man-5-menubar-app_TC_002 | Built menu-bar app launches and stays running | P2 | e2e_cli |  |

### man-5-menubar-app_TC_001 — Clean build has no warnings

**Preconditions**

- fresh scratch path

1. run swift build with a temp scratch path → exit 0, output has no warning lines

- Verification: spec AC1: exit code and grep for warnings
- Disposition: automate — critical path

### man-5-menubar-app_TC_002 — Built menu-bar app launches and stays running

**Preconditions**

- debug binary built

1. launch the Manc binary and wait 4 seconds → process still alive, no crash output

- Verification: spec Behavior: MancApp is a real App; a placeholder main would exit at once
- Disposition: automate — smoke check of entry point


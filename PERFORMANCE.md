# Performance

CoveDock is planned as a lightweight macOS companion dock. Performance requirements should be measured on the macOS 26+ prototype before setting numeric budgets.

## Principles

- Keep dock interaction and rendering responsive; never perform extension startup, decoding, or IPC synchronously on the main thread.
- Keep work proportional to visible and enabled content. A disabled extension should do zero ongoing work: no polling, timers, or snapshot delivery.
- Prefer push or event-driven snapshot updates where the platform supports them. Establish a refresh interval only when the clock prototype or another concrete requirement needs one.
- Bound snapshot sizes, decode costs, update frequency, and concurrent extension work.
- Avoid rebuilding unchanged UI. Coalesce bursts and discard superseded snapshots.
- Suspend or reduce unnecessary work when the dock is hidden or the host is inactive, subject to the eventual product behavior.

## Measurement plan

Use the clock prototype to record host and extension idle CPU, memory, launch/enable cost, update cost, and behavior over repeated enable/disable cycles. Measure the host with zero extensions and with representative extension activity. Use Instruments and signpost lifecycle, IPC, decode, and render steps so costs can be separated.

Check for main-thread stalls, retained processes or timers after disable, unbounded memory growth, and duplicate updates. Compare results across a range of extension counts and snapshot sizes before choosing budgets.

## Current uncertainty

See the [host profiling baseline](Documentation/Profiling.md) for early measurements and the accessibility matrix. ExtensionFoundation lifecycle overhead, XPC behavior, snapshot transport, and Liquid Glass rendering costs need measurement on supported hardware and macOS 26. Do not claim performance targets until those measurements exist.

## Disable test

Record OS, hardware, commit, refresh interval and power source. Capture an empty host, a running clock and the same host after disabling the clock. Observe at least two full refresh intervals per state. Repeat after relaunch.

Pass when the disabled provider performs no refreshes, retries, timer callbacks or network requests and the host schedules none on its behalf. Record resident memory separately because macOS controls process reclamation. Attach redacted traces and counters to the issue.

# Host profiling baseline

The first run uses an Apple M4 Mac16,1 with 24 GiB RAM, macOS 26.5
(25F71), built-in display and battery power at the start. Source revision
035da7f, SwiftPM debug build with temporary phase instrumentation. An
isolated preferences domain completed Skip before the run. The controller
asserted an empty initial layout, toggled Battery at 130 and 260 seconds,
checked monitor presence in each phase and quit at 390 seconds.

## Repeat manually

Use an isolated test account and a consistent display configuration. Record
revision, hardware, OS, power source and build configuration. Launch the app
and choose Skip. Check the process path and supply its PID. Run one command
per phase. Between commands use Add Battery, then Remove Battery. Keep the
panel visible and avoid interaction during sampling. Quit, relaunch, verify
Battery remains disabled and repeat with the new PID and new filenames.

```sh
./Scripts/profile-host.sh "$PID" idle > idle1.csv
./Scripts/profile-host.sh "$PID" active > active1.csv
./Scripts/profile-host.sh "$PID" disabled > disabled1.csv
awk -f Scripts/summarize-profile.awk idle1.csv
```

The sampler records 25 observations five seconds apart. CPU seconds are the
difference between first and last cumulative process CPU readings, rounded
to hundredths. RSS is resident memory in MiB. Startup before the first
observation is excluded. Zero at this precision cannot establish zero work.
Activity in XPC processes is outside these samples.

## Accessibility and display matrix

| Check | Evidence | Still needed |
| --- | --- | --- |
| VoiceOver and keyboard | Earlier Clock, Weather and Battery sample announcements, keyboard reorder and popover dismissal passed | Repeat with production content and onboarding |
| Reduced transparency, contrast and motion | Existing host controls and appearance smoke checks | Visual comparison with each system setting |
| Built-in display | Bottom and left menu changes verified, four-edge smoke passed | Full item set at maximum size |
| External display and Spaces | No second display available | Unplug, switch Spaces and check recovery under #17 |
| Auto-hide | Earlier user verification of dwell, quick crossing and popover hold | Repeat with the full widget set |
| Welcome | Skip and relaunch passed with fresh preferences | Clean macOS account under #42 |

## Open release checks

The signed pin fixture still needs sandbox recovery under #38. The signed
Clock harness and host-only Battery and Folder previews cannot stand in for
the complete MVP. Repeat with the signed release build and all tools. Collect
Instruments energy, allocations and hangs traces plus provider process,
timer, refresh, request and retry counters across disable and relaunch.
Check at least two minute boundaries per phase. Redact personal paths,
process arguments and identifiers before sharing. No energy budget or
release pass follows from this partial baseline.

## Observations

Each row links to 25 host-only samples. Active means Battery enabled.
Disabled means Battery removed in the same process.

| Run | State | CPU seconds added | RSS range (MiB) |
| --- | --- | ---: | ---: |
| 1 | [Empty](Measurements/idle1.csv) | 0.00 | 60.1–78.4 |
| 1 | [Active](Measurements/active1.csv) | 0.01 | 71.2–71.4 |
| 1 | [Disabled](Measurements/disabled1.csv) | 0.00 | 71.5–71.7 |
| 2 | [Empty](Measurements/idle2.csv) | 0.00 | 75.5–78.4 |
| 2 | [Active](Measurements/active2.csv) | 0.01 | 76.5–76.6 |
| 2 | [Disabled](Measurements/disabled2.csv) | 0.19 | 72.9–76.8 |

The second disabled sample gained 0.19 CPU seconds during the first 31 seconds
and then stayed flat. The host had released its Battery monitor at phase entry.
These counters cannot attribute the increase. Repeat with Time Profiler and
signposts around monitor callbacks, panel updates and layout before drawing
conclusions about disabled work.

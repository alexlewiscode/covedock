# Playback and system metrics prototypes

These are standalone SwiftPM targets. The host does not link them, launch
players or schedule their sampling. Provider packaging and UI are pending.

## Music controls (#49)

The first adapter targets the running macOS Music app (com.apple.Music).
It uses [NSAppleEventDescriptor](https://developer.apple.com/documentation/foundation/nsappleeventdescriptor)
and the public Music scripting dictionary. In Script Editor, open Music's
dictionary and inspect the Music suite for player state, play and pause.
The adapter sends events to the running PID only. Each reply has a two-second
timeout. An actor serializes requests away from the dock UI.

| Observed state | Offered command |
| --- | --- |
| Playing | Pause |
| Paused or stopped | Play |
| App closed, Automation denied, timeout or unknown state | None |

Recheck state before an explicit action. Do not retry commands on a timeout.
Other players have no adapter. Avoid private media frameworks and global
media-key simulation. Before packaging, configure NSAppleEventsUsageDescription,
the hardened runtime Apple Events entitlement and sandbox
[scripting targets](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.scripting-targets)
for the Music playback group. Verify user-initiated consent, denial and
revocation with an isolated provider. Test play and pause with a local test
recording. Do not interrupt a user's existing playback.

A temporary app verified disconnected, denied, play and pause with a local
silent WAV. Music acknowledged commands before changing state. Recheck
only the state after 100, 250 and 650 ms if still unchanged. Never resend
the command. Suppress overlapping actions during reconciliation.

## System metrics (#50)

Call setVisible(true) only while enabled and visible. Hide, disable, teardown
and sleep must stop the sampler. Start a fresh baseline on reveal or wake.
One shared sample every two seconds reads both counters. No process names,
persistent history or remote telemetry are needed.

- CPU busy is the change in system-wide user, system and nice ticks divided by
  the change in all ticks, including idle, expressed as 0–100%. The first
  sample has no CPU value. Counter subtraction handles a 32-bit wrap.
- Wired memory is the wired page count multiplied by the system page size,
  divided by 1,073,741,824. Label this metric Wired GiB. It excludes other
  memory categories. Compare with [Wired Memory](https://support.apple.com/guide/activity-monitor/view-memory-usage-actmntr1004/mac),
  accounting for decimal versus binary units.
- Missing samples reset the baseline. A zero tick delta yields no percentage.

On macOS 26.5, a four-second single-worker loop raised measured CPU busy
from about 17–18% to 22–23%. Five samples were delivered and no more arrived
during three seconds hidden. A separate comparison read 220,061 and 220,040
wired pages immediately around a vm_stat reading of 220,065 pages. Samples
were sequential. These observations are illustrative, not performance budgets.

With one busy worker, Activity Monitor showed 77.72% idle (22.28% busy)
beside 24.16% sampled busy. Wired Memory showed 3.74 GB beside 3.69 GiB.
The sampling windows differ. A separate 54-sample run stopped while hidden.

For repeat checks, compare aligned intervals against Activity Monitor's
100% minus Idle and Wired Memory under idle, single-worker and memory loads.
Repeat hide and reveal, inspect cancellation and confirm no sampling while
the provider is disabled.

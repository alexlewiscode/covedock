# Local search and display layouts

## Spotlight (#53)

The optional CoveSearch target accepts a caller-approved local folder.
Keep its access lease until cancellation. Pass each edit to search and
cancel on hide, disable or scope change. Each edit clears the old results,
stops the old query and invalidates outstanding callbacks. Input is a
predicate argument. Only filenames are matched.

The prototype accepts 2–100 trimmed characters, waits 150 ms for edits,
and checks gathering at 50 ms intervals for up to two seconds. It stops
at 20 matches or when gathering completes. The cap bounds results read
and returned, not Spotlight's internal index work. Results stay in memory.
A live /System/Applications probe issued Notes, Maps and Calculator in
succession and returned Calculator.app alone. Cancellation cleared it.
Panel presentation and a signed sandbox scope check remain open.

## Display layouts (#54)

Use the ColorSync display UUID instead of enumeration order. The existing
dock.layout is the fallback. The dock.displays.v1 preference stores explicit
overrides. Disconnection does not erase an assignment. A screen without
a stable ID should use the fallback without saving an override.

Keep one DisplaySessions value for the host. Pass a complete snapshot of
connected layouts to update after topology changes. Start each added
provider once and stop it only when the last enabled layout drops it.
Visibility and subscription delivery remain separate from ownership.

Unit coverage saves and reloads two layouts, disconnects both and restores
them in reverse order. Physical reconnection, UUID collision handling,
panel placement and wiring the session changes to the runtime remain open.

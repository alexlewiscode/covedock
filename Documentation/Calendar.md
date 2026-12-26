# Calendar provider experiment

This package target is isolated from the dock executable. No calendar data
is read at startup. The future signed provider needs a purpose string
(NSCalendarsFullAccessUsageDescription), calendar sandbox access and a
user-initiated enable control. Explain that EventKit full access allows
reading and writing. The experiment only reads. Never log event titles or
include them in diagnostic traces.

The prototype searches today and the next six local calendar days. It shows
an ongoing timed event before a future appointment and uses an all-day event
as fallback. It refreshes on store, timezone and clock changes and the next
event boundary or midnight. Disable cancels the boundary task, removes
observers, releases the store and clears the displayed appointment.

Before offering this widget, verify authorization denial and revocation,
wake after a missed boundary, large calendars, signed XPC delivery and teardown
in a separate provider. Use synthetic calendars. Review the synchronous query
cost in the provider and keep it off the host UI thread. Release remains
dependent on #45.

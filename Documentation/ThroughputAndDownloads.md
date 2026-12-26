# Local throughput and recent downloads

These optional SwiftPM prototypes are independent of the dock executable.
Provider packaging, interface selection and browsing UI remain open.
Release review (#45) remains deferred.

## Throughput (#51)

Call Throughput.sample every two seconds while enabled and visible, passing
one selected interface name. The kernel route table supplies cumulative
64-bit received and sent bytes. Divide deltas by monotonic elapsed seconds
for download and upload in B/s. Never aggregate overlapping tunnels or
read packet contents. No timer is owned by this adapter.

Display a missing value as unavailable. A missing interface clears the
baseline. Switching interfaces, a decreasing counter or a gap outside
0.5–5 seconds starts a new baseline. Call reset on hide, disable, sleep,
wake and path changes, including reconnects that reuse an interface name.

Verify by switching between two active interfaces and sleeping across a
sample. Expect no first rate after each transition. Compare the next
interval with the same interface's byte deltas in netstat -ib.
The local probe alternated lo0 and en0. Physical handoff and system
sleep remain to be checked with the provider.

## Recent downloads (#52)

Pass observe(bookmark:) a read-only security-scoped bookmark created
after explicit folder selection. Ask for selection again on stale or
denied access. Never fall back to the default Downloads folder. Discard
the stored bookmark when the user forgets the folder. Call revoke on
hide or disable to clear names and cancel the directory source. The
cancellation handler closes the descriptor and balances scoped access.

The list shows ten direct regular files by modification time with a
filename tie-breaker. It excludes dotfiles, symlinks and subdirectories.
No file contents are read. A rename or deletion of the watched folder
ends observation. Large directory scans still run synchronously in this
prototype and need profiling before UI integration.

Run swift test --filter directoryEventsAndRevocation with a disposable
directory. Repeat in a sandboxed provider using a picker, replace the
folder, revoke access and verify that no further changes are delivered.

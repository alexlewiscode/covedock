# Extensions

CoveDock extensions are planned as independently installed containing apps that contribute content to the CoveDock host. Extension support is not implemented yet.

## Contract direction

Use ExtensionFoundation with a CoveDock-defined extension point. The host discovers and manages extensions; each extension runs in its own app/process context. Define the shared interface in CoveDockKit and keep it small, versioned, and independent of SwiftUI view types.

Extensions should communicate with the host through XPC. The host should receive data snapshots and render them itself. A snapshot should be bounded, identifiable, timestamped or otherwise freshness-checkable, and safe to decode. The host owns layout, interaction affordances, and visual styling. Extensions should not get arbitrary access to host state or paths.

## Lifecycle expectations

Design for extensions that are absent, disabled, launching, slow, terminated, upgraded, or returning invalid data. Isolate timeouts and failures per extension. Disabling an extension should stop its work and updates; when disabled, its ongoing work should be zero. Do not poll continuously just to detect changes without evidence that polling is needed.

Configuration belongs to the host where practical. Request only the permissions an extension needs, and make data exchange explicit. Never treat an extension's display name, identifier, or snapshot as trusted without validation.

## Prototype and validation

The first prototype should be a clock extension. Use it to validate discovery, enable/disable, update delivery, stale content, termination, and host recovery. Before stabilizing the API, verify the actual ExtensionFoundation custom point support and XPC mechanics on macOS 26. Document any platform constraints and revise the contract based on that experiment.

## Contributor checklist

- Keep the extension contract versioned and document compatibility behavior.
- Bound payload size and update rate; reject malformed data safely.
- Keep extension work off the main thread and avoid blocking host rendering.
- Verify that disabling or removing an extension stops updates and releases resources.
- Make failures local to the extension and preserve the rest of the dock.

## Clock acceptance scenario

1. Install the separate containing app. Discovery alone must not start refresh work.
2. Enable the provider in macOS and place the clock in CoveDock. Verify the host renders the supplied time.
3. Disable the provider during a refresh. Invalidate the connection and discard late replies from that session.
4. Restart CoveDock and confirm that the disabled preference survives. Remove the containing app and check that stale entries disappear.

Removing a placement only removes that view. Disabling a provider stops work for all its placements. Bundled providers remain on disk until the host is removed.

## Draft snapshot format

The package-internal JSON contract uses a version object with integer major and minor fields. Readers accept major 1 and nonnegative minor versions. Minor revisions may add optional fields. Readers ignore unknown fields and reject other major versions.

```json
{
  "version": {"major": 1, "minor": 1},
  "providerID": "dev.example.clock",
  "title": "Clock",
  "value": "12:30",
  "generatedAt": 1800000000,
  "expiresAt": 1800000060,
  "actionIDs": ["open"]
}
```

The provider bundle identifier and both display strings must contain non-whitespace text. Times are integer Unix seconds. Freshness includes the generation instant and excludes expiry. Version 1.0 may omit the action list, which defaults to empty. Action IDs are unique, nonblank, provider-scoped tokens. The host must verify identity against the connection and enforce payload limits before accepting data over XPC. This draft only implements the format and freshness rules.

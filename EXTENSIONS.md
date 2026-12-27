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

## Runtime eligibility and XPC requests

The host persists enabled provider IDs separately from placement. Missing consent defaults to off for real providers. Only legacy demo layouts infer sample selection from placement. Each discovery update supplies a complete catalog. Missing, revoked or duplicate identities are ineligible even with saved consent. Deactivation by the system leaves the saved preference intact.

The runtime checks eligibility before asking the caller for a dedicated, unresumed connection to the verified provider. The caller owns endpoint authentication and must cancel outstanding work when eligibility changes. The request owns connection invalidation. The only reply type is Data. Current provisional limits are 64 KiB before JSON decoding, 16 provider-scoped action IDs from a host allowlist and a two-second response deadline. The byte check occurs after Foundation delivers Data, so it cannot bound transport allocation.

The anonymous listener tests exercise this path locally. The signed clock prototype still uses its fixed-width wire format. Production discovery and connection lifecycle integration remain outstanding.

## Session ownership and demand

Create one ProviderSession per eligible provider and share it across placement IDs. Supply a refresh closure that requests a validated snapshot, a publication callback and an idempotent disconnect callback. Releasing one visible placement keeps the others running. Losing the last visible placement cancels the request and timer and releases the connection. Global disable is terminal. A subsequent opt-in requires a new session.

Events are the default. Call changed() for provider changes. The session observes workspace sleep and wake, releases work before sleep and reconciles visible demand once on wake. An optional interval uses one timer per provider with a one-second minimum. The next deadline starts from completion, so missed ticks do not accumulate. Changes during a request produce at most one follow-up. Late results from cancelled generations are discarded. The demo has no live providers. Disabled sessions unregister their workspace observers.

## Recovery and permissions

Call interrupted() for a lost live transport. Transport errors and timeouts allow three retries after 1, 2 and 4 seconds. Provider events cannot bypass the deadline. After exhaustion or invalid data, wait for an explicit retry. Display lastSnapshot as stale whenever unavailable is true. Disabling clears retained data. A disconnect callback must be idempotent and clear old transport handlers.

Create one IntegrationPermission per integration. Display the owner and purpose before invoking requestFromUser from an explicit user action. Reconcile system state on return from Settings and on access changes. Denial and revocation suppress repeat requests. The stop callback must disable the affected session. A later grant requires a fresh session. The model stores no credentials and performs no system requests on its own.

## Rendering and actions

ProviderSession maps a validated snapshot to host-owned WidgetContent. The host can render the title, value, freshness and action identifiers. Empty and stale presentations have no actions. Each callback checks the original session generation, visibility, snapshot and expiry again at invocation. The host supplies the session-specific dispatch closure. For signed providers, supply an ActionChannel tied to the same extension process. It accepts one in-flight action, waits up to two seconds for acknowledgement and never retries. The return value indicates submission only. The separate completion reports acknowledgement.

## Experimental standalone starter

Run `Scripts/export-starter.sh ../MyWidget` from the checkout. See the
[starter guide](Starter/README.md) for signing, preview, compatibility
checks and the current host integration limits.

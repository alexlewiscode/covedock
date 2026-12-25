# Architecture

CoveDock is a planned native macOS 26+ companion dock, built with Swift 6, SwiftUI, and AppKit. The repository is a design baseline; no application code has been implemented yet. Treat the choices below as direction to validate, not shipped behavior.

## App boundary

The containing CoveDock app owns the dock window, user preferences, extension lifecycle, and presentation. Keep the shell useful without extensions. SwiftUI should handle composition and state-driven presentation; use AppKit where macOS windowing, status-item, accessibility, or system integration needs APIs SwiftUI does not expose.

Use platform-provided Liquid Glass materials and effects where they fit the system design. Keep visual structure and controls legible when glass is unavailable or reduced by system settings.

## Extensions

The intended extension model uses ExtensionFoundation as a custom extension point. Extensions are independent containing apps, so CoveDock must not assume an extension shares its process, lifetime, or filesystem access. Define a narrow, versioned CoveDockKit contract for discovery, lifecycle, user configuration, and content exchange.

The host renders extension-provided snapshots delivered through XPC. Prefer immutable, bounded snapshot payloads over remote view hierarchies or arbitrary executable UI. Treat every extension response as untrusted input: validate versions, sizes, identifiers, and update frequency, and handle missing, stale, or malformed content without disrupting the dock.

Validate ExtensionFoundation lifecycle details and the XPC contract on macOS 26 before stabilizing the public API. The clock extension is the initial prototype for exercising discovery, snapshot updates, failure handling, and removal.

## State and failures

Keep extension state isolated by extension identity. One extension's crash, timeout, or invalid update must not block other content or the host UI. Show a clear unavailable state and allow retry or disablement. Persist only host-owned preferences and the minimum extension configuration needed to restore the user's setup.

## Open decisions

- Exact ExtensionFoundation manifest and extension-point declarations.
- CoveDockKit API and compatibility/version negotiation.
- XPC ownership, authentication, and snapshot serialization format.
- Snapshot refresh policy and clock prototype behavior.
- Minimum deployment target and fallback behavior for system presentation features.

# Standalone widget starter

Use macOS 26 with Xcode 26 and Swift 6. From a CoveDock checkout,
run `Scripts/export-starter.sh ../MyWidget` with a new destination.
The exported directory includes the license and an SDK.swift assembled
from the same snapshot decoder, encoder and XPC interface as the host.
It can live in its own repository. Export again to a new directory to
compare SDK changes before updating. This is an experimental source SDK.

## Build and preview

From the exported directory, edit the title and value in Example.swift.
Keep the cancellation checks and use the extension's supplied identifier.
Run the following commands.

```sh
./check.sh --self-test
xcodebuild -project Example.xcodeproj -target Provider -configuration Debug \
  SYMROOT="$PWD/build" OBJROOT="$PWD/intermediates"
open build/Debug/Provider.app
```

The containing app displays a local preview using the same snapshot
function as the embedded Widget.appex. The default is Focus · 25 min.
It performs no scheduled updates. Edit Example.swift and rebuild to change
the preview. Keep the app and widget in the sandbox.

## Development signing

Open Example.xcodeproj, choose both targets and set your development team.
Replace the app bundle identifier with your own reverse-DNS identifier.
Use that identifier plus .extension for Widget. Select Apple Development
for Debug on both targets. Alternatively append
`CODE_SIGN_IDENTITY="Apple Development" DEVELOPMENT_TEAM=YOUR_TEAM_ID`
to the build command after configuring identifiers. Verify with
`codesign --verify --deep --strict build/Debug/Provider.app`.
The default ad hoc build is for local compilation and preview only.

Widget binds to an isolated placeholder point on dev.covedock.example.host.
The discovery experiment uses a different clock-only XPC protocol. The
normal host has no published point yet. Do not register this sample against
the clock host. A signed reference host verified XPC delivery. Rendering in the normal CoveDock app remains pending. Keep Widget-Info.plist and the identifier in Widget.swift in sync. CI checks the embedded extension binding.

## Compatibility

Run `./check.sh` after every change. It exits nonzero for invalid replies or
a provider that ignores cancellation before work. The sample contract
accepts one read-only snapshot with a matching ID, major version 1,
nonnegative minor, at most 64 KiB and a valid time window in Unix seconds.
The encoder gives it a 60-second lifetime. No actions are offered.

The self-test also compiles a deliberately expired provider and requires a
stale rejection. The suite exercises local code. It does not certify signing,
XPC transport, in-flight cancellation or process termination. Use the host
runtime tests for transport failures and timeouts.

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

## Accessible actions and long text (#60)

Run the containing app and open [Provider.swift](Provider.swift). Its
preview marks the snapshot title as a heading. A native button changes
between “Show snapshot details” and “Hide snapshot details” and exposes
“Collapsed” or “Expanded” as its accessibility value. The action only
toggles local presentation. The sample extension remains read-only.

Use the same pattern for a host-rendered action. Give it a specific verb
and object, keep focus on the control after activation, and announce the
resulting state. Keep user-facing labels separate from action identifiers.
A provider must never supply arbitrary executable actions.

Select **Enlarge preview text** to increase the paragraph from 17 to 30
points. The paragraph takes its full wrapped height inside a scroll view.
This switch is a local stress test. Also test system text settings, long
translations, VoiceOver and keyboard-only operation in the target host.

1. With VoiceOver enabled, navigate to the heading and then the button.
2. Activate Show details and confirm the new label and expanded state.
3. Narrow the window and enlarge the text. Scroll to the final sentence.
4. Collapse the details and confirm that focus remains on the button.

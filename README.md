# CoveDock

An open-source, modular dock for macOS. Built with Swift and SwiftUI, featuring native Liquid Glass, live widgets, independent extensions and privacy-first design.

**Project status** — Early development. The native shell runs locally. There is no downloadable build yet.

CoveDock will sit alongside the macOS Dock. Choose the widgets you need, arrange them on a glass surface and turn them off when you’re done. Disabled providers should stop scheduled work, monitoring and network activity.

See the [distribution rehearsal](Documentation/Distribution.md) for signing, notarisation and clean-install checks.

## Build from source

### Develop in Xcode

Open [CoveDock.xcodeproj](CoveDock.xcodeproj/project.pbxproj) from Finder with Xcode 26. Select **My Mac** and one of the shared schemes.

| Scheme | Run with ⌘R |
| --- | --- |
| Demo | Preview sample widgets in a separate preferences suite without signing into a developer account. |
| Host | Run the menu bar app with the gallery and native extension point. |
| Clock | Run the separate CoveClock app containing the sandboxed Clock extension. |

Use ⌘U to run the test suite. Open `CoveDesign → DockStudy.swift` in the canvas for synthetic five-tile designs. These previews require no provider access. The Xcode targets share files with the Swift package. When adding a file, check its target membership in Xcode as well as SwiftPM.

For live Clock debugging, use Apple Development signing with the same local team on CoveDock, CoveClock and Clock. Create a git-ignored `LocalSigning.xcconfig` at the repository root with these two lines, replacing the placeholder with your own team. Debug builds default to ad hoc signing without this file. This is sufficient for Demo, but Clock may fail to deliver a snapshot.

```xcconfig
DEVELOPMENT_TEAM = YOUR_TEAM_ID
CODE_SIGN_IDENTITY = Apple Development
```

Run Clock first and leave the containing app installed, then run Host. Allow Clock under Manage System Extensions and enable the widget in Settings. Use Debug → Attach to Process by PID or Name and wait for Clock before requesting a refresh.

If two Clock entries appear, disable the older copy and quit old development builds. Keep only one registered copy of CoveClock, relaunch Host and refresh. The host rejects ambiguous provider identities. Run `Scripts/check-xcode.sh` to verify clean tests, schemes, resources and extension binding without a development identity.

### Build from Terminal

Use macOS 26 or later with Xcode 26 and Swift 6.2 or newer. From the repository root, run

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
./Scripts/build-app.sh --smoke-test
swift test
open .build/CoveDock.app
```

The smoke test cycles the floating panel through all four edges in a graphical login session, checks keyboard entry and dismissal, then exits. Run it with the macOS Dock visible and again with automatic hiding enabled and the Dock tucked away. The panel should stay 12 points inside the visible frame on each edge.

Opening the app places a rail at the bottom, behind ordinary windows. macOS does not give CoveDock a writable workspace inset. Overlapping windows cover the rail and receive clicks normally. Pause at the centre of its screen edge to bring it forward temporarily, or use **Focus CoveDock** from the menu bar. Click the CoveDock menu bar icon for Show or Hide, Focus, Edit Dock, Auto-hide and Settings. More… retains the full menu including Quit. A media card appears when an enabled player has supplied a track. Choose **Focus CoveDock** to move the panel with arrow keys. Escape dismisses it. Choose **Unified** for one continuous surface or **Islands** for separate groups. Both use the same widget order. Grouping, edge selection and auto-hide are saved across launches. Existing layouts default to Unified. Choose **Show CoveDock** to recover a hidden panel. It stays visible until the pointer enters and leaves it.

This development bundle uses no distribution credentials. The host starts with an empty provider catalog and performs no live discovery. The [signed extension experiment](Prototypes/Discovery/README.md) remains separate.

Pull requests and pushes to main run the development build and unit tests on macOS 26. The **Report toolchain** step prints macOS, Xcode, SDK and Swift versions. Run the graphical smoke check locally.

## Explore the project

| Guide | What it covers |
| --- | --- |
| [Roadmap](ROADMAP.md) | Milestones, issues and release goals |
| [Architecture](ARCHITECTURE.md) | Host responsibilities and process boundaries |
| [Extensions](EXTENSIONS.md) | CoveDockKit, discovery and snapshot delivery |
| [Design](DESIGN.md) | Liquid Glass, interaction and accessibility |
| [Performance](PERFORMANCE.md) | Measuring idle work and resource use |
| [Changelog](CHANGELOG.md) | Release history |

## Contribute

Read the [contribution guide](CONTRIBUTING.md) and [code of conduct](CODE_OF_CONDUCT.md). Use the [issue tracker](https://github.com/alexlewiscode/covedock/issues) for proposals and the [security policy](SECURITY.md) for private reports. Coding assistants should follow [AGENTS.md](AGENTS.md).

Licensed under the [Apache License 2.0](LICENSE).

## Display changes and auto-hide

CoveDock keeps one panel across Spaces, with full-screen auxiliary behaviour disabled. It stays on its launch display until that display disconnects, then falls back to the primary display. To check this, launch on a secondary display, switch Spaces, unplug it and confirm the same panel remains reachable on the primary display.

**Auto-hide CoveDock** is off by default. When enabled, pause for 220 ms near the centre of the selected physical edge. The trigger extends across the gap to the panel, including any space reserved by the macOS Dock. The strip spans the panel’s width or height. Moving away starts a 500 ms dismissal delay. Try a quick crossing, then a deliberate pause. Open the information popover and move away to confirm it stays visible. Close the popover and move away to hide the panel. With auto-hide off, the same event-driven pointer monitors allow temporary reveal behind overlapping windows. Moving away lowers the rail after 500 ms instead of hiding it. No keyboard monitor, screen recording or Accessibility access is needed.

## Preferences and login

Choose **Settings…** in the CoveDock menu to manage **Open CoveDock at login**. Registration is opt-in. The toggle reads the system registration status. Use **Open Login Items…** to review approval in System Settings. Test registration with a stable installed build before relying on it. Development bundles can move when rebuilt.

The host stores a versioned layout in user defaults, including ordered provider identifiers. Invalid, duplicate or unsupported data falls back to the bottom edge with auto-hide off and no widgets. The smoke test ignores saved layouts.

## Try widget interactions

After building, quit the normal host and run `open .build/CoveDock.app --args --demo-widgets`. The sample widgets use a separate preferences suite and launch no providers. Quit and reopen without the flag to return to the normal layout.

- Drag a label over another. The accent line marks the insertion side. Release over the destination to commit or outside the labels to cancel.
- Choose **Focus CoveDock** from the menu bar. Use Tab or Shift-Tab to select a label and Option with an arrow key to move it earlier or later. Plain arrow keys still change the panel edge.
- Switch between Unified and Islands and relaunch the demo to check the saved order. Disabled providers retain their saved slots.
- With auto-hide enabled, pause at the edge to reveal the panel. Reduce Motion makes hover and reveal feedback immediate after the dwell delay.

In demo mode, use the menu bar’s Add and Remove commands to change the samples. Removing all samples keeps the demo empty across relaunches. Choose Focus CoveDock, then Tab or Shift-Tab to select a widget. Return or Space opens its details. Click outside or press Escape to dismiss. With VoiceOver, use the widget’s default action to expand and its Move earlier or Move later actions to reorder.

### Appearance

Open Settings → Dock for the edge, auto-hide and Unified or Islands previews. Use Appearance to adjust widget size and spacing. Changes apply immediately. Reset Appearance restores standard widget size and 10-point spacing while keeping the layout mode, edge, auto-hide and widget list. Use the demo to preview size changes when no providers are installed.

### Extension settings preview

In demo mode, open Settings → Extensions. Hide removes a widget from the panel while retaining consent. Disable withdraws consent and preserves any existing slot. Enable restores the widget. Removing the containing app in Finder uninstalls an actual extension. Demo samples are built in and require no uninstall.

The samples illustrate three presentation states. Clock displays local time and offers a Settings action. Weather displays a stale fixture and Battery has no data.

### Adaptive layout

The dock centres its contents and scrolls along the current edge when space runs out. Use a trackpad or choose Focus CoveDock and press Tab or Shift-Tab to reveal each item. Clock shows local time and date from one snapshot. Battery displays a percentage ring and a bolt while charging. A Mac without a battery shows a text fallback.

Choose **Group App Shortcuts** in the menu bar to pack adjacent pinned apps into 2×2 tiles. A separator, spacer or another kind of widget starts a new group. Each app keeps its own name, activation and reorder position. Turn grouping off to restore individual icons. Folder shortcuts use the selected folder’s icon and the same click and details gestures.

### Clock and pinned applications

The demo clock follows local minute boundaries and updates on timezone, clock, locale and wake notifications. Hide or disable Clock to stop its timer. The separately signed Discovery prototype also aligns normal clock requests to minute boundaries. For live Clock snapshots, build the host and separate sandboxed provider with Xcode 26 and an Apple Development identity. Quit other CoveDock builds first.

```sh
DEVELOPMENT_TEAM=YOUR_TEAM_ID Scripts/build-clock.sh
open .build/Clock/CoveClock.app
open .build/Clock/CoveDock.app
```

In CoveDock Settings, choose **Manage System Extensions…**, allow Clock under CoveClock, click Done, then enable Clock. Hide or disable it to stop requests. If Clock shows Unavailable, check the system switch and use Refresh in the widget details. Remove CoveClock.app separately to uninstall. The ordinary build stays independent of signing credentials. The Clock build is for development and has no notarisation.

Choose Pin Application… in the CoveDock menu, then select an app. Click the icon or focus it and press Return to launch it. Option-click or press Space for details, including Unpin. Missing shortcuts offer Try Again. CoveDock stores a bundle identifier in the current layout. macOS resolves the installed copy each time, so moving a registered application generally preserves the pin. Applications outside Launch Services registration can appear missing. Use Try Again after reinstalling, or Unpin to remove the shortcut without deleting the app.

### Folder and Battery previews

Choose Folder… saves one read-only security-scoped bookmark in the local layout.
Open resolves it on demand and asks Finder to open the folder. Choose Again…
replaces unavailable access. Remove forgets the bookmark.

In normal mode, Add Battery reads the internal battery and subscribes to macOS
power-source changes. Remove Battery drops that subscription. The demo retains
its empty Battery fixture for accessibility testing. Both previews currently run
in the host while signed extension integration remains pending.

### First launch and layout

On a fresh layout, Skip starts empty. Add Battery and Choose Folder… are
optional. Existing layouts bypass the welcome screen. From the menu bar,
choose Layout → Before item → Separator or Spacer. None removes the decoration.
Decorations follow their item when reordered and never register as providers.


### Editing the dock

Choose **Edit Dock…** from the menu bar to search for app and folder shortcuts or show a widget. The picker stays beside the dock as you add tiles. **Browse Extension Gallery…** opens the offline catalogue. Clock still requires system approval.

In demo mode, add Weather and Now Playing to preview the new cards. Try Large or Extra Large on a horizontal edge to see the three-day forecast. Demo cards only use samples. They never contact a weather service or control Music.

In the regular host, enabling Weather fetches daily highs for London from Open-Meteo without requesting location. Cached results can appear when offline. Open the card for attribution and manual refresh. Now Playing reads an already running Music app after Automation approval. Open the card for the supported Play or Pause command and Refresh. Track, progress and artwork update on inspection or control, without a polling timer. Disable either widget in Settings to end its session.

While **Edit Dock…** is open, use the minus badge to remove a tile from the layout. **Undo Remove from Dock** in the menu restores the last removed tile to its former position. Removing a placement keeps the widget installed and its configuration available. Disabling a widget in Settings stops it and preserves its slot. Uninstalling the provider app is a separate macOS action.

Open **Settings…** for a searchable sidebar with General, Appearance, Dock and Extensions. Select a widget to manage its behaviour or visibility. Clock’s Settings action opens its own page.

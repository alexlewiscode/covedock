# CoveDock

An open-source, modular dock for macOS. Built with Swift and SwiftUI, featuring native Liquid Glass, live widgets, independent extensions and privacy-first design.

**Project status** — Early development. The native shell runs locally. There is no downloadable build yet.

CoveDock will sit alongside the macOS Dock. Choose the widgets you need, arrange them on a glass surface and turn them off when you’re done. Disabled providers should stop scheduled work, monitoring and network activity.

## Build from source

Use macOS 26 or later with Xcode 26 and Swift 6.2 or newer. From the repository root, run

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
./Scripts/build-app.sh --smoke-test
swift test
open .build/CoveDock.app
```

The smoke test cycles the floating panel through all four edges in a graphical login session, checks keyboard entry and dismissal, then exits. Run it with the macOS Dock visible and again with automatic hiding enabled and the Dock tucked away. The panel should stay 12 points inside the visible frame on each edge.

Opening the app shows a floating panel at the bottom. Use the CoveDock menu bar icon to show, hide, change edge or quit. Choose **Focus CoveDock** to move the panel with arrow keys. Escape dismisses it. Edge selection lasts for the current session.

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

CoveDock keeps one panel across Spaces, including full-screen Spaces where macOS allows auxiliary windows. It stays on its launch display until that display disconnects, then falls back to the primary display. To check this, launch on a secondary display, switch Spaces, unplug it and confirm the same panel remains reachable on the primary display.

**Auto-hide CoveDock** is off by default and lasts for the session. When enabled, pause for 220 ms in the central six-point strip along the selected edge of the usable desktop. The strip spans the panel’s width or height. Moving away starts a 500 ms dismissal delay. Try a quick crossing, then a deliberate pause. Open the information popover and move away to confirm it stays visible. Close the popover and move away to hide the panel. Disabling auto-hide removes both mouse movement monitors.

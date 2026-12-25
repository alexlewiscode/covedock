# CoveDock

An open-source, modular dock for macOS. Built with Swift and SwiftUI, featuring native Liquid Glass, live widgets, independent extensions and privacy-first design.

**Project status** — Planning and technical validation. There is no downloadable build yet.

CoveDock will sit alongside the macOS Dock. Choose the widgets you need, arrange them on a glass surface and turn them off when you’re done. Disabled providers should stop scheduled work, monitoring and network activity.

## First milestone for developers

The [clock experiment](https://github.com/alexlewiscode/covedock/issues/6) will test whether a separate containing app can supply a widget through a custom Apple extension point. The host will render its timestamp. The [disable test](https://github.com/alexlewiscode/covedock/issues/10) will measure what happens when the user turns it off.

The proposed baseline is macOS 26+, Swift 6, SwiftUI and AppKit. The first public release aims to include a clock, app launcher, folder shortcuts, battery indicator and spacers.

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

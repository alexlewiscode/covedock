# Guidance for coding agents

## Project direction

CoveDock is planned as a native companion dock for macOS 26 and later, built with Swift 6, SwiftUI, and AppKit, with a Liquid Glass presentation. The root package contains the early app shell. Treat these as product constraints, not evidence that a specific architecture or API has already been selected.

## Engineering principles

- Keep the experience native, accessible, and respectful of macOS conventions.
- Widgets are intended to be independent ExtensionFoundation extensions communicating through XPC. Preserve process and failure isolation between widgets.
- A disabled widget must perform zero work: no polling, timers, network activity, or background refresh until enabled.
- Keep permissions, data collection, persistence, and background activity minimal and explicit.
- Prefer small, reviewable changes. Explain user-visible behavior and tradeoffs in the change description.
- Do not claim builds or tests pass unless you actually ran them. Follow repository documentation as build and verification workflows are added.
- Do not invent product behavior, deployment targets, contacts, or infrastructure that is not present in the repository.

## Workflow

- Check the roadmap and linked prerequisites before taking an issue. Link the issue in the pull request and record verification evidence.
- Update the affected guides when behavior or architecture changes. Keep status in GitHub and durable decisions in the repository.
- When delegation is authorised, use `gpt-6-luna` for subagents. If unavailable, continue locally.

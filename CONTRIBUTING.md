# Contributing to CoveDock

Thanks for your interest. CoveDock is planned as a native Swift 6 companion dock for macOS 26 and later, using SwiftUI and AppKit. See the [local build instructions](README.md#build-from-source) to run the shell.

## Before opening a change

- Check existing issues and pull requests for related work.
- For a substantial feature or architecture change, open an issue first so the direction can be discussed.
- Keep changes focused and explain the user need they address.

## Development expectations

- Target macOS 26+ and use Swift 6 language features.
- Prefer native SwiftUI and AppKit APIs and follow the platform's accessibility and interaction conventions.
- Widgets are intended to run independently through ExtensionFoundation and XPC. Keep failures isolated; disabled widgets should do no work.
- Do not add a dependency, permission, background task, or data collection without explaining why it is needed.
- Include clear steps to reproduce or verify behavior. Run the documented build and tests and report what you verified.

## Pull requests

Describe the change, its motivation, and any visible behavior or architecture impact. Link the related issue when applicable. Call out platform limitations and include screenshots or recordings for UI changes when helpful. Keep the PR ready for review and respond to feedback in the discussion.

By contributing, you agree that your contribution is provided under the repository's [Apache License 2.0](LICENSE).

For a community widget listing, follow the [gallery review guide](Gallery/README.md).

## Pull request checks

Run these commands from the repository root with Python 3 available.

```sh
python3 -m venv .build/links
.build/links/bin/python -m pip install --require-hashes --only-binary=:all: -r Scripts/links-requirements.txt
.build/links/bin/python Scripts/check-links.py
```

The links job uses a Markdown parser to distinguish links and images from code examples.
Stage new files first so their names appear in the Git index. The check compares paths
case-sensitively and skips external URLs, heading fragments and raw HTML.

The native job reports macOS, Xcode, SDK and Swift versions. It checks the gallery,
builds the unsigned app, runs `swift test` and verifies the exported starter.
A failed test fails the job. See the failed step in GitHub Actions for diagnostics.

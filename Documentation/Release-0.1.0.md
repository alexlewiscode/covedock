# CoveDock v0.1.0 release candidate notes

**Draft only. No public binary is approved.** Require the full performance
review (#43), distribution verification (#44) and a clean installation before
tagging or publishing. Record the reviewed commit, OS and hardware matrix,
notarisation results, archive names and SHA-256 digests in the review.

## Preview for testers

CoveDock is a companion panel for macOS 26 or later. It supports four edges,
auto-hide, keyboard reordering, layout separators, app pins, a chosen folder
and an optional battery display. Choose Skip to start empty. The macOS Dock
remains available. Calendar is outside this release.

Known limitations include the separate signed Clock prototype, host-only
Battery and Folder previews, sandboxed pin recovery and incomplete external
display verification. Resolve release blockers and update these notes against
the final build before publication.

## Installation rehearsal

1. Download the approved archives and SHA256SUMS from the reviewed release.
   Compare the hashes to the approved release record. In their directory run
   `shasum -a 256 -c SHA256SUMS`. Stop on any mismatch.
2. Expand with Archive Utility. Move CoveDock to Applications, open it and
   choose Skip. Check the empty panel after relaunch. Stop on any unexpected
   Gatekeeper warning.
3. Install the optional provider separately. Enable it in the extension
   browser, show Clock and verify the time. Disable it and confirm updates stop.
4. Remove Battery and Folder from CoveDock, unpin test apps and turn off
   launch at login. Quit CoveDock and the provider. Move both apps to the Bin.
   Verify no login launch or active provider after signing back in. Removing
   a shortcut must leave its target untouched. Preferences may remain.

## Maintainer verification

After stapling and repackaging, run `Scripts/release-checksums.sh` with the
two final ZIP paths. Keep SHA256SUMS alongside those archives. This checks
file integrity only. Sign-off requires actual install, disable, uninstall
and clean discovery evidence. Never publish development builds.

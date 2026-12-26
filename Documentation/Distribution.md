# Distribution rehearsal

Use a disposable build directory. Never commit signing identities, notarisation
credentials, provisioning profiles, keychain exports or raw service logs.
The SwiftPM shell and the Discovery prototype are separate development products.
Neither is a release archive.

## Prepare two independent apps

1. Build Release archives with Xcode and export for Developer ID distribution.
   Sign nested frameworks first, then Clock.appex, then its containing Provider.app.
   Independently sign the host after its embedded code. Use the same team,
   hardened runtime, secure timestamps and target-specific sandbox entitlements.
   Remove debugger access. Review the generated extension point and binding
   against the actual host identifier. Avoid recursive signing.
2. Run strict signature checks on each component. For the Discovery prototype
   also run Prototypes/Discovery/verify.sh with its products directory.
   Compare entitlements to the reviewed target configuration. Verify the host
   can only open user-selected folders with read-only scope.
3. For an approved submission, use a local keychain profile configured with
   notarytool. Set APP to one exported app, ZIP to a new temporary archive path,
   FINAL to a different unused output path and PROFILE to the profile name.
   Repeat separately for each app. The submit command uploads the archive to Apple.

```sh
ditto -c -k --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait
```

Continue only for an Accepted result. For a rejection, review the submission
log locally and rebuild. Staple each original app before repackaging.

```sh
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
ditto -c -k --keepParent "$APP" "$FINAL"
shasum -a 256 "$FINAL"
```

## Verify the delivered artifacts

Download both final archives through a quarantine-preserving browser on a
clean Mac. Check published hashes, extract with Archive Utility and run this
from the repository with HOST and PROVIDER pointing to the extracted apps.

```sh
./Scripts/check-distribution.sh "$HOST" "$PROVIDER" "$PROVIDER/Contents/Extensions/Clock.appex"
```

Launch the host alone, skip setup and verify an empty dock. Install and launch
the provider separately. Confirm discovery in the system browser, enable Clock,
verify one current snapshot and disable it. Check removal and reinstallation
without restarting the host. Repeat offline to exercise the stapled tickets.
Record OS build, archive hashes, assessment results and provider counts.
Never disable Gatekeeper or remove quarantine to obtain a pass.

## Initial rehearsal

On macOS 26.5 (25F71), the Discovery Debug build passed strict signature,
sandbox and binding checks. Gatekeeper rejected both Apple Development apps.
The local signing inventory lacked Developer ID Application. No submission,
stapling, clean-install assessment or distribution discovery pass is claimed.

See Apple's [notarisation guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
and [custom workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).

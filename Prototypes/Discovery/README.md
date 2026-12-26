# External clock discovery · [#6](https://github.com/alexlewiscode/covedock/issues/6)

Can a standalone macOS app supply a clock extension to a separate host? The host observes enabled providers. Turning on **Show clock** starts the external provider and displays its XPC replies in a nonactivating glass panel.

## Build on macOS 26

Use Xcode 26 with an Apple Development identity. From this directory, set TEAM_ID to your local development team ID. Keep signing overrides out of source control.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
out="$(mktemp -d)"
xcodebuild -project Discovery.xcodeproj -alltargets -configuration Debug \
  SYMROOT="$out/products" OBJROOT="$out/objects" \
  DEVELOPMENT_TEAM="${TEAM_ID:?Set TEAM_ID}" CODE_SIGN_IDENTITY="Apple Development"
apps="$out/products/Debug"
./verify.sh "$apps"
```

| Product | Bundle identifier | Role |
| --- | --- | --- |
| Host.app | dev.covedock.prototype.host | Declares the external widget point and presents the system extension browser |
| Provider.app | dev.covedock.prototype.clock | Contains Clock.appex in Contents/Extensions |
| Clock.appex | dev.covedock.prototype.clock.extension | Binds to dev.covedock.prototype.host.widget |

All three Debug products use the app sandbox and allow debugger attachment. No app group or network entitlement is needed. Xcode generates the host declaration and binding with EX_ENABLE_EXTENSION_POINT_GENERATION. The verifier checks signatures, sandboxing, the binding and the host scope.

## Repeat on a clean test account

1. Open `"$apps/Host.app"` with Finder. Confirm the list shows no enabled providers.
2. Open `"$apps/Provider.app"`. Check registration with `pluginkit -m -A -D -i dev.covedock.prototype.clock.extension`. Wait for the monitor to update. Record the enabled list separately from the browser's list of available providers.
3. In **Manage extensions…**, enable Clock. Expect exactly one entry for dev.covedock.prototype.clock.extension.
4. Disable Clock and wait for the monitor to update. Expect **No enabled providers**. Quit both apps. Keep only one copy of each build during testing to avoid duplicate registrations.

For a one-shot check with both apps quit, run the following. Neither command changes the user's enablement choice.

```sh
open -g -W "$apps/Provider.app" --args --probe
open -g -W --stdout "$out/result" "$apps/Host.app" --args --probe
cat "$out/result"
```

## Live experiment · #8, #9 and #10

Enable Clock in **Manage extensions…** and choose **Done**, then turn on **Show clock**. The host requests a timestamp at startup, at local minute boundaries and when the system timezone changes. **Test +1 hour** changes one reply. **Invalid sample** sends a negative timestamp. **Interrupt** invalidates the process handle. The host retains the last valid time with a stale indicator and reports unavailable. Turn Show clock off and on to reconnect.

The wire format consists of a Double Unix timestamp and an Int32 provider PID. The host rejects non-finite times, dates outside 1970–2099 and replies claiming the host PID. The PID is diagnostic data, not proof of identity. This prototype has no production trust policy. It accepts no commands beyond the three clock samples.

### Reproduce the lifecycle check

Quit the host first and keep the system provider enabled. The exercise changes **Show clock** and leaves it off. Run these commands in the same shell as the build.

```sh
open -n -g -W --stdout "$out/run" "$apps/Host.app" --args --exercise
cat "$out/run"
open -n -g -W --stdout "$out/restart" "$apps/Host.app" --args --restart-check
cat "$out/restart"
xcrun xctrace record --template 'Time Profiler' --time-limit 18s \
  --output "$out/Clock.trace" --target-stdout "$out/counts.txt" \
  --launch -- "$apps/Host.app/Contents/MacOS/Host" --exercise
```

Compare the two arrays of launch attempts, requests and reply callbacks. The exercise uses a two-second interval, then observes five seconds after disabling. Restart must print `enabled=false launches=0`. Restore the system switch to its previous value after testing. Keep raw profiles local.

### Evidence on macOS 26.5, Xcode 26.6

- The development account showed zero, one and zero identities as Clock went from off to on to off. A clean user account remains to be tested.
- In the 8.75-second Time Profiler run, host PID 33023 received 22:35 then 23:35 from PID 33026, rejected the invalid timestamp and reached unavailable after interruption. The process exited successfully.
- Counters stayed at [2, 5, 5] throughout the disabled window. A separate restart reported zero launches. These counters measure host work. They do not measure residual provider memory or guarantee immediate process exit.
- Xcode 26.6 emitted an empty binding when ClockWire.swift preceded Clock.swift in the extension source phase. Keep Clock.swift first and run verify.sh after changes.

## Provider removal

Use a disposable build. Quit other copies. Enable Clock under **Manage extensions…**, choose **Done** and leave **Show clock** off.

1. Run `"$apps/Host.app/Contents/MacOS/Host" --removal-check`. After the first snapshot the host sends a request with an eight-second delayed reply.
2. At `REFRESH_PENDING`, remove the test containing app. For the recorded test we unregistered only its Clock.appex and Provider.app, then moved the bundle aside. Confirm removal independently with PlugInKit and a new host using `--probe`.
3. Wait for `REINSTALL_READY`. The three-second deadline must release the transport. At ten seconds the accepted reply count must still be one. Record cached identities separately.
4. Restore and open Provider.app within 15 seconds of REINSTALL_READY. Leave the host running. The check requires a single matching registration with a different UUID and a second visible live reply in the original host. A fresh host with `--reinstall-check` is an optional control.
5. In interactive use, select **Show clock** after removal clears the preference. If the switch stayed on and the clock is unavailable, choose **Reconnect clock**. Return both switches to their original states after testing.

The monitor still drives ongoing discovery. Each activation takes one independent snapshot via `AppExtensionIdentity.matching` because even a new monitor returned the previous registration in testing. This call produces a macOS 26 deprecation warning. The [lifecycle decision](../../Documentation/Decisions/001-extension-lifecycle.md) tracks the release risk.

After closing Manage extensions, the prototype listens for independent identity updates. On the signed test build a retained Monitor could show Clock after revocation. Verify that enabling Clock alone leaves Show clock off, then start it and revoke Clock. Expect No enabled providers and a disabled Show clock in the same window. This uses the deprecated matching API already used for replacement detection. Treat it as prototype evidence pending a supported replacement.

### Removing deprecated discovery calls

Apple recommends [AppExtensionPoint.Monitor](https://developer.apple.com/documentation/extensionfoundation/appextensionpoint/monitor) on macOS 26. The package runtime consumes a catalog and has no dependency on the deprecated matching API. Keep the compatibility code confined to this prototype.

A signed diagnostic variant returned ExtensionKit error 16 during remove/add of the extension point after the browser closed. The original host could retain a revoked identity. A fresh process saw the correct state. This does not establish a missing entitlement. Reproduce in a minimal signed host that observes monitor.state, log the operation that fails, and compare the generated extension point declaration with the signed host identifier. Report reproducible failures to Apple with OS and SDK versions through Feedback Assistant.

Before removing both matching calls, verify enable, revoke while connected, uninstall and reinstall without a host restart on the minimum and latest supported macOS. Require zero, one, then zero eligible providers and a fresh identity on replacement. Fail closed if eligibility is uncertain. Avoid private entitlements and periodic polling.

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
3. In the host's system browser, enable Clock. Expect exactly one entry for dev.covedock.prototype.clock.extension.
4. Disable Clock and wait for the monitor to update. Expect **No enabled providers**. Quit both apps. Keep only one copy of each build during testing to avoid duplicate registrations.

For a one-shot check with both apps quit, run the following. Neither command changes the user's enablement choice.

```sh
open -g -W "$apps/Provider.app" --args --probe
open -g -W --stdout "$out/result" "$apps/Host.app" --args --probe
cat "$out/result"
```

## Live experiment · #8, #9 and #10

Enable Clock in the system browser, then turn on **Show clock**. The host requests one timestamp every 60 seconds. **Test +1 hour** changes one reply. **Invalid sample** sends a negative timestamp. **Interrupt** invalidates the process handle. The host retains the last valid time with a stale indicator and reports unavailable. Turn Show clock off and on to reconnect.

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

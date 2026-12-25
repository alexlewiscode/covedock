# External clock discovery · [#6](https://github.com/alexlewiscode/covedock/issues/6)

Can a standalone macOS app supply a clock extension to a separate host? This experiment enumerates enabled providers without creating an AppExtensionProcess. The clock rejects incoming XPC connections until [#8](https://github.com/alexlewiscode/covedock/issues/8).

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
2. Open `"$apps/Provider.app"`. Check registration with `pluginkit -m -A -D -i dev.covedock.prototype.clock.extension`. Refresh the host. Record the enabled list separately from the browser's list of available providers.
3. In the host's system browser, enable Clock and choose **Refresh discovery**. Expect exactly one entry for dev.covedock.prototype.clock.extension.
4. Disable Clock and refresh. Expect **No enabled providers**. Quit both apps. Keep only one copy of each build during testing to avoid duplicate registrations.

For a one-shot check with both apps quit, run the following. Neither command changes the user's enablement choice.

```sh
open -g -W "$apps/Provider.app" --args --probe
open -g -W --stdout "$out/result" "$apps/Host.app" --args --probe
cat "$out/result"
```

## Evidence

On macOS 26.5 (25F71), Apple silicon, Xcode 26.6 (17F113), the three development signatures and generated metadata passed verification. The host reported **No enabled providers** before and after the provider's first launch. PlugInKit listed the clock after launch. This confirms registration on the development account. The clean-account enable and disable round trip remains unverified.

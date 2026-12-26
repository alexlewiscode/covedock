#!/bin/bash
# Local checks only. Never sign, submit, install, or change Gatekeeper settings.
set -euo pipefail
host=${1:?Pass host.app provider.app clock.appex}
provider=${2:?Pass provider.app}
clock=${3:?Pass provider.app/Contents/Extensions/Clock.appex}
[[ $clock == "$provider"/Contents/Extensions/*.appex && ! -L $clock ]] || exit 2
team=
for bundle in "$clock" "$provider" "$host"; do
    codesign --verify --strict --verbose "$bundle"
    details=$(codesign --display --verbose=4 "$bundle" 2>&1)
    grep -q '^Authority=Developer ID Application:' <<<"$details" || {
        echo "Missing Developer ID Application signature on $bundle" >&2
        exit 1
    }
    grep -q 'flags=.*runtime' <<<"$details"
    grep -q '^Timestamp=' <<<"$details"
    current=$(sed -n 's/^TeamIdentifier=//p' <<<"$details")
    [[ -n $current && $current != 'not set' && ${team:-$current} == "$current" ]]
    team=$current
    entitlements=$(codesign --display --entitlements - --xml "$bundle" 2>/dev/null)
    plutil -extract 'com\.apple\.security\.app-sandbox' raw - <<<"$entitlements" | grep -qx true
    if plutil -extract 'com\.apple\.security\.get-task-allow' raw - <<<"$entitlements" 2>/dev/null | grep -qx true; then
        echo "Debugger entitlement present on $bundle" >&2
        exit 1
    fi
done
for bundle in "$host" "$provider"; do
    xcrun stapler validate "$bundle"
    spctl --assess --type execute --verbose=2 "$bundle"
done

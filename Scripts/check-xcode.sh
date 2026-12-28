#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
project=CoveDock.xcodeproj
derived=$(mktemp -d "${TMPDIR:-/tmp}/CoveDockChecks.XXXXXX")
products="$derived/Build/Products/Debug"
cleanup() {
    # Xcode registers products even when a check never opens them.
    local register=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    for app in "$products/CoveClock.app" "$products/CoveDock.app"; do
        if [[ -d "$app" ]]; then
            "$register" -u "$app" || echo "Could not unregister $app" >&2
        fi
    done
    rm -rf "$derived"
}
trap cleanup EXIT
xcodebuild -project "$project" -list
build() {
    xcodebuild -project "$project" -scheme "$1" -configuration Debug \
        -destination 'platform=macOS' -derivedDataPath "$derived" CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= "${@:2}"
}
build Host clean test
build Demo build
build Clock build
host="$products/CoveDock.app/Contents"
widget="$products/CoveClock.app/Contents/Extensions/Clock.appex"
cmp Gallery/listings.json "$host/Resources/listings.json"
plutil -extract 'dev\.covedock\.host\.widget.EXExtensionPointName' raw "$host/Extensions/CoveDock.appexpt" | grep -Fx widget
plutil -extract EXAppExtensionAttributes.EXExtensionPointIdentifier raw "$widget/Contents/Info.plist" | grep -Fx dev.covedock.host.widget
plutil -extract CFBundleIdentifier raw "$widget/Contents/Info.plist" | grep -Fx dev.covedock.clock.extension

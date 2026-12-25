#!/bin/bash
set -euo pipefail
cd "${1:?Pass the directory containing Host.app and Provider.app}"
clock=Provider.app/Contents/Extensions/Clock.appex
for bundle in Host.app Provider.app "$clock"; do
    codesign --verify --strict --verbose "$bundle"
    codesign -d --entitlements - --xml "$bundle" 2>/dev/null |
        plutil -extract 'com\.apple\.security\.app-sandbox' raw - | grep -qx true
done
point=$(/usr/libexec/PlistBuddy -c 'Print :EXAppExtensionAttributes:EXExtensionPointIdentifier' "$clock/Contents/Info.plist")
test "$point" = dev.covedock.prototype.host.widget
test "$(/usr/libexec/PlistBuddy -c "Print :$point:_EXScopeRestriction" Host.app/Contents/Extensions/Host.appexpt)" = none
echo "Verified external binding: $point"

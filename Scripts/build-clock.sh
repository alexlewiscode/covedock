#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out=.build/Clock
mkdir -p "$out"
d=$(mktemp -d "$PWD/.build/Clock/build.XXXXXX")
trap 'rm -rf "$d"' EXIT
Scripts/build-app.sh
ditto .build/CoveDock.app "$d/CoveDock.app"
echo '["ExtensionPointDefining"]' > "$d/protocols.json"
swiftc -parse-as-library -target "$(uname -m)-apple-macos26.0" -emit-object -o "$d/point.o" -emit-const-values -Xfrontend -const-gather-protocols-file -Xfrontend "$d/protocols.json" Sources/CoveDock/WidgetPoint.swift
xcrun exutil extract-extension-points --module-name CoveDock --sdk-root "$(xcrun --show-sdk-path)" --xcode-version "$(xcodebuild -version | tail -1 | awk '{print $NF}')" --platform-family macOS --deployment-target 26.0 --bundle-identifier dev.covedock.host --output "$d/CoveDock.appexpt" "$d/point.swiftconstvalues"
plutil -extract 'dev\.covedock\.host\.widget.EXExtensionPointName' raw "$d/CoveDock.appexpt" | grep -Fx widget
host="$d/CoveDock.app/Contents"
mkdir -p "$host/Extensions"
cp "$d/CoveDock.appexpt" "$host/Extensions/"
plutil -insert CoveClockEnabled -bool YES "$host/Info.plist"

# Reuse the standalone provider's XPC transport and sandboxed Xcode targets.
Scripts/export-starter.sh "$d/provider"
cp Providers/Clock/*.swift "$d/provider/"
cat Sources/CoveCore/MinuteClock.swift >> "$d/provider/SDK.swift"
sed -i '' 's/dev.covedock.example.host/dev.covedock.host/g' "$d/provider/"{Widget.swift,Widget-Info.plist}
sed -i '' 's/dev.covedock.example/dev.covedock.clock/g;s/PRODUCT_NAME = Widget/PRODUCT_NAME = Clock/g;s/Widget.appex/Clock.appex/g;s/PRODUCT_NAME = Provider/PRODUCT_NAME = CoveClock/g;s/Provider.app/CoveClock.app/g' "$d/provider/Example.xcodeproj/project.pbxproj"
sign=("CODE_SIGN_IDENTITY=-")
if [[ -n ${DEVELOPMENT_TEAM:-} ]]; then
    sign=("DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM" "CODE_SIGN_IDENTITY=Apple Development")
fi
xcodebuild -project "$d/provider/Example.xcodeproj" -target Provider -configuration Debug \
    SYMROOT="$d/products" OBJROOT="$d/objects" "${sign[@]}"
if [[ -n ${DEVELOPMENT_TEAM:-} ]]; then
    codesign --force --sign "Apple Development" "$d/CoveDock.app"
fi
widget="$d/products/Debug/CoveClock.app/Contents/Extensions/Clock.appex"
plutil -extract EXAppExtensionAttributes.EXExtensionPointIdentifier raw "$widget/Contents/Info.plist" | grep -Fx dev.covedock.host.widget
plutil -extract CFBundleIdentifier raw "$widget/Contents/Info.plist" | grep -Fx dev.covedock.clock.extension
mkdir -p "$d/output"
mv "$d/CoveDock.app" "$d/products/Debug/CoveClock.app" "$d/output/"
for product in CoveDock.app CoveClock.app; do
    if [[ -e "$out/$product" ]]; then mv "$out/$product" "$d/old-$product"; fi
    mv "$d/output/$product" "$out/"
done
echo "Built $out/CoveDock.app and $out/CoveClock.app"

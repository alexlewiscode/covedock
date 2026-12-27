#!/bin/bash
set -euo pipefail
out=${1:?Supply a new destination directory}
root=$(cd "$(dirname "$0")/.." && pwd)
mkdir "$out"
mkdir "$out/Example.xcodeproj"
cp "$root"/Starter/*.swift "$root"/Starter/Widget-Info.plist "$root"/Starter/README.md "$root"/Starter/check.sh "$root"/LICENSE "$out/"
cp "$root"/Starter/Example.xcodeproj/project.pbxproj "$out/Example.xcodeproj/"
cat "$root"/Sources/CoveDockKit/{Snapshot,SnapshotWire}.swift > "$out/SDK.swift"

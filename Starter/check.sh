#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sources=(SDK.swift)
if [[ ! -f SDK.swift ]]; then
    sources=(../Sources/CoveDockKit/{Snapshot,SnapshotWire}.swift)
fi
run() {
    xcrun swiftc -swift-version 6 -package-name Starter "${sources[@]}" "$1" Compatibility.swift -o "$work/check"
    "$work/check"
}
run Example.swift
if [[ ${1:-} == --self-test ]]; then
    cat > "$work/Bad.swift" <<'SWIFT'
import Foundation
enum Example {
    static func snapshot(id: String, now: Int64) async throws -> Data {
        try Snapshot.encode(id: id, title: "Expired", value: "Fixture", now: now - 60)
    }
}
SWIFT
    if run "$work/Bad.swift" > "$work/result"; then
        echo "Invalid provider passed"
        exit 1
    fi
    grep -Fx 'FAIL stale' "$work/result" >/dev/null
    echo "PASS invalid provider rejected"
fi

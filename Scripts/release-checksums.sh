#!/bin/bash
set -euo pipefail
[[ $# == 2 ]] || { echo "Pass host.zip and provider.zip in one directory" >&2; exit 2; }
dir=$(cd "$(dirname "$1")" && pwd -P)
[[ $dir == "$(cd "$(dirname "$2")" && pwd -P)" ]] || exit 2
cd "$dir"
host=${1##*/}
provider=${2##*/}
[[ $host != "$provider" ]] || exit 2
for archive in "$host" "$provider"; do
    [[ $archive =~ ^[A-Za-z0-9][A-Za-z0-9._-]*\.zip$ && -f $archive && ! -L $archive ]] || exit 2
    unzip -tq "$archive" >/dev/null
done
set -C
shasum -a 256 "$host" "$provider" > SHA256SUMS
shasum -a 256 -c SHA256SUMS

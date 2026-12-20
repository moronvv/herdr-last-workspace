#!/bin/sh
set -eu

case "$(uname -s)" in
    Darwin) os=macos ;;
    Linux) os=linux ;;
    *) echo "Unsupported operating system" >&2; exit 1 ;;
esac

case "$(uname -m)" in
    arm64|aarch64) arch=aarch64 ;;
    x86_64|amd64) arch=x86_64 ;;
    *)
        echo "No prebuilt binary for $(uname -m); building from source with Cargo." >&2
        exec cargo build --release --locked --target-dir target
        ;;
esac

version=$(awk -F '"' '/^version = "/ {print $2; exit}' herdr-plugin.toml)
if [ -z "$version" ]; then
    echo "Missing version in herdr-plugin.toml" >&2
    exit 1
fi

base="https://github.com/moronvv/herdr-last-workspace/releases/download/v$version"
asset="last-workspace-$os-$arch"
mkdir -p target/release
tmp=$(mktemp -d target/release/.install.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT

download() {
    curl --proto '=https' -fsSL --retry 3 "$base/$1" -o "$tmp/$1"
}

download SHA256SUMS
download "$asset"

expected=$(awk -v asset="$asset" '$2 == asset {print $1}' "$tmp/SHA256SUMS")
if command -v sha256sum >/dev/null 2>&1; then
    actual=$(sha256sum "$tmp/$asset")
else
    actual=$(shasum -a 256 "$tmp/$asset")
fi
if [ "$expected" != "${actual%% *}" ]; then
    echo "Missing or invalid SHA-256 checksum for $asset (v$version)" >&2
    exit 1
fi

chmod 755 "$tmp/$asset"
mv -f "$tmp/$asset" target/release/last-workspace

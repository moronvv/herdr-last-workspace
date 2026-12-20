#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
cd "$sandbox"
mkdir bin
export PATH="$sandbox/bin:$PATH"
echo 'version = "1.2.3"' > herdr-plugin.toml

# Keep the installer offline and fail if it requests a different release.
cat > bin/curl <<'EOF'
#!/bin/sh
set -eu
while [ "$1" != "-o" ]; do url=$1; shift; done
base=https://github.com/moronvv/herdr-last-workspace/releases/download/v1.2.3
case "$url" in
    "$base/SHA256SUMS"|"$base/$ASSET") cp "${url##*/}" "$2" ;;
    *) echo "Unexpected URL: $url" >&2; exit 1 ;;
esac
EOF
cat > bin/uname <<'EOF'
#!/bin/sh
case "$1" in
    -s) echo "$OS" ;;
    -m) echo "$ARCH" ;;
esac
EOF
cat > bin/cargo <<'EOF'
#!/bin/sh
echo "$*" > cargo.args
EOF
chmod +x bin/*

install_plugin() {
    sh "$root/scripts/install.sh"
}

binary=target/release/last-workspace
for platform in 'Darwin arm64 macos-aarch64' 'Darwin x86_64 macos-x86_64' \
                'Linux aarch64 linux-aarch64' 'Linux x86_64 linux-x86_64'; do
    read -r OS ARCH suffix <<< "$platform"
    export OS ARCH ASSET="last-workspace-$suffix"
    echo "$ASSET" > "$ASSET"
    shasum -a 256 "$ASSET" >> SHA256SUMS
    install_plugin
    test -x "$binary"
    cmp "$ASSET" "$binary"
done

cp "$binary" original
echo corrupt > "$ASSET"
if install_plugin; then echo "Accepted corrupt asset" >&2; exit 1; fi
rm SHA256SUMS
if install_plugin; then echo "Accepted missing release" >&2; exit 1; fi
cmp original "$binary"
test ! -e cargo.args

ARCH=riscv64 install_plugin
grep -Fxq 'build --release --locked --target-dir target' cargo.args
echo "Installer tests passed"

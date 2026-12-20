# Last Workspace for Herdr

Jump back to the last workspace you used in [Herdr](https://herdr.dev/).
Press the same shortcut again to return, like `switch-client -l` in tmux.

## Install

On macOS or Linux, you'll need Herdr 0.7.5 or newer and Git.

```sh
herdr plugin install moronvv/herdr-last-workspace
```

On Apple Silicon, Intel Macs, and x86_64 or ARM64 Linux systems, the installer
uses `curl` to download a prebuilt binary from [GitHub Releases](https://github.com/moronvv/herdr-last-workspace/releases).
It verifies the SHA-256 checksum with `sha256sum` or `shasum` before installing.
No Rust toolchain is required.

On other architectures, the installer builds from source using
[Rust](https://rustup.rs/) 1.89 or newer and Cargo. A failed download or
checksum check stops the installation.

## Bind a key

Add this to your Herdr `config.toml` (usually `~/.config/herdr/config.toml`):

```toml
[[keys.command]]
key = "prefix+l"
type = "plugin_action"
command = "moronvv.last-workspace.toggle"
description = "Switch to last workspace"
```

Focus workspace A, then B. Press your Herdr prefix followed by `l` to return
to A. Repeat to go back to B. You can also invoke the action directly:

```sh
herdr plugin action invoke moronvv.last-workspace.toggle
```

The plugin tracks focus changes separately for each Herdr server. If there
is no previous workspace or it has been closed, Herdr shows a notification.

## Update or uninstall

```sh
herdr plugin update moronvv.last-workspace
```

To remove the plugin, delete the keybinding and run:

```sh
herdr plugin uninstall moronvv.last-workspace
```

## Local development

Install Rust 1.89 or newer with Cargo, then build from the repository root
before linking. Unlike `plugin install`, `plugin link` skips the build step.

```sh
cargo build --release --locked --target-dir target
herdr plugin link .
```

Rebuild after editing the source. Run the checks with:

```sh
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo test --locked
```

Run the installer and integration tests with Bash, `shasum`, `jq`, and Herdr
(CI uses Herdr 0.9.5). The installer tests run offline. The integration tests
use the release binary and start two isolated Herdr servers.

```sh
bash tests/install.sh
bash tests/integration.sh
```

With Herdr running, use `herdr plugin unlink moronvv.last-workspace` before
switching back to the GitHub installation.

## AI disclosure

This project was developed entirely with AI, including the implementation,
tests, CI/CD workflows, and documentation.

## License

[MIT](LICENSE)

# Last Workspace for Herdr

Jump back to the last workspace you used in [Herdr](https://herdr.dev/).
Press the same shortcut again to return, like `switch-client -l` in tmux.

## Install

On macOS or Linux, install Herdr 0.7.5 or newer, Git, and
[Rust](https://rustup.rs/) 1.89 or newer with Cargo. Herdr builds the plugin
from source during installation.

```sh
herdr plugin install moronvv/herdr-last-workspace
```

If you previously linked `local.last-workspace`, start Herdr and run
`herdr plugin unlink local.last-workspace` before installing. Update your existing keybinding
to use the new action ID below. The new plugin starts with an empty history.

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

From the repository root, build before linking. Unlike `plugin install`,
`plugin link` does not run the manifest's build command.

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

With Herdr running, use `herdr plugin unlink moronvv.last-workspace` before
switching back to the GitHub installation.

## License

[MIT](LICENSE)

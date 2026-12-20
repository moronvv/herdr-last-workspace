//! Switch between the two most recently focused Herdr workspaces.

use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::env;
use std::fs::{self, OpenOptions};
use std::hash::{DefaultHasher, Hash, Hasher};
use std::io;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode, Output};

#[derive(Default, Deserialize, Serialize)]
struct History {
    current: Option<String>,
    previous: Option<String>,
}

impl History {
    fn record(&mut self, workspace: String) -> bool {
        if self.current.as_ref() == Some(&workspace) {
            return false;
        }
        self.previous = self.current.replace(workspace);
        true
    }

    fn load(dir: &Path) -> io::Result<Self> {
        match fs::read(dir.join("history.json")) {
            Ok(bytes) => Ok(serde_json::from_slice(&bytes)?),
            Err(err) if err.kind() == io::ErrorKind::NotFound => Ok(Self::default()),
            Err(err) => Err(err),
        }
    }

    fn save(&self, dir: &Path) -> io::Result<()> {
        let tmp = dir.join("history.json.tmp");
        fs::write(&tmp, serde_json::to_vec(self)?)?;
        fs::rename(tmp, dir.join("history.json"))
    }
}

fn state_dir() -> io::Result<PathBuf> {
    let mut dir = env::var_os("HERDR_PLUGIN_STATE_DIR")
        .map(PathBuf::from)
        .ok_or_else(|| io::Error::other("missing HERDR_PLUGIN_STATE_DIR"))?;
    // Workspace IDs are local to a server, but Herdr shares plugin storage.
    if let Some(socket) = env::var_os("HERDR_SOCKET_PATH") {
        let mut hash = DefaultHasher::new();
        socket.hash(&mut hash);
        dir.push(format!("{:016x}", hash.finish()));
    }
    Ok(dir)
}

fn herdr(args: &[&str]) -> io::Result<Output> {
    Command::new(env::var_os("HERDR_BIN_PATH").unwrap_or_else(|| "herdr".into()))
        .args(args)
        .output()
        .map_err(|err| io::Error::other(format!("herdr {}: {err}", args.join(" "))))
}

fn check(output: &Output) -> io::Result<()> {
    if output.status.success() {
        return Ok(());
    }
    Err(io::Error::other(format!(
        "herdr failed ({}): {}",
        output.status,
        String::from_utf8_lossy(&output.stderr).trim()
    )))
}

fn focused_workspace() -> io::Result<Option<String>> {
    if let Ok(event) = env::var("HERDR_PLUGIN_EVENT_JSON") {
        let event: Value = serde_json::from_str(&event)?;
        if let Some(id) = event.pointer("/data/workspace_id").and_then(Value::as_str) {
            return Ok(Some(id.to_owned()));
        }
    }
    if let Some(id) = env::var("HERDR_WORKSPACE_ID")
        .ok()
        .filter(|s| !s.is_empty())
    {
        return Ok(Some(id));
    }
    // Startup hooks may run without a workspace context.
    let output = herdr(&["api", "snapshot"])?;
    check(&output)?;
    let response: Value = serde_json::from_slice(&output.stdout)?;
    Ok(response
        .pointer("/result/snapshot/focused_workspace_id")
        .and_then(Value::as_str)
        .map(str::to_owned))
}

fn notify(body: &str) -> io::Result<()> {
    check(&herdr(&[
        "notification",
        "show",
        "Last Workspace",
        "--body",
        body,
    ])?)
}

fn run(action: fn(&Path, History) -> io::Result<()>) -> io::Result<()> {
    let dir = state_dir()?;
    fs::create_dir_all(&dir)?;
    let lock = OpenOptions::new()
        .create(true)
        .write(true)
        .truncate(false)
        .open(dir.join("history.lock"))?;
    lock.lock()?;
    action(&dir, History::load(&dir)?)
}

fn track(dir: &Path, mut history: History) -> io::Result<()> {
    if let Some(id) = focused_workspace()? {
        if history.record(id) {
            history.save(dir)?;
        }
    }
    Ok(())
}

fn toggle(dir: &Path, mut history: History) -> io::Result<()> {
    let Some(previous) = history.previous.take() else {
        return notify("No previous workspace yet");
    };
    let output = herdr(&["workspace", "focus", &previous])?;
    if output.status.success() {
        // A second toggle can arrive before the focus hook.
        history.record(previous);
        return history.save(dir);
    }
    if let Ok(error) = serde_json::from_slice::<Value>(&output.stderr) {
        if error["error"]["code"] == "workspace_not_found" {
            history.save(dir)?;
            return notify("The previous workspace has been closed");
        }
    }
    check(&output)
}

fn main() -> ExitCode {
    let result = match env::args().nth(1).as_deref() {
        Some("track") => run(track),
        Some("toggle") => run(toggle),
        _ => {
            eprintln!("usage: last-workspace track|toggle");
            return ExitCode::from(2);
        }
    };
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprintln!("last-workspace: {err}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn repeated_focus_preserves_previous_workspace() {
        let mut history = History::default();
        assert!(history.record("w1".into()));
        assert!(history.previous.is_none());
        assert!(history.record("w2".into()));
        assert!(!history.record("w2".into()));
        assert_eq!(history.previous.as_deref(), Some("w1"));
    }

    #[test]
    fn only_the_last_two_workspaces_survive_a_round_trip() {
        let mut history = History::default();
        for id in ["w1", "w2", "w3", "w2"] {
            history.record(id.into());
        }
        let saved = serde_json::to_vec(&history).unwrap();
        let restored: History = serde_json::from_slice(&saved).unwrap();
        assert_eq!(restored.current.as_deref(), Some("w2"));
        assert_eq!(restored.previous.as_deref(), Some("w3"));
    }
}

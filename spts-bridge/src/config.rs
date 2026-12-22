//! `config.json` (bot token, channel, allowed user) and the small state file kept next to it.

use std::{
    fs,
    io::{self, Write},
    path::PathBuf,
};

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct BridgeConfig {
    pub bot_token: String,
    pub channel_id: String,
    pub allowed_user_id: String,
    pub port: u16,
    pub bridge_secret: String,
}

impl Default for BridgeConfig {
    fn default() -> Self {
        Self {
            bot_token: String::new(),
            channel_id: String::new(),
            allowed_user_id: String::new(),
            port: 47821,
            bridge_secret: String::new(),
        }
    }
}

impl BridgeConfig {
    pub fn allows(&self, user_id: u64) -> bool {
        self.allowed_user_id.is_empty() || self.allowed_user_id == user_id.to_string()
    }
}

/// Message ids that survive a restart, so the bridge edits its old cards instead of posting new ones.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct SavedIds {
    pub channel_id: String,
    pub card: Option<u64>,
    pub live_report: Option<u64>,
}

fn config_path() -> PathBuf {
    if let Some(dir) = std::env::current_exe().ok().and_then(|e| e.parent().map(PathBuf::from)) {
        let candidate = dir.join("config.json");
        if candidate.exists() {
            return candidate;
        }
    }
    PathBuf::from("config.json")
}

fn ids_path() -> PathBuf {
    config_path().with_file_name("bridge_state.json")
}

pub fn load_ids(channel_id: &str) -> SavedIds {
    fs::read_to_string(ids_path())
        .ok()
        .and_then(|raw| serde_json::from_str::<SavedIds>(&raw).ok())
        .filter(|s| s.channel_id == channel_id)
        .unwrap_or_else(|| SavedIds { channel_id: channel_id.to_string(), ..Default::default() })
}

pub fn save_ids(ids: &SavedIds) {
    let written = serde_json::to_string(ids).map_err(|e| e.to_string());
    if let Err(e) = written.and_then(|raw| fs::write(ids_path(), raw).map_err(|e| e.to_string())) {
        eprintln!("[bridge] Could not save message ids: {e}");
    }
}

fn norm_token(raw: &str) -> String {
    let s = raw.trim();
    match s.get(..4) {
        Some(p) if p.eq_ignore_ascii_case("bot ") => s[4..].trim().to_string(),
        _ => s.to_string(),
    }
}

fn digits(raw: &str) -> String {
    raw.chars().filter(char::is_ascii_digit).collect()
}

fn prompt_line(label: &str) -> String {
    print!("{label}");
    let _ = io::stdout().flush();
    let mut buf = String::new();
    let _ = io::stdin().read_line(&mut buf);
    buf.trim().to_string()
}

pub fn load_or_create() -> Result<BridgeConfig, String> {
    let path = config_path();
    let mut cfg = if path.exists() {
        let raw = fs::read_to_string(&path).map_err(|e| format!("Failed to read {}: {e}", path.display()))?;
        serde_json::from_str(&raw).map_err(|e| format!("Invalid JSON in {}: {e}", path.display()))?
    } else {
        BridgeConfig::default()
    };
    cfg.bot_token = norm_token(&cfg.bot_token);
    cfg.channel_id = digits(&cfg.channel_id);
    cfg.allowed_user_id = digits(&cfg.allowed_user_id);

    let mut changed = false;
    if cfg.bot_token.is_empty() {
        println!("=== SPTS Bridge First-Time Setup ===");
        println!("Tip: you can copy these from your executor's SPTS_Tekkit/_discord.json");
        cfg.bot_token = norm_token(&prompt_line("Bot Token: "));
        changed = true;
    }
    if cfg.channel_id.is_empty() {
        cfg.channel_id = digits(&prompt_line("Discord Channel ID: "));
        changed = true;
    }
    if changed && cfg.allowed_user_id.is_empty() {
        cfg.allowed_user_id = digits(&prompt_line("Allowed User ID (press Enter to allow anyone in channel): "));
    }
    if cfg.bot_token.is_empty() || cfg.channel_id.is_empty() {
        return Err("Bot Token and Channel ID are required.".to_string());
    }
    if changed {
        let pretty = serde_json::to_string_pretty(&cfg).map_err(|e| e.to_string())?;
        fs::write(&path, pretty).map_err(|e| format!("Failed to write {}: {e}", path.display()))?;
        println!("Saved config to {}", path.display());
    }
    Ok(cfg)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn token_prefix_is_stripped_without_panicking_on_odd_text() {
        assert_eq!(norm_token("  Bot abc "), "abc");
        assert_eq!(norm_token("abc"), "abc");
        assert_eq!(norm_token("æøå"), "æøå");
    }

    #[test]
    fn old_config_files_still_load() {
        let c: BridgeConfig = serde_json::from_str(r#"{"botToken":"t","channelId":"1"}"#).unwrap();
        assert_eq!((c.port, c.bot_token.as_str()), (47821, "t"));
    }
}

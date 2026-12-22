use std::{
    collections::{HashMap, VecDeque},
    fs,
    io::{self, Write},
    net::SocketAddr,
    path::PathBuf,
    sync::Arc,
    time::{Duration, Instant},
};

use axum::{
    extract::{Query, State},
    http::{HeaderMap, StatusCode},
    response::IntoResponse,
    routing::{get, post},
    Json, Router,
};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use serenity::{
    all::{
        ButtonStyle, ChannelId, CreateActionRow, CreateButton, CreateEmbed, CreateEmbedFooter,
        CreateInteractionResponse, CreateInteractionResponseMessage, CreateMessage, EditMessage,
        Interaction, Message, MessageId, Ready,
    },
    async_trait,
    http::Http,
    prelude::*,
};
use tokio::sync::{Mutex, Notify};

#[derive(Debug, Clone, Serialize, Deserialize)]
struct BridgeConfig {
    #[serde(rename = "botToken", default)]
    bot_token: String,
    #[serde(rename = "channelId", default)]
    channel_id: String,
    #[serde(rename = "allowedUserId", default)]
    allowed_user_id: String,
    #[serde(default = "default_port")]
    port: u16,
    #[serde(rename = "bridgeSecret", default)]
    bridge_secret: String,
}

fn default_port() -> u16 {
    47821
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
struct ZoneSnap {
    #[serde(default)]
    lbl: Option<String>,
    #[serde(default)]
    eta: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
struct MqSnap {
    #[serde(default)]
    no: Option<Value>,
    #[serde(default)]
    done: bool,
    #[serde(default)]
    tag: Option<String>,
    #[serde(default)]
    pct: f64,
    #[serde(default)]
    eta: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
struct GoalSnap {
    #[serde(default)]
    active: bool,
    #[serde(default)]
    stat: Option<String>,
    #[serde(default)]
    target: Option<String>,
    #[serde(default)]
    pct: f64,
    #[serde(default)]
    eta: Option<String>,
    #[serde(default)]
    rem: Option<f64>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
struct HubState {
    #[serde(rename = "playerName", default)]
    player_name: String,
    #[serde(rename = "jobShort", default)]
    job_short: String,
    #[serde(rename = "remotePaused", default)]
    remote_paused: bool,
    #[serde(rename = "smartBTFarm", default)]
    smart_bt_farm: bool,
    #[serde(rename = "smartBTAuto", default)]
    smart_bt_auto: bool,
    #[serde(rename = "autoMainQuest", default)]
    auto_main_quest: bool,
    #[serde(rename = "activeZoneStat", default)]
    active_zone_stat: Option<String>,
    #[serde(rename = "healMode", default)]
    heal_mode: String,
    #[serde(rename = "healLabel", default)]
    heal_label: String,
    #[serde(default)]
    goal: Option<GoalSnap>,
    #[serde(default)]
    zones: HashMap<String, ZoneSnap>,
    #[serde(default)]
    mq: Option<MqSnap>,
}

#[derive(Debug, Clone, Serialize)]
struct BridgeEvent {
    kind: String,
    content: String,
    #[serde(rename = "msgId", skip_serializing_if = "Option::is_none")]
    msg_id: Option<String>,
    #[serde(default)]
    silent: bool,
}

#[derive(Debug, Clone, Default)]
struct MenuTracker {
    msg_id: Option<MessageId>,
    page: String,
    last_interaction_at: Option<Instant>,
}

struct SharedInner {
    events: VecDeque<BridgeEvent>,
    hub_state: HubState,
    state_hash: String,
    menu: MenuTracker,
    live_msg_id: Option<MessageId>,
    discord_ready: bool,
    bot_tag: String,
    poll_waiters: usize,
    last_roblox_poll_at: Option<Instant>,
}

struct PollWaiterGuard(Arc<AppState>);
impl Drop for PollWaiterGuard {
    fn drop(&mut self) {
        let app = self.0.clone();
        tokio::spawn(async move {
            let mut inner = app.inner.lock().await;
            inner.poll_waiters = inner.poll_waiters.saturating_sub(1);
            inner.last_roblox_poll_at = Some(Instant::now());
        });
    }
}

fn is_roblox_linked(inner: &SharedInner) -> bool {
    inner.poll_waiters > 0
        || inner
            .last_roblox_poll_at
            .map(|t| t.elapsed() < Duration::from_secs(20))
            .unwrap_or(false)
}

fn strip_webhook_only_fields(payload: &mut Value) {
    if let Some(obj) = payload.as_object_mut() {
        obj.remove("username");
        obj.remove("avatar_url");
    }
}

struct AppState {
    cfg: BridgeConfig,
    channel_id: ChannelId,
    http: Arc<Http>,
    inner: Mutex<SharedInner>,
    notify: Notify,
}

#[derive(Deserialize)]
struct PollQuery {
    wait: Option<u64>,
}

#[derive(Deserialize)]
struct ReplyBody {
    payload: Value,
    #[serde(rename = "replyMsgId", default)]
    reply_msg_id: Option<String>,
}

#[derive(Deserialize)]
struct SendBody {
    payload: Value,
    #[serde(rename = "liveEdit", default)]
    live_edit: bool,
}

fn norm_token(raw: &str) -> String {
    let s = raw.trim();
    if s.len() >= 4 && s[..4].eq_ignore_ascii_case("bot ") {
        s[4..].trim().to_string()
    } else {
        s.to_string()
    }
}

fn clean_digits(raw: &str) -> String {
    raw.chars().filter(|c| c.is_ascii_digit()).collect()
}

fn config_path() -> PathBuf {
    if let Ok(exe) = std::env::current_exe() {
        if let Some(dir) = exe.parent() {
            let candidate = dir.join("config.json");
            if candidate.exists() {
                return candidate;
            }
        }
    }
    PathBuf::from("config.json")
}

fn prompt_line(label: &str) -> String {
    print!("{label}");
    let _ = io::stdout().flush();
    let mut buf = String::new();
    let _ = io::stdin().read_line(&mut buf);
    buf.trim().to_string()
}

fn load_or_create_config() -> Result<BridgeConfig, String> {
    let path = config_path();
    let mut cfg = if path.exists() {
        let raw = fs::read_to_string(&path)
            .map_err(|e| format!("Failed to read {}: {e}", path.display()))?;
        serde_json::from_str::<BridgeConfig>(&raw)
            .map_err(|e| format!("Invalid JSON in {}: {e}", path.display()))?
    } else {
        BridgeConfig {
            bot_token: String::new(),
            channel_id: String::new(),
            allowed_user_id: String::new(),
            port: default_port(),
            bridge_secret: String::new(),
        }
    };

    cfg.bot_token = norm_token(&cfg.bot_token);
    cfg.channel_id = clean_digits(&cfg.channel_id);
    cfg.allowed_user_id = clean_digits(&cfg.allowed_user_id);

    let mut changed = false;
    if cfg.bot_token.is_empty() {
        println!("=== SPTS Bridge First-Time Setup ===");
        println!("Tip: you can copy these from your executor's SPTS_Utility_UI/_discord.json");
        let tok = prompt_line("Bot Token: ");
        cfg.bot_token = norm_token(&tok);
        changed = true;
    }
    if cfg.channel_id.is_empty() {
        let ch = prompt_line("Discord Channel ID: ");
        cfg.channel_id = clean_digits(&ch);
        changed = true;
    }
    if changed && cfg.allowed_user_id.is_empty() {
        let uid = prompt_line("Allowed User ID (press Enter to allow anyone in channel): ");
        cfg.allowed_user_id = clean_digits(&uid);
    }

    if cfg.bot_token.is_empty() || cfg.channel_id.is_empty() {
        return Err("Bot Token and Channel ID are required.".to_string());
    }

    if changed || !path.exists() {
        let save_path = if path.exists() {
            path
        } else {
            PathBuf::from("config.json")
        };
        let pretty = serde_json::to_string_pretty(&cfg).map_err(|e| e.to_string())?;
        fs::write(&save_path, pretty)
            .map_err(|e| format!("Failed to write {}: {e}", save_path.display()))?;
        println!("Saved config to {}", save_path.display());
    }

    Ok(cfg)
}

fn check_secret(headers: &HeaderMap, secret: &str) -> bool {
    if secret.is_empty() {
        return true;
    }
    headers
        .get("x-bridge-secret")
        .and_then(|v| v.to_str().ok())
        .map(|s| s == secret)
        .unwrap_or(false)
}

fn is_allowed_user(cfg: &BridgeConfig, user_id: u64) -> bool {
    cfg.allowed_user_id.is_empty() || cfg.allowed_user_id == user_id.to_string()
}

fn eta_word(s: Option<&str>) -> String {
    let e = s.unwrap_or("---");
    if e == "MAXED" {
        return "maxed".to_string();
    }
    if let Some(rest) = e.strip_prefix("---") {
        return format!("idle{rest}");
    }
    e.to_string()
}

fn mode_label(st: &HubState) -> String {
    if st.remote_paused {
        return "Paused".to_string();
    }
    if st.smart_bt_farm {
        let hl = if st.heal_label.is_empty() {
            st.heal_mode.clone()
        } else {
            st.heal_label.replace(" (Default)", "")
        };
        return format!("BT+Farm ({hl})");
    }
    if let Some(z) = &st.active_zone_stat {
        if !z.is_empty() {
            return format!("Zone {z}");
        }
    }
    if st.auto_main_quest {
        return "Main Quest".to_string();
    }
    "Idle".to_string()
}

fn build_dashboard(st: &HubState, page: &str, roblox_linked: bool) -> (CreateEmbed, Vec<CreateActionRow>) {
    let page_key = match page {
        "zones" | "bt" => page,
        _ => "main",
    };

    let mut lines: Vec<String> = Vec::new();
    if let Some(g) = &st.goal {
        if g.active {
            if let (Some(stat), Some(target)) = (&g.stat, &g.target) {
                let eta = if g.rem.unwrap_or(1.0) <= 0.0 {
                    "done".to_string()
                } else {
                    eta_word(g.eta.as_deref())
                };
                lines.push(format!(
                    "**Goal**  {stat} -> {target}  ·  {:.0}%  ·  **{eta}**",
                    g.pct
                ));
            }
        }
    }

    let mut zb = Vec::new();
    for k in ["BT", "FS", "PS"] {
        if let Some(z) = st.zones.get(k) {
            let txt = if z.lbl.is_some() {
                eta_word(z.eta.as_deref())
            } else {
                "maxed".to_string()
            };
            zb.push(format!("{k} **{txt}**"));
        }
    }
    if !zb.is_empty() {
        lines.push(format!("**Next zone**  {}", zb.join("  ·  ")));
    }

    if let Some(mq) = &st.mq {
        if let Some(no) = &mq.no {
            let no_str = match no {
                Value::String(s) => s.clone(),
                Value::Number(n) => n.to_string(),
                _ => "?".to_string(),
            };
            if mq.done {
                lines.push(format!("**MQ #{no_str}**  ready to turn in"));
            } else {
                let tag = mq.tag.as_deref().unwrap_or("Task");
                lines.push(format!(
                    "**MQ #{no_str}**  {tag} {:.0}%  ·  **{}**",
                    mq.pct,
                    eta_word(mq.eta.as_deref())
                ));
            }
        }
    }

    if lines.is_empty() {
        lines.push("Waiting for live telemetry from Roblox...".to_string());
    }

    let page_title = match page_key {
        "zones" => "Zones",
        "bt" => "BT / Heal",
        _ => "Main",
    };

    let color = if st.remote_paused { 0xF59E0B } else { 0x22C55E };
    let footer_who = if st.player_name.is_empty() {
        "SPTS Control".to_string()
    } else if st.job_short.is_empty() {
        st.player_name.clone()
    } else {
        format!("{} · {}", st.player_name, st.job_short)
    };

    let link_badge = if roblox_linked {
        "🟢 Roblox linked"
    } else {
        "⚪ Waiting for Roblox"
    };
    let embed = CreateEmbed::new()
        .title(format!("SPTS Control  ·  {}", mode_label(st)))
        .description(lines.join("\n"))
        .color(color)
        .footer(CreateEmbedFooter::new(format!(
            "{footer_who}  ·  {page_title}  ·  {link_badge}"
        )));

    let toggle_style = |on: bool| {
        if on {
            ButtonStyle::Success
        } else {
            ButtonStyle::Secondary
        }
    };

    let rows = match page_key {
        "zones" => {
            let z = st.active_zone_stat.as_deref().unwrap_or("");
            vec![
                CreateActionRow::Buttons(vec![
                    CreateButton::new("cmd:!zone bt")
                        .label("Lock BT")
                        .style(toggle_style(z == "BT")),
                    CreateButton::new("cmd:!zone fs")
                        .label("Lock FS")
                        .style(toggle_style(z == "FS")),
                    CreateButton::new("cmd:!zone ps")
                        .label("Lock PS")
                        .style(toggle_style(z == "PS")),
                    CreateButton::new("cmd:!zone off")
                        .label("Zone OFF")
                        .style(toggle_style(z.is_empty())),
                ]),
                CreateActionRow::Buttons(vec![
                    CreateButton::new("info:!zones")
                        .label("Zone & MQ ETAs")
                        .style(ButtonStyle::Primary),
                    CreateButton::new("nav:main")
                        .label("‹ Back")
                        .style(ButtonStyle::Secondary),
                ]),
            ]
        }
        "bt" => {
            let hm = st.heal_mode.as_str();
            vec![
                CreateActionRow::Buttons(vec![
                    CreateButton::new("cmd:!smartbt")
                        .label(format!(
                            "Super Smart BT: {}",
                            if st.smart_bt_auto { "ON" } else { "OFF" }
                        ))
                        .style(toggle_style(st.smart_bt_auto)),
                    CreateButton::new("cmd:!healmode mobs")
                        .label("Heal: Mobs")
                        .style(toggle_style(hm == "mobs" || hm.is_empty())),
                    CreateButton::new("cmd:!healmode ps")
                        .label("Heal: PS")
                        .style(toggle_style(hm == "ps")),
                ]),
                CreateActionRow::Buttons(vec![
                    CreateButton::new("cmd:!healmode fs")
                        .label("Heal: FS")
                        .style(toggle_style(hm == "fs")),
                    CreateButton::new("cmd:!healmode bt_safe")
                        .label("Heal: Safe BT")
                        .style(toggle_style(hm == "bt_safe")),
                    CreateButton::new("nav:main")
                        .label("‹ Back")
                        .style(ButtonStyle::Secondary),
                ]),
            ]
        }
        _ => vec![
            CreateActionRow::Buttons(vec![
                CreateButton::new("info:!status")
                    .label("Status")
                    .style(ButtonStyle::Primary),
                CreateButton::new("cmd:!mq")
                    .label(format!(
                        "Auto MQ: {}",
                        if st.auto_main_quest { "ON" } else { "OFF" }
                    ))
                    .style(toggle_style(st.auto_main_quest)),
                CreateButton::new("cmd:!farm")
                    .label(format!(
                        "BT+Farm: {}",
                        if st.smart_bt_farm { "ON" } else { "OFF" }
                    ))
                    .style(toggle_style(st.smart_bt_farm)),
            ]),
            CreateActionRow::Buttons(vec![
                CreateButton::new("nav:zones")
                    .label("Zones ›")
                    .style(ButtonStyle::Primary),
                CreateButton::new("nav:bt")
                    .label("BT / Heal ›")
                    .style(ButtonStyle::Primary),
                CreateButton::new(if st.remote_paused {
                    "cmd:!resume"
                } else {
                    "cmd:!pause"
                })
                .label(if st.remote_paused { "Resume" } else { "Pause" })
                .style(if st.remote_paused {
                    ButtonStyle::Success
                } else {
                    ButtonStyle::Danger
                }),
            ]),
            CreateActionRow::Buttons(vec![
                CreateButton::new("info:!hop 1")
                    .label("Hop 1-Plr")
                    .style(ButtonStyle::Secondary),
                CreateButton::new("info:!goaleta")
                    .label("Goal ETA")
                    .style(ButtonStyle::Secondary),
                CreateButton::new("nav:refresh")
                    .label("Refresh")
                    .style(ButtonStyle::Secondary),
            ]),
        ],
    };

    (embed, rows)
}

async fn push_event(state: &AppState, ev: BridgeEvent) {
    let mut inner = state.inner.lock().await;
    if inner.events.len() >= 64 {
        inner.events.pop_front();
    }
    inner.events.push_back(ev);
    drop(inner);
    state.notify.notify_waiters();
}

async fn refresh_menu_if_live(state: &AppState) {
    let (msg_id, page, st, recent, linked) = {
        let inner = state.inner.lock().await;
        let recent = inner
            .menu
            .last_interaction_at
            .map(|t| t.elapsed() < Duration::from_secs(120))
            .unwrap_or(false);
        (
            inner.menu.msg_id,
            inner.menu.page.clone(),
            inner.hub_state.clone(),
            recent,
            is_roblox_linked(&inner),
        )
    };
    let Some(mid) = msg_id else { return };
    if !recent {
        return;
    }
    let (embed, rows) = build_dashboard(&st, &page, linked);
    let edit = EditMessage::new().embed(embed).components(rows);
    if let Err(err) = state.channel_id.edit_message(&state.http, mid, edit).await {
        eprintln!("[bridge] dashboard edit failed: {err}");
    }
}

struct Handler {
    app: Arc<AppState>,
}

#[async_trait]
impl EventHandler for Handler {
    async fn ready(&self, _ctx: Context, ready: Ready) {
        let tag = format!("@{}", ready.user.name);
        {
            let mut inner = self.app.inner.lock().await;
            inner.discord_ready = true;
            inner.bot_tag = tag.clone();
        }
        println!("[bridge] Connected to Discord Gateway as {tag}");
        println!(
            "[bridge] Watching channel {} | Local bridge http://127.0.0.1:{}",
            self.app.cfg.channel_id, self.app.cfg.port
        );
        println!("[bridge] Send `!` in Discord for instant real buttons.");
    }

    async fn message(&self, ctx: Context, msg: Message) {
        if msg.author.bot || msg.channel_id != self.app.channel_id {
            return;
        }
        if !is_allowed_user(&self.app.cfg, msg.author.id.get()) {
            return;
        }
        let trimmed = msg.content.trim();
        if !trimmed.starts_with('!') {
            return;
        }
        let first = trimmed.split_whitespace().next().unwrap_or("").to_lowercase();

        if first == "!" || first == "!menu" {
            let (old_id, st, linked) = {
                let inner = self.app.inner.lock().await;
                (
                    inner.menu.msg_id,
                    inner.hub_state.clone(),
                    is_roblox_linked(&inner),
                )
            };
            let (embed, rows) = build_dashboard(&st, "main", linked);
            let builder = CreateMessage::new().embed(embed).components(rows);
            match msg.channel_id.send_message(&ctx.http, builder).await {
                Ok(sent) => {
                    {
                        let mut inner = self.app.inner.lock().await;
                        inner.menu.msg_id = Some(sent.id);
                        inner.menu.page = "main".to_string();
                        inner.menu.last_interaction_at = Some(Instant::now());
                    }
                    if let Some(prev) = old_id {
                        if prev != sent.id {
                            let http = ctx.http.clone();
                            let ch = msg.channel_id;
                            tokio::spawn(async move {
                                let _ = ch.delete_message(&http, prev).await;
                            });
                        }
                    }
                }
                Err(e) => eprintln!("[bridge] menu post failed: {e}"),
            }
            return;
        }

        let linked_now = {
            let inner = self.app.inner.lock().await;
            is_roblox_linked(&inner)
        };
        if !linked_now {
            let _ = msg
                .channel_id
                .send_message(
                    &ctx.http,
                    CreateMessage::new().content(
                        "⚠️ Roblox isn't connected to `spts-bridge` yet — run the latest `spts_utility.lua` (with `Local Rust Bridge (Auto)` ON).",
                    ),
                )
                .await;
            return;
        }

        push_event(
            &self.app,
            BridgeEvent {
                kind: "cmd".to_string(),
                content: trimmed.to_string(),
                msg_id: Some(msg.id.get().to_string()),
                silent: false,
            },
        )
        .await;
    }

    async fn interaction_create(&self, ctx: Context, interaction: Interaction) {
        let Interaction::Component(comp) = interaction else {
            return;
        };
        if comp.channel_id != self.app.channel_id {
            return;
        }
        if !is_allowed_user(&self.app.cfg, comp.user.id.get()) {
            let _ = comp
                .create_response(
                    &ctx.http,
                    CreateInteractionResponse::Message(
                        CreateInteractionResponseMessage::new()
                            .content("Not authorized for this bot.")
                            .ephemeral(true),
                    ),
                )
                .await;
            return;
        }

        let cid = comp.data.custom_id.as_str();
        if let Some(target_page) = cid.strip_prefix("nav:") {
            let (st, page, linked) = {
                let mut inner = self.app.inner.lock().await;
                let p = if target_page == "refresh" {
                    if inner.menu.page.is_empty() {
                        "main".to_string()
                    } else {
                        inner.menu.page.clone()
                    }
                } else {
                    target_page.to_string()
                };
                inner.menu.msg_id = Some(comp.message.id);
                inner.menu.page = p.clone();
                inner.menu.last_interaction_at = Some(Instant::now());
                (inner.hub_state.clone(), p, is_roblox_linked(&inner))
            };
            let (embed, rows) = build_dashboard(&st, &page, linked);
            if let Err(e) = comp
                .create_response(
                    &ctx.http,
                    CreateInteractionResponse::UpdateMessage(
                        CreateInteractionResponseMessage::new()
                            .embed(embed)
                            .components(rows),
                    ),
                )
                .await
            {
                eprintln!("[bridge] nav interaction response failed: {e}");
            }
            return;
        }

        let linked_now = {
            let inner = self.app.inner.lock().await;
            is_roblox_linked(&inner)
        };
        if !linked_now {
            if let Err(e) = comp
                .create_response(
                    &ctx.http,
                    CreateInteractionResponse::Message(
                        CreateInteractionResponseMessage::new()
                            .content("⚠️ Roblox isn't connected to `spts-bridge` yet.\nRe-run the latest `spts_utility.lua` (wait ~60s after pushes if raw GitHub is caching) and make sure **Local Rust Bridge (Auto)** is ON.")
                            .ephemeral(true),
                    ),
                )
                .await
            {
                eprintln!("[bridge] unlinked warning failed: {e}");
            }
            return;
        }

        if let Some(cmd_str) = cid.strip_prefix("info:") {
            if let Err(e) = comp
                .create_response(&ctx.http, CreateInteractionResponse::Acknowledge)
                .await
            {
                eprintln!("[bridge] info ack failed: {e}");
            }
            println!("[bridge] button -> {cmd_str}");
            {
                let mut inner = self.app.inner.lock().await;
                inner.menu.msg_id = Some(comp.message.id);
                inner.menu.last_interaction_at = Some(Instant::now());
            }
            push_event(
                &self.app,
                BridgeEvent {
                    kind: "cmd".to_string(),
                    content: cmd_str.to_string(),
                    msg_id: None,
                    silent: false,
                },
            )
            .await;
            return;
        }

        if let Some(cmd_str) = cid.strip_prefix("cmd:") {
            if let Err(e) = comp
                .create_response(&ctx.http, CreateInteractionResponse::Acknowledge)
                .await
            {
                eprintln!("[bridge] cmd ack failed: {e}");
            }
            println!("[bridge] button -> {cmd_str}");
            {
                let mut inner = self.app.inner.lock().await;
                inner.menu.msg_id = Some(comp.message.id);
                inner.menu.last_interaction_at = Some(Instant::now());
            }
            push_event(
                &self.app,
                BridgeEvent {
                    kind: "cmd".to_string(),
                    content: cmd_str.to_string(),
                    msg_id: None,
                    silent: true,
                },
            )
            .await;
        }
    }
}

async fn api_health(State(app): State<Arc<AppState>>, headers: HeaderMap) -> impl IntoResponse {
    if !check_secret(&headers, &app.cfg.bridge_secret) {
        return (StatusCode::UNAUTHORIZED, Json(json!({ "ok": false })));
    }
    let inner = app.inner.lock().await;
    (
        StatusCode::OK,
        Json(json!({
            "ok": true,
            "discordReady": inner.discord_ready,
            "botTag": inner.bot_tag,
            "channelId": app.cfg.channel_id,
            "robloxLinked": is_roblox_linked(&inner),
        })),
    )
}

async fn api_poll(
    State(app): State<Arc<AppState>>,
    headers: HeaderMap,
    Query(q): Query<PollQuery>,
) -> impl IntoResponse {
    if !check_secret(&headers, &app.cfg.bridge_secret) {
        return (StatusCode::UNAUTHORIZED, Json(json!({ "ok": false, "events": [] })));
    }
    let wait_sec = q.wait.unwrap_or(12).clamp(0, 25);

    {
        let mut inner = app.inner.lock().await;
        let was_linked = is_roblox_linked(&inner);
        inner.last_roblox_poll_at = Some(Instant::now());
        if !inner.events.is_empty() {
            let events: Vec<_> = inner.events.drain(..).collect();
            return (StatusCode::OK, Json(json!({ "ok": true, "events": events })));
        }
        inner.poll_waiters += 1;
        if !was_linked {
            println!("[bridge] Roblox linked!");
        }
    }
    let _guard = PollWaiterGuard(app.clone());

    if wait_sec > 0 {
        let _ = tokio::time::timeout(Duration::from_secs(wait_sec), app.notify.notified()).await;
    }

    let mut inner = app.inner.lock().await;
    inner.last_roblox_poll_at = Some(Instant::now());
    let events: Vec<_> = inner.events.drain(..).collect();
    (StatusCode::OK, Json(json!({ "ok": true, "events": events })))
}

async fn api_state(
    State(app): State<Arc<AppState>>,
    headers: HeaderMap,
    Json(st): Json<HubState>,
) -> impl IntoResponse {
    if !check_secret(&headers, &app.cfg.bridge_secret) {
        return StatusCode::UNAUTHORIZED;
    }
    let hash = serde_json::to_string(&st).unwrap_or_default();
    let changed = {
        let mut inner = app.inner.lock().await;
        let diff = inner.state_hash != hash;
        inner.state_hash = hash;
        inner.hub_state = st;
        diff
    };
    if changed {
        let app_clone = app.clone();
        tokio::spawn(async move {
            refresh_menu_if_live(&app_clone).await;
        });
    }
    StatusCode::OK
}

async fn api_reply(
    State(app): State<Arc<AppState>>,
    headers: HeaderMap,
    Json(mut body): Json<ReplyBody>,
) -> impl IntoResponse {
    if !check_secret(&headers, &app.cfg.bridge_secret) {
        return (StatusCode::UNAUTHORIZED, Json(json!({ "ok": false })));
    }
    strip_webhook_only_fields(&mut body.payload);
    if let Some(mid) = body.reply_msg_id.take() {
        if let Some(obj) = body.payload.as_object_mut() {
            obj.insert(
                "message_reference".to_string(),
                json!({ "message_id": mid, "fail_if_not_exists": false }),
            );
        }
    }
    match app
        .http
        .send_message(app.channel_id, Vec::new(), &body.payload)
        .await
    {
        Ok(m) => (
            StatusCode::OK,
            Json(json!({ "ok": true, "id": m.id.get().to_string() })),
        ),
        Err(e) => {
            eprintln!("[bridge] /reply send failed: {e}");
            (
                StatusCode::BAD_GATEWAY,
                Json(json!({ "ok": false, "error": e.to_string() })),
            )
        }
    }
}

async fn api_discord_send(
    State(app): State<Arc<AppState>>,
    headers: HeaderMap,
    Json(mut body): Json<SendBody>,
) -> impl IntoResponse {
    if !check_secret(&headers, &app.cfg.bridge_secret) {
        return (StatusCode::UNAUTHORIZED, Json(json!({ "ok": false })));
    }
    strip_webhook_only_fields(&mut body.payload);

    if body.live_edit {
        let existing = { app.inner.lock().await.live_msg_id };
        if let Some(mid) = existing {
            match app
                .http
                .edit_message(app.channel_id, mid, &body.payload, Vec::new())
                .await
            {
                Ok(m) => {
                    return (
                        StatusCode::OK,
                        Json(json!({ "ok": true, "edited": true, "id": m.id.get().to_string() })),
                    );
                }
                Err(e) => {
                    let es = e.to_string();
                    if es.contains("404") || es.contains("Unknown Message") {
                        app.inner.lock().await.live_msg_id = None;
                    } else {
                        eprintln!("[bridge] /discord/send PATCH failed: {e}");
                    }
                }
            }
        }
    }

    match app
        .http
        .send_message(app.channel_id, Vec::new(), &body.payload)
        .await
    {
        Ok(m) => {
            if body.live_edit {
                app.inner.lock().await.live_msg_id = Some(m.id);
            }
            (
                StatusCode::OK,
                Json(json!({ "ok": true, "edited": false, "id": m.id.get().to_string() })),
            )
        }
        Err(e) => {
            eprintln!("[bridge] /discord/send POST failed: {e}");
            (
                StatusCode::BAD_GATEWAY,
                Json(json!({ "ok": false, "error": e.to_string() })),
            )
        }
    }
}

#[tokio::main]
async fn main() {
    let cfg = match load_or_create_config() {
        Ok(c) => c,
        Err(e) => {
            eprintln!("[bridge] Config error: {e}");
            std::process::exit(1);
        }
    };

    let ch_num: u64 = match cfg.channel_id.parse() {
        Ok(n) if n > 0 => n,
        _ => {
            eprintln!("[bridge] Invalid channelId in config.json");
            std::process::exit(1);
        }
    };

    let http = Arc::new(Http::new(&cfg.bot_token));
    let app = Arc::new(AppState {
        cfg: cfg.clone(),
        channel_id: ChannelId::new(ch_num),
        http,
        inner: Mutex::new(SharedInner {
            events: VecDeque::new(),
            hub_state: HubState::default(),
            state_hash: String::new(),
            menu: MenuTracker::default(),
            live_msg_id: None,
            discord_ready: false,
            bot_tag: String::new(),
            poll_waiters: 0,
            last_roblox_poll_at: None,
        }),
        notify: Notify::new(),
    });

    let intents = GatewayIntents::GUILD_MESSAGES
        | GatewayIntents::DIRECT_MESSAGES
        | GatewayIntents::MESSAGE_CONTENT;

    let mut client = match Client::builder(&cfg.bot_token, intents)
        .event_handler(Handler { app: app.clone() })
        .await
    {
        Ok(c) => c,
        Err(e) => {
            eprintln!("[bridge] Failed to initialize Discord client: {e}");
            std::process::exit(1);
        }
    };

    let router = Router::new()
        .route("/health", get(api_health))
        .route("/poll", get(api_poll))
        .route("/state", post(api_state))
        .route("/reply", post(api_reply))
        .route("/discord/send", post(api_discord_send))
        .with_state(app.clone());

    let addr: SocketAddr = ([127, 0, 0, 1], cfg.port).into();
    let listener = match tokio::net::TcpListener::bind(addr).await {
        Ok(l) => l,
        Err(e) => {
            eprintln!("[bridge] Failed to bind {addr}: {e}");
            std::process::exit(1);
        }
    };

    println!("[bridge] Local HTTP bridge listening on http://{addr}");

    let server_task = tokio::spawn(async move {
        if let Err(e) = axum::serve(listener, router).await {
            eprintln!("[bridge] HTTP server error: {e}");
        }
    });

    tokio::select! {
        res = client.start() => {
            if let Err(e) = res {
                eprintln!("[bridge] Discord client error: {e}");
            }
        }
        _ = tokio::signal::ctrl_c() => {
            println!("\n[bridge] Shutting down...");
        }
    }

    server_task.abort();
}

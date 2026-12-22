//! Draws the control card with Discord's container layout (IS_COMPONENTS_V2).
//!
//! Limits: 40 components and 4000 characters of text per message.

use serde_json::{json, Value};

use crate::hub::{HubState, Zone};

/// IS_COMPONENTS_V2
const LAYOUT_V2: u32 = 1 << 15;
/// SUPPRESS_NOTIFICATIONS: you asked for the card, so it does not need to ping you
const SILENT: u32 = 1 << 12;

const GREEN: u32 = 0x22C55E;
const AMBER: u32 = 0xF59E0B;
const RED: u32 = 0xEF4444;
const GREY: u32 = 0x64748B;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Page {
    #[default]
    Home,
    Farm,
    Zones,
    Goal,
    Stats,
}

impl Page {
    const ALL: [(Self, &'static str, &'static str); 5] = [
        (Self::Home, "home", "Home"),
        (Self::Farm, "farm", "Farm"),
        (Self::Zones, "zones", "Zones"),
        (Self::Goal, "goal", "Goal"),
        (Self::Stats, "stats", "Stats"),
    ];

    /// `main` and `bt` are the names used by cards from before version 0.2.
    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "main" => Some(Self::Home),
            "bt" => Some(Self::Farm),
            _ => Self::ALL.iter().find(|p| p.1 == s).map(|p| p.0),
        }
    }
}

pub const GOAL_STATS: [(&str, &str); 7] = [
    ("BT", "Body Toughness"),
    ("FS", "Fist Strength"),
    ("PS", "Psychic Power"),
    ("MS", "Movement Speed"),
    ("JF", "Jump Force"),
    ("TOK", "Tokens"),
    ("SHD", "Shards"),
];

pub struct View<'a> {
    pub st: &'a HubState,
    pub page: Page,
    pub linked: bool,
    /// A press is on its way to Roblox
    pub waiting: bool,
    pub notice: Option<&'a str>,
}

fn text(s: impl Into<String>) -> Value {
    json!({ "type": 10, "content": s.into() })
}

fn line() -> Value {
    json!({ "type": 14, "divider": true, "spacing": 1 })
}

fn row(items: Vec<Value>) -> Value {
    json!({ "type": 1, "components": items })
}

#[derive(Clone, Copy)]
enum Look {
    Blue = 1,
    Grey = 2,
    Green = 3,
    Red = 4,
}

fn button(id: impl Into<String>, label: &str, look: Look) -> Value {
    json!({ "type": 2, "custom_id": id.into(), "label": label, "style": look as u8 })
}

fn choice(id: &str, label: &str, chosen: bool) -> Value {
    button(id, label, if chosen { Look::Green } else { Look::Grey })
}

/// A title and description with an On/Off button beside it. The command names the new state,
/// so a double press can never flip it back.
fn switch(title: &str, about: &str, cmd: &str, on: bool) -> Value {
    json!({
        "type": 9,
        "components": [text(format!("**{title}**\n-# {about}"))],
        "accessory": choice(&format!("cmd:{cmd} {}", if on { "off" } else { "on" }), if on { "On" } else { "Off" }, on),
    })
}

fn menu(id: &str, placeholder: &str, options: Vec<Value>) -> Value {
    row(vec![json!({ "type": 3, "custom_id": id, "placeholder": placeholder, "options": options })])
}

fn eta(raw: Option<&str>) -> String {
    match raw.unwrap_or("---") {
        "MAXED" => "maxed".into(),
        e => match e.strip_prefix("---") {
            Some(rest) => format!("no gain yet{rest}"),
            None => e.into(),
        },
    }
}

fn zone_eta(z: &Zone) -> String {
    if z.lbl.is_some() { eta(z.eta.as_deref()) } else { "maxed".into() }
}

fn bar(pct: f64) -> String {
    let full = (pct.clamp(0.0, 100.0) / 10.0).round() as usize;
    format!("`{}{}`", "▰".repeat(full), "▱".repeat(10 - full))
}

fn clip(s: &str, max: usize) -> String {
    if s.chars().count() <= max { s.into() } else { s.chars().take(max - 1).chain(['…']).collect() }
}

/// Gives up decimals before it gives up the unit: `+496.57Qa` in 8 characters is `+496.5Qa`.
fn fit_number(s: &str, max: usize) -> String {
    let mut out = s.to_string();
    while out.chars().count() > max {
        let Some(dot) = out.find('.') else { return clip(&out, max) };
        let decimals = out[dot + 1..].chars().take_while(char::is_ascii_digit).count();
        // The dot goes together with the last decimal
        out.replace_range(if decimals > 1 { dot + decimals..=dot + decimals } else { dot..=dot + decimals }, "");
    }
    out
}

fn heal_word(st: &HubState) -> &str {
    match st.heal_mode.as_str() {
        "" | "mobs" => "mobs",
        "ps" => "the PS zone",
        "fs" => "the FS zone",
        "bt_safe" => "a safe BT zone",
        _ => st.heal_label.as_str(),
    }
}

/// Dot, headline and accent colour.
fn headline(v: &View) -> (&'static str, String, u32) {
    let st = v.st;
    if !v.linked {
        return ("⚪", "Roblox is not connected".into(), GREY);
    }
    if st.remote_paused {
        return ("🟡", "Paused".into(), AMBER);
    }
    if let Some(g) = &st.guard {
        return ("🔴", format!("Holding: {}", clip(g, 60)), RED);
    }
    let doing = if st.farm {
        "BT + mob farm".into()
    } else if let Some(z) = st.active_zone_stat.as_deref().filter(|z| !z.is_empty()) {
        format!("Training in the {z} zone")
    } else if st.quest {
        "Main quest".into()
    } else {
        return ("⚪", "Nothing running".into(), GREY);
    };
    ("🟢", doing, GREEN)
}

fn header(v: &View) -> String {
    let (dot, title, _) = headline(v);
    let st = v.st;
    let mut bits: Vec<String> = Vec::new();
    if v.linked {
        bits.extend(st.phase.as_deref().filter(|p| !p.is_empty()).map(|p| clip(p, 60)));
        bits.extend(st.hp.map(|hp| format!("{hp:.0}% health")));
        if let (Some(n), Some(max)) = (st.players, st.max_players) {
            bits.push(format!("{n}/{max} players"));
        }
        // Discord counts this up by itself, so it costs no edits
        bits.extend(st.since.map(|t| format!("started <t:{t}:R>")));
    } else {
        bits.push("Start SPTS in the game and this card wakes up by itself".into());
    }
    let sub = if bits.is_empty() { String::new() } else { format!("\n-# {}", bits.join(" · ")) };
    format!("## {dot} {title}{sub}")
}

fn goal_text(st: &HubState) -> Option<String> {
    let g = st.goal.as_ref().filter(|g| g.active)?;
    let (stat, target) = (g.stat.as_ref()?, g.target.as_ref()?);
    let left = if g.rem.is_some_and(|r| r <= 0.0) { "reached".into() } else { eta(g.eta.as_deref()) };
    let cur = g.cur.as_ref().map(|c| format!("{c} of ")).unwrap_or_default();
    Some(format!("**Goal: {stat} {target}**\n{} {:.0}% · {cur}{target} · **{left}**", bar(g.pct), g.pct))
}

fn quest_text(st: &HubState) -> Option<String> {
    let q = st.mq.as_ref()?;
    let no = match q.no.as_ref()? {
        Value::String(s) => s.clone(),
        other => other.to_string(),
    };
    Some(if q.done {
        format!("**Main quest {no}**\nReady to turn in")
    } else {
        let tag = q.tag.as_deref().unwrap_or("Task");
        format!("**Main quest {no}**\n{} {:.0}% · {tag} · **{}**", bar(q.pct), q.pct, eta(q.eta.as_deref()))
    })
}

fn zones_short(st: &HubState) -> Option<String> {
    let bits: Vec<_> = ["BT", "FS", "PS"]
        .iter()
        .filter_map(|k| st.zones.get(*k).map(|z| format!("{k} **{}**", zone_eta(z))))
        .collect();
    (!bits.is_empty()).then(|| format!("**Next zone**\n{}", bits.join(" · ")))
}

fn farm_switch(st: &HubState) -> Value {
    let escape = st.escape_pct.map(|p| format!("Trains BT down to {p:.0}% health, then heals")).unwrap_or_else(|| "Trains BT, then heals".into());
    switch("BT + mob farm", &format!("{escape} on {}", heal_word(st)), "!farm", st.farm)
}

fn quest_switch(st: &HubState) -> Value {
    switch("Main quest", "Trains what the quest needs and turns it in", "!mq", st.quest)
}

fn home(st: &HubState) -> Vec<Value> {
    let progress: Vec<_> = [goal_text(st), quest_text(st), zones_short(st)].into_iter().flatten().collect();
    let mut out = Vec::new();
    if !progress.is_empty() {
        out.extend([text(progress.join("\n\n")), line()]);
    }
    out.extend([
        farm_switch(st),
        quest_switch(st),
        row(vec![if st.remote_paused {
            button("cmd:!resume", "Resume", Look::Green)
        } else {
            button("cmd:!pause", "Pause everything", Look::Red)
        }]),
        menu(
            "pick:hop",
            "Hop to another server…",
            [("1", "Only me", "Nobody else on the server"), ("2", "2 players or fewer", ""), ("4", "4 players or fewer", ""), ("any", "Any server", "The emptiest one it finds")]
                .iter()
                .map(|(v, l, d)| {
                    let mut o = json!({ "value": v, "label": l });
                    if !d.is_empty() {
                        o["description"] = json!(d);
                    }
                    o
                })
                .collect(),
        ),
    ]);
    out
}

fn farm(st: &HubState) -> Vec<Value> {
    let zone = st.farm_zone.as_deref().map(|z| format!("Now: {}", clip(z, 60)));
    let heal = st.heal_mode.as_str();
    vec![
        farm_switch(st),
        switch("Pick the best BT zone", zone.as_deref().unwrap_or("Uses the highest zone you can survive"), "!smartbt", st.smart_zone),
        quest_switch(st),
        line(),
        text("**Heal with**\n-# What the farm does while your health comes back"),
        row(vec![
            choice("cmd:!healmode mobs", "Mobs", heal == "mobs" || heal.is_empty()),
            choice("cmd:!healmode ps", "PS", heal == "ps"),
            choice("cmd:!healmode fs", "FS", heal == "fs"),
            choice("cmd:!healmode bt_safe", "Safe BT", heal == "bt_safe"),
        ]),
    ]
}

fn zones(st: &HubState) -> Vec<Value> {
    let locked = st.active_zone_stat.as_deref().unwrap_or("");
    let lines: Vec<_> = ["BT", "FS", "PS"]
        .iter()
        .filter_map(|k| {
            st.zones.get(*k).map(|z| match &z.lbl {
                Some(next) => format!("**{k}** {} · **{}**", clip(next, 60), zone_eta(z)),
                None => format!("**{k}** maxed"),
            })
        })
        .collect();
    let next = if lines.is_empty() { "-# Waiting for the first numbers from Roblox".into() } else { lines.join("\n") };
    vec![
        text(format!("**Next zones**\n{next}")),
        line(),
        text("**Stay in one zone**\n-# Trains your highest unlocked zone for that stat"),
        row(vec![
            choice("cmd:!zone off", "Off", locked.is_empty()),
            choice("cmd:!zone bt", "BT", locked == "BT"),
            choice("cmd:!zone fs", "FS", locked == "FS"),
            choice("cmd:!zone ps", "PS", locked == "PS"),
        ]),
        row(vec![button("info:!zones", "Post full zone info", Look::Grey)]),
    ]
}

fn goal(st: &HubState) -> Vec<Value> {
    let mut out = vec![text(goal_text(st).unwrap_or_else(|| "**No goal set**\nPick a stat below and type how far you want to get.".into()))];
    if let Some(stop) = st.stop_on_goal {
        out.push(switch("Stop at the goal", "Stops all farming and waits in the SafeZone", "!goalstop", stop));
    }
    out.push(menu(
        "pick:goal",
        "Set a new goal…",
        GOAL_STATS.iter().map(|(v, l)| json!({ "value": v, "label": l, "description": v })).collect(),
    ));
    out.push(row(vec![button("info:!goaleta", "Post goal details", Look::Grey)]));
    out
}

fn stats(st: &HubState) -> Vec<Value> {
    let body = if st.stats.is_empty() {
        "**Stats**\n-# This page needs the newest SPTS. The full report below works with any version.".to_string()
    } else {
        // 32 columns: the widest that does not wrap on a phone
        let mut t = format!("```\n{:<7}{:>8} {:>8} {:>7}\n", "", "now", "per hour", "gained");
        for s in st.stats.iter().take(10) {
            let cell = |v: &Option<String>, w| v.as_deref().map(|v| fit_number(v, w)).unwrap_or_else(|| "–".into());
            t += &format!("{:<7}{:>8} {:>8} {:>7}\n", clip(&s.name, 7), clip(&s.now, 8), cell(&s.hour, 8), cell(&s.sess, 7));
        }
        t + "```\n-# Gained is since SPTS started"
    };
    let server = [
        (!st.job_short.is_empty()).then(|| format!("Server `{}`", clip(&st.job_short, 12))),
        (st.hops > 0).then(|| format!("{} server hop{}", st.hops, if st.hops == 1 { "" } else { "s" })),
    ];
    let mut out = vec![text(body)];
    let server: Vec<_> = server.into_iter().flatten().collect();
    if !server.is_empty() {
        out.push(text(format!("-# {}", server.join(" · "))));
    }
    out.push(row(vec![button("info:!status", "Post full report", Look::Grey)]));
    out
}

/// The card without its "updated" time, so two of them can be compared.
/// Greys out every control except the page buttons.
fn switch_off(part: &mut Value) {
    let is_page = part["custom_id"].as_str().is_some_and(|id| id.starts_with("nav:"));
    if matches!(part["type"].as_u64(), Some(2 | 3)) && !is_page {
        part["disabled"] = json!(true);
    }
    if let Some(button) = part.get_mut("accessory") {
        switch_off(button);
    }
    part.get_mut("components").and_then(Value::as_array_mut).into_iter().flatten().for_each(switch_off);
}

pub fn draw(v: &View) -> Vec<Value> {
    let mut parts = vec![text(header(v))];
    // SPTS never reported anything, so there is nothing true to show yet
    if !v.linked && v.st.player_name.is_empty() {
        return vec![json!({ "type": 17, "accent_color": headline(v).2, "components": parts })];
    }
    if v.waiting {
        parts.push(text("-# Sending to Roblox…"));
    } else if let Some(n) = v.notice {
        parts.push(text(format!("-# {}", clip(n, 200))));
    }
    parts.push(line());
    parts.extend(match v.page {
        Page::Home => home(v.st),
        Page::Farm => farm(v.st),
        Page::Zones => zones(v.st),
        Page::Goal => goal(v.st),
        Page::Stats => stats(v.st),
    });
    parts.push(line());
    parts.push(row(
        Page::ALL
            .iter()
            .map(|(p, id, label)| button(format!("nav:{id}"), label, if *p == v.page { Look::Blue } else { Look::Grey }))
            .collect(),
    ));
    if !v.linked {
        parts.iter_mut().for_each(switch_off);
    }
    vec![json!({ "type": 17, "accent_color": headline(v).2, "components": parts })]
}

/// The message body for Discord. `old_layout` clears the embed of a card from before version 0.2.
pub fn message(mut parts: Vec<Value>, who: &str, now: u64, old_layout: bool) -> Value {
    let who = if who.is_empty() { String::new() } else { format!("{who} · ") };
    if let Some(inner) = parts[0]["components"].as_array_mut() {
        inner.push(text(format!("-# {who}updated <t:{now}:R>")));
    }
    let mut msg = json!({ "flags": LAYOUT_V2, "components": parts, "allowed_mentions": { "parse": [] } });
    if old_layout {
        msg["content"] = Value::Null;
        msg["embeds"] = Value::Null;
    }
    msg
}

pub fn new_message(parts: Vec<Value>, who: &str, now: u64) -> Value {
    let mut msg = message(parts, who, now, false);
    msg["flags"] = json!(LAYOUT_V2 | SILENT);
    msg
}

/// The box that asks how far a goal should go.
pub fn goal_form(stat: &str) -> Option<Value> {
    let (key, name) = GOAL_STATS.iter().find(|(k, _)| *k == stat)?;
    Some(json!({
        "custom_id": format!("goal:{key}"),
        "title": format!("New goal: {name}"),
        "components": [row(vec![json!({
            "type": 4, "custom_id": "target", "style": 1, "label": "How far?",
            "placeholder": "For example 250K, 5M or 30Qa", "min_length": 1, "max_length": 16, "required": true,
        })])],
    }))
}

/// Accepts "30 qa" or "1,5M" and refuses anything that is not a number with a suffix.
pub fn clean_target(raw: &str) -> Option<String> {
    let s: String = raw.chars().filter(|c| !c.is_whitespace()).map(|c| if c == ',' { '.' } else { c }).collect();
    let digits = s.find(|c: char| !(c.is_ascii_digit() || c == '.')).unwrap_or(s.len());
    let (num, suffix) = s.split_at(digits);
    let ok = num.parse::<f64>().is_ok_and(|n| n > 0.0) && suffix.len() <= 4 && suffix.chars().all(|c| c.is_ascii_alphabetic());
    ok.then_some(s)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashSet;

    pub fn busy() -> HubState {
        serde_json::from_str(include_str!("../tests/busy.json")).unwrap()
    }

    fn walk<'a>(v: &'a Value, out: &mut Vec<&'a Value>) {
        match v {
            Value::Array(a) => a.iter().for_each(|x| walk(x, out)),
            Value::Object(o) => {
                if o.contains_key("type") {
                    out.push(v);
                }
                o.values().for_each(|x| walk(x, out));
            }
            _ => {}
        }
    }

    #[test]
    fn every_page_stays_within_discords_limits() {
        let long = "x".repeat(500);
        let mut huge = busy();
        huge.phase = Some(long.clone());
        huge.guard = Some(long.clone());
        huge.farm_zone = Some(long.clone());
        for s in &mut huge.stats {
            s.now = long.clone();
        }
        for z in huge.zones.values_mut() {
            z.lbl = Some(long.clone());
        }
        for st in [HubState::default(), busy(), huge] {
            for (page, name, _) in Page::ALL {
                for linked in [true, false] {
                    let v = View { st: &st, page, linked, waiting: false, notice: Some(&long) };
                    let msg = message(draw(&v), &st.player_name, 1, false);
                    let mut all = Vec::new();
                    walk(&msg["components"], &mut all);
                    assert!(all.len() <= 40, "{name}: {} components", all.len());
                    let chars: usize = all.iter().filter_map(|c| c["content"].as_str()).map(|s| s.chars().count()).sum();
                    assert!(chars <= 4000, "{name}: {chars} characters");
                    let ids: Vec<_> = all.iter().filter_map(|c| c["custom_id"].as_str()).collect();
                    assert_eq!(ids.len(), ids.iter().collect::<HashSet<_>>().len(), "{name}: repeated id");
                    for c in &all {
                        assert!(c["content"].as_str() != Some(""), "{name}: empty text");
                        assert!(c["label"].as_str().is_none_or(|l| (1..=80).contains(&l.len())));
                        assert!(c["custom_id"].as_str().is_none_or(|l| l.len() <= 100));
                        assert!(c["type"] != 1 || (1..=5).contains(&c["components"].as_array().unwrap().len()));
                    }
                }
            }
        }
    }

    #[test]
    fn stats_table_fits_a_phone() {
        let st = busy();
        let v = View { st: &st, page: Page::Stats, linked: true, waiting: false, notice: None };
        let all = serde_json::to_string(&draw(&v)).unwrap();
        let table = all.split("```").nth(1).unwrap();
        assert!(table.split("\\n").all(|l| l.chars().count() <= 32), "{table}");
    }

    #[test]
    fn controls_are_off_without_roblox() {
        let st = busy();
        let card = draw(&View { st: &st, page: Page::Home, linked: false, waiting: false, notice: None });
        let mut all = Vec::new();
        walk(&card[0], &mut all);
        let controls: Vec<_> = all.iter().filter(|c| c["custom_id"].is_string()).collect();
        assert!(controls.len() > 5);
        for c in controls {
            let page = c["custom_id"].as_str().unwrap().starts_with("nav:");
            assert_eq!(c["disabled"] == json!(true), !page, "{c}");
        }
        assert!(!card[0].to_string().contains("null"));
        let nothing_yet = HubState::default();
        let card = draw(&View { st: &nothing_yet, page: Page::Home, linked: false, waiting: false, notice: None });
        assert_eq!(card[0]["components"].as_array().unwrap().len(), 1);
    }

    #[test]
    fn long_numbers_keep_their_unit() {
        assert_eq!(fit_number("+496.57Qa", 8), "+496.5Qa");
        assert_eq!(fit_number("138.91Qa", 7), "138.9Qa");
        assert_eq!(fit_number("138.91Qa", 6), "138Qa");
        assert_eq!(fit_number("1.11Qi", 8), "1.11Qi");
        assert_eq!(fit_number("123456789", 5), "1234…");
        assert_eq!(fit_number("5.Qa", 3), "5Qa");
    }

    #[test]
    fn old_page_names_still_open() {
        assert_eq!(Page::parse("main"), Some(Page::Home));
        assert_eq!(Page::parse("bt"), Some(Page::Farm));
        assert_eq!(Page::parse("nope"), None);
    }

    #[test]
    fn goal_targets() {
        assert_eq!(clean_target(" 30 Qa").as_deref(), Some("30Qa"));
        assert_eq!(clean_target("1,5M").as_deref(), Some("1.5M"));
        for bad in ["", "abc", "-5", "0", "5M stop", "1.2.3K", "5`x`"] {
            assert_eq!(clean_target(bad), None, "{bad}");
        }
    }
}

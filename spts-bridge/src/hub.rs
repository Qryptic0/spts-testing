//! What SPTS tells the bridge, and the button presses it has not confirmed yet.

use std::{
    collections::HashMap,
    time::{Duration, Instant},
};

use serde::{Deserialize, Deserializer};
use serde_json::Value;

/// How long a press may stay unconfirmed before the card goes back to what Roblox last reported.
pub const CONFIRM_WITHIN: Duration = Duration::from_secs(6);

/// Luau writes an empty table as `[]`, also where a map is meant, so anything unexpected counts as empty.
fn lenient<'de, D, T>(d: D) -> Result<T, D::Error>
where
    D: Deserializer<'de>,
    T: serde::de::DeserializeOwned + Default,
{
    Ok(serde_json::from_value(Value::deserialize(d)?).unwrap_or_default())
}

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default)]
pub struct Zone {
    #[serde(deserialize_with = "lenient")]
    pub lbl: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub eta: Option<String>,
}

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default)]
pub struct Quest {
    pub no: Option<Value>,
    #[serde(deserialize_with = "lenient")]
    pub done: bool,
    #[serde(deserialize_with = "lenient")]
    pub tag: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub pct: f64,
    #[serde(deserialize_with = "lenient")]
    pub eta: Option<String>,
}

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default)]
pub struct Goal {
    pub active: bool,
    #[serde(deserialize_with = "lenient")]
    pub stat: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub target: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub cur: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub pct: f64,
    #[serde(deserialize_with = "lenient")]
    pub eta: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub rem: Option<f64>,
}

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default)]
pub struct Stat {
    pub name: String,
    pub now: String,
    #[serde(deserialize_with = "lenient")]
    pub hour: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub sess: Option<String>,
}

/// Outcome of the last command SPTS ran for us.
#[derive(Debug, Clone, Default, Deserialize)]
#[serde(default)]
pub struct Outcome {
    pub id: u64,
    pub title: String,
    pub text: String,
}

/// Everything from `phase` down needs a recent SPTS; older versions simply leave it out.
#[derive(Debug, Clone, Default, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct HubState {
    pub player_name: String,
    pub job_short: String,
    pub remote_paused: bool,
    #[serde(rename = "smartBTFarm")]
    pub farm: bool,
    #[serde(rename = "smartBTAuto")]
    pub smart_zone: bool,
    #[serde(rename = "autoMainQuest")]
    pub quest: bool,
    pub active_zone_stat: Option<String>,
    pub heal_mode: String,
    pub heal_label: String,
    #[serde(deserialize_with = "lenient")]
    pub goal: Option<Goal>,
    #[serde(deserialize_with = "lenient")]
    pub zones: HashMap<String, Zone>,
    #[serde(deserialize_with = "lenient")]
    pub mq: Option<Quest>,
    #[serde(deserialize_with = "lenient")]
    pub phase: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub farm_zone: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub hp: Option<f64>,
    #[serde(deserialize_with = "lenient")]
    pub escape_pct: Option<f64>,
    #[serde(deserialize_with = "lenient")]
    pub players: Option<u32>,
    #[serde(deserialize_with = "lenient")]
    pub max_players: Option<u32>,
    /// Unix time SPTS started, so Discord can count the uptime itself
    #[serde(deserialize_with = "lenient")]
    pub since: Option<u64>,
    #[serde(deserialize_with = "lenient")]
    pub hops: u32,
    #[serde(deserialize_with = "lenient")]
    pub guard: Option<String>,
    #[serde(deserialize_with = "lenient")]
    pub stop_on_goal: Option<bool>,
    #[serde(deserialize_with = "lenient")]
    pub stats: Vec<Stat>,
    #[serde(deserialize_with = "lenient")]
    pub result: Option<Outcome>,
}

/// The visible effect a command will have once SPTS has run it.
#[derive(Debug, Clone, PartialEq)]
pub enum Effect {
    Farm(bool),
    SmartZone(bool),
    Quest(bool),
    Paused(bool),
    StopOnGoal(bool),
    Zone(Option<String>),
    Heal(String),
}

impl Effect {
    pub fn of(cmd: &str) -> Option<Self> {
        let mut words = cmd.split_whitespace();
        let (name, arg) = (words.next()?, words.next());
        let on = match arg {
            Some("on") => Some(true),
            Some("off") => Some(false),
            _ => None,
        };
        Some(match name {
            "!farm" => Self::Farm(on?),
            "!smartbt" => Self::SmartZone(on?),
            "!mq" => Self::Quest(on?),
            "!goalstop" => Self::StopOnGoal(on?),
            "!pause" => Self::Paused(true),
            "!resume" => Self::Paused(false),
            "!zone" => Self::Zone(Some(arg?).filter(|z| *z != "off").map(str::to_uppercase)),
            "!healmode" => Self::Heal(arg?.to_string()),
            _ => return None,
        })
    }

    pub fn apply(&self, st: &mut HubState) {
        match self {
            Self::Farm(v) => st.farm = *v,
            Self::SmartZone(v) => st.smart_zone = *v,
            Self::Quest(v) => st.quest = *v,
            Self::Paused(v) => st.remote_paused = *v,
            Self::StopOnGoal(v) => st.stop_on_goal = Some(*v),
            Self::Zone(z) => st.active_zone_stat = z.clone(),
            Self::Heal(m) => st.heal_mode = m.clone(),
        }
    }

    pub fn visible_in(&self, st: &HubState) -> bool {
        match self {
            Self::Farm(v) => st.farm == *v,
            Self::SmartZone(v) => st.smart_zone == *v,
            Self::Quest(v) => st.quest == *v,
            Self::Paused(v) => st.remote_paused == *v,
            Self::StopOnGoal(v) => st.stop_on_goal == Some(*v),
            Self::Zone(z) => st.active_zone_stat.as_deref().unwrap_or("") == z.as_deref().unwrap_or(""),
            Self::Heal(m) => &st.heal_mode == m,
        }
    }
}

#[derive(Debug, Clone)]
pub struct Pending {
    pub id: u64,
    pub effect: Option<Effect>,
    pub sent: Instant,
}

/// The last report from SPTS plus the presses it has not answered yet.
#[derive(Debug, Default)]
pub struct Hub {
    pub reported: HubState,
    pub pending: Vec<Pending>,
}

impl Hub {
    /// Takes a new report. Returns true when it answered a press.
    pub fn report(&mut self, st: HubState) -> bool {
        let before = self.pending.len();
        let done = st.result.as_ref().map_or(0, |r| r.id);
        let knows_ids = st.result.is_some();
        // Without ids (older SPTS) a press counts as answered once its effect shows up
        self.pending.retain(|p| {
            p.id > done && (knows_ids || !p.effect.as_ref().is_some_and(|e| e.visible_in(&st)))
        });
        self.reported = st;
        self.pending.len() != before
    }

    /// Drops presses SPTS never answered. Returns true if one of them should have changed something visible.
    pub fn expire(&mut self, now: Instant) -> bool {
        let mut lost = false;
        let reported = &self.reported;
        self.pending.retain(|p| {
            let keep = now.duration_since(p.sent) < CONFIRM_WITHIN;
            lost |= !keep && p.effect.as_ref().is_some_and(|e| !e.visible_in(reported));
            keep
        });
        lost
    }

    /// What the card shows: the report with unanswered presses already applied.
    pub fn shown(&self) -> HubState {
        let mut st = self.reported.clone();
        self.pending.iter().filter_map(|p| p.effect.as_ref()).for_each(|e| e.apply(&mut st));
        st
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn press(id: u64, cmd: &str) -> Pending {
        Pending { id, effect: Effect::of(cmd), sent: Instant::now() }
    }

    #[test]
    fn luau_empty_tables_and_missing_fields_load() {
        let st: HubState = serde_json::from_str(
            r#"{"playerName":"A","zones":[],"stats":{},"goal":[],"mq":{"no":28,"pct":14.9},"hp":"?","activeZoneStat":null}"#,
        )
        .unwrap();
        assert!(st.zones.is_empty() && st.stats.is_empty() && st.hp.is_none());
        assert_eq!(st.mq.unwrap().pct, 14.9);
    }

    #[test]
    fn press_shows_at_once_and_clears_on_its_answer() {
        let mut hub = Hub::default();
        hub.pending.push(press(1, "!farm on"));
        assert!(hub.shown().farm && !hub.reported.farm);
        // A report sent before SPTS saw the press must not undo it
        let stale = HubState { result: Some(Outcome { id: 0, ..Default::default() }), ..Default::default() };
        assert!(!hub.report(stale));
        assert!(hub.shown().farm);
        // SPTS answered but refused: reality wins
        let refused = HubState { result: Some(Outcome { id: 1, ..Default::default() }), ..Default::default() };
        assert!(hub.report(refused));
        assert!(!hub.shown().farm);
    }

    #[test]
    fn older_hubs_confirm_by_effect() {
        let mut hub = Hub::default();
        hub.pending.push(press(1, "!zone bt"));
        hub.pending.push(press(2, "!zone off"));
        assert!(hub.report(HubState { active_zone_stat: Some("BT".into()), ..Default::default() }));
        assert_eq!(hub.shown().active_zone_stat, None);
        assert_eq!(hub.pending.len(), 1);
    }

    #[test]
    fn unanswered_presses_expire() {
        let mut hub = Hub::default();
        hub.pending.push(press(1, "!pause"));
        assert!(!hub.expire(Instant::now()));
        assert!(hub.expire(Instant::now() + CONFIRM_WITHIN));
        assert!(!hub.shown().remote_paused);
    }

    #[test]
    fn unknown_commands_have_no_effect() {
        assert_eq!(Effect::of("!hop 1"), None);
        assert_eq!(Effect::of("!farm"), None);
        assert_eq!(Effect::of("!zone off"), Some(Effect::Zone(None)));
    }
}

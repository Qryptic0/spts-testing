//! Shared state, the command queue for SPTS, and the one task that edits the card.

use std::{
    collections::VecDeque,
    sync::{Arc, Mutex, MutexGuard},
    time::{Duration, Instant, SystemTime, UNIX_EPOCH},
};

use serde::Serialize;
use serde_json::Value;
use serenity::{
    all::{ChannelId, MessageId},
    http::Http,
};
use tokio::sync::Notify;

use crate::{
    card::{self, Page, View},
    config::{self, BridgeConfig, SavedIds},
    hub::{Effect, Hub, Pending},
};

/// SPTS keeps a request open all the time, so a gap this long means it is gone.
const LINK_GRACE: Duration = Duration::from_secs(8);
/// A command SPTS did not fetch in time (server hop, crash) must not run minutes later.
const EVENT_LIFE: Duration = Duration::from_secs(30);
/// Discord accepts edits through a button press for 15 minutes.
const TOKEN_LIFE: Duration = Duration::from_secs(14 * 60);
const QUEUE_MAX: usize = 64;

#[derive(Debug, Clone, Serialize)]
pub struct Event {
    pub id: u64,
    pub content: String,
    #[serde(rename = "msgId", skip_serializing_if = "Option::is_none")]
    pub msg_id: Option<String>,
    pub silent: bool,
    #[serde(skip)]
    at: Instant,
}

#[derive(Default)]
pub struct Card {
    pub msg: Option<MessageId>,
    pub page: Page,
    /// Token of the last press. Edits through it have their own rate limit.
    pub token: Option<(String, Instant)>,
    pub touched: Option<Instant>,
    /// Presses being answered right now; the editor waits for them
    pub answering: usize,
    /// Goes up with every press, so an edit that was overtaken by one is noticed
    pub version: u64,
    shown: Vec<Value>,
    edited: Option<Instant>,
    retry_at: Option<Instant>,
    urgent: bool,
}

impl Card {
    /// A fresh start that still counts the presses being answered.
    fn forgotten(&self) -> Self {
        Self { version: self.version + 1, answering: self.answering, ..Default::default() }
    }
}

/// One change to the card, ready to send
struct Edit {
    msg: MessageId,
    token: Option<String>,
    parts: Vec<Value>,
    body: Value,
    version: u64,
}

pub struct Inner {
    pub hub: Hub,
    pub card: Card,
    pub ids: SavedIds,
    pub discord_ready: bool,
    pub bot_tag: String,
    pub notice: Option<String>,
    events: VecDeque<Event>,
    next_id: u64,
    poll_turn: u64,
    polls_open: usize,
    last_poll: Option<Instant>,
    was_linked: bool,
}

impl Inner {
    pub fn linked(&self) -> bool {
        self.polls_open > 0 || self.last_poll.is_some_and(|t| t.elapsed() < LINK_GRACE)
    }

    fn draw(&self) -> Vec<Value> {
        let st = self.hub.shown();
        card::draw(&View {
            st: &st,
            page: self.card.page,
            linked: self.linked(),
            waiting: !self.hub.pending.is_empty(),
            notice: self.notice.as_deref(),
        })
    }

    pub fn who(&self) -> &str {
        &self.hub.reported.player_name
    }

    fn drop_old_events(&mut self) {
        self.events.retain(|e| e.at.elapsed() < EVENT_LIFE);
    }
}

pub struct App {
    pub cfg: BridgeConfig,
    pub channel: ChannelId,
    pub http: Arc<Http>,
    inner: Mutex<Inner>,
    /// Wakes SPTS's open request
    events_ready: Notify,
    /// Wakes the card editor
    card_dirty: Notify,
}

pub fn unix_now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs())
}

/// Counts an open request, also when SPTS drops the connection halfway.
struct OpenPoll(Arc<App>);
impl Drop for OpenPoll {
    fn drop(&mut self) {
        let mut inner = self.0.lock();
        inner.polls_open -= 1;
        inner.last_poll = Some(Instant::now());
    }
}

impl App {
    pub fn new(cfg: BridgeConfig, channel: ChannelId, http: Arc<Http>) -> Arc<Self> {
        let ids = config::load_ids(&cfg.channel_id);
        Arc::new(Self {
            cfg,
            channel,
            http,
            inner: Mutex::new(Inner {
                hub: Hub::default(),
                card: Card { msg: ids.card.filter(|n| *n > 0).map(MessageId::new), ..Default::default() },
                ids,
                discord_ready: false,
                bot_tag: String::new(),
                notice: None,
                events: VecDeque::new(),
                // Time based, so ids keep rising when the bridge restarts while SPTS runs on
                next_id: unix_now(),
                poll_turn: 0,
                polls_open: 0,
                last_poll: None,
                was_linked: false,
            }),
            events_ready: Notify::new(),
            card_dirty: Notify::new(),
        })
    }

    /// Never held across an await.
    pub fn lock(&self) -> MutexGuard<'_, Inner> {
        self.inner.lock().unwrap_or_else(|e| e.into_inner())
    }

    pub fn wake_card(&self) {
        self.card_dirty.notify_one();
    }

    /// Hands a command to SPTS. Presses on the card are silent: the card itself is the answer.
    pub fn send_command(&self, inner: &mut Inner, content: String, msg_id: Option<String>, silent: bool) {
        inner.next_id += 1;
        let id = inner.next_id;
        if silent {
            inner.hub.pending.push(Pending { id, effect: Effect::of(&content), sent: Instant::now() });
        }
        if inner.events.len() >= QUEUE_MAX {
            inner.events.pop_front();
        }
        inner.events.push_back(Event { id, content, msg_id, silent, at: Instant::now() });
        self.events_ready.notify_waiters();
    }

    /// Waits for commands. A newer request takes over from an older one, so a replaced copy of SPTS
    /// that still has a request open cannot take a press away from the running one.
    pub async fn wait_for_events(self: &Arc<Self>, wait: Duration) -> Vec<Event> {
        let (turn, first) = {
            let mut inner = self.lock();
            inner.poll_turn += 1;
            inner.polls_open += 1;
            if !inner.was_linked {
                inner.was_linked = true;
                inner.card.urgent = true;
                println!("[bridge] Roblox linked!");
            }
            (inner.poll_turn, inner.polls_open == 1)
        };
        let _open = OpenPoll(self.clone());
        if !first {
            self.events_ready.notify_waiters();
        }
        self.wake_card();
        let deadline = tokio::time::Instant::now() + wait;
        loop {
            // Registered before looking at the queue, so a press in between is not missed
            let ready = self.events_ready.notified();
            tokio::pin!(ready);
            ready.as_mut().enable();
            {
                let mut inner = self.lock();
                if inner.poll_turn != turn {
                    return Vec::new();
                }
                inner.drop_old_events();
                if !inner.events.is_empty() {
                    return inner.events.drain(..).collect();
                }
            }
            if tokio::time::timeout_at(deadline, ready).await.is_err() {
                return Vec::new();
            }
        }
    }

    pub fn hub_report(&self, st: crate::hub::HubState) {
        let mut inner = self.lock();
        let last = inner.hub.reported.result.as_ref().map_or(0, |r| r.id);
        let news = st.result.clone().filter(|r| r.id > last && inner.hub.pending.iter().any(|p| p.id == r.id));
        if let Some(r) = news {
            let plain = r.text.replace("**", "").replace('`', "").replace('\n', " · ");
            // A switch that did what it should already shows it; only refusals and other commands need words
            let obvious = inner.hub.pending.iter().any(|p| p.id == r.id && p.effect.as_ref().is_some_and(|e| e.visible_in(&st)));
            inner.notice = (!obvious).then(|| format!("{}: {plain}", r.title));
        }
        if inner.hub.report(st) {
            inner.card.urgent = true;
        }
        drop(inner);
        self.wake_card();
    }

    /// The card as an answer to a press; counts as shown.
    pub fn card_for_press(&self, inner: &mut Inner, old_layout: bool) -> Value {
        let parts = inner.draw();
        inner.card.shown = parts.clone();
        inner.card.edited = Some(Instant::now());
        inner.card.urgent = false;
        card::message(parts, inner.who(), unix_now(), old_layout)
    }

    pub fn card_to_post(&self, inner: &mut Inner) -> Value {
        inner.card.page = Page::Home;
        inner.notice = None;
        let parts = inner.draw();
        card::new_message(parts, inner.who(), unix_now())
    }

    pub fn card_posted(&self, inner: &mut Inner, id: MessageId) -> Option<MessageId> {
        let now = Instant::now();
        // Already pressed before Discord told us the id: keep what that press set
        let pressed = inner.card.msg == Some(id);
        let old = inner.card.msg.replace(id).filter(|o| *o != id);
        if !pressed {
            inner.card = Card { msg: Some(id), touched: Some(now), edited: Some(now), ..inner.card.forgotten() };
        }
        inner.ids.card = Some(id.get());
        config::save_ids(&inner.ids);
        old
    }

    /// The next edit, if one is due. Quick while you are looking, slow later, then only when the link changes.
    fn edit_due(inner: &mut Inner) -> Option<Edit> {
        let linked = inner.linked();
        if linked != inner.was_linked {
            inner.was_linked = linked;
            inner.card.urgent = true;
            println!("[bridge] Roblox {}", if linked { "linked!" } else { "disconnected" });
        }
        if inner.hub.expire(Instant::now()) {
            inner.notice = Some("Roblox did not answer, so nothing changed".into());
            inner.card.urgent = true;
        }
        let msg = inner.card.msg?;
        let since = |t: Option<Instant>| t.map_or(Duration::MAX, |t| t.elapsed());
        if inner.card.answering > 0 || inner.card.retry_at.is_some_and(|t| t > Instant::now()) {
            return None;
        }
        let every = match since(inner.card.touched) {
            t if t < Duration::from_secs(120) => Duration::from_secs(4),
            t if t < Duration::from_secs(900) => Duration::from_secs(20),
            _ => Duration::MAX,
        };
        if !inner.card.urgent && since(inner.card.edited) < every {
            return None;
        }
        if !inner.card.urgent && every == Duration::MAX {
            return None;
        }
        let parts = inner.draw();
        inner.card.urgent = false;
        if parts == inner.card.shown {
            return None;
        }
        let token = inner.card.token.as_ref().filter(|t| t.1.elapsed() < TOKEN_LIFE).map(|t| t.0.clone());
        let body = card::message(parts.clone(), inner.who(), unix_now(), false);
        Some(Edit { msg, token, parts, body, version: inner.card.version })
    }

    /// The only place that edits the card outside of a press. One edit at a time, always with the newest state.
    pub async fn keep_card_fresh(self: Arc<Self>) {
        loop {
            let _ = tokio::time::timeout(Duration::from_secs(1), self.card_dirty.notified()).await;
            let Some(Edit { msg, token, parts, body, version }) = Self::edit_due(&mut self.lock()) else { continue };
            let through_press = match &token {
                Some(t) => self.http.edit_original_interaction_response(t, &body, Vec::new()).await,
                None => self.http.edit_message(self.channel, msg, &body, Vec::new()).await,
            };
            let done = match through_press {
                Err(_) if token.is_some() => self.http.edit_message(self.channel, msg, &body, Vec::new()).await,
                other => other,
            };
            let mut inner = self.lock();
            if inner.card.msg != Some(msg) {
                continue;
            }
            match done {
                Ok(_) if inner.card.version == version => {
                    inner.card.shown = parts;
                    inner.card.edited = Some(Instant::now());
                }
                // A press answered while this edit was on its way: it may have been drawn over, so draw again
                Ok(_) => {
                    inner.card.shown = Vec::new();
                    inner.card.urgent = true;
                    drop(inner);
                    self.wake_card();
                }
                Err(e) if is_gone(&e) => {
                    inner.card = inner.card.forgotten();
                    inner.ids.card = None;
                    config::save_ids(&inner.ids);
                }
                Err(e) => {
                    eprintln!("[bridge] card edit failed: {e}");
                    inner.card.token = None;
                    inner.card.urgent = true;
                    inner.card.retry_at = Some(Instant::now() + Duration::from_secs(5));
                }
            }
        }
    }
}

/// The message was deleted.
pub fn is_gone(e: &serenity::Error) -> bool {
    matches!(e, serenity::Error::Http(h) if h.status_code().is_some_and(|c| c.as_u16() == 404))
}

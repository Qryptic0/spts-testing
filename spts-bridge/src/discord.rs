//! Messages and button presses coming from Discord.

use std::{sync::Arc, time::Instant};

use serde_json::{json, Value};
use serenity::{
    all::{
        ActionRowComponent, ComponentInteraction, ComponentInteractionDataKind, Interaction, InteractionId, Message, ModalInteraction, Ready,
    },
    async_trait,
    prelude::*,
};

use crate::{
    app::App,
    card::{self, Page},
};

const NOT_LINKED: &str = "Roblox is not connected. Start SPTS in the game with **Local Rust Bridge (Auto)** on, then try again.";

pub struct Handler {
    pub app: Arc<App>,
}

impl Handler {
    async fn respond(&self, id: InteractionId, token: &str, body: Value) {
        if let Err(e) = self.app.http.create_interaction_response(id, token, &body, Vec::new()).await {
            eprintln!("[bridge] answer to a press failed: {e}");
        }
    }

    /// Only the person who pressed sees this.
    async fn whisper(&self, id: InteractionId, token: &str, text: &str) {
        self.respond(id, token, json!({ "type": 4, "data": { "content": text, "flags": 64 } })).await;
    }

    /// Changes the card in the same answer that confirms the press, so there is one round trip instead of
    /// waiting for Roblox first. The command goes out before that answer.
    async fn press(&self, id: InteractionId, token: &str, msg: &Message, page: Option<Page>, command: Option<(String, bool)>) {
        let body = {
            let mut inner = self.app.lock();
            let now = Instant::now();
            inner.notice = None;
            inner.card.msg = Some(msg.id);
            inner.card.touched = Some(now);
            inner.card.token = Some((token.to_string(), now));
            inner.card.version += 1;
            inner.card.answering += 1;
            if let Some(p) = page {
                inner.card.page = p;
            }
            if let Some((cmd, silent)) = command {
                println!("[bridge] button -> {cmd}");
                self.app.send_command(&mut inner, cmd, None, silent);
            }
            self.app.card_for_press(&mut inner, !msg.embeds.is_empty())
        };
        self.respond(id, token, json!({ "type": 7, "data": body })).await;
        let mut inner = self.app.lock();
        inner.card.answering -= 1;
        drop(inner);
        self.app.wake_card();
    }

    async fn component(&self, comp: ComponentInteraction) {
        let picked = match &comp.data.kind {
            ComponentInteractionDataKind::StringSelect { values } => values.first().map(String::as_str),
            _ => None,
        };
        let (kind, rest) = comp.data.custom_id.split_once(':').unwrap_or(("", ""));
        if kind == "nav" {
            // "refresh" comes from cards posted before version 0.2
            return self.press(comp.id, &comp.token, &comp.message, Page::parse(rest), None).await;
        }
        if !self.app.lock().linked() {
            return self.whisper(comp.id, &comp.token, NOT_LINKED).await;
        }
        match (kind, rest, picked) {
            ("cmd", cmd, _) => self.press(comp.id, &comp.token, &comp.message, None, Some((cmd.into(), true))).await,
            // Posts its answer as a message of its own
            ("info", cmd, _) => self.press(comp.id, &comp.token, &comp.message, None, Some((cmd.into(), false))).await,
            ("pick", "hop", Some(max)) => {
                self.press(comp.id, &comp.token, &comp.message, None, Some((format!("!hop {max}"), true))).await
            }
            ("pick", "goal", Some(stat)) => {
                if let Some(form) = card::goal_form(stat) {
                    self.respond(comp.id, &comp.token, json!({ "type": 9, "data": form })).await;
                }
            }
            _ => self.whisper(comp.id, &comp.token, "This button is from an older card. Send `!` for a new one.").await,
        }
    }

    async fn form(&self, form: ModalInteraction) {
        let typed = form.data.components.iter().flat_map(|r| &r.components).find_map(|c| match c {
            ActionRowComponent::InputText(t) => t.value.as_deref(),
            _ => None,
        });
        let stat = form.data.custom_id.strip_prefix("goal:").filter(|s| card::GOAL_STATS.iter().any(|g| g.0 == *s));
        let (Some(stat), Some(typed), Some(msg)) = (stat, typed, form.message.as_deref()) else { return };
        let Some(target) = card::clean_target(typed) else {
            return self.whisper(form.id, &form.token, "That is not a number I understand. Try something like `250K`, `5M` or `30Qa`.").await;
        };
        if !self.app.lock().linked() {
            return self.whisper(form.id, &form.token, NOT_LINKED).await;
        }
        self.press(form.id, &form.token, msg, None, Some((format!("!goal {stat} {target}"), true))).await;
    }

    async fn post_card(&self, asked_by: &Message) {
        let body = self.app.card_to_post(&mut self.app.lock());
        match self.app.http.send_message(asked_by.channel_id, Vec::new(), &body).await {
            Ok(sent) => {
                let old = self.app.card_posted(&mut self.app.lock(), sent.id);
                self.app.wake_card();
                if let Some(old) = old {
                    let _ = self.app.http.delete_message(asked_by.channel_id, old, None).await;
                }
            }
            Err(e) => eprintln!("[bridge] could not post the card: {e}"),
        }
    }
}

#[async_trait]
impl EventHandler for Handler {
    async fn ready(&self, _ctx: Context, ready: Ready) {
        let tag = format!("@{}", ready.user.name);
        // Needed for edits through a press
        self.app.http.set_application_id(ready.application.id);
        {
            let mut inner = self.app.lock();
            inner.discord_ready = true;
            inner.bot_tag = tag.clone();
        }
        println!("[bridge] Connected to Discord as {tag}, watching channel {}", self.app.channel);
        println!("[bridge] Send ! in Discord to open the control card.");
    }

    async fn message(&self, _ctx: Context, msg: Message) {
        let text = msg.content.trim();
        if msg.author.bot || msg.channel_id != self.app.channel || !text.starts_with('!') || !self.app.cfg.allows(msg.author.id.get()) {
            return;
        }
        if matches!(text.to_lowercase().as_str(), "!" | "!menu") {
            return self.post_card(&msg).await;
        }
        let linked = {
            let mut inner = self.app.lock();
            let linked = inner.linked();
            if linked {
                self.app.send_command(&mut inner, text.to_string(), Some(msg.id.get().to_string()), false);
            }
            linked
        };
        if !linked {
            let _ = self.app.http.send_message(msg.channel_id, Vec::new(), &json!({ "content": NOT_LINKED })).await;
        }
    }

    async fn interaction_create(&self, _ctx: Context, interaction: Interaction) {
        let (id, token, channel, user) = match &interaction {
            Interaction::Component(c) => (c.id, c.token.clone(), c.channel_id, c.user.id),
            Interaction::Modal(m) => (m.id, m.token.clone(), m.channel_id, m.user.id),
            _ => return,
        };
        if channel != self.app.channel {
            return;
        }
        if !self.app.cfg.allows(user.get()) {
            return self.whisper(id, &token, "Only the owner of this hub can use these buttons.").await;
        }
        match interaction {
            Interaction::Component(c) => self.component(c).await,
            Interaction::Modal(m) => self.form(m).await,
            _ => {}
        }
    }
}

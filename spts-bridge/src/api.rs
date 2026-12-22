//! The local address SPTS talks to (127.0.0.1 only).

use std::{sync::Arc, time::Duration};

use axum::{
    extract::{Query, Request, State},
    http::StatusCode,
    middleware::{self, Next},
    response::{IntoResponse, Response},
    routing::{get, post},
    Json, Router,
};
use serde::Deserialize;
use serde_json::{json, Value};
use serenity::all::{Message, MessageId};

use crate::{
    app::{is_gone, App},
    config,
    hub::HubState,
};

type Shared = State<Arc<App>>;

pub fn router(app: Arc<App>) -> Router {
    Router::new()
        .route("/health", get(health))
        .route("/poll", get(poll))
        .route("/state", post(state))
        .route("/reply", post(reply))
        .route("/discord/send", post(send))
        .layer(middleware::from_fn_with_state(app.clone(), check_secret))
        .with_state(app)
}

async fn check_secret(State(app): Shared, req: Request, next: Next) -> Response {
    let secret = &app.cfg.bridge_secret;
    if !secret.is_empty() && req.headers().get("x-bridge-secret").and_then(|v| v.to_str().ok()) != Some(secret) {
        return (StatusCode::UNAUTHORIZED, Json(json!({ "ok": false }))).into_response();
    }
    next.run(req).await
}

async fn health(State(app): Shared) -> Json<Value> {
    let inner = app.lock();
    Json(json!({
        "ok": true,
        "version": env!("CARGO_PKG_VERSION"),
        "discordReady": inner.discord_ready,
        "botTag": inner.bot_tag,
        "channelId": app.cfg.channel_id,
        "robloxLinked": inner.linked(),
    }))
}

#[derive(Deserialize)]
struct PollQuery {
    wait: Option<u64>,
}

async fn poll(State(app): Shared, Query(q): Query<PollQuery>) -> Json<Value> {
    let events = app.wait_for_events(Duration::from_secs(q.wait.unwrap_or(12).min(25))).await;
    Json(json!({ "ok": true, "events": events }))
}

async fn state(State(app): Shared, Json(st): Json<HubState>) -> StatusCode {
    app.hub_report(st);
    StatusCode::OK
}

/// Fields only webhooks accept.
fn for_bot(mut payload: Value) -> Value {
    if let Some(o) = payload.as_object_mut() {
        o.remove("username");
        o.remove("avatar_url");
    }
    payload
}

fn answer(sent: serenity::Result<Message>, edited: bool) -> (StatusCode, Json<Value>) {
    match sent {
        Ok(m) => (StatusCode::OK, Json(json!({ "ok": true, "edited": edited, "id": m.id.get().to_string() }))),
        Err(e) => {
            eprintln!("[bridge] sending to Discord failed: {e}");
            (StatusCode::BAD_GATEWAY, Json(json!({ "ok": false, "error": e.to_string() })))
        }
    }
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct ReplyBody {
    payload: Value,
    #[serde(default)]
    reply_msg_id: Option<String>,
}

async fn reply(State(app): Shared, Json(body): Json<ReplyBody>) -> (StatusCode, Json<Value>) {
    let mut payload = for_bot(body.payload);
    if let (Some(id), Some(o)) = (body.reply_msg_id, payload.as_object_mut()) {
        o.insert("message_reference".into(), json!({ "message_id": id, "fail_if_not_exists": false }));
    }
    answer(app.http.send_message(app.channel, Vec::new(), &payload).await, false)
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct SendBody {
    payload: Value,
    #[serde(default)]
    live_edit: bool,
}

async fn send(State(app): Shared, Json(body): Json<SendBody>) -> (StatusCode, Json<Value>) {
    let payload = for_bot(body.payload);
    if body.live_edit {
        let old = app.lock().ids.live_report.filter(|n| *n > 0).map(MessageId::new);
        if let Some(id) = old {
            match app.http.edit_message(app.channel, id, &payload, Vec::new()).await {
                // Deleted by hand: post a new one below
                Err(e) if is_gone(&e) => {}
                other => return answer(other, true),
            }
        }
    }
    let sent = app.http.send_message(app.channel, Vec::new(), &payload).await;
    if let (true, Ok(m)) = (body.live_edit, &sent) {
        let mut inner = app.lock();
        inner.ids.live_report = Some(m.id.get());
        config::save_ids(&inner.ids);
    }
    answer(sent, false)
}

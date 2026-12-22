//! SPTS Bridge: connects SPTS in Roblox to Discord through a bot on your own computer.

mod api;
mod app;
mod card;
mod config;
mod discord;
mod hub;

use std::{net::SocketAddr, sync::Arc, time::Duration};

use serenity::{
    all::{ChannelId, GatewayIntents, HttpBuilder},
    client::ClientBuilder,
    http::Http,
};

/// Opening a new connection to Discord costs several times a normal request, so keep idle ones for longer
/// than the usual 90 seconds.
fn web_client() -> Result<reqwest::Client, String> {
    reqwest::Client::builder()
        .use_rustls_tls()
        .pool_idle_timeout(Duration::from_secs(350))
        .tcp_nodelay(true)
        .timeout(Duration::from_secs(20))
        .build()
        .map_err(|e| e.to_string())
}

fn discord_http(token: &str, client: reqwest::Client) -> Http {
    HttpBuilder::new(token).client(client).build()
}

async fn run() -> Result<(), String> {
    let cfg = config::load_or_create().map_err(|e| format!("Config error: {e}"))?;
    let channel = cfg.channel_id.parse().ok().filter(|n| *n > 0).ok_or("Invalid channelId in config.json")?;
    if cfg.allowed_user_id.is_empty() {
        println!("[bridge] Note: anyone who can write in the channel can control SPTS. Set allowedUserId in config.json to lock it to you.");
    }

    let addr = SocketAddr::from(([127, 0, 0, 1], cfg.port));
    let listener = tokio::net::TcpListener::bind(addr)
        .await
        .map_err(|e| format!("Port {} is taken (is the bridge already running?): {e}", cfg.port))?;

    // serenity wants an Http of its own to connect with. All our requests go through `app.http`,
    // and both share one set of open connections.
    let web = web_client()?;
    let connect = discord_http(&cfg.bot_token, web.clone());
    let http = Arc::new(discord_http(&cfg.bot_token, web));
    let intents = GatewayIntents::GUILD_MESSAGES | GatewayIntents::DIRECT_MESSAGES | GatewayIntents::MESSAGE_CONTENT;
    let app = app::App::new(cfg, ChannelId::new(channel), http);
    let mut client = ClientBuilder::new_with_http(connect, intents)
        .event_handler(discord::Handler { app: Arc::clone(&app) })
        .await
        .map_err(|e| format!("Failed to initialize Discord client: {e}"))?;

    println!("[bridge] Listening for SPTS on http://{addr}");
    tokio::spawn(Arc::clone(&app).keep_card_fresh());
    let router = api::router(app);
    tokio::select! {
        res = client.start() => res.map_err(|e| format!("Discord client error: {e}")),
        res = async { axum::serve(listener, router).tcp_nodelay(true).await } => res.map_err(|e| format!("Local server error: {e}")),
        _ = tokio::signal::ctrl_c() => {
            println!("\n[bridge] Shutting down...");
            Ok(())
        }
    }
}

#[tokio::main]
async fn main() {
    if let Err(e) = run().await {
        eprintln!("[bridge] {e}");
        std::process::exit(1);
    }
}

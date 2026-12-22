# SPTS Bridge (Rust Discord Companion Bot)

Ultra-lightweight companion bot (`~5–15 MB` RAM, `~0%` idle CPU) that replaces Discord REST polling with **real-time Discord Gateway WebSocket events** and **real clickable Discord buttons** for `spts-testing`.

## Setup (1 minute)
1. Run `spts-bridge.exe` (located at `target/release/spts-bridge.exe`).
2. On first run it asks for:
   - **Bot Token** (same token from `SPTS_Tekkit/_discord.json` — leading `Bot ` is stripped automatically)
   - **Channel ID** (the Discord channel where you want the dashboard & `!commands`)
   - **Allowed User ID** (recommended — locks buttons & commands to your Discord account)
3. In the [Discord Developer Portal](https://discord.com/developers/applications) for your bot, make sure **Message Content Intent** is turned **ON** (under *Bot*).
4. Run `spts_utility.lua` in Roblox as usual — it **auto-detects** `spts-bridge.exe` on `127.0.0.1:47821` and switches to instant buttons automatically. If you close `spts-bridge.exe`, the script automatically falls back to pure Luau REST polling.

## The control card
Send `!` in the channel. The card has five pages:

| Page | What it does |
|---|---|
| **Home** | Goal, main quest and next zone, the two main switches, pause and server hop |
| **Farm** | Farm switches and what to heal with |
| **Zones** | Time to each next zone, and staying in one zone |
| **Goal** | Set a goal by picking a stat and typing a number like `5Qi`, stop at the goal |
| **Stats** | Now, per hour and gained since start |

- A press changes the card right away and says *Sending to Roblox…* until SPTS confirms it. If SPTS refuses or does not answer, the card goes back and says why.
- The card refreshes every few seconds after you use it, more slowly after 2 minutes, and stops after 15 minutes. *Updated … ago* at the bottom shows how fresh it is. Press any page to wake it.
- All `!commands` still work.

## Files it writes
Next to `spts-bridge.exe` (or in the folder you start it from, if `config.json` is only there): `config.json` (your settings) and `bridge_state.json` (which messages to keep editing after a restart).

## Security
- Binds strictly to **`127.0.0.1`** (localhost only — never reachable from the internet).
- `config.json` is listed in `.gitignore` so your bot token is never committed to Git.
- Optional: set `"bridgeSecret"` in `config.json` if you want an `X-Bridge-Secret` header check.

## Build from source
```powershell
cargo build --release
```

`cargo test` checks the card against Discord's size limits. For tests against a stand-in for Discord, build with a patched `serenity`; the bridge itself has no option to send the token anywhere else.

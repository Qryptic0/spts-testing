# SPTS Bridge (Rust Discord Companion Bot)

Ultra-lightweight companion bot (`~5–15 MB` RAM, `~0%` idle CPU) that replaces Discord REST polling with **real-time Discord Gateway WebSocket events** and **real clickable Discord buttons** for `spts-testing`.

## Setup (1 minute)
1. Run `spts-bridge.exe` (located at `target/release/spts-bridge.exe`).
2. On first run it asks for:
   - **Bot Token** (same token from `SPTS_Utility_UI/_discord.json` — leading `Bot ` is stripped automatically)
   - **Channel ID** (the Discord channel where you want the dashboard & `!commands`)
   - **Allowed User ID** (recommended — locks buttons & commands to your Discord account)
3. In the [Discord Developer Portal](https://discord.com/developers/applications) for your bot, make sure **Message Content Intent** is turned **ON** (under *Bot*).
4. Run `spts_utility.lua` in Roblox as usual — it **auto-detects** `spts-bridge.exe` on `127.0.0.1:47821` and switches to instant buttons automatically. If you close `spts-bridge.exe`, the script automatically falls back to pure Luau REST polling.

## Security
- Binds strictly to **`127.0.0.1`** (localhost only — never reachable from the internet).
- `config.json` is listed in `.gitignore` so your bot token is never committed to Git.
- Optional: set `"bridgeSecret"` in `config.json` if you want an `X-Bridge-Secret` header check.

## Build from source
```powershell
cargo build --release
```

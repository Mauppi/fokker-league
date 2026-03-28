# Fokker League

`Fokker League` is a Godot 4.7 multiplayer word-league project built around an authoritative ENet server, a data-driven ruleset, and shared runtime paths for desktop clients, dedicated headless servers, and headless bot clients.

## Current MVP

- Authoritative host/join flow using Godot multiplayer APIs and `ENetMultiplayerPeer`
- Discord-style async rounds with shared letters, multi-word submissions, duplicate handling, and per-round score summaries
- Multiple host-selectable game modes: `Classic`, `Sprint`, `Duel`, and `Marathon`
- Language-aware letter pools and vocabulary support for English and Finnish
- Data-driven defaults in `data/presets/default_league.json`
- Headless server startup and headless client bot support from the same project
- Minimal desktop UI for menu, lobby, match, and results flows
- Focused test scripts for rules evaluation and round transitions

## Project Layout

- `scenes/bootstrap/` contains startup and screen routing
- `scenes/ui/` contains the client screens
- `scripts/core/` contains shared app state, CLI config, bootstrap, and screen routing
- `scripts/network/` contains ENet session and RPC handling
- `scripts/gameplay/` contains the rules engine and authoritative match flow
- `scripts/services/` contains dictionary loading, state helpers, and headless client automation
- `data/` contains rules presets and dictionary assets
- `tests/` contains headless script-based checks

## Local Run Modes

Run the desktop client:

```powershell
godot4 --path .
```

Run a dedicated headless server:

```powershell
godot4 --path . --headless -- --server --player-name=ServerHost --server-name=FokkerLeague --game-mode=marathon --language=finnish --vocabulary=common --port=7000 --auto-start --bot-count=2
```

Run a headless bot client:

```powershell
godot4 --path . --headless -- --headless-client --player-name=BotClient --connect=127.0.0.1 --port=7000
```

### CLI Flags

- `--server` starts the authoritative dedicated server path
- `--headless-client` starts an automated client that joins and submits words
- `--player-name=<name>` sets the local player/bot name
- `--server-name=<name>` sets the lobby name when hosting
- `--game-mode=<classic|sprint|duel|marathon>` sets the default mode
- `--language=<english|finnish>` sets the language-specific letter pool
- `--vocabulary=<name>` selects a vocabulary pack for the chosen language
- `--connect=<ip-or-host>` sets the server address for clients
- `--port=<number>` sets the server/client port
- `--preset=<res://path>` loads a different preset JSON
- `--max-players=<number>` overrides player cap
- `--rounds=<number>` overrides round count
- `--round-time=<seconds>` overrides round duration
- `--letters=<number>` overrides letters per round
- `--vowels=<number>` overrides vowels per round
- `--min-word-length=<number>` overrides the minimum accepted word length
- `--max-words=<number>` overrides max submitted words per round
- `--duplicate-policy=<zero_out_duplicates|allow_shared_words|penalize_duplicates>` overrides duplicate handling
- `--auto-start` auto-reads the host player and starts immediately on a dedicated server
- `--bot-count=<number>` adds simulated local bot players on the dedicated server

## Extending Rules

The current ruleset is intentionally data-driven:

- Match defaults live in `data/presets/default_league.json`
- Letter generation and scoring live in `scripts/gameplay/rules_engine.gd`
- Match progression lives in `scripts/gameplay/match_service.gd`
- Word validation lives in `scripts/services/dictionary_service.gd`

Built-in game modes currently behave like this:

- `Classic`: default league pacing with duplicate zero-out scoring
- `Sprint`: shorter rounds with a bonus for each scored word
- `Duel`: two-player focused settings with a longest-word bonus and shared words allowed
- `Marathon`: longer matches with more letters, more submissions, and a bingo bonus for using the full rack

Vocabulary packs currently available:

- `english/basic`
- `english/extended`
- `finnish/common`

To add a new league mode, start by duplicating the preset and then expand the rules engine or split it into rule-specific evaluators.

## Tests

Run the rules engine test:

```powershell
godot4 --path . --headless -s res://tests/rules_engine_test.gd
```

Run the match flow smoke test:

```powershell
godot4 --path . --headless -s res://tests/match_flow_test.gd
```

## Manual Smoke Test

1. Start one dedicated server with `--server`.
2. Launch two desktop clients or one desktop client plus one headless client.
3. Join the same lobby and ready up.
4. Try different host settings from the main menu: game mode, duplicate policy, language, letters, and word limits.
5. Start the match and submit overlapping words to confirm the selected duplicate behavior.
6. Verify standings update after each round and the match ends cleanly after the configured round count.

## Export Notes

- `export_presets.cfg` includes a desktop client preset and a Linux dedicated server preset.
- Dedicated servers in Godot 4 are expected to run in headless mode from the same project/runtime path.
- For local Windows server testing, you can also run the project with `--headless` directly even if your deployment target server export is Linux-based.

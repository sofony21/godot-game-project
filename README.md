# Eclipse: Peladra

This scene introduces the water part of the Eclipse world. Every part in this world survives through trading, swapping goods with one another, and the water part—Peladra—needs enough funds to complete each type of trade. The core idea is simple: collect coins and turn them into funds that can later be spent on trading. You play as a coin that gathers other coins along the way, cashing them in as you pass through the bank. Thieves try to knock away your coins, and a fiery pit waits below the path.

## Editing the level

- Open `Main.tscn`. Coins, wallets, safes, platforms, pits and portals are editable instances under `Level/Coins`, `Wallets`, `Safes`, `Platforms`, `Pits` and `Portals`; move them independently.
- Add or remove an item by duplicating its matching reusable scene (for example `CoinBlue.tscn` or `Wallet_Flying.tscn`) into its container. Coins are not children of platforms.
- Resize platforms with `width_tiles`. Resize pits with `width_tiles`; keep their left and right linked ground segments. The pit width also sets its fire and death area.
- The level alternates flat stretches and platform stretches. Move the `Flat_1`, `Platforms_1`, `Flat_2` and following markers under `Level/StretchMarkers` to plan the order; editor-placed items remain independent.
- Move `Level/StartPoint` to change where the opening swim ends. Adjust `INTRO_DURATION` in `scripts/game_config.gd` to change its duration.
- Platforms use whole 64-pixel grid units through `width_tiles`. Their 50-pixel visual layer and one-way collision share `GROUND_TOP_THICKNESS` with the ground in `scripts/game_config.gd`.
- The map has 32 coins, including one blue and one red special. Keep `MAP_COIN_COUNT`, `MAP_GOLD_COIN_COUNT`, and special coin counts in `scripts/game_config.gd` aligned with the editor-placed instances. The bank goal is $100.
- Safes show editor warnings if their collision bounds overlap another object or if the final portal clearance is too small.
- Ground runs are continuous between pits. Each pit uses even whole 64-pixel grid units; its editor warning reports any edge mismatch.
- Grid snap is enabled at 4 pixels in the 2D editor. Toggle it with **Shift+G**.
- Leave the locked `Level` manager, `Ground`, `GroundDecorations`, `Hero`, `Camera2D`, `BackgroundLayers` and `UI` nodes in place. Shared gameplay values live in `scripts/game_config.gd`.

# BS Garage System

**Author:** Brevix Scripts  
Premium purple & black FiveM garage and impound system with automatic SQL setup (**ESX / QBCore / QBox / Standalone**).

## Features
- **Automatic SQL Setup** – No manual `.sql` import required. Tables (`bs_garage_vehicles`, `bs_garage_logs`) are automatically created and migrated on startup, and existing `owned_vehicles` / `player_vehicles` entries are synced automatically.
- **Configurable Interaction** – Switch between `Config.Interaction = 'textui'` (NPC + custom `[E]` prompt) and `'target'` (NPC + `ox_target`).
- **Full Tuning & Condition Persistence** – Saves all `ox_lib` vehicle properties (engine, brakes, transmission, suspension, armor, turbo, xenon, neon, colors, visual mods), fuel, engine health, and body health.
- **Trunk & Glovebox Persistence** – Saves and restores `ox_inventory` trunk and glovebox items with duplication protection, and displays stored items for `qb-inventory` / `ps-inventory` / `lj-inventory`.
- **Showroom Purple/Black NUI** – Custom BS logo branding, search, custom sort dropdown, filters, vehicle nicknames, garage transfers, GPS locator, impound lot, and toast notifications.

## Installation
1. Place the `bs_garage` folder into your server's `resources` directory.
2. Ensure the dependencies start before `bs_garage` in `server.cfg`:
   ```cfg
   ensure oxmysql
   ensure ox_lib
   ensure bs_garage
   ```
3. Start the server — the database tables will be created automatically.

## Interaction Mode (`config.lua`)
```lua
Config.Interaction = 'textui'
```
Set to `'textui'` for NPC + `[E]` key or `'target'` for NPC + `ox_target`.

## Custom Vehicle Images
Drop custom vehicle images into `html/images/` named after the lowercase spawn name (`.png`, `.webp`, or `.jpg` — e.g. `html/images/rs6.png`). Local images are loaded first; if none is found, the UI falls back to the default FiveM vehicle preview or an icon.

## Commands & Exports
- Admin command: `/bsgiveveh [playerId] [model] [car|boat|air]`
- Server exports:
  - `exports.bs_garage:AddVehicle(identifierOrSource, model, plate, props, garage, category)`
  - `exports.bs_garage:ImpoundVehicle(plate)`
  - `exports.bs_garage:GetVehicle(plate)`
  - `exports.bs_garage:GetPlayerVehicles(identifier)`
- Client exports:
  - `exports.bs_garage:OpenGarage(garageId)`
  - `exports.bs_garage:OpenImpound(impoundId)`
  - `exports.bs_garage:IsOpen()`

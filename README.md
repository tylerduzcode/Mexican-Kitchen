# Abuela's Kitchen

A cozy, funny Roblox cooking game about learning to cook authentic Mexican food from Abuela,
then running your own taco stand with friends.

## First playable version

- **Abuela's kitchen.** You spawn inside her house on your own plot.
- **Chapter 1: Learning from Abuela.** Three lessons (Tacos, Quesadillas, Horchata), each one:
  *Abuela demonstrates → you practice → you prove it* in a timed test with a quality bar
  (e.g. 3 tacos in 90 s with onion, cilantro, lime and salsa → recipe + 💰100).
- **Cooking minigames.** Timing bars (tortilla, meat, flip), topping picks and a pour meter, scored 0–100.
- **Your first food stand.** Unlocks when you graduate; customers walk up and order.
- **Customers.** Regulars, impatient ones and food critics, each with patience, tips and lines.
- **Money, XP and upgrades.** Better grill, tortilla press, extra tables, papel picado, macetas,
  vitrolero, plus aprons.
- **Saving.** DataStore `AbuelasKitchen_v1`.
- **Co-op.** Friends join your crew at your gate automatically; anyone else asks and you accept.
  Helpers earn rewards and give the owner a cut and bonus tips.

Abuela stays around after the tutorial with tips and food facts.

## Progression

A fast early loop: every few minutes there is something new to buy, and each purchase changes
what you see or how you play.

- **Paid lessons.** Abuela pays for every practice dish (💰20), the first taste of each lesson
  (💰15) and every test dish (💰10), so the first upgrades come within minutes.
- **19 upgrades in 4 groups** (Tienda → Mejoras):
  - *Cocina:* espátula, better grill, vitrolero, tortilla press, a second comal.
  - *Comedor:* chairs, papel picado, extra tables, macetas, string lights, a piñata, mariachi.
  - *Puesto:* tip jar, ¡ABIERTO! sign, family table, bigger tip jar, tourist guide.
  - *Mascotas:* a pet house for a second pet.
- **Pets.** Chihuahua, cat, xoloitzcuintle, macaw and axolotl. Each follows you and gives a
  bonus to tips, XP or coins.
- **New customers.** Families (3 dishes, pay more) and tourists (big tips) once you buy
  their upgrade.
- **Tip jar.** Fills with coins while your crew is at the stand; walk up to collect.
- **Metas.** 13 goals with tiers (dishes served, perfect dishes, critics, families, pets…),
  each claimed in the Tienda for coins and XP.
- **The 🛒 Tienda button** shows a badge with how many things you can buy or claim right now.

## Layout

| Path | Studio location |
|---|---|
| `src/shared/Config.luau` | `ReplicatedStorage.AbuelaShared.Config` (all tuning: recipes, lessons, upgrades, prices) |
| `src/server/Main.server.luau` | `ServerScriptService.AbuelaServer.Main` |
| `src/server/Services/*.luau` | `ServerScriptService.AbuelaServer.Services` |
| `src/client/AbuelaClient.client.luau` | `StarterPlayer.StarterPlayerScripts.AbuelaClient` |
| `tools/BuildWorld.luau` | Run once in the Studio command bar to (re)build the plots and the city |
| `tools/ZFightCheck.luau` | Z-fighting detector: lists visible parts with overlapping coplanar faces (see below) |

The server is authoritative: it owns cooking sessions, validates scores and toppings, and
computes every reward and purchase.

## Setup

1. Open the place in Studio and run `tools/BuildWorld.luau` in the command bar (it rebuilds
   `Workspace.Plots` and `Workspace.City`: a Mexico City–inspired downtown, the Periférico ring
   road, colonias out to the mountains, and the volcanoes). `City` is set to
   `ModelStreamingMode = Persistent`, because with streaming on, clients would otherwise only
   load the blocks near the player and the rest of the map would look empty.
2. Sync the scripts with Rojo (see below).
3. For saving to work in Studio: **Game Settings → Security → Enable Studio Access to API Services**.
4. Press Play.

## Dev workflow (Rojo)

The repo is the source of truth for every script. Studio holds only the world (`Workspace`).

1. Install Rojo 7.7.1 (`rokit install`, using the pinned `rokit.toml`) and the Rojo Studio plugin (`rojo plugin install`).
2. From the repo root, run `rojo serve` (it reads `default.project.json` and listens on port 34872).
3. In Studio, open the Rojo plugin and click **Connect**.
4. Edit `.luau` files in the repo. Changes appear in Studio within about a second. Don't edit
   synced scripts in Studio, because Rojo overwrites them.
5. Press Play to test, then commit and push from the repo. Use Ctrl+S in Studio only to save world changes.

## Z-fighting check

Two parts whose faces lie in the same plane flicker in game. `tools/ZFightCheck.luau` finds them.
Paste it into the Studio command bar to check the world. To include the runtime decor and
pets, run it on the server during Play with every upgrade unlocked. It returns
`(count, report)`; fix what it lists and run it again until it reports 0 pairs.

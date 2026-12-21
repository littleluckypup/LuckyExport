# LuckyExport

A comprehensive character & account exporter for **World of Warcraft: Forever** (Patch 1.60.1) with a **built-in in-game Visual Viewer** and a **100% offline HTML dashboard**.

Export clean **Markdown** (great for AI session planning, gear advice, or sharing builds), **Full JSON**, or drop your `SavedVariables/LuckyExport.lua` straight into the browser viewer to inspect every character on your account at once.

---

## Features

- **Full First + Last Name Support:** Properly reads WoW: Forever's first name and surname so alts sharing a first name never collide in `SavedVariables`.
- **33 Exportable Data Categories:**
  - **Character & Combat:** Overview, `/played`, XP & Rested XP, ruleset tag, full stats, spell resistances, active buffs, and cooldowns.
  - **Gear & Build:** Equipped gear with rarity, iLvl, compact Forever healing/spell tags (`+13 Heal / +4 SP`), enchants, gems, saved Equipment Sets, Talents & Dual Spec loadouts, **WoW: Forever Legacy Traits** (accurate shared-pool point count), Riding/Travel forms, and utility spells.
  - **Quests, World & PvP:** Active quest log with objectives, completed quest IDs, Reputations, unlocked Flight Paths, All-Zone Exploration Map, PvP Rank & Honor, Achievements & Legacy Challenges, and Earned Titles.
  - **Inventory & Economy:** Bags (with Vendor & optional **Auctionator** valuation + `[BoE]` tags), Personal & Warband Banks, multi-tab Guild Bank, Mailbox, Auction House listings, and Currencies.
  - **Professions, Camp & Collections:** Skill ranks, specializations, cached known recipes, **Campsite Blueprints** (learned vs. missing for your professions), Mounts, Pets, Toys, and Wardrobe/Transmog summary (including illusions & sets).
  - **Account-Wide Tracking & UI Backup:** Account Roster with combined **Total Gold** and **Total `/played`**, Cross-Alt Materials & BoE Ledger, saved Macros, slotted Action Bar abilities, and enabled AddOns.
- **Built-In In-Game Viewer (`/le view`):** Browse and filter any character stored in `LuckyExportDB` across 6 tabs without logging over.
- **Safe Snapshot Protection:** Captures debounced live snapshots out of combat and guards against logout teardown zeros/wipes when switching alts.
- **Offline HTML Viewer (`docs/index.html`):** Local-first, zero-tracking browser dashboard supporting `LuckyExport.lua`, JSON, and Markdown—plus a 33-checkbox AI Export Builder to copy or download `.md`/`.json` files.

---

## Installation

### From CurseForge (Recommended)
Install **LuckyExport** via the CurseForge App or download the latest release ZIP from CurseForge and extract the `LuckyExport` folder into:
```text
_forever_\Interface\AddOns\LuckyExport\
```

### From GitHub
1. Download the latest release ZIP from the **Releases** page (or clone this repository into `_forever_\Interface\AddOns\LuckyExport\`).
2. Restart WoW: Forever and verify `LuckyExport: Loaded v1.5.8 (<Character Name>)` appears in chat.

---

## Slash Commands & Controls

| Command / Action | Description |
|---|---|
| `/le` or `/luckyexport` | Open or close the Export Window (Markdown / Full JSON + 33 section toggles) |
| `/le view` | Open or close the built-in 6-tab In-Game Visual Viewer |
| `/le save` | Capture a full snapshot and reload UI to flush `LuckyExport.lua` to disk |
| `/le played` | Request and cache `/played` time for the current character |
| `/le status` | Print cache status for Bank, Guild Bank, Mailbox, AH, Flight Paths, Recipes, and Alts |
| `/le ruleset <tag>` | Set an optional ruleset tag (`Normal`, `PvP`, `RP`, `Hardcore`, or `clear`) |
| `/le minimap [show\|hide\|reset]` | Toggle, show, hide, or reset the minimap button position |
| `/le diag` | Print raw Toy Box & Wardrobe diagnostic counts to chat |

**Minimap Button:**
- **Left-Click:** Open Export Window
- **Shift + Left-Click:** Open In-Game Visual Viewer
- **Right-Click:** Save Full Snapshot & Reload UI
- **Shift + Right-Click:** Hide Minimap Button
- **Left-Drag:** Move around round or square minimaps

---

## Using the Offline HTML Viewer

Open `docs/index.html` locally in any browser (or via GitHub Pages if enabled on this repo) and drag-and-drop:
```text
_forever_\WTF\Account\<YOUR_ACCOUNT>\SavedVariables\LuckyExport.lua
```
Everything is parsed 100% locally in your browser—no data ever leaves your computer.

> **First-Time Cache Tip:** WoW only streams Bank, Guild Bank, Mailbox, Auction House listings, Flight Paths, and Profession Recipes to the client when you open those windows. Open each window once per character (and run `/played` once if needed) so LuckyExport caches them automatically.

---

## Other Addons by LittleLuckyPup

Check out my other mods on CurseForge: [curseforge.com/members/littleluckypup/projects](https://www.curseforge.com/members/littleluckypup/projects)

- **Lucky Catch** — WoW: Forever fishing HUD & 5-tab reference guide
- **Lucky Gavel** — Animated gavel sale popups, mailbox payout bars & AH craft profit ledger
- **AH Tab Resizer** — Live resizer for bottom Auction House tabs
- **Lucky Portraits** — Custom reactive player portraits for shapeshifts, stances & combat

---

## License

MIT License — see [LICENSE](LICENSE) for details.

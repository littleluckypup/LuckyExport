# CurseForge Listing Copy — LuckyExport

## Short Summary (CurseForge Summary Box — max ~255 chars)
Comprehensive WoW: Forever character & account exporter (Markdown, JSON & SavedVariables) with a built-in 6-tab in-game viewer, cross-alt materials/gold/played ledger, Campsite Blueprints tracker, and offline HTML dashboard.

---

## Full Project Description (Paste into CurseForge Description)

**LuckyExport** captures nearly everything World of Warcraft: Forever exposes to Lua into clean **Markdown**, **Full JSON**, or `SavedVariables/LuckyExport.lua`—and lets you browse every character on your account right inside WoW or in a 100% offline HTML dashboard.

Whether you want to paste a compact character summary into an AI chat for gear/quest planning, audit crafting materials across alts, or keep a complete backup of your roster, LuckyExport handles it automatically without logout data wipes.

### Key Features
- **Full First + Last Name Support:** Reads both WoW: Forever name fields so characters sharing a first name stay cleanly separated.
- **Built-In In-Game Viewer (`/le view`):** Searchable 6-tab dashboard inside WoW with `<` / `>` alt switching, clickable Account Roster, quality-colored gear, and live filtering.
- **Account Roster Totals:** Tracks combined **Total Gold** and **Total `/played`** across all saved characters, plus a **Cross-Alt Materials & BoE Ledger**.
- **Complete Character Snapshot (33 Toggleable Sections):**
  - Overview, XP/Rested XP, `/played`, ruleset tag, combat stats, spell resistances, active buffs & cooldowns
  - Equipped gear with rarity, iLvl, compact healing/spell tags, enchants, gems & saved Equipment Sets
  - Talents, Dual Spec/saved loadouts, **WoW: Forever Legacy Traits**, Riding/Travel spells & utility spells
  - Active quest log, completed quest IDs, Reputations, unlocked Flight Paths, All-Zone Exploration Map, PvP Rank & Honor, Achievements & Legacy Challenges, and Earned Titles
  - Bags (with Vendor & optional **Auctionator** valuation + `[BoE]` tagging), Personal/Warband Banks, multi-tab Guild Bank, Mailbox, Auction House listings & Currencies
  - Professions, specializations, cached recipes, **Campsite Blueprints** (learned vs. missing), Mounts, Pets, Toys, Wardrobe/Transmog summary, Macros, Action Bars & enabled AddOns
- **Safe Snapshot Architecture:** Live debounced out-of-combat auto-snapshots and teardown guards so switching alts never overwrites cached gold, bags, mail, or auctions with zeros.
- **Draggable Minimap Button:** Left-Click for Exporter, Shift+Left-Click for In-Game Viewer, Right-Click to Save & Reload, Shift+Right-Click to hide (`/le minimap` to toggle).

### Slash Commands
- `/le` — Open the Exporter window (Markdown / Full JSON + All On / Compact presets)
- `/le view` — Open the built-in In-Game Visual Viewer
- `/le save` — Save a full snapshot and reload UI to flush `LuckyExport.lua` to disk
- `/le played` — Request and cache `/played` time
- `/le status` — Show cached status for Bank, Guild Bank, Mailbox, AH, Flight Paths, Recipes, and Alts
- `/le ruleset <tag>` — Set an optional ruleset tag (`Normal`, `PvP`, `RP`, `Hardcore`, or `clear`)
- `/le minimap [show|hide|reset]` — Toggle or reset the minimap button

### Companion Offline HTML Viewer
Grab the standalone offline HTML viewer (`docs/index.html`) from the [GitHub repository](https://github.com/LittleLuckyPup/LuckyExport) and drop `_forever_\WTF\Account\<YOUR_ACCOUNT>\SavedVariables\LuckyExport.lua` onto it for an 8-tab browser dashboard and customizable AI Export Builder—100% local and private.

### Check Out My Other Mods on CurseForge!
- [All Projects by LittleLuckyPup](https://www.curseforge.com/members/littleluckypup/projects)
- [Lucky Catch](https://www.curseforge.com/wow/addons/lucky-catch) — Fishing HUD & 5-tab WoW: Forever reference guide
- [Lucky Gavel](https://www.curseforge.com/wow/addons/lucky-gavel) — Animated gavel sale popups, mailbox payout bars & AH craft profit ledger
- [AH Tab Resizer](https://www.curseforge.com/wow/addons/ah-tab-resizer) — Live bottom Auction House tab resizer
- [Lucky Portraits](https://www.curseforge.com/wow/addons/lucky-portraits) — Custom reactive player portraits

---

## Suggested CurseForge Categories
- **Primary Category:** Miscellaneous (or Interface Enhancements / Bags & Inventory)
- **Additional Categories:** Guild, Professions, Quests & Leveling, Roleplay
- **Game Version:** World of Warcraft: Forever (1.60.1)

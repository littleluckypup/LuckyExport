# Changelog

## v1.5.8 — 2026-12-21
Initial public release for **World of Warcraft: Forever** (Patch 1.60.1).

### Highlights
- **Comprehensive Character & Account Exporter:** Captures character overview (full First + Last name, guild, hearthstone, XP/Rested XP, `/played`, ruleset tag), combat stats & spell resistances, active buffs, equipped gear with compact stat/enchant/gem tags, saved equipment sets, talents & Dual Spec loadouts, WoW: Forever Legacy traits, riding & class travel spells, PvP rank & honor, professions/specializations/recipes, Campsite Blueprints, active cooldowns, utility spellbook highlights, instance lockouts, active & completed quests, all-zone exploration map, reputations, currencies, collections (mounts/pets/toys), Wardrobe/Transmog summary, earned titles, achievements & Legacy challenges, and interface backups (macros, action bars, enabled addons).
- **Event-Cached Storage & Cross-Alt Ledger:** Automatically caches Bags (with Vendor & optional Auctionator valuation + `[BoE]` tagging), Personal & Warband Banks, multi-tab Guild Bank, Mailbox, Auction House listings, Flight Paths, and Profession Recipes—plus aggregates materials and unbound BoE gear across every character on your account.
- **Built-In In-Game Visual Viewer (`/le view`):** Searchable 6-tab dashboard inside WoW with quick `<` / `>` alt switching, clickable Account Roster (including per-alt and total Gold + `/played`), and one-click switching between Exporter and Viewer.
- **Offline HTML Viewer (`docs/index.html`):** Drag-and-drop `SavedVariables/LuckyExport.lua`, Full JSON, or Markdown exports for an 8-tab local browser dashboard and customizable 33-section AI Export Builder (Markdown or JSON).
- **Safe Snapshot Architecture:** Live debounced out-of-combat auto-snapshots, session-locked character identity, logout teardown guards (for gold, level, bags, and character fields), and server-response guards on Mailbox and Auction House opens so switching alts never wipes cached data.
- **Draggable Minimap Button & Controls:** Uses WoW's native Vehicle Exit icon with left-click (Exporter), Shift+Left-Click (In-Game Viewer), right-click (Save & Reload), Shift+Right-Click (Hide), and `/le minimap` toggle.

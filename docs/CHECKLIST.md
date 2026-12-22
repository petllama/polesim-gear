# In-game checklist — PoleSim Gear 1.1.1

**1.1.1 over 1.1.0:** No new addon files (`/reload` is enough when updating from 1.1.0; a full game restart is still required if updating from 1.0.3 or earlier):
- **Minimap Button Collectors (EllesmereUI / HidingBar / Addon Compartment):** Detached the minimap Weight Type & Equip Best popup into `UIParent` screen coordinates at `FULLSCREEN_DIALOG` strata so auto-hiding minimap drawers no longer close the menu before you can click an equip option, raised the BoE confirmation dialog above drawers, and enabled right-clicking PoleSim Gear in the Addon Compartment to open the menu at the cursor.
- **Slash Command `/psg equip`:** Added `/psg equip [main | off | quest | dps | heal | tank]` as a direct and macroable fallback for equipping best bag gear.
- **One-Time Notice:** Decoupled the leveling-weights notice from the addon version string so players who already dismissed the 1.1 notice won't see it again on 1.1.1 or future updates unless the notice itself changes.

**1.1.0 over 1.0.3:** **FULL GAME RESTART required** (adds `BestEquip.lua`, `RecordContext.lua`, `RecordEvents.lua`, and `RecordPower.lua`; `/reload` won't load new files). Major pre-60 leveling weights overhaul, cross-role Questing tooltips, and one-click Equip Best from Bags (Level 60 Dungeon and Raid weights are unchanged):
- **Pre-60 Leveling Weights Overhaul (all classes):** Rebuilt **Dungeon DPS** (20 specs) with a sustained multi-pull dungeon model so casters and hunters properly value Intellect, Spirit, and MP5 instead of stacking Stamina and going OOM; updated **Dungeon Healing** (13 specs) for sustained leveling pulls (`MP5 > Intellect > Spirit > +Healing`); updated **Questing** (20 DPS specs) to blend solo pace with dungeon capability, fix Warrior and Rogue Stamina vs. Spirit survivability, and keep Hunter and Enhancement secondary mana stats behind primary damage stats.
- **Equip Best from Bags:** Added an **Equip Best** button to `/psg`'s bottom `Equipped gear` bar (left-click equips for your current view; right-click picks any main-spec mode or off-spec; hover previews swaps) plus an **Equip Best from Bags** section on the minimap right-click menu. Already-bound upgrades equip immediately out of combat; unbound Bind-on-Equip (BoE) upgrades open a confirmation dialog before binding.
- **Cross-Role Questing Tooltips:** Hovering items while leveling in Questing mode now shows `Dungeon DPS` and `Dungeon Healing` comparison checks alongside health/mana tradeoff flags (warnings never alter scores).
- **Recorder v2:** Expanded optional dungeon group observations; existing volunteers are asked once for fresh consent while prior refusals stay off, and older recordings remain exportable.

**1.0.3 over 1.0.2:** No new addon files. `/reload` is enough when updating from 1.0.2.
- **DaylightUI:** The upgrades panel now follows DaylightUI's auction house window. Click an upgrade to search by name on the Buy tab. Check the suffix and price before buying.
- **Support:** Open `/psg` → Settings → Support / Discord to copy the Polestar Discord invite.

**1.0.2 over 1.0.1:** No new addon files. `/reload` is enough when updating from 1.0.1.
- **Tanks:** Dungeon and raid stat weights now use simulated threat alongside survival. Protection Paladins benefit from corrected Righteous Fury and multi-target spell usage. A gear score percentage is not a percentage change in threat or survival.
- **Gear and consumables:** Refreshed affected DPS weights, tank and DPS consumables, item effects and set bonuses. Some raid effects are not yet modeled, and tank proc scores remain estimates.
- **Gear Plan:** Added 14 Phase 1 raid items. They appear under Raids without a named boss until drop sources are confirmed.
- **Upgrade arrows:** If the game reports an equipped item but hasn't loaded its link or details, comparisons for that slot now wait instead of treating it as empty. When the game omits Armor, the addon uses its item data and retries the read. This applies to main and secondary spec arrows.

**1.0.1 over 1.0.0:** No new files: `/reload` is enough when updating from 1.0.0.
- **Open World Questing:** Updated stat weights for Enhancement Shamans and Beast Mastery Hunters across all six level bands. Gear scores and upgrade recommendations may change.
- **Dungeon Tank:** Updated tank weights for Bear Druids, Protection Paladins and Protection Warriors across all six level bands. Raid weights are unchanged.
- **Recorder:** At level 60, where kills grant no XP, the Recorder now uses death and party kill events and falls back to loot in some fights. It checks for duplicate events and player deaths, but kill counts are still estimates when the game hides enemy identities.

**1.0.0 over 0.9.6:** **FULL GAME RESTART required** (new files `Consumables.lua`, `Data/Consumables.lua`, `TabConsumables.lua`; `/reload` is not enough). Major 1.0.0 release featuring simulated Consumables across all 7 modes, Phase 1 Raid Loot (`1.60.1.71346`), full Set Bonus scoring & BiS optimization, and Gear Plan / QoL upgrades:
- **Simulated Consumables (all 7 modes):** New **Consumables** tab with a **Best by Slot** prep checklist covering flasks, elixirs, food, scrolls, weapon imbues, and utility consumables across all 7 weight modes (`Open World Questing`, `Dungeon DPS`, `Dungeon Healing`, `Dungeon Tank`, `Raid DPS`, `Raid Healing`, `Raid Tank`). Includes consumable tooltips with score gains, a dedicated **AH Consumables** scanner with a **Min gain** filter, `+#` score badges across bags, bank, crafting, merchants, mail, loot, and quest rewards, **`Hyjal / Barrow Deeps`** zone tags, and an **`Event: Off/On`** seasonal toggle.
- **Phase 1 Raid Loot (`1.60.1.71346`) & Clean PvE Database:** Added **+391 Phase 1 items** and **300+ delta-simmed procs/relics** (including newly scored pre-raid relics and trinkets). Enforces a strict **Phase 1 gate** (no AQ/Naxx/MC/P2+ leaks), filters out PvP items and PvP sets, strips QA/DNT/placeholder items, and adds a **Raids** source filter (`p1_raid` drops plus Onyxia's Head quests gated behind Raids).
- **Set Bonuses (Option A + Option B):** Live **worn-aware marginal complete/break set-bonus math** (Option A) across tooltips, upgrade arrows, Auction House scans, equip prompts, and Gear Plan comparisons, paired with a **from-scratch set-bundle BiS optimizer** (Option B) across **66 Phase 1 PvE sets** (T0.5, Devilsaur, Tier 1, etc.).
- **Gear Plan & QoL:** Added a **`"Level 60 (Endgame)"` Look Ahead** preview for leveling characters, switched Gear Plan to **straight BiS by default** (`preferQuest` opt-in in Settings, automatically suppressed at 60/endgame), added **dual-ring tooltip comparison**, and refreshed weights with the **Dec 8–9 WoW: Forever hotfixes** (Hunter/Warlock pets, Summon Hawk, Undead Touch of the Grave, and Judgement of Wisdom in Raid DPS).

**0.9.6 over 0.9.5:** No new files: `/reload` is enough. Localized combat XP parser hotfix:
- **Fixed `Record.lua:533: invalid capture index` on localized WoW clients (Issue #2):** Replaced the regex-chained `COMBATLOG_XPGAIN_*` conversion in `Record.ParseXP` with a proper tokenizing converter (`Record.XPPattern`) that handles standard (`%s`/`%d`), positional (`%1$s`/`%2$d`), and reordered format placeholders, literal `%%`, and Lua pattern metacharacters, capturing only argument 2 (total XP gained) so non-English clients no longer throw a Lua error on mob kills (thanks @Syntax555!).

**0.9.5 over 0.9.4:** No new files: `/reload` is enough. Full 28-spec questing weights refresh (Dec 4–7 WoW: Forever hotfixes + Spirit/Stamina accuracy overhaul) and Dual-Wield Off-Hand Auction House QoL:
- **Dual-Wield Off-Hand Auction Upgrades QoL (Rogue & Fury Warrior):** Fixed one-handed weapons (`INVTYPE_WEAPON`) in the Auction Upgrades panel always being labeled `Main hand` even when scored for the off hand. Fast off-hand daggers/weapons and Assassination/Subtlety non-daggers now display **`Off hand`**, compare against your worn off-hand weapon in the hover card, and populate **`Off hand (N)`** in the Slot filter dropdown. One-handers that upgrade *both* hands show their bigger hand once in `All slots` (with an `Also upgrades Off hand / Main hand` line on hover) while appearing in *both* `Main hand` and `Off hand` filters with each hand's own score, gain, and `Gain/g`. Fury Warriors wearing a two-hander also pair two one-handers together as a weapon set.
- **Spirit, Stamina & Tank Questing Overhaul (all 28 specs re-simmed):** Fixed three simulation biases identified from 132 player recordings — switched zero-rest/zero-death cliff stats (`Spirit`, `Stamina`, `Intellect`, `Armor`, `Health`, `Mana`) to forward-difference marginal valuation, removed phantom sit-down meal overhead on fully bandaged pulls, and aligned tank questing multi-mob pull mixes (`42%` multi-mob on Protection Warrior, Protection Paladin, and Feral Bear) with real player data. Eliminates inflated Spirit/Stamina weights across melee and tanks (e.g., Prot Warrior Spirit `1.0 -> 0.03–0.10`, Combat Rogue Spirit `1.6 -> 0.23–0.32`, Arms/Fury Warrior Spirit down 60–70%, Enhancement Shaman Stamina `1.4 -> 0.26–0.35`).
- **December 4–7 WoW: Forever Class Tuning (`build 1.60.1.71309`):** All 28 specs re-simmed with the latest Rogue (Eviscerate, Garrote, Rupture, Poisons, Mutilate MH-first, Hemorrhage, Aggression, DW Spec, Boot Knife, Death Mark), Druid (Lacerate, Natural Reaction, Thick Hide, tank threat), Paladin (Righteous Fury, Seal/Judgement of Faith, Holy Shock, Oath of Light), Priest (Shadow Weaving, Improved Mind Flay), Shaman (Call of Thunder, Lightning Mastery, Maelstrom), and Hunter (Arcane Shot) hotfixes.

**0.9.4 over 0.9.3:** No new files: `/reload` is enough. Endgame Tank & Raid profiles, weapon/armor proc scoring, live Hit-cap awareness, and tooltip/minimap QoL:
- **Dedicated Dungeon Tank & Level-60 Raid weight profiles:** Added `Dungeon Tank` (levels 15–60) and `Raid Tank` (level 60) profiles for Protection Warrior, Protection Paladin, and Feral Bear Druid (`ref = Stamina`, balancing boss/trash survivability with threat), plus level-60 `Raid DPS` (all 20 DPS specs, 150s level-63 skull boss with raid buffs & armor debuffs) and `Raid Healing` (all 13 healing-capable specs, 240s raid boss with full raid buffs & consumables). At level 60, all 28 specs are now 100% endgame-only (`Dungeon` + `Raid` modes); Raid modes are automatically hidden below 60.
- **219 non-trinket combat effects scored (295 total with trinkets):** Delta-simmed modeled weapon procs, shields, iconic armor, and relics with zero stat/DPS double-counting — including *Thunderfury*, *Ironfoe*, *Felstriker*, *Thrash Blade*, *Sulfuras*, *Wolfshead Helm*, *Force Reactive Disk*, *Skullflame Shield*, *Manual Crowd Pummeler*, *Black Grasp of the Destroyer*, *Idol of the Moon*, *Lord Sakrasis' Scepter*, *Wrath of Cenarius*, *Iceblade Hacker*, and more (with unit-consistent Stamina-scaled scores for `Dungeon Tank` / `Raid Tank` and healing scores for `Dungeon Healing` / `Raid Healing`).
- **Live Hit-cap awareness:** Reads your equipped Hit % plus per-band talent Hit bonuses (excluding off-hand-only *Furious Precision*) and caps marginal Hit value against WoW: Forever's target caps (`Questing`: 5% phys / 4% spell; `Dungeon`: 6% / 6%; `Raid`: 8% / 17%; Dual Wield retains 35% white-hit value past yellow cap). Dropping redundant excess Hit above cap now properly scores as an upgrade (including smart paired-slot ring/trinket selection), and tooltips show an amber `Hit capped` / `Special Hit capped` / `Spell Hit capped` note plus a `Hit cap adjustment` line in the Shift breakdown.
- **Tooltip & Minimap QoL:** Holding `Shift` now expands each spec's stat/proc breakdown directly underneath its own card (both Main spec and Off-spec expand cleanly in place). **Right-click the minimap button** to switch weight types on the fly via PoleSim Gear's taint-free popup menu.

**0.9.3 over 0.9.2:** **FULL GAME RESTART recommended** (new bundled logo texture `Media/polestar.tga`; `/reload` works for everything else). Major accuracy, trinket scoring, level-60 endgame, and UI polish release:
- **Sim-derived trinket effect scoring & unscored-effect flags:** 74 modeled trinkets are now scored for their actual proc/use effects (delta-simmed across all 28 specs + analytic Dungeon Healing mana/healing formulas — including *Heart of Wyrmthalak*, *Mindtap Talisman*, *Second Wind*, *Warmth of Forgiveness*, *Briarwood Reed*, *Hand of Justice*, *Talisman of Ephemeral Power*, *Diamond Flask*, and more). Hold `Shift` to see the effect breakdown and caveats (e.g., Fire immunity / 3× vs Orcs on Heart of Wyrmthalak). 445 unmodeled combat-effect items now display an amber `Has equip/use effect (not scored)` line instead of looking like plain stat sticks.
- **Hunter Intellect fix & all 20 Dungeon DPS specs refreshed:** Removed non-existent TBC Aspect of the Viper from Hunter questing sims, added natural pet out-of-combat health regen and empirical pull-gap timing (`29s` decile spread from 9,110 uploads), and re-simmed all 3 Hunter Questing specs at full `1500 × 2` precision (`Int` is now `< 1.0` across every Hunter band; *Don Julio's Band* and *Tarnished Elven Ring* handily outrank `+14 Int` caster rings). Added level-scaled 5-man party buffs (`AI + MotW + BoW/Mana Spring`) + L60 dungeon-gear scaling to `dungeon.py` and re-simmed all 20 `Dungeon DPS` specs to eliminate artificial boss OOM cliffs.
- **Level-60 endgame-only weights:** At level 60, `Open World Questing` is disabled/hidden for all non-tank specs across Weights, Settings, Welcome modal, AH picker, header menu, and `/psg mode` (saved questing preferences automatically switch to `Dungeon DPS` / `Dungeon Healing`; tanks keep their tank profile). Minimap hover and header tooltips show your active spec & weight mode.
- **Independent Ring 1 / Ring 2 and Trinket 1 / Trinket 2 in Gear Plan & Slot Upgrades:** Both rings and both trinkets now appear as separate rows with their own equipped item, distinct non-duplicate recommendations (respecting Unique items worn in the paired slot), independent paperdoll badges, and 16-slot Gear Plan progress.
- **First-time Welcome / Onboarding modal & UI polish:** New Obsidian & Gold onboarding screen for choosing default weight style, off-spec, equip prompt, look-ahead, and recorder opt-in; universal `UIParent`-docked visual tooltip cards everywhere (DaylightUI Rich Tooltip & WoW 12.0 taint safe); **red downgrade arrows** (and true-blue off-spec arrows); clickable AH column-header sorting, gold empty-slot upgrade highlights, AH tooltip details moved inside the docked card, and 20-minute stale-scan threshold; freely draggable Equip Prompt; bundled Polestar logo across the UI (keeping the minimap icon); 40+ Shadowform summary and 35–39 gear transition notes.

**0.9.2 over 0.9.1:** **Obsidian & Gold UI redesign** (Main Window + Auction House panel) and quality-of-life fixes:
- **Main Window redesign:** Deep obsidian surfaces with burnished gold framing, a left vertical navigation rail (`Gear Plan`, `Slot Upgrades`, `Sources`, `Weights`, `Settings`) with icons and gold active indicator, context-aware `Sources` / `Show` filters (shown only on Gear Plan and Slot Upgrades), a bottom-left `Gear Score` card, and a compact integrated top bar that gives every tab `+82px` more vertical room. The bottom-right Stat Weights summary card automatically hides on `Weights` and `Settings`.
- **1-click header Spec & Weight Type quick-switcher:** Clicking the top-bar Character/Spec pill from any tab opens a taint-free popup to switch Weight type (`Open World Questing`, `Dungeon Healing`, `Dungeon DPS`), active vs. off-spec/other-spec View, or Spec on the fly (right-click still toggles active/other spec directly).
- **Dungeon names & crafting professions in Gear Plan / Slot Upgrades:** The Source column now shows the actual dungeon name (e.g., `Blackfathom Deeps`, `Shadowfang Keep`) and crafting profession (e.g., `Tailoring`, `Blacksmithing`, `Leatherworking`) instead of generic `Dungeon` / `Craft`.
- **Auction House Upgrades panel redesign:** Unified Obsidian & Gold header (no duplicate title), emerald `Scan for upgrades` CTA, gold-accented segmented sort pills, upgrade percentage (`+19.3%`) stacked right underneath `+Gain`, and clear amber warning cues when viewing cached/stale scan data (`Refresh scan` button, amber status pill, `Price (old)` column header, dimmed cached prices).
- **Visual tooltip card everywhere (taint-free):** Docked an Obsidian & Gold companion score card directly to `GameTooltip` for Main Window rows, AH Upgrades rows, and Blizzard AH/fallback tooltips (avoiding WoW 12.0's `GameTooltip_InsertFrame` secret-number taint error), with live `Shift`-to-expand stat breakdown inside the card.
- **Bugfixes:** Fixed `Context.ForSpec` so selecting Open World Questing (`Shadow`, etc.) in the AH dropdown works cleanly when your active spec is in a Dungeon mode; extended `LevelLessGate` to world-drop sources and unknown-level mob drops so level-less high-ilvl items (e.g., `Hakkari Shroud`, `Hakkari Breastplate`, `Mark of Hakkar`, ilvl 51) no longer appear in low-level Gear Plans. No new files: `/reload` is enough.

**0.9.1 over 0.9.0:** Data refresh for the **December 4, 2026 Hunter hotfixes** and **ranged-only Mage Dungeon DPS**: re-simmed Beast Mastery, Marksmanship, and Survival Hunter (Open World Questing + Dungeon DPS) with Arcane Shot (-30%), Hunter's Mark (15/35/60/90 RAP), Trueshot Aura (15/30/45/65/90 RAP), Lone Wolf (15%), Summon Hawk (dive base -25%, RAP share 5% -> 4%, hawk swing AP/DPS 60 -> 112), Volley (30 s cooldown), and Strider Kick (8 s cooldown shared with Aimed/Multi-Shot) — melee stat-stick DPS weight nearly halved while Dungeon DPS ranged weapon DPS and slower-weapon speed rose. Also re-simmed Frost, Fire, and Arcane Mage Dungeon DPS using ranged-only AoE (Blizzard / Flamestrike) instead of melee Arcane Explosion / Frost Nova / Cone of Cold. Data only, no new files: `/reload` is enough.

**0.9.0 over 0.8.1:** Weight types (Open World Questing, Dungeon Healing, Dungeon DPS) + **Off-spec** without Dual Spec + upgraded **visual tooltip card**: every spec now lets you pick which weights to score with in Settings, the Weights tab, `/psg mode questing|heal|dps`, and the auction house panel's **Scored for** dropdown, with a plain-English summary and warning explaining what each profile is built for. Settings also adds an **Off-spec** (+ Weight type) row right under Spec when Dual Spec is not purchased, giving you a compact off-spec card in tooltips, blue upgrade arrows, a second blue quest-reward icon, loot keep-it alerts, and a clickable window spec card from level 1 (e.g., questing as Shadow while tracking Shadow Dungeon Healing in your bags). Item tooltips now embed a colored visual card (green upgrade border/tint, spec icon, bold score, up/down arrow + gain, `vs <worn item>`, and a compact off-spec card underneath; holding Shift adds the stat-by-stat breakdown below the card). Includes 13 Dungeon Healing specs (Priest, Paladin, Shaman, Druid — main and off-spec healers, `heal = 1`, `sp = 1`, `spDmg = 0`, flat light `sta = 0.25`) and 20 high-precision (`2500 x 3`) Dungeon DPS specs (`sta` floor `0.20`), plus refreshed Forever item data with Expertise / Armor Penetration rating parsing and no unscored `"other"` drift. Bugfix: `"of ... Wrath"` random-suffix greens (e.g., Ivycloth Robe of Arcane Wrath) now backfill their school spell damage from the suffix table when Forever's `GetItemStats` omits it, so bag/tooltip scores match AH/Gear Plan scores. No new files: `/reload` is enough.

**0.8.1 over 0.8.0:** Dual spec (section Z): both specs' talents are read, the spec choice is kept per spec,
tooltips get a blue line for the other spec, items only your other spec wants get a blue arrow, the quest reward pick
marks the other spec's best choice, the window's spec card switches the window to the other spec (compared with the
best items you own for it, bags included), the auction house panel's **Scored for** dropdown switches what the AH scan
scores for (other spec or any supported spec, AH-only, resets on close), and a spec swap rescores at once. No new files: `/reload` is enough.

**0.8.0 over 0.7.24:** **FULL GAME RESTART needed** (new files `LocalCodex.lua` and `Data/Sources.lua`; `/reload` is not enough). Standalone mode: Polestar is now optional — PoleSim Gear bundles open GPL-3.0 item sources (`Data/Sources.lua` via `LocalCodex.lua`) and falls back to TomTom or native map pins for waypoints; when Polestar is installed, all Polestar integrations (route awareness, live Codex, quest Lookup, Polestar waypoints) activate automatically. Full v2 sim weights for all 28 leveling specs (wowsims-forever-v2 `2c5576515f`), rebuilt on the Nov 30 upstream engine with the December 1, 2026 WoW: Forever hotfixes (15 HP/Stamina above 20, +25% food/drinks/bandages/healing potions, +20% outdoor enemy damage, Frost Fingers of Frost once per Blizzard wave, Undead Touch of the Grave CC guard), the Nov 25 Balance Druid rework (51/51 talent mapping), and audited player-realistic leveling rotations across all 9 classes.

**0.7.24 over 0.7.23:** **FULL GAME RESTART needed** (new files `Data/Reagents.lua` and `Reagents.lua`; `/reload` is not enough). New: crafting material costs: crafted items show what their materials cost (Sources > Crafting rows, Slot Upgrades and the Gear Plan where it fits), and hovering one lists the materials with price, where the price comes from and how many you have (section X). Weapon swap option, on by default: Settings > "Compare weapons with the best weapon I own (bags included)", so a staff in your bags no longer flips every weapon suggestion. Near quests replace the best upgrade only when they are at least half as good as it. New spec Feral (tank): pick it in Settings > Spec (or `/psg spec bear`); weights for leveling as a bear, less certain like the other tanks. New sim model for every spec: hit weights for melee and ranged roughly doubled (the old method halved them), mp5 valued properly, casters already at the spell hit cap from talents (Balance, Arcane) show spell hit near 0; Fire/Arcane kills per hour corrected down 4-11% (Fire 22: 74 -> 66, Arcane 44: 72 -> 69) after their openers were fixed; Frost (Missiles procs, 60: 61 -> 67), Feral (44: 72 -> 80), Holy Priest (44: 45 -> 51), Discipline (44: 54 -> 60), Retribution (44: 79 -> 83), Elemental (weapon imbue), Affliction (Life Tap, 60: 64 -> 69) and Demonology (Succubus) improved. Drift check: the unscored "other" stat (weapon skills, profession bonuses) no longer shows as data drift.

**0.7.23 over 0.7.22:** Holy Paladin: the sim spent its mana on Holy Shock and Consecration and then could not heal; now it does that only above half mana. Escapes at 44-60 drop from 10-13% to about 3%, and Stamina from 2.6x to 1.7x Strength at 44. Priests now keep Power Word: Fortitude up (they never did in the sim), and Holy/Disc stop spending mana on Mind Blast below half mana. Stamina drops for all priests at low levels (Shadow 22: 0.70 to 0.49); Holy Priest at 44 escapes 6% instead of 17%.

**0.7.22 over 0.7.21:** Stamina fix part 3: new weights for Restoration Shaman, Holy and Protection Paladin, Beast
Mastery and Marksmanship Hunter (first run on the new model), and a refresh for Shadow/Discipline/Holy Priest,
Retribution, Enhancement, Feral, Restoration Druid and Elemental: the sim no longer runs from fights it would win with
a heal, HoT or potion still available. Biggest effect: Resto Shaman Stamina down ~20% at 44-60. Protection Warrior is
still to come.

**0.7.21 over 0.7.20:** New weights for Holy Paladin (Stamina lower at 40-60, about 3.1 -> 2.0 of Strength at
60; Spirit up across the levels) and Marksmanship Hunter (Stamina about half at 40-59; Spirit and Intellect up, Spirit
above Agility at 10-19 where Forever's low-Spirit regen makes mana the limit). Both get one more small update after
tonight's run. No new files: `/reload` is enough.

**0.7.20 over 0.7.19:** New weights for Demonology and Destruction Warlock (small changes: the pet already kept
warlocks alive) and Restoration Druid (fake deaths removed; Stamina and Intellect now both ~0.4-0.55 of spell power,
Spirit higher at 60). Restoration Shaman is held back for a check. No new files: `/reload` is enough.

**0.7.19 over 0.7.18:** the window's "Slot Upgrades" tab button is wider, so its label is no longer cut
off (each tab button now fits its label). No new files: `/reload` is enough.

**0.7.18 over 0.7.17:** PoleSim Gear is now also on CurseForge (releases upload there automatically).
The zip now holds only the PoleSimGear folder (README, licence and notice moved inside it), so unzipping it
into AddOns leaves no loose files. The update notice says to update in the CurseForge app or from GitHub.
No new files: `/reload` is enough.

**0.7.17 over 0.7.16:** Enhancement Shaman: the sim now heals mid-pull (Healing Wave), so Stamina drops by
about half at low levels and Intellect rises. Feral Druid: fixed a sim bug that made Feral run from fights it
was winning; Stamina drops at 22-34. The data-drift check no longer flags the spell damage of "of ... Wrath"
suffixes (the game does not report it to addons; the bonus works). No new files: `/reload` is enough.

**0.7.16 over 0.7.15:** Stamina fix part 2: new weights for Fire/Frost/Arcane Mage, Balance and Feral
Druid, Combat/Assassination/Subtlety Rogue, Arms Warrior, Enhancement Shaman, Survival Hunter, Affliction
Warlock (escapes from lost bad pulls instead of fighting to the death, Forever mana regen). Remaining specs
next. No new files: `/reload` is enough.

**0.7.15 over 0.7.14:** new weights for Shadow, Discipline and Holy Priest, Retribution Paladin, Fury
Warrior and Elemental Shaman. The sim now uses Forever's real mana regeneration (measured from player
uploads), and a pull that goes wrong ends the way it does for real players: you escape (Psychic Scream,
Fade, running away) instead of always fighting to the death. Stamina is no longer inflated by those
deaths. The other specs get their new weights over the next days. No new files: `/reload` is enough.

**0.7.14 over 0.7.13:** with recording on, the recorder also records dungeon group fights, but only
while you are in a party inside a dungeon (nothing changes anywhere else): each pull's mobs (id, level,
elite/boss), boss encounters, the party's classes and levels by role (you, tank, others: no names), your
healing per spell and per role, the damage the party took per role (melee/spell, by mob and spell, the
biggest hit), deaths per role, your mana each second if the game lets addons read it, your healing stats
at the pull and drinking time between pulls. Forever's combat log is closed to addons, so heal and
damage totals come from the game's own damage meter, read right after each fight. `/psg group` says
whether it is recording where you stand and what the last fight could read. At most 200 fights per
export. The upload page lists the new data. No new files: `/reload` is enough. Check: W1-W7.

**0.7.13 over 0.7.12:** Shift-click a quest-sourced item in the Gear Plan or Slot Upgrades, or a quest
(or one of its rewards) in Sources > Quests, to open that quest in Polestar's Lookup (its sources, chain
and "Guide me"); the Gear Plan's right-click menu also offers "Open quest in Polestar: <quest>". With
several quests the one on your Polestar route is opened, else the first one listed. Only quest rows say
"Shift-click: quest details in Polestar" in their tooltip; other rows click as before. Shift was free:
rows never linked items to chat. A Polestar without its Lookup says "Update Polestar to open quests in
its Lookup" in chat; with Lookup turned off Polestar says so itself. Also: once a character has two
primary professions, Bind on Pickup crafted items of another profession are no longer suggested (Gear
Plan, Slot Upgrades, Sources > Crafting; e.g. Shadow Gown for a non-tailor); with fewer than two they
stay with their "Crafted: Tailoring 110" note, BoE crafts always stay, and an item's other sources
(quest, drop, vendor) still list it. Professions or binding unknown: kept. No new files: `/reload` is
enough. Check: T5, T6.

**0.7.12 over 0.7.11:** the auction house upgrades panel keeps its results. A full scan is saved for
your realm and faction (every character there shares it): next time the auction house opens, the list
is back, scored for the character standing there, with "Last scan 3 h ago" in the status until you scan
again. Those prices are only a hint: a click still opens the live listings. Each scan also keeps one
price a day per item (the day's cheapest, 14 days, items unseen for 30 days forgotten), and a row whose
price is at most 60% of its usual price (the median of 3 or more earlier days) gets an orange **deal**
tag and a tooltip line "Deal: 45% below usual (median ... over N days)"; the new **Deals** sort lists
them first. No history yet = no deals (nothing is guessed). Scans now search 2 levels past your level
(or your look ahead, if more) so price history builds for gear you will wear soon; only gear within
your look ahead is listed. No new files: `/reload` is enough. Check: N14.

**0.7.11 over 0.7.10:** Settings > "Ask me to upload every" now has a **2 h / 4 h / 6 h** dropdown
(default 2 h, counted from your last upload; a new choice applies at once; Later still asks again after an
hour of play). The recorder also notes item data drift: at login and every level-up it runs the
`/psg drift` check on worn and bagged items and records only differences (item id, suffix id, stat,
PoleSim's value, the game's value), once per character, at most 50 per export; the website lists items
several players flag. No new files: `/reload` is enough. Check: R11, R12.

**0.7.10 over 0.7.9:** caster suffixes "of the Sorcerer/Elder/Channeler/Physician/Prophet/Hierophant/Magic/
Healing" lower a weapon's damage to 2/3 (one-hand) or 29/39 (two-hand) as in game; scores and `/psg drift`
now match the tooltip (Carving Knife of Healing 3.75 DPS, a bare Carving Knife 5.94). No new files: `/reload`
is enough. Check: `/psg drift` with such a weapon worn or in the bags lists no DPS difference for it.

**0.7.9 over 0.7.8:** update notices. About 20 s after login PoleSim Gear joins a hidden chat channel
"PoleSimGear" (temporary, in no chat window) and says hello with its version (only the version number);
a player on a newer version answers once. An older version then prints one chat line per login
("version X is out (you have Y): download it from <releases page>") and shows "Update available: X" under
the window's title. Settings: "Update notices (joins a hidden PoleSimGear channel)" (on by default; off
leaves the channel and sends nothing). `/psg version`. Only works from 0.7.9 on (older versions don't
listen). Recorder: kills are counted even when the game hides the mob's identity; cleaner level-up/logout
marks; buffs recorded separately from base stats. New file (Update.lua): **restart the game**, `/reload`
is not enough. Check: V1-V3.

**0.7.8 over 0.7.7:** new weights. Caster openers follow Method's guides: priests and shamans put their
DoT (Shadow Word: Pain, Flame Shock) on right after the first cast-time spell, not when the mob arrives;
druids pick per level between that order and holding Moonfire/Insect Swarm until the mob arrives (the sim
takes the faster one). Protection paladins: Redoubt procs 10% of the time at every rank and Shieldsworn
lets you block casters' bolts. Fury warriors: steadier weights (three seeds). Paladins: "+spell damage"
alone now scores like Holy spell damage and "+healing" counts (Holy Light), so a "+spell damage" item
scores a bit lower for Retribution and an "of the Physician"-style healing item a bit higher. Data only, no
new files: `/reload` is enough.

**0.7.7 over 0.7.6:** `/psg export gear` opens a window with one highlighted line (your class, spec,
level, race and worn items: no names) to paste in the website's Armory ("Paste from PoleSim Gear"), which
now also has a **Dungeon finder** and a **Copy link** button. The auction house upgrades panel says which
spec it scores with ("Scored for: Retribution (chosen)" / "(talents)" / "(default)"): a player took a
Retribution scan for Holy weights; a test now checks a 0-talent paladin with Retribution chosen scans
with Retribution's weights. New files (GearString.lua, GearExport.lua): **restart the game**, `/reload`
is not enough. Check: N13, U1.

**0.7.6 over 0.7.5:** the recorder offers its upload every **2 h** of active play (was 4 h); a
character already waiting for the old 4 h mark is asked at 2 h. No new files: `/reload` is enough.

**0.7.5 over 0.7.4:** the Slot dropdown is greyed out (its tooltip says "Scan first") until a scan has
listed upgrades, and while a scan runs, so it never opens empty. No new files: `/reload` is enough.
Check: N12.

**0.7.4 over 0.7.3:** the auction house upgrades panel has a **Slot** dropdown right of Gain / Value /
Price (our own popup, not Blizzard's menu). **All slots** by default, then only the slots the scan found,
in paper-doll order with their counts ("Main hand (3)", "Rings (12)"). A choice lists that slot only,
still sorted, from the top. It stays while the auction house is open (a new scan keeps it; if that slot
has nothing left it goes back to All slots) and resets to All slots when the auction house closes. The
"Next: <partner>" button still opens the other half when that row is filtered out; it is a bit
narrower now (a long name ends in "..."). No new files: `/reload` is enough. Check: N11.

**0.7.3 over 0.7.2:** auction house weapon sets read as a pair at a glance. A set row (a one-hander
under your two-hander with the best off hand for sale, or the reverse) shows the partner's small icon
on its icon's bottom-right corner, "Main hand + <partner>" (or "Off hand + <one-hander>") in teal under
the name (a long name ends in "..."), and its **Price** is both items' price with "set of 2" under it,
the price its Gain/g uses; sorting by Price uses it too. The tooltip still gives the item's own price
and "Weapon set with X (price): Y together". Other rows are unchanged. No new files: `/reload` is enough.
Check: N10.

**0.7.2 over 0.7.1:** auction house weapon sets. A weapon-set row (a one-hander under your two-hander
paired with the best off hand for sale, or the reverse) now takes you to the other half too:
**right-click** the row opens the partner's listings (its tooltip ends with "Right-click: <partner>'s
listings"), and after you click a set row a **Next: <partner>** button appears next to the sort buttons;
it opens the partner's listings and hides (a new scan, a row without a partner or closing the auction
house hide it too). If the partner's listing is gone, it searches the auction house for it by name and
says so in chat. No new files: `/reload` is enough. Check: N9.

**0.7.1 over 0.7.0:** tanks. Warrior and Paladin **Protection** now get scores, arrows, the quest reward
mark, the equip prompt, the window and the auction house scan, from PoleSim's simulated tank weights
(one-hander + shield; weapon speed against the reference weapon, as for the other melee specs). Tank
weights are less certain (Stamina, armor and avoidance rest on the least validated parts of the model):
the Weights tab says so under the spec choice. Prot Paladin's note there: block is a damage stat from 42
(Holy Shield, Reckoning), faster weapons are better until ~55, and the level-60 weapon speed weight is set
to neutral (PoleSim's sim and wowsims/forever disagree on it). The auction house scan now follows the
spec's weapon style like the Gear Plan and the website (no two-handers for a tank, no one-handers or
shields for Arms/Retribution/Enhancement). No new files: `/reload` is enough. Checks: S1 and S6 on a
Protection warrior or paladin (talents in Protection, or Settings > Spec > Protection).

**0.7.0 over 0.6.0:** melee and hunter weights, and the Recorder. **New files: restart the game** (a
`/reload` does not load them). Warriors (Arms, Fury), Rogues (Assassination, Combat, Subtlety), Hunters
(Beast Mastery, Marksmanship, Survival), Druid Feral, Shaman Enhancement and Paladin Retribution now get
scores, arrows, the quest reward mark, the equip prompt, the window and the auction house scan, from
PoleSim's new simulated weights with **weapon speed**: at the same DPS a slow two-hander is worth more
to Arms, Retribution and Enhancement, a slow main hand to Combat and Subtlety, a fast off hand to most
dual wielders (counted against the weapon PoleSim fought with at your level, at most 0.6 s either way).
Off-hand weapons have their own weights; Assassination and Subtlety need a dagger in the main hand and
hunters a bow, gun or crossbow (other weapons are never an upgrade there; the tooltip says why); rogues
and Fury warriors dual wield (a one-hander compares in its better hand; a set never plans one item in
both hands). Warrior and Paladin Protection are not supported yet (tank weights pending): pick another
spec in Settings. With no talent points yet a druid starts on Balance, a shaman on Elemental and a
paladin on Holy (casters, as in 0.6.0; the website's import starts them on Feral/Enhancement/Retribution).
Quest rewards and items with no level show no level (no more "lvl 0", "(0)" or "[0]"). New
`/psg drift [itemID]`: lists items whose live stats differ from PoleSim's shipped table (shipped -> live),
for Blizzard hotfixes. With Polestar's Gear module on, one chat line per session says our equip prompt
stays quiet. **Recorder:** an opt-in leveling recorder for PoleSim
(asked once; off until you say yes): pulls, casts, kills and XP, meals, deaths and character sheets, never
names, chat or gold; every 2 h of play (2-6 h since 0.7.11) it offers a copy-paste export for polesim.petllama.com/upload.
Checks: sections S, R and T. Item data about 1.3 MB (weapon speeds added).

**0.6.0 over 0.5.1:** four more classes. Warlock (Affliction, Demonology, Destruction), Druid (Balance,
Restoration), Shaman (Elemental, Restoration) and Paladin (Holy) now get scores, arrows, the quest reward
mark, the equip prompt, the window and the auction house scan, from PoleSim's simulated leveling weights
(scores equal the website's armory). Feral, Enhancement, Retribution and Protection, and all Warriors,
Rogues and Hunters are not supported yet (their melee/hunter weapon rules are not done). A druid, shaman
or paladin whose talents point to such a spec is not scored with another spec's weights: chat and the
window say "<Class> <Spec> isn't supported yet. Pick a supported spec in Settings to use its weights.",
and the new Spec choice in Settings (also the Weights tab and `/psg spec`) lists only the class's specs
with weights. Restoration and Holy weights are leveling weights (killing while questing), not dungeon
healing. Relics (idols, totems, librams) score their stats only (none today: 0). Checks: section Q. No
new files: `/reload` is enough after updating (the item data is larger: about 1.2 MB, 0.5 MB before).

**0.5.1 over 0.5.0:** fixes a "C stack overflow" error when hovering a row in the PoleSim upgrades
list at the Auction House (or any window row) with Auctionator installed. Auctionator's tooltip hook
makes the game report the item as loaded from inside the tooltip draw, and PoleSim Gear redrew the
tooltip on that report, which drew again, without end. The row tooltip now never redraws from inside
its own draw and ignores "item loaded" for an item already shown with its full tooltip. Check: with
Auctionator on, scan at the AH and hover several rows: no error, the tooltip shows the item, its
Auctionator prices and PoleSim's lines. `/reload` is enough.

**0.5.0 over 0.4.4:** an equip prompt. A new upgrade reaching your bags (loot, quest reward, mail, a
purchase, a trade) now asks to be equipped: a small card directly above Polestar's guide window with the
item, its slot and the gain in green (Upgrade +0.5 (+3%)), **Equip** and **Not now**; several upgrades
queue ("1 of 3"). Equip puts it in the slot it replaces (the weaker ring or trinket); a bind-on-equip
item still brings up the game's own confirmation. In combat the button reads "After combat" and comes
back when the fight ends. Right-click the card: Never for this item (account-wide; Settings > Clear).
Settings: "Ask to equip upgrades I pick up" (on) and "Minimum gain to ask to equip" (any/1%/3%/5%). Quiet
while Polestar's own Gear module is on (its "Wear it" banner asks instead). `/psg ask` asks about every
upgrade already in your bags. Checks: section P. **A new file (Prompt.lua): restart the game** (a
`/reload` does not load it).

**0.4.4 over 0.4.3:** a taint fix. Setting a raid marker from the target frame's right-click menu (Target
Marker Icon > Skull) could be blocked ("an action was blocked because of taint from PoleSimGear -
SetRaidTarget()") after you had used one of our dropdowns or the Gear Plan's right-click menu: those were
Blizzard's menus, which the unit menus share, and opening them from an addon tainted them. The look-ahead
dropdowns (header and Settings), the Slot Upgrades slot picker and the Gear Plan right-click menu are now
our own popup (same choices, our colours; a click outside or Escape closes it, Escape without closing the
window). Check (O1): `/console taintLog 1`, `/reload`, open the window, pick a look ahead in the header
dropdown, right-click a Gear Plan row and pick an entry, close the window, target a mob, right-click its
target frame > Target Marker Icon > Skull: the skull is set, no "blocked" message, and after logging out
Logs/taint.log has no PoleSimGear line. `/console taintLog 0` afterwards. `/reload` is enough.

**0.4.3 over 0.4.2:** items Forever's server does not have are gone. The item data included ~4,800
Classic-only items (Season of Discovery ids such as Scout's Blade, Lorekeeper's Staff and Resilient Cloth
Headband from vendors, Scourge Invasion loot such as Abomination Skin Leggings, raid and PvP gear): the
game never loads them, so their tooltip stayed at "Retrieving item information". The data now keeps only
items Forever serves (its own tables, its server's answers, or proof on Wowhead Forever). As a safety net,
an item the game reports it cannot load is remembered (until the next version) and left out of every
list, the AH results and arrows (`/psg missing` lists them, `/psg missing clear` forgets them), and a row
whose item takes over 2 s to load shows its name and a grey "Item data not loaded from the server yet"
under our lines instead of an empty tooltip. `/reload` is enough.

**0.4.2 over 0.4.1:** AH upgrades while you wear a two-hander: off hands are no longer listed one by one
(each rode on the best one-hander's score and flooded the list); only the best one-hander + off hand set
is shown, as its two rows ("with <item> (AH) over your two-hander"). One-handers still pair with that
off hand. `/reload` is enough.

**0.4.1 over 0.4.0:** two fixes to the auction house upgrades. Developer and placeholder items are no
longer in the item data (QATest +1000 Spell Dmg Ring, which topped the list at +1200, the 72
"[PH] ... Dawn" items and 29 more test, "(DNT)"/"(DND)"/"(OLD)" and monster items; the website dropped
them too). Items with no required level now follow the same item-level rule as the Gear Plan's sources:
above your level + the look ahead + 5 they are not upgrades yet (Stormrager, Wand of Biting Cold and
Woestave no longer show at 21). Check: at level ~21 a scan's top rows are items of about your level.

**0.4.0 over 0.3.7:** auction house upgrades. At the auction house a "PoleSim upgrades" button (right
of the auction house's top-right corner) shows a panel docked to its right; **Scan for upgrades** runs
a few browse searches (6 on a priest or mage: cloth; neck, rings, trinkets, off hands and cloaks; one per
weapon type; usable, common to epic, up to your level + the look ahead), one at a time as the auction
house allows (Cancel stops it), and lists the upgrades for sale: name with suffix, slot, "lvl N" for
items above your level, gain, cheapest price and gain per gold, sorted by Gain, Value or Price. Weapons
count as a set (under a staff, a one-hander with the best off hand for sale); rings and trinkets against
the weaker one. Hover: the item's tooltip with PoleSim's lines; click: its listings in the auction house,
cheapest first. Buying stays yours (nothing is bought). While the auction house is open, the Gear Plan
shows "AH: <price>" on plan items for sale and the equipped strip's tooltip names a scanned item that
beats the plan. Two new files: **restart the game** (a `/reload` does not load new files). Check: N1-N8.

**0.3.7 over 0.3.6:** Bagnon bags get arrows and gains: Bagnon keeps its own copy of BagBrother's
classes (`Bagnon.Item`), which is now hooked (0.3.6 and earlier only looked at `BagBrother.Item`, absent
there). Check: an upgrade in Bagnon shows the arrow top-right and "+N" in green. `/reload` is enough.

**0.3.6 over 0.3.5:** bag (and Bagnon, loot roll, merchant, mail) item buttons that are upgrades show
their gain in green at the icon's bottom ("+1.0"), as on quest rewards; nothing for non-upgrades (no
minus numbers); auction house rows keep the arrow only. `/reload` is enough.

**0.3.5 over 0.3.4** (no new files: `tools/install.sh` then `/reload` is enough): main hand and off hand
are **one decision, the weapon set**: a two-hander alone, or a one-hander + an off hand. The Gear Plan
suggests the best set (your picks and the near-quest rule apply per item); an off hand is suggested only
together with a one-hander that is available from the ticked sources or planned ("with <item> (also
planned)"), and only when the pair beats what you wear. Wearing a staff that the best pair does not beat
(or with a two-hander as the plan), the Off hand row says "Uses the two-hander" (All gear only, no gain).
Gains split so the two rows add up: a one-hander replacing a staff shows its score minus the staff's, the
off hand its own score; the tooltip says "Weapon set: +X over <staff>". Slot Upgrades pairs each
one-hander/off hand with the best other hand from the ticked sources (or your pick); under All gear the
pairs that lose to the staff are listed with their negative gain. Progress counts the weapons once
(14 slots). Check: K24.

**0.3.4 over 0.3.3** (no new files: `tools/install.sh` then `/reload` is enough): when a slot has no
pick of yours, the Gear Plan suggests an upgrade from an **upcoming quest of your Polestar guide** (a
turn-in ahead on the active guide, another open tab or the next guide; quest level and the item's level
at most your level + 2) over the best overall (a dungeon drop, a craft); the row says "near quest" and
"BiS +N", the tooltip "Best overall: <item> +N (<source>)". Quests not on your guide never replace the
best. Settings: "Prefer upcoming guide quests (within 2 levels, when at least half as good)" (off by default) turns it on. Check:
K23.

**0.3.3 over 0.3.2** (no new files: `tools/install.sh` then `/reload` is enough): a quest reward that one
of your open Polestar guides turns in **ahead of you** says how far: "in 12 steps" (active guide),
"(this step)", "The Barrens, in 30 steps" (another open tab), "next guide: <name>" (the guide yours hands
off to), in blue on Slot Upgrades and Gear Plan rows and on the Sources tab's quest headers; the row
tooltip says "On your Polestar route: <guide>, step 87 (12 steps ahead)"; the game's item tooltip gets
"Polestar: in 12 steps (<quest>)". Passed or turned-in quests show nothing. Check: K22.

**0.3.2 over 0.3.1** (data only, no new files: `tools/install.sh` then `/reload` is enough): caster
weapons (210 caster staves, maces and daggers) carry the spell power the game gives them in the window
and on the website, not only in the live tooltip. Living Root shows "healing 45, spell damage 15" (23.2
for Shadow at 20, the same as its tooltip score) and is listed in Slot Upgrades > Main hand; caster
weapons' damage matches the game (Living Root 34-51). Check: Slot Upgrades > Main hand at 18-24 on a
priest, hover Living Root: window score = tooltip score.

**0.3.1 over 0.3.0:** clicking an icon in the equipped strip opens Slot Upgrades on that slot (both rings: Rings;
both trinkets: Trinkets); the slot's tooltip ends with "Click: this slot's upgrades". `/reload` is enough.

**0.3.0 over 0.2.3** (no new files: `tools/install.sh` then `/reload` is enough on an existing install;
a first install needs the game restarted): Mage support (Frost, Fire, Arcane: weights, spec detection,
swords and mage-only items in the lists). Other classes get one chat line and nothing else. Checks: M1-M4.

**0.2.3 over 0.2.2** (no new files: `tools/install.sh` then `/reload` is enough): hovering an item in
the window shows the game's own item tooltip (stats, with the row's "of the ..." suffix), then
PoleSim's lines below it; Shift compares with what you wear. The Gear Plan's current item has its own
tooltip. Check: K21.

**0.2.2 over 0.2.1** (no new files: `tools/install.sh` then `/reload` is enough): green world drops
("... of Magic", "... of the Whale": any mob of their levels drops them) are no longer dungeon loot;
they are under BoE / World only. Dungeons keep boss/dungeon drops and blue+ items. Check: K14.

**0.2.1 over 0.2.0** (no new files: `tools/install.sh` then `/reload` is enough): the window is larger
(980x600) and resizable, nothing in it is cut, worn items show their icon and name, the equipped strip
explains its dots. Checks: K3, K7, K10.

One ordered pass over everything that can only be checked in the game (plan Tasks 24, 26, 28, 30,
31, 32, 34, 36 and 45, and the window v2 plan's Phase 8). Work top to bottom; a check that needs a
place you are not at (a group, the auction house) can be skipped and done later; mark it so in the
results table at the end.

How to use it:

- Paste each `/run` line into chat as it is (every one is under 255 characters; `tests/test_checklist.lua`
  checks that, and that every addon name used here exists).
- "This item" checks: pick the item first with `/run X=[[<item>]]`: type `/run X=[[`, Shift-click
  the item into the chat box, type `]]`, Enter. The next lines read `X`.
- **Report**, per check: what it says to report (copy printed lines), anything that differs from
  "Expected", and any Lua error with its text (BugSack or `/console scriptErrors 1`).
- Fill the **Results** table at the end (ok / differs + note / skipped).

## 0. Before the session (outside the game)

1. `tools/install.sh` (copies the committed addon into the AddOns folder).
2. Bring, if you have them: a worn chest piece and a wand; a green "of the Owl"/"of the Eagle" item;
   an item whose tooltip has "Equip: Increases damage and healing done by magical spells...";
   an upgrade item in your bags (or one to buy); an alt that can mail you an item.
3. Polestar on, with its **Gear module on** (Polestar options: Questing > Rewards & gear > Gear
   advice) and a leveling guide open in its window. Bagnon on, if you use it.
4. **Full game restart** (new .lua files since the last install need it; `/reload` is not enough).

## A. Login

**A1. Lua errors on.** `/console scriptErrors 1` (or BugSack). Report any error from here on.

**A2. Modules loaded.**

```
/run local P=PoleSimGear print(P.Arrows and "arrows ok", P.Rewards and "rewards ok", P.Coexist and "coexist ok", P.Window and "ui ok", BagBrother and BagBrother.Item and BagBrother.Item.Update)
```

Expected: `arrows ok rewards ok coexist ok ui ok function: ...` (the last value is Bagnon's item
update, which arrows hook; `nil` without Bagnon).

**A3. Spec right after login.** As soon as the loading screen is gone, then again ~5 seconds later:

```
/run print(PoleSimGear.Context.Get().specSource)
```

Expected: `talents` the second time at the latest (a `default` right after login is read again every
2 seconds, up to 5 times). Report if it still says `default` after 15 seconds with talent points spent.

**A4. The Polestar question (wording pending).** About 5 seconds after login one question shows:
"Polestar's gear scores are on. Turn them off so you see one score?". *The wording, and what Yes does,
are pending your decision: note here what you would want it to say/do.* **Do not answer yet**; first:

```
/run print(PoleSimGear.Coexist and "coexist ok", Polestar.Gear and Polestar.Gear.IsEnabled(), PoleSimGearDB.askedPolestarGear)
```

Expected: `coexist ok true nil` (`nil` = not answered yet). If no question showed and this prints `yes`
or `no` (answered in an earlier session): `/run PoleSimGearDB.askedPolestarGear=nil`, `/reload`, and
start A4 again.

**A5. No.** Click **No**. Chat: "Both score items: ours is the line that says PoleSim." `/reload`: no
question (remembered); `/run print(PoleSimGearDB.askedPolestarGear)` prints `no`. Polestar's scores stay
on for sections B-D, so both show (ours labelled **PoleSim score**).

## B. Item stats from the client (Task 24, Risk R3)

Wear a chest piece (slot 5) and a wand (slot 18) if you have them.

**B1. What `C_Item.GetItemStats` returns.**

```
/run local function d(l) if not l then return end print(l) for k,v in pairs(C_Item.GetItemStats(l) or {}) do print("  ",k,v) end end d(GetInventoryItemLink("player",5)) d(GetInventoryItemLink("player",18))
/run local l=select(2,C_Item.GetItemInfo(11288)) if l then for k,v in pairs(C_Item.GetItemStats(l) or {}) do print(k,v) end end
```

The second line is Greater Magic Wand (`sp = 2` in our data); run it twice (the first call may only
ask the server). Then with `X` set to a green "of the Owl"/"of the Eagle" item, and again to an item
with an "Equip: Increases damage and healing done by magical spells..." line:

```
/run print(X) for k,v in pairs(C_Item.GetItemStats(X) or {}) do print(k,v) end
```

Report (copy the printed lines) and fill **Probe results** at the end:

- the key for "+spell damage and healing" (expected `ITEM_MOD_SPELL_POWER_SHORT`);
- whether **Equip:** effects appear at all (spell damage, mp5, hit/crit) or are missing;
- armor as `RESISTANCE0_NAME`? DPS as `ITEM_MOD_DAMAGE_PER_SECOND_SHORT`?
- ratings as rating points (e.g. 14 for 1% crit), not percent?
- one bonus under two names? e.g. mp5 as both `ITEM_MOD_MANA_REGENERATION_SHORT` and
  `ITEM_MOD_POWER_REGEN0_SHORT`, or hit/crit as both `..._MELEE_RATING_SHORT` and
  `..._RANGED_RATING_SHORT`. PoleSim Gear counts such a pair once (the larger value): which pairs
  appear, and do two such keys ever carry two different bonuses on one item?
- any key not in this list: `ITEM_MOD_*_SHORT` for strength, agility, stamina, intellect, spirit,
  health, mana, attack power, ranged attack power, spell power, spell damage done, spell healing done,
  each school's spell damage, mana/health regeneration, defense, block value, spell penetration, the
  hit/crit/dodge/parry/block/haste ratings, `RESISTANCE0..6_NAME`. (A new key must go into `Live.lua`.)

**B2. How PoleSim Gear reads the same item** (`X` as above):

```
/run local i=PoleSimGear.Live.Instance(X) if i then print(i.id,i.bonus,i.inv,i.rl,i.armor,i.dps) for k,v in pairs(i.stats) do print(k,v,i.filled[k] and "TABLE" or "") end else print("none/pending") end
```

Expected: the item ID, its suffix id for a random-suffix green (e.g. `12720` for some "of the Owl"),
then one line per stat. If an "of the ..." item prints `nil` for the suffix, report its link. `TABLE`
marks an equip bonus the client did not report, filled from PoleSim's item table (a whole family, e.g.
all spell damage, comes from one or the other). Equip effects missing in B1 should show `TABLE`; if
the client reports them, nothing should say `TABLE`.

## C. Spec, level band and worn scores (Task 26, Risk R4)

**C1.**

```
/run local c=PoleSimGear.Context.Get() print(c.spec,c.specSource,c.level,c.band.upTo,c.ref) for s,e in pairs(c.worn) do print(s,e.inst.id,("%.2f"):format(e.score)) end
/psg spec
```

Expected: your spec with source `talents`, the band end (e.g. `39` at level 34), `spShadow` (Shadow)
or `sp` (Holy/Discipline); one line per worn slot with a score. `/psg spec` prints the talent points
per column (e.g. `0/5/21`). If the points are all 0 while talents are spent, report it with:

```
/run local c=C_ClassTalents.GetActiveConfigID() local t=c and C_Traits.GetConfigInfo(c).treeIDs[1] for _,g in ipairs(t and C_Traits.GetGroupDisplayInfoByTreeID(t) or {}) do print(g.groupID,g.displayName,g.orderIndex) end
```

**C2. Website.** On https://polesim.petllama.com/#armory pick the same spec and level, enter one worn
item (same random suffix): its score equals C1's to 2 decimals for a plain item (enchants are ignored
in both).

## D. The tooltip line (Task 28)

**D1.** Hover: a bag item, a worn item (character sheet), a vendor item, a quest reward in the quest
log, an item link in chat (click it: ItemRefTooltip). On items a priest can wear (up to 5 levels above
yours):

- `PoleSim score x.x` (Polestar's scores are on since A5) and, on the right, `+y.y (+z%)` (green gain,
  red loss); Polestar's own line also shows;
- `Shadow, levels 30-39: points of Shadow spell damage` (your spec and band);
- `requires level N` above your level; rings/trinkets say `against your weaker one`; a two-hander says
  `replaces main and off hand` only when you wear an off hand and no two-hander;
- worn items say `equipped` on the right;
- plate/mail/other-class items and the shopping comparison tooltips show nothing;
- an item missing from PoleSim's table (new on Forever) is judged by armor/weapon type only: report a
  class-restricted item of another class that still shows a score.

**D2. Shift: how?** Holding Shift redraws the tooltip with one line per stat (`Intellect 10 x 0.5   5.00`;
a stat from the item table ends in `(item table)`), then `minus worn` and `gain`. Blizzard's comparison
tooltips open beside it (no PoleSim lines there). A clicked chat link redraws on Shift too. In combat
Shift does nothing until you hover again.

**D3. Website.** One green "of the Owl" item's tooltip score equals the website's (same spec, level,
item and suffix).

## E. The Polestar question: Yes (Task 36; wording pending)

**E1.** `/psg polestar`: the question again (wording pending, see A4). Click **Yes**. Chat: "Polestar's
gear scores are off (Polestar options: Questing > Rewards & gear > Gear advice to turn them back on)."
At once (no `/reload`): Polestar's tooltip line and bag arrows are gone; ours says **Score** (no
"PoleSim" label).

```
/run print(Polestar.Gear.IsEnabled(), Polestar.Get("gear.enabled"), PoleSimGearDB.askedPolestarGear)
```

Expected: `false false yes`. If Yes could not change it, chat says "... set off, but Polestar reported
an error applying it: /reload if they still show." or "Could not turn off Polestar's gear scores: ...":
report which.

**E2.** `/psg polestar` again (Polestar's Gear now off): "Polestar's gear scores are off: nothing to ask."
and no question.

Note: the answer is kept for the account, but Yes changes only the Polestar settings profile of this
character; a character on another Polestar profile can still have Polestar's Gear on and is not
asked again (`/psg polestar` there).

## F. Bag arrows (Task 30, Risk R6)

An arrow means: you can wear the item **now** and it scores above what you wear (green `+x.x` in the
tooltip). Ours is the green bag arrow **top-right**; Polestar's (if its Gear is on) sits top-left.

**F1.** Open the bags (Bagnon). A known upgrade: arrow top-right. A worse item, plate/mail: none.

```
/run for b=0,4 do for s=1,C_Container.GetContainerNumSlots(b) do local l=C_Container.GetContainerItemLink(b,s) if l and PoleSimGear.Arrows.Verdict(l) then print(b,s,l) end end end
```

lists the bag items PoleSim calls upgrades; one item: `/run print(PoleSimGear.Arrows.Verdict(X))`.
If Bagnon shows no arrows while this lists upgrades, report it with A2's output.

**F2.** Equip the upgrade: its arrow goes; the old item (now in the bag) has none. Move an item between
slots/bags: the arrow moves with it.

**F3. Combat.** Fight a mob (or dummy) with the bags open and loot an upgrade: the arrow appears; no
"Interface action failed because of an AddOn"; bag items use/equip normally after combat.

**F4.** The client's own bags (Bagnon's inventory off, or the combined bag): F1-F2 again.

**F5.** Bagnon's character selector, an alt's bags: no arrows. Back to yours: they return. Your own
bank viewed away from the banker keeps its arrows.

**F6.** A PoleSim error on one item appears once per item per session (not on every bag update; at most
50 per session). Report it with the item.

## G. The Polestar question in combat (Task 36)

**G1.** Turn Polestar's Gear back on in its options, `/run PoleSimGearDB.askedPolestarGear=nil`, pull a
mob and `/psg polestar` (or `/reload`) during the fight: no question in combat; it appears when combat
ends (wording pending). Answer as you prefer (No keeps both scores; Yes turns Polestar's off).

## H. Merchant and loot rolls (Task 31)

**H1.** A vendor selling an upgrade (cloth, staff, dagger, mace, wand): arrow top-right of its icon.
Page forward and back: arrows stay on the right items.

**H2.** The **Buyback** tab: no arrows, even on an upgrade you sold; back on the first tab they return.

**H3.** (In a group) a roll on a usable upgrade: arrow on the roll frame's item icon; none on items you
cannot wear.

## I. Mail and the auction house (Task 32, Risk R7)

**I1.** Mail yourself an upgrade from an alt: the inbox row's icon has the arrow (first item only); the
opened letter's attachment has it. A non-upgrade: none.

**I2.** Auction house: search "Robe" / "Staff". Usable upgrades without a random suffix get an arrow
top-right of their **row** (there is no stable item icon to anchor to). "of the ..." items get none in
that list; click one: each auction's row shows the arrow when that auction's suffix is an upgrade.
Scroll: arrows stay with their rows. Report if it overlaps the favourite star / time-left column or
reads unclearly. If no row has an arrow at all, report with:

```
/run local f=AuctionHouseFrame print(f and f.BrowseResultsFrame and f.BrowseResultsFrame.ItemList.ScrollBox, f and f.ItemBuyFrame and f.ItemBuyFrame.ItemList.getEntry)
```

## J. Quest reward pick (Task 34, Risk R2)

Turn in a quest with two or more reward choices.

**J1.** The best choice shows our green arrow at the **left edge** of its icon and green `+x.x` at the
**bottom**. When no choice is an upgrade, the least loss gets a grey `-x.x` and no arrow.

**J2.** Each choice's tooltip gain equals the number on its icon.

**J3.** A choice you cannot wear (mail, plate, shield) or a currency choice is never marked.

**J4.** Only the quest giver's turn-in panel is marked (not the quest log or the accept panel).

**J5.** A choice needing a level above yours (up to 5) can be the pick: no arrow, the gain in **gold**
when it will be an upgrade (grey if not), `lvl N` at the top of the icon.

**J6.** With Polestar's reward marks on, theirs (arrow top-left, coin top-right, ring) and ours do not
overlap. Note whether two highlights on one panel bother you (R2).

**J7.** Close the panel, open another turn-in: no leftover mark, not even for a frame.

On the turn-in panel, what PoleSim read:

```
/run local R=PoleSimGear.Rewards for _,c in ipairs(R.Choices(PoleSimGear.Context.Get())) do print(c.index,c.usable,c.gain,c.score,c.pending,c.rl) end print(R.Pick(R.Choices(PoleSimGear.Context.Get())))
```

Expected: `index true gain score nil nil` for wearable items (last value: the level needed when above
yours), `index nil` for others, then the picked index and `true` when it is an upgrade. A choice still
pending after a second or two: report the quest (after ~1 s it counts as unusable and the best of the
others is marked; redrawn if its data comes later).

## K. The PoleSim Gear window (v2)

New files since 0.1.x: **restart the game once** after installing (`/reload` is not enough). A Polestar
guide open in its window, for the route tags.

**K1. Parts the window reads.**

```
/run local P=PoleSimGear print(P.Window and "ui ok", P.Sources.Codex() and "codex ok", Polestar.Nav and Polestar.Nav.API and Polestar.Nav.API.version)
/run local n=0 for _ in pairs(PoleSimGear.Route.Build(Polestar.Engine.GetGuide())) do n=n+1 end print("route turn-ins",n)
```

Expected: `ui ok codex ok 1` (`nil` or another number instead of 1: no Waypoint buttons in K14), and the
open guide's number of turn-ins.

**K2. Open and close, no stutter.** Each of these opens the window and a second press closes it:
`/psg`; the addon compartment button ("PoleSim Gear"); the **minimap button** (round, cloth-chest icon
on the minimap's edge; hover: "PoleSim Gear", "Left-click: open or close the window", "Drag: move";
right-click does nothing). Escape and the red X close it too. While it scores, the progress card says
"scoring..." (a second at most) **with no stutter**. Drag the window by its title bar and the minimap
button around the edge, `/reload`: both stay where they were left. `/psg minimap` hides the button
(chat says so), `/reload`: still hidden; `/psg minimap` shows it again.

**K3. Look.** Against the template: dark body; white title "PoleSim Gear" with a gold-framed icon; five
tabs right of the title (Gear Plan, Slot Upgrades, Sources, Weights, Settings), the active one teal; a
red X; four header cards; the Sources / Show panel on the left; the equipped strip and the stat
weights card at the bottom. Every kind icon (quest, dungeon skull, crafting hammer, vendor coin, world
bag) and the weights card's pencil render: a green square instead of an icon is a missing texture: name which one.
**Size (0.2.1):** the window opens at about 980x600 (a first open, or after `/run PoleSimGearDB.window=nil`
and `/reload`) and **no text is cut** ("..."): the Gear Plan's `#` column, slot names (Ranged, Main
hand, Off hand, Trinkets), the current item's score ("130.4"), Gain, Gain % ("+1177%"), the source kind
("Dungeon"), item names, and the weights card (two values a line). **Resize** by the grip at the bottom
right corner (the chat frame's grabber): it stops at 780x500 and at the screen; the tables stretch and
their columns move with it (rows already shown too); at 780 wide the current item shows its icon and
score only. `/reload` and reopen: the same size and place.

**K4. Header.** "Level N Priest" with the class icon; spec "Shadow (auto)" (no "(auto)" once you choose
a spec in K15); Gear score = the sum of the "PoleSim score" lines of what you wear (check that two worn
items' tooltip scores are part of it; hover the card: the band's levels and the stat it counts in);
"Gear plan progress" with a bar and "d / 15 (p%)".

**K5. Look ahead.** Header dropdown Now -> "+3 levels (N)": Gear Plan and Slot Upgrades show rows with
"level N" (items you can wear soon); no "scoring..." (it does not rebuild). Back to Now.

**K6. Sources checkboxes.** By default all ticked but **BoE / World**. Tick it: world drops appear in the
lists; untick **Quests**: quest rows go; nothing rebuilds. `/reload` and reopen: the ticks are kept (per
character). Tick Quests again.

**K7. Gear Plan.** One row per slot with an upgrade: priority 1-3 in gold badges (then grey), the slot,
what you wear (**its own icon and name**, with an "of the Owl" style suffix if it has one; no red
question mark, no "?") and its score, the plan item, Gain and Gain %, the source icon and kind. Hover a row: the
"how?" (as D2: Score, its terms, "Gain over what you wear", the sources) and at the bottom "Click: this
slot's upgrades. Right-click: back to suggestion, wishlist.". Click a row: Slot Upgrades opens on that
slot. (The item tooltip above those lines: K21.)

**K8. Picks.** Slot Upgrades on a slot with two or more rows: **Set as plan** on the 2nd row. Gear Plan:
that slot shows the item with "Your pick" and "BiS +N" (the best overall's gain; hover: "Best overall:
<item> +N (<source>)"). Right-click the row -> **Back to suggestion**: the suggestion is back. Pick again, then switch
spec on the Weights tab (Holy): no pick on that slot; back to **Automatic (talents)**: the pick is back
(picks are per spec).

**K9. A pick that goes away.** Pick a quest reward (Slot Upgrades, "Quest" kind), then untick **Quests**:
the Gear Plan row stays, greyed, "its sources are off: Quests". Tick Quests again: normal.

**K10. Equip a pick.** Equip the picked item (or any plan item) from your bags: the slot's pick clears,
the row shows the next suggestion (or goes), progress goes up, and that slot's dot in the equipped
strip turns green or goes. **The strip (0.2.1):** under the icons a legend: a green dot "suggested
upgrade", a gold dot "your pick". Hover a slot: its item's tooltip, then one line: "Suggested upgrade:
<item> +N" (green), "Your pick: <item> +N" (gold) or "No upgrade from the ticked sources" (grey). An
empty slot shows that slot's own empty art (the character frame's), not one shared picture.

**K11. Wishlist.** Star two rows (the star at the row's left, any tab). Show -> **Wishlist** lists both
with their gains. The item's own tooltip (bag or a chat link) shows "On your PoleSim wishlist".
`/reload`: still starred. Unstar one: it leaves the list.

**K12. All gear.** Show -> **All gear**: every slot listed; a slot without an upgrade says "nothing better
now" with what you wear. Back to **Upgrades only**.

**K13. Slot Upgrades.** The slot picker lists every slot; the count line ("N upgrades: Quests 3, Vendors
2, ..."); rows with "lvl N", the source, "in N steps" in blue on rewards of your guide's turn-ins (K22), "needs:
<quest> first" in orange; the Gear Plan's suggestion's button says "Suggested" (the first row, or
a near guide quest: K23). On a crowded slot (chest at 30+),
where the list was trimmed (25 kept per source kind), the last row says "Show all (N)": click it,
"Scoring every upgrade..." briefly, then all N.

**K14. Sources.** Pills with counts: Dungeons, Quests, Crafting, Vendors, BoE / World. Dungeons: places
with level ranges; a dungeon's rows show the boss (or mob) and the chance; drops under 1% are faded and
last (hover: "luck, not a plan"). Quests: a zone's quests as "[level] title" headers (tags elite / in N
steps / needs: X first on a second line; hover: the full title); their rewards below. Crafting;
Vendors with prices; BoE / World. **Waypoint** on a quest header: Polestar's arrow points at the quest
giver; on a dungeon header: at the entrance; on a vendor row: at the vendor. Set as plan and the star
work here too. **0.2.2:** a dungeon lists no green "of Magic / of the Whale" items (e.g. Medicine Staff,
Buccaneer's Vest, Zircon Band); tick BoE / World and they are there, their hover starting with "World drop,
levels A-B" and a dungeon drop saying where ("Drop: Gilnid, 1.25%, Deadmines"). Boss loot (Cookie's
Tenderizer, Bloody Apron) and blue BoEs (Skycaller, Witching Stave) stay under Dungeons.

**K15. Weights.** "Levels A-B (your band)" with the weights and bars. ">" steps to the next band, "<"
back; at the first band "<" is faded and does nothing, at the last ">" is. The spec radios: Holy
switches scoring (the header, the bottom weights card and the lists follow; "Now: Holy, your choice");
**Automatic (talents)** goes back.

**K16. Settings.** Each switch works at once, no `/reload`: minimap button (hidden/shown), the score line
in item tooltips, the upgrade arrows (bags, merchant), the best quest reward mark, "Prefer upcoming guide quests (within 2 levels, when at least half as good)" (K23; hover: what it does), "Compare weapons with the best weapon I own (bags included)" (K26). "Look ahead for a new
character" sets the default for a character that never chose one. **Ask again** shows the Polestar
question (wording pending, see A4) when Polestar's scores are on; the line under it says what you
answered.

**K17. Memory**, window closed, then open (wait for the list), then closed again. (The first visit to
each tab creates its frames, which stay for the session to be reused: compare open/close pairs taken
after K3-K16, not against a reading from before them.)

```
/run collectgarbage() UpdateAddOnMemoryUsage() print(format("PoleSim Gear %.0f KB",GetAddOnMemoryUsage("PoleSimGear")))
```

Expected: open adds a few MB at most, closing gives it back. (Polestar's own number grows ~7 MB the
first time any addon reads its Codex: Polestar's, once per session.) Offline (tools/fullload.lua, real
Codex, lua5.1) closing left +0.5 to +0.9 MB at levels 10, 30, 60.

**K18. Time** (this one hitches once, on purpose):

```
/run local t=debugprofilestop() PoleSimGear.Browser.Build(PoleSimGear.Window.Env()) print(format("build %.0f ms",debugprofilestop()-t))
```

Offline (tools/fullload.lua, lua5.1) the window's build took 109 ms at level 10, 219 ms at 30, 429 ms at
60, spread over frames of at most 11-14 ms. After K18, close and reopen the window once: K18 builds the
item index outside the window, and only a window close releases it.

**K19. Skyborne only.**

```
/run local c=PoleSimGear.Context.Get() print(c.raceBit, PoleSimGear.Sources.RaceOk(2^33+178, c.raceBit))
```

Expected: `4294967296 false` (High Order) or `8589934592 true` (Windshaper); the window lists your
side's and the Skyborne-only quests' rewards.

**K20. Turn-in rebuild.** Note a Quest row (Gear Plan or Slot Upgrades), turn that quest in with the
window open: about a second later "scoring..." and the row is gone.

**K21. Item tooltips in the window.** Hover a plan item in the Gear Plan, then a row in Slot Upgrades,
Sources (an item row) and the Wishlist, and a greyed "not available now" pick:
- the top is the game's own item tooltip: name in quality colour, binding, slot, armor, the stats
  (green "Equip:" lines too). For an "of the Owl" style row the name and the stats are that suffix's
  (the same suffix as the row's name);
- below a blank line, PoleSim's lines: Score and its terms, "Gain over what you wear", your pick /
  wishlist marks, the sources (zone, cost, needs, route), the hint at the bottom. **Only one** score
  block: no second "Score"/"PoleSim score" line and no "Shift: how?" line from the bag tooltip;
- an item you have never seen this session may show "Retrieving item information" for a moment: then
  the stats fill in and PoleSim's lines are still there;
- hold **Shift** while hovering: the game's comparison tooltip(s) with what you wear open beside it
  (release: they close); PoleSim's lines stay.
Hover the **current item** (icon or name in the "Current item" column): the worn item's own tooltip
(as the equipped strip's) with the slot's plan line ("Suggested upgrade: ..." or "Your pick: ...");
a click there still opens Slot Upgrades. Hover a bag item afterwards: its usual PoleSim score line is
back. Report: a row whose stats or suffix differ from the row's name, a missing or doubled score block,
lines lost after "Retrieving item information", any Lua error.

**K22. Steps ahead on your Polestar route (0.3.3).** Polestar's guide window open, on a guide with quest
turn-ins ahead. First the turn-ins of the active guide within 15 steps (quest id, then the tag):

```
/run local R,E=PoleSimGear.Route,Polestar.Engine print("live",E.GetLiveStep()) for q in pairs(R.Build(E.GetGuide())) do local r=R.Upcoming(q) if r and r.ahead and r.ahead<15 then print(q,R.Tag(r)) end end
```

Expected: `live 75` (your step) and lines like `1234 in 3 steps`. Then:
- open the window; on Slot Upgrades (the slot of such a reward) its row says "Quest: ... in 3 steps" in
  blue; the Gear Plan row (if it is the plan) has the blue dot and "in 3 steps" under the name; Sources
  -> Quests: the quest's header tags say "in 3 steps"; hover a row: "On your Polestar route: <guide>,
  step N (3 steps ahead)";
- hover the reward anywhere else (quest log, chat link): the item tooltip's last lines include a blue
  "Polestar: in 3 steps (<quest>)" (only once the window has been opened this session: it reads
  Polestar's quest data only while it is loaded);
- finish (or Skip) the current step: with the window open, the counts drop by one without a rebuild
  (no "Scoring items..."); the tooltip line too;
- High Robe of the Adjudicator (Assault on Fenris Isle): tagged only if one of your open tabs, or the
  guide your active one hands off to, turns that quest in ahead of where that tab is; then it names the
  guide ("<guide>, in N steps" / "next guide: <guide>"). Nothing on any guide: no tag (as before).

**K23. Upcoming guide quests over BiS (0.3.4, opt-in).** Polestar's guide on a stretch with quest turn-ins
ahead (K22), window open; in Settings, tick "Prefer upcoming guide quests (within 2 levels, when at least half as good)" (off by default), then open Gear Plan. The slots whose suggestion is a near guide quest:

```
/run local W=PoleSimGear.Window for _,s in ipairs(PoleSimGear.Browser.SLOTS) do local k,n=W.SuggestedKey(s.key) if n then print(s.key,k,"near quest") end end
```

Expected: a line per such slot (`legs 1234:0 near quest`), or none when no reward of a turn-in ahead
beats what you wear. Then:
- the Gear Plan row of that slot shows the quest's item, gold "near quest", blue "in N steps" and "BiS
  +N" (the best overall's gain); hover: "Best overall: <item> +N (<source>)";
- the equipped strip's tooltip of that slot: "Suggested upgrade: <the quest's item> +N";
- Slot Upgrades on that slot: the quest's row says "Suggested", the BiS row is still listed ("Set as
  plan"); Set as plan on the BiS row -> Gear Plan: "Your pick" (a pick always wins);
- a reward of a quest NOT on your guide (or above your level + 2) is never suggested over the best;
- a near quest gaining LESS than half of the best overall is not suggested (since the weapons-plan
  change): the row shows the best overall, and its tooltip adds "Upcoming guide quest: <item> +N (less
  than half the gain of the best, so not suggested)" (the Feral report: Spellshifter Rod +5.9 no longer
  hides a +124.7 BiS);
- Settings: untick "Prefer upcoming guide quests (within 2 levels, when at least half as good)": the Gear
  Plan shows the best overall again (no "near quest").

**K24. Weapon set (0.3.5).** Wearing a staff (e.g. Wind Rider Staff), window open (Gear Plan, All gear):

```
/run local W,P=PoleSimGear.Window,PoleSimGear local m,o=P.View.Weapons(W.state.model,P.Context.Get().worn,W.St(),W.St().ahead) print(m.plan and m.plan.c.inst.name,m.plan and m.plan.gain,o.twoHander,o.plan and o.plan.c.inst.name)
```

Expected: one line: the main-hand plan and its gain, then `true nil` when the best set is a two-hander
(or the staff you wear), else `nil <off hand>`. Then:
- best set a two-hander: Main hand row = it (gain over the staff); Off hand row greyed "Uses the
  two-hander", no gain, no number; hover: "Off hand: uses the two-hander"; Upgrades only: no Off hand row;
- best set a one-hander + off hand: both rows planned, each tooltip "with <other> (also planned)" and
  "Weapon set: +X over <staff>"; the two Gain cells add up to X (the main hand may be negative);
- Sources: untick Dungeons: the off hand never pairs with a dungeon one-hander; if no pair beats the
  staff any more, the Off hand row "uses the two-hander";
- Slot Upgrades > Off hand: every row "with <one-hander> in the main hand" (from the ticked sources);
  Set as plan on a one-hander (Main hand list): the off hands now pair with it; Show: All gear also lists
  the off hands whose pair loses (negative gain); the count line counts only upgrades;
- Choose an off hand as your pick: the Main hand row becomes the best one-hander (no staff);
- header progress: "N / 14".

**K25. Near quests only when at least half as good.** Covered by K23's new bullet: on a slot where an
upcoming guide quest gains less than half of the best overall, the Gear Plan row is the best overall and
its tooltip names the quest ("Upcoming guide quest: <item> +N (less than half the gain of the best, so not
suggested)"). Settings: hover the switch "Prefer upcoming guide quests (within 2 levels, when at least
half as good)": a tooltip explains the rule.

**K26. Weapon swap: compare with the best weapon you own.** Any class with two weapon sets, e.g. a druid
wearing a staff with a better (for the spec PoleSim scores) mace in the bags. Settings: "Compare weapons
with the best weapon I own (bags included)" is ticked (also on an old install: default on); hover explains.
What the weapons are compared with now:

```
/run local c=PoleSimGear.Context.Get() for _,s in ipairs({16,17}) do local e=c.worn[s] print(s,e and e.inst.name,e and e.bag,c.equipped[s] and c.equipped[s].inst.name) end
```

Expected: `16 <mace> true <staff>` (the base from the bags, the worn staff after it) and `17 nil nil nil`.
Then:
- Gear Plan, Main hand row: Current item = the mace with gold "in bags"; hover: the mace's tooltip, "In
  your bags: better than what you wear ...", "You wear: <staff> (N)", the Settings hint; the suggestion's
  gain is over the mace (e.g. Taran Icebreaker +39 rather than +124 over the staff); row hover: "Gain over
  your best weapons" and "compared with <mace> (in bags)"; the equipped strip's main-hand tooltip says the
  same;
- header gear score unchanged by the switch (it counts what you wear);
- hover the mace in your bags: "your best weapon", no green arrow on it; hover the worn staff: a negative
  gain, "compared with <mace> (in bags), the best weapons you own"; Shift: "minus best owned";
- move the mace to the bank (or sell it to a vendor and buy it back): within ~1 s the Gear Plan rebuilds
  against the staff; put it back: against the mace. Looting junk or moving other items does not rebuild
  (no "Scoring items..." flash);
- equip the mace (`/psg` stays open): nothing changes in the plan (the base is the same mace, now worn);
  swap back to the staff: same;
- loot or buy a weapon better than the mace: the equip prompt still asks ("Upgrade +N"), though the new
  weapon has become the base (no arrow on it in the bags);
- untick the switch: the Main hand row is compared with the staff again (no "in bags"); tick it again;
- a weapon in the bags the class can't use, or above your level, is never the base.

## L. Later in the session (or another session)

**L1. Arrows follow changes.** Level up, change talents or equip something: within a moment the arrows
in open bags, vendor and mail update (no `/reload`); opening a bag or the vendor does not stutter.

**L2. Another character** of the account: no Polestar question (the answer is account-wide).

**L3.** Group loot roll (H3) and auction house (I2), if skipped above.

## M. On a mage (0.3.0)

Log in on a mage (any level; the first tester is a Frost mage).

**M1. Spec auto-detect.**

```
/psg spec
/run local c=PoleSimGear.Context.Get() print(c.cls,c.spec,c.specSource,c.level,c.band.upTo,c.ref,c.classBit)
```

Expected: `spec frost (talents)` with the talent points per column Arcane/Fire/Frost (e.g. `0/0/11`;
no points yet: `frost (default)`); the second line `mage frost talents <level> <band end> spFrost 128`.

**M2. Weights tab.** `/psg`, tab Weights: the header says Frost, the radios are Automatic, Arcane,
Fire, Frost only (no priest specs); the reference line says `in points of Frost spell damage.`;
choosing Fire switches the reference to Fire spell damage; back to Automatic.

**M3. Tooltip.** Hover a cloth item with Frost (or plain spell) damage: the second PoleSim line reads
`Frost, levels X-Y: points of Frost spell damage`. A one-hand sword or a dagger shows a score; a mace,
a shield and a priest-only item show nothing.

**M4. Gear Plan sane.** Gear Plan tab: the top rows carry Frost/spell damage, Stamina and (below 30)
a wand high up (wand DPS weighs a lot at low level); Intellect and Spirit weigh little. No mace,
shield or priest-only item anywhere; swords appear in Main hand. Report the first five rows (item,
gain, source).

## N. Auction house upgrades (0.4.0)

At an auctioneer, on a priest (and once on a mage). Report the numbers and anything that reads wrong.

**N1. Open the auction house.** A "PoleSim upgrades" button sits just right of the auction house's
top-right corner, the panel below it (title, Scan for upgrades, "Gear you can wear up to level N",
Gain / Value / Price, an empty list). Clicking the button hides the panel; close and reopen the auction
house: it stays hidden; click again to show it. Report if it covers your bags or another window.

**N2. Scan.** Click **Scan for upgrades**: it turns into Cancel and the line says "Scanning 1/6...",
"2/6"... then "Scoring N results..." and "Done: N upgrades in M results" (", K not scored" for items
PoleSim has no data for). Time it (about 6 searches, each a few pages). No error, no
"too many requests" message. Run it a second time: same counts.

```
/run print(PoleSimGear.AH.Status(), #PoleSimGear.AH.Rows())
```

**N3. Rows.** Each row: icon, name in its quality colour (with "of the ..." when the auction has one),
the slot below, "lvl N" in gold for an item above your level (set Look ahead to 2-3 in the window
first), "any suffix" when the browse list gives one row for every suffix, the gain in green, the price
in gold/silver/copper and the gain per gold. Nothing you wear, nothing worse than what you wear, no
item another class needs. A star lights for wishlist items, "plan" in gold for your Gear Plan item.

**N4. Sort.** Gain (biggest first), Value (most gain per gold first), Price (cheapest first): the list
reorders at once.

**N5. Hover.** The game's item tooltip (with the row's suffix), PoleSim's score lines, "Auction house:
<price> (cheapest)", "Gain per gold", for a weapon under your staff "Weapon set with <off hand>", for an
"any suffix" row which suffix scored it, and "Click: its listings in the auction house". Shift compares.

**N6. Click and buy manually.** Click a row: the auction house shows that item's listings, cheapest
first (the item buy view). Click another row while there: its listings replace them. Buy one yourself
with Blizzard's Buyout button: it must work as usual (report any "blocked" or "interface action failed"
message). Equip it: the row leaves the list. If a click says "the item's data is not loaded yet", click
again.

**N7. Gear Plan while the auction house is open.** `/psg`: a Gear Plan row whose item is for sale says
"AH: <price>" in its second line; hover the equipped strip's slots: a slot where the scan found a bigger
upgrade than the plan ends with "AH: <item> +N (<price>)". Close the auction house: both are gone.

**N8. Cancel and closing.** Start a scan and click Cancel: "Cancelled (n/6 searched)" and what it had
found is listed. Start another and close the auction house mid-scan: no error; reopen: the panel is
empty ("Gear you can wear..."). Search for something yourself mid-scan: "Stopped: another search
started".

**N9. Weapon set partner (0.7.2).** Wearing a staff, scan; find a one-hander row whose tooltip says
"Weapon set with <off hand>". The tooltip ends with "Right-click: <off hand>'s listings". Right-click the
row: the off hand's listings show. Right-click the off hand's row: the one-hander's. Left-click the
one-hander row: its listings, and a "Next: <off hand>" button right of Gain / Value / Price; click it:
the off hand's listings, the button hides. Left-click a non-weapon row: no Next button; right-click it:
nothing happens. Then buy something with Blizzard's Buyout button: no "blocked" message.

**N10. Weapon set rows (0.7.3).** Same scan: the one-hander and the off hand rows each carry the other's
small teal-framed icon on their icon and "+ <partner>" in teal on the second line; their Price is the
sum of both (the tooltip's "... together" figure) with "set of 2" under it, and Gain/g = gain / that
price in gold. Sort by Price: the set rows sit at the pair's price. A chest or ring row: no small icon,
plain slot line, its own price.

**N11. Slot filter (0.7.4).** After a scan the Slot dropdown (right of Gain / Value / Price) says "All
slots"; open it: All slots, then only slots in the list, head to ranged, each with its count. Pick one:
only that slot's rows, from the top; Price/Gain still sort them. Wearing a staff, pick Main hand, click a
one-hander set row, then "Next: <off hand>": the off hand's listings, though its row is hidden. Scan
again: the choice stays. Close and reopen the auction house: All slots. Then a raid marker from the
target frame's menu: no "blocked" message.

**N12. Slot dropdown waits for a scan (0.7.5).** Open the auction house: the Slot dropdown is faded and
does nothing; its tooltip says "Scan first". Scan: it stays faded while scanning, then turns on. Scan
again: faded during the scan, your choice is back after it.

**N13. Spec dropdown on the AH panel (0.7.7, 0.8.1).** Open the auction house: the panel's header, right of
"PoleSim upgrades", has **Scored for** and a spec dropdown showing `<Spec> (active)` (hover says whether it
came from your talents, Settings or the default), on one line, not cut. Open it: your active spec, your
dual-spec other spec (`<Spec> (other spec)`) if you have one, and your class's other specs. Pick another
spec: the rows rescore at once without re-scanning (compared with your best owned items, bags included);
Settings > Spec and tooltips stay on your active spec. Close and reopen the auction house: back to your
active spec. Settings > Spec: pick another spec: the dropdown follows and the rows rescore.

**N14. Kept results and deals (0.7.12).** Scan, close the auction house, open it again: the same rows
are back without a search and the status says "Last scan N min ago: X upgrades (old prices)"; a row's
tooltip ends "Price from the last scan, ... ago"; clicking it opens its live listings. On another
character of the same faction and realm: the list is back, scored for that character (other gear, other
gains). Scan again: the status is the normal "Done: ..." line. Deals need 3 earlier days of scans: after
that, an item listed far below its usual price shows an orange "deal" on its slot line and a "Deal: N%
below usual (median ... over N days)" tooltip line; Deals sorts them first. Then a raid marker from the
target frame's menu: no "blocked" message.

If the browse rows of "of the ..." items never show their suffix (every such row "any suffix"), paste
this after a normal search for e.g. "of the Owl" and report the lines:

```
/run local r=C_AuctionHouse.GetBrowseResults() for i=1,math.min(8,#r) do local k=r[i].itemKey local n=C_AuctionHouse.GetItemKeyInfo(k) print(k.itemID,k.itemSuffix,k.itemLevel,n and n.itemName) end
```

## O. Our popups, no taint (0.4.4)

**O1. Raid marker after our menus.** As the 0.4.4 paragraph at the top: header Look ahead dropdown (its
popup opens under it with a dot on the current choice; a click picks and closes; Escape closes only the
popup, a second Escape the window), Slot Upgrades slot picker, a Gear Plan right-click (slot name in gold,
Choose another upgrade, Back to suggestion on a pick, Add/Remove wishlist), then a mob's target frame >
Target Marker Icon > Skull: set, no "blocked" popup; with `/console taintLog 1` no PoleSimGear line in
Logs/taint.log.

## P. Equip prompt (0.5.0)

Before: a full game restart (new file), Polestar's guide window shown, Polestar's own Gear module off (as
after "Yes" in A4; with it on our prompt stays quiet: P6).

**P1. Loot an upgrade.** Loot (or buy from a vendor, or take from mail) a piece you can wear now that
shows our green arrow in the bags. A card appears directly above Polestar's guide window: icon with a
quality border, the name, the slot and "Upgrade +N (+N%)" in green, Equip, Not now and X. Hover the icon:
the item's own tooltip with our score line and "Right-click the card: never ask for this item". Move
Polestar's window: the card follows. Hide Polestar's window (its close button or /polestar hide): the card
moves under the minimap; drag it somewhere and show Polestar's window again: back above it. Items already
in the bags at login and moving an item to another bag never ask. Screenshot the card.

**P2. Equip.** Click Equip: the item goes on (a bind-on-equip item first shows the game's "will bind"
confirmation; Okay equips it, Cancel leaves it in the bags and the Equip button comes back after a few
seconds). Chat: "Wearing <item> (Upgrade +N (+N%))." and the card closes. A ring or trinket replaces the
weaker of the two you wear (the one the tooltip compares against).

**P3. In combat.** Pull a mob, then loot an upgrade during the fight (or have one waiting): the Equip button
is greyed and reads "After combat"; clicking it does nothing. When the fight ends it reads Equip again
and works.

**P4. Queue, Not now.** Get two upgrades at once (a quest reward plus a vendor buy, or `/psg ask` with two
upgrades in the bags): "1 of 2" top right; Not now (or X) shows the next; the last one has no counter.
Not now remembers that copy for the session (it does not ask again; `/psg ask` does).

**P5. Never.** Right-click the card > Never for this item: it closes and the same item never asks again (on
any character). Settings shows "1 item never asked" and Clear; Clear empties it.

**P6. Settings and Polestar.** Settings: "Ask to equip upgrades I pick up" off: no card for a new upgrade.
"Minimum gain to ask to equip" +5%: a smaller upgrade does not ask. With Polestar's Gear module on
(Polestar options: Questing > Rewards & gear > Gear advice), the Settings note says Polestar's "Wear it"
asks, and our card does not show (only Polestar's banner offers it): never two prompts for one item.

## Q. Warlock, Druid, Shaman, Paladin (0.6.0)

On an alt of a new class (any level; 40+ shows mail/plate on a shaman/paladin). Report the printed lines.

**Q1. Spec auto-detect.**

```
/psg spec
/run local c=PoleSimGear.Context.Get() if c then print(c.cls,c.spec,c.specSource,c.level,c.band.upTo,c.ref,c.classBit) else print("no context") end
```

Expected: `spec <key> (talents)` with your talent points per column (Warlock Affliction/Demonology/
Destruction, Druid Balance/Feral/Restoration, Shaman Elemental/Enhancement/Restoration, Paladin Holy/
Protection/Retribution), the most points wins; no points yet: `affliction`/`balance`/`elemental`/`holy`
`(default)`. Second line e.g. `warlock affliction talents 21 29 spShadow 256`, `druid balance ... sp 1024`,
`shaman elemental ... sp 64` (Restoration: `str`), `paladin holy ... str 2`.

**Q2. Unsupported spec (since 0.7.1 every spec has weights: skip unless a later release gates one).** With most
points in such a tree (or on a friend's character): at login (or after `/reload`) one chat line
`<Class> <Spec> isn't supported yet. Pick a supported spec in Settings to use its weights.`; no PoleSim
line in item tooltips, no arrows; the minimap button is there; `/psg` opens the window: the header says
`<Spec> (not supported)`, the Gear Plan says the same sentence. Settings > Spec lists only Automatic and
the class's supported specs (Druid: Balance, Restoration; Shaman: Elemental, Restoration; Paladin:
Holy); picking one scores with its weights (tooltips, Gear Plan); Automatic brings the message back.

**Q3. Weights tab and Settings.** Weights tab: the radios are Automatic plus the supported specs only
(no Feral/Enhancement/Retribution/Protection); Settings shows the Spec choice and the line "Healer specs'
weights are for leveling (killing while questing), not dungeon healing."

**Q4. Tooltips by proficiency.** Hover, and report any that differ:
- Warlock: a dagger, a one-hand sword, a staff and a wand show a score; a mace, leather and a shield don't.
- Druid: leather, a mace, a two-hand mace, a staff, a dagger and a fist weapon show a score (an idol
  scores 0: its effect isn't scored); mail, a shield, a wand and a totem don't. **Also report:** at
  20+, is a polearm's "Polearm" line white (usable) or red in the game's tooltip? (The client has a
  druid polearm row; PoleSim follows Classic: no polearms.)
- Shaman: leather, a shield, a totem, a one- or two-hand axe/mace, a staff, a dagger, a fist weapon show
  a score; mail only from 40 (at 39 nothing); a sword, plate and a wand don't. **Also report:** is a two-hand axe's or mace's type line white or red without the
  Enhancement talent? (Classic needed the talent; PoleSim lets shamans use them.)
- Paladin: mail, a shield, a libram, one- and two-hand swords/maces/axes and a polearm show a score;
  plate only from 40; a staff, a dagger and a wand don't.

**Q5. A score equals the website.** Hover one worn item, Shift for "how?"; on
https://polesim.petllama.com/#armory pick the same class, spec and level and the same item: the score
and the parts are the same.

**Q6. Gear Plan sane.** Gear Plan tab: Main hand suggests two-handers for a druid, shaman or paladin
(no off-hand suggestions: PoleSim plays them with a two-hander), one-handers and off hands for a
warlock; no item of an armor type you can't wear yet. Report the first five rows (item, gain, source).
A Holy paladin's or Restoration shaman's top rows may be Strength and weapon DPS: they melee while
leveling.

**Q7. Auction house** (if near one): Scan for upgrades: the scan's steps count the class's armor types
(e.g. a level 40 shaman: cloth, leather, mail, shields, jewelry, 7 weapon types = 12), the rows are items
you can wear.

## S. Warrior, Rogue, Hunter, Feral, Enhancement, Retribution (0.7.0)

On a character of one of these specs (any level; 20+ for dual wield and off-hand checks). After the
game restart. Report the printed lines.

**S1. Spec and reference weapon.**

```
/psg spec
/run local c=PoleSimGear.Context.Get() if c then print(c.cls,c.spec,c.specSource,c.level,c.band.upTo,c.ref,c.w._mhSpeed,c.w.speed,c.w._ohSpeed,c.w.ohSpeed,c.w._rSpeed,c.w.rspeed) else print("no context") end
```

Expected: your spec from the talents (no points yet: `arms`, `combat`, `beastmastery`, and for a druid,
shaman or paladin their caster spec `balance`, `elemental`, `holy` `(default)`); the second line e.g. `warrior arms talents 30 39 str 3 9.8 nil
nil nil nil` (reference main-hand speed and its weight; rogues also the off hand, hunters the ranged
weapon). Feral: `nil` speed (the paw ignores it). Protection (warrior or paladin, 0.7.1): e.g. `paladin
protection talents 45 49 str 2.4 -14 nil nil nil nil`; the Weights tab shows the tank note under the spec
choice (Prot Paladin: also the block / weapon speed note).

**S2. Slow vs fast at the same DPS.** Hover two weapons of about the same DPS and different speed (e.g. a
3.6 s and a 2.7 s two-hander for Arms/Ret/Enhancement, a slow and a fast one-hander in the main hand for
Combat): with Shift, the "how?" has a "Weapon speed (s over the reference weapon, at most ±0.6)" line,
positive for the slower one. Compare one score with https://polesim.petllama.com/#armory (same spec and
level): same score and parts.

**S3. Weapon rules.** Assassination/Subtlety: hover a one-hand sword or mace: it is compared in the off
hand only (grey line "in the off hand"), never as a main hand; a main-hand-only sword or mace: "not for
Assassination" (red) and the red line "Backstab, Ambush and Mutilate need a dagger in the main hand", no
arrow. Hunter: a thrown weapon says "not for <spec>" and "Auto Shot, Aimed Shot and Multi-Shot need a bow,
gun or crossbow"; a bow scores. Report the lines.

**S4. Dual wield.** Rogue (or Fury warrior 20+): hover a one-hander: it is compared in the hand where it
gains most (an off-hand comparison has the grey line "in the off hand"). Gear Plan: Main hand and Off
hand rows suggest different items (never the same one-hander twice). Report both rows.

**S5. Gear Plan sane.** Gear Plan tab: Arms/Ret/Enhancement/Feral/hunter main hand suggests two-handers
(no off-hand list: "Uses the two-hander"); Assassination/Subtlety main hand only daggers; hunter ranged
only bows, guns and crossbows. Report the first five rows (item, gain, source) and anything absurd (an
item far above your level, a weapon type you can't use).

**S6. Weights tab.** The radios list the class's supported specs only (Warrior: Arms, Fury; Paladin: Holy,
Retribution); the weight list shows "Weapon speed ..." (and off-hand/ranged speed) rows; a negative one
(e.g. off-hand speed for Combat) sits at the bottom.

## R. Recording for PoleSim (0.7.0)

Before: a full game restart (new files). Any class, out of a dungeon. `/console scriptErrors 1`.

**R1. The question.** About 8 s after login, out of combat: a PoleSim-styled dialog "Help improve PoleSim's
gear weights?" with what is recorded / never recorded and **Yes, record** / **No thanks**. In combat it
waits until the fight ends. Click Yes: chat "Recording leveling data for PoleSim ...". Screenshot it.
`/reload`: it does not ask again (nor on another character).

**R2. State.** `/psg record` prints "Recording on; 0.0 h of active play recorded; ...". Settings tab, right
column: "Record leveling data for PoleSim" and "Ask me to upload every" ticked with "2 h" beside it, the hours and
an Export now button.

**R3. A pull.** Kill one mob with a few casts, wait 3 s, then:
`/run local b=PoleSimGearCharDB.rec.blocks b=b[#b] local p=b.p[#b.p] print(#b.p,p.n,#p.k,p.k[1] and p.k[1][3],p.e-p.s,p.l)`
prints: pulls so far, mobs engaged (1), kills (1), the XP the kill paid (as in chat), fight seconds, your
level. Then two mobs at once: the second number is 2. Casts of the last pull:
`/run local b=PoleSimGearCharDB.rec.blocks b=b[#b] for id,n in pairs(b.p[#b.p].c) do print(id,C_Spell.GetSpellName(id),n) end`
(the opener cast just before the fight counts).

**R4. The mobs.** `/run local b=PoleSimGearCharDB.rec.blocks b=b[#b] for _,m in ipairs(b.p[#b.p].m) do print(unpack(m)) end`
prints each mob: creature id, level, creature type, 1 if it uses mana. If it prints nothing, report it
(identity secret in combat on this content: the pull then has flag "s").

**R5. Character sheet.** `/run local c=PoleSimGearCharDB.rec.blocks[1].c[1] print(c.l,c.cls,c.hp,c.mp,c.ar,c.mr[1],c.mr[2],#c.it,#c.ta)`
prints level, class, max health and mana, armor, mana regen out of combat and while casting (per second;
both 0 for a warrior/rogue), items worn, talent nodes. After the next level-up (3 s, out of combat) there
is a second sheet: `/run local b=PoleSimGearCharDB.rec.blocks print(#b[#b].c)`.

**R6. A meal.** Eat or drink 10 s, stand up, then
`/run local b=PoleSimGearCharDB.rec.blocks b=b[#b] local m=b.m[#b.m] print(m and m.k,m and m.d,m and m.a,m and m.i)`:
f/d/b, seconds sat, the aura's length, nil (1 when a pull interrupted it).

**R7. AFK.** `/run print(PoleSimGear.Record.ActiveSeconds())`, then `/afk` for 3 minutes, come back, move
for 10 s and run it again: it grew by about 10 s, not 190.

**R8. Export and upload.** `/psg export`: a window with one line of text, already highlighted; Ctrl+C. Open
https://polesim.petllama.com/upload, paste, tick the Cloudflare check, Send: a 6-character code. In game:
**I uploaded it**, type the code, **Confirm** (or Enter): chat "Thanks! ..."; `/psg record` now says 0.0 h
since the last upload. A wrong code says it doesn't match and deletes nothing.

**R9. The reminder.** Force it: `/run PoleSimGearCharDB.rec.askAt=0` and wait 5 s out of combat (not at a
vendor/mailbox/AH, not casting): the card "N h of leveling recorded. Upload it?" with Copy export, Later,
Stop asking. Pull a mob while it shows: it hides and comes back after. Later: gone for an hour of play.
Force again, Stop asking: never again; Settings "Ask me to upload every" back on: it shows.

**R11. Upload interval (0.7.11).** Settings, right column: click the "2 h" dropdown beside "Ask me to upload
every": our own small list 2 h / 4 h / 6 h (not the game's menu). Pick 4 h, then
`/run local r=PoleSimGearCharDB.rec print(r.since,r.askAt)`: the second number is 14400 (6 h: 21600; 2 h:
7200; after a Later it is the first number + 3600 until you change the choice). `/reload`: 4 h is still
selected, also on another character.

**R12. Drift rows (0.7.11).** Log in (or level up) with recording on, wait 10 s out of combat, then
`/run local n=0 for _,b in ipairs(PoleSimGearCharDB.rec.blocks) do for _,f in ipairs(b.f or {}) do n=n+1 print(f.i,f.sx,f.k,f.s,f.v) end end print(n,"drift rows")`
Each line is item id, suffix id (0 none), stat, PoleSim's value, the game's value; they match what
`/psg drift` lists (usually "0 drift rows" and "no differences"). Another `/reload` adds no repeats.

**R10. No taint.** After the dialogs and the export window, use a unit frame's menu (Target Marker Icon >
Skull) on your target: no "blocked" message.

## T. Small changes (0.7.0)

**T1. No "lvl 0".** Open the window: Gear Plan, Slot Upgrades (a slot with a quest reward that has no
required level), Sources > Quests (a quest with no level) and the AH upgrades panel: a missing level is
blank, never "lvl 0", "(0)", "[0]" or "level 0". Hover such a row: the source line has no "(0)".

**T2. /psg drift.**

```
/psg drift
```

Expected: either "drift: no differences (N items checked)" or one line per item "Name (id): stat
shipped -> live, ..." (at most 15, then "and N more"), plus "N items not loaded yet, run again" if some
were not cached (run it again after a few seconds: the count drops). Running it twice at once prints
"ran a moment ago, try again in N s". `/psg drift 8071` checks one item (Sizzle Stick). Send me the list
if it shows differences.

**T3. Polestar's Gear notice.** With Polestar's Gear module on (and the Polestar question answered
earlier), log in: one chat line "PoleSim Gear: Polestar's Gear is on: PoleSim Gear's equip prompt stays
quiet." once; `/reload` shows it again (a new session), turning Polestar's Gear off: none at the next login.

**T4. Default spec.** A druid, shaman or paladin with no talent points (a new character, or after a
talent reset): `/psg spec` says `balance` / `elemental` / `holy` `(default)`.

## U. Gear for the website (0.7.7)

**U1. /psg export gear.** Type `/psg export gear`: a window "Your gear for PoleSim" with one highlighted
line starting `PSGG1:<class>:<spec>:<level>:`. Ctrl+C, open polesim.petllama.com > Armory > Import >
"Paste from PoleSim Gear", paste, Import: your level, race and every worn item appear (green items with
the right "of the ..." suffix). Typing in the line does not change it; Escape closes it. Plain
`/psg export` is still the recorder's export.

**T5. Quests in Polestar (0.7.13).** Gear Plan: hover a row whose source is a quest: the tooltip ends
"Shift-click: quest details in Polestar"; a dungeon/crafted/vendor row has no such line. Shift-click the
quest row: Polestar's window opens at Lookup on that quest (the one tagged "in N steps"/"near quest" when
the row shows one) and PoleSim stays on the Gear Plan; a plain click still opens Slot Upgrades.
Right-click the quest row: "Open quest in Polestar: <quest>" does the same. Slot Upgrades: Shift-click a
quest upgrade: same. Sources > Quests: Shift-click a quest title and one of its rewards: that quest.
Polestar Settings > Discovery > Lookup off: Shift-click prints Polestar's "Lookup is turned off" line.
Then a raid marker from the target frame's menu: no "blocked" message.

**T6. Profession crafts (0.7.13).** On a character with two primary professions, neither Tailoring:
no Bind on Pickup Tailoring item (e.g. Shadow Gown) in the Gear Plan, Slot Upgrades or Sources >
Crafting; BoE crafts still listed. On a character with one or no profession: they are back with
"Crafted: Tailoring N". Learning a second profession with the window open rebuilds it within a second.

## V. Update notices (0.7.9; full game restart after installing)

**V1. The hidden channel.** ~20 s after login: no "Joined Channel" line in any chat tab, no new channel
in the chat tabs. `/psg version`: "version 0.7.9", "no newer version heard of", "update notices: on, in
the hidden PoleSimGear channel". `/chatlist` (or Social > Chat channels) lists PoleSimGear (that is the
only place it shows). Settings tab: the box "Update notices (joins a hidden PoleSimGear channel)" ticked;
right column "Update notices" with "No newer version heard of".

**V2. An older one hears it** (two characters online at once, any faction/guild/party; addon messages on a
custom channel are what this checks: if V2 shows nothing, tell me). On the second character's install
edit `PoleSimGear.toc` to `## Version: 0.7.8` (and restart that game), log both in. Within ~35 s of the
later login the 0.7.8 one gets ONE chat line "PoleSim Gear: version 0.7.9 is out (you have 0.7.8):
download it from https://github.com/petllama/polesim-gear/releases/latest" and its window shows "Update
available: 0.7.9" in green under the title (hover: where to download). `/psg version` there: "newest
known: 0.7.9, heard ... ago". Nothing shows in any chat tab on either character. `/reload` on the old one:
the chat line once again after ~10 s, no more. Put the real 0.7.9 TOC back afterwards.

**V3. Off.** Untick the box: `/chatlist` no longer lists PoleSimGear, `/psg version` says "update
notices: off". Tick it again: back in the channel within a few seconds.

## W. Dungeon healing recording (0.7.14; `/reload` is enough)

Before: recording on (`/psg record` says "Recording on"), a healer (priest), `/console scriptErrors 1`.
Note whether the game's own damage meter is on (Options > Gameplay > Advanced: "Enable Damage Meter");
W6 tries it off and on.

**W1. Off outside.** In the open world (in a party or not) and solo inside a dungeon: `/psg group` says
"Dungeon group recording: off (not in a dungeon)" / "off (not in a group)".

**W2. On inside.** In a party inside the dungeon: `/psg group` says "ON here; 0 of 200 fights held" (the
number counts fights not uploaded yet). Probe once, out of combat:
`/run print(C_DamageMeter and C_DamageMeter.IsDamageMeterAvailable(),C_CVar.GetCVar("damageMeterEnabled"),issecretvalue(UnitPower("player",0)))`
prints true/false + a reason, the meter setting (1/0), and whether your mana is secret (true = secret).

**W3. A trash pull.** Heal through one pull, wait until everyone is out of combat plus 3 s, then
`/psg group`: "Last fight: pull 1, N s, M mobs, healing X (S spells), tank took Y, mana A -> B, tank by
role|damage". Screenshot it. Your heals per spell (spell, amount, overheal, to you, tank, others, unknown):
`/run local _,_,_,g=PoleSimGear.Record.GroupStatus() for _,h in ipairs(g and g.h or {}) do print(C_Spell.GetSpellName(h[1]),unpack(h)) end`
Compare the total with the damage meter's healing for that fight (Healing Done, current session).

**W4. Damage taken and deaths.** After a pull where someone died (or any pull):
`/run local _,_,_,g=PoleSimGear.Record.GroupStatus() for r,v in pairs(g and g.dt or {}) do print(r,unpack(v)) end print(g and g.x.s,g.x.t,g.x.o)`
prints per role (s you, t tank, o others): total, melee, spell, biggest hit (-1 = unknown), hits seen; then
deaths you/tank/others. Compare the tank's total with the meter's Damage Taken.

**W5. Mobs, boss, mana.** After a boss:
`/run local _,_,_,g=PoleSimGear.Record.GroupStatus() for _,m in ipairs(g and g.m or {}) do print(unpack(m)) end print(g and g.e,g and g.es,g and g.b)`
prints each mob (creature id, level, class: e elite, b boss) and the encounter id, 1 if won, 1 for boss.
`/run local _,_,_,g=PoleSimGear.Record.GroupStatus() print(g and #g.mp.c,g and g.mp.a,g and g.mp.z,g and g.f)`
prints mana samples, start, end and the flags (p = mana secret, M = no meter data, S = meter secret,
u = hit sizes secret). Tell me the flags you see.

**W6. The meter setting.** If W3 shows "no damage meter data": turn the game's damage meter on (setting in
the Before line), `/reload`, one more pull, `/psg group` again: tell me whether healing now shows.

**W7. Leaving.** Hearth or walk out mid-run: `/psg group` says off again; no Lua errors anywhere in the run.
Then `/psg export` as usual (R8): the upload works and the confirmation code clears it.

## X. Crafting materials (0.7.24; full game restart after installing)

Auctionator installed (TSM optional), ideally after an Auctionator scan at the auction house.

**X1. Price sources.**

```
/run local i=Polestar.Codex.Item(2321) for _,s in ipairs(i.sources) do if s.type=="vendor" then print("codex",s.cost) break end end
/run print("auctionator",Auctionator.API.v1.GetAuctionPriceByItemID("PoleSimGear",4306))
/run local R=PoleSimGear.Reagents print(R.Auctionator() and "AH ok",R.TSM() and "TSM ok",R.Price(4291))
```

Expected: `codex 100` (Fine Thread costs 1 silver at a trade goods vendor: the Codex cost is copper per item),
`auctionator <n>` = Auctionator's tooltip "Auction" price of Silk Cloth in copper per item (nil: not seen in a
scan yet), and `AH ok nil 500 vendor false` (Silken Thread, 5 silver at a vendor; a lower number with `ah`
means the auction house is cheaper; `TSM ok` only with TSM).

**X2. The rows.** Open the window, Sources > Crafting, Tailoring (or your crafting profession): every craft's
second line reads "Tailoring 100 · mats ~1g 20s" (gold text), or "mats 45s+, 1 unknown" when some material has
no price, or "mats: no prices". Nothing is cut at the default size; at the least size the cost shortens
("~1g 20s") or goes, the profession stays. Slot Upgrades (a slot with a crafted upgrade) and the Gear Plan (a
crafted plan item) show the same tag after the source when there is room.

**X3. The tooltip.** Hover Spidersilk Boots (Tailoring 100, level 25 cloth: raise the look ahead if needed):
after the item tooltip and the PoleSim lines, "Materials" with `2 x Bolt of Silk Cloth`, `4 x Medium Leather`,
`4 x Spider's Silk`, `1 x Iridescent Pearl`, each with "N each = total" and its source (vendor / AH / TSM /
scan / from materials; Bolt of Silk Cloth without an AH price: "from materials" and a line "made from 4 Silk
Cloth (AH)"), "(have N)" when you carry or bank some, and "Total about ...". Open the tailoring window on the
boots: the same materials and counts. Without Auctionator/TSM the block ends with "Install Auctionator (or TSM)
for auction prices of the materials."

**X4. Names load.** On a fresh login hover a crafted row whose materials you have never seen: a material may
read "item 4305 (loading)" for a moment and turns into its name without moving the mouse.

## Z. Dual spec (0.8.1; `/reload` is enough)

A character of level 40+ with dual spec bought and different talents in its two specs. `/console scriptErrors 1` first.

- **Z1** Probe (paste as is): `/run local S,T=C_SpecializationInfo,C_Traits local c=S.GetCombatConfigIDForSpecGroup(3-S.GetActiveSpecGroup()) local n=0 for _,d in ipairs(T.GetTreeNodes(T.GetConfigInfo(c).treeIDs[1])) do n=n+(T.GetNodeInfo(c,d).ranksPurchased or 0) end print(c,n)`
  Expected: a number (the other spec's talent config) and its talent points (not 0). Note both. An error or 0 means
  the other spec's talents can't be read: Settings > Spec 2 then picks it by hand.
- **Z2** `/psg spec`: the first line names the active spec, a second line `other spec <spec> (spec N)`.
- **Z3** Hover an item the other spec values (a healing item for a damage spec): a blue `<Spec> (other spec)` line
  with a gain; Shift still breaks down only the active spec.
- **Z4** Bags: an item only the other spec wants has a BLUE arrow and blue gain; a normal upgrade keeps the green one.
- **Z5** Window: the top-left card says `Active / Other` (shown spec in white). Click it: the card's second name turns
  white, "Gear score" reads "Owned set", the Gear Plan and the weights card show the other spec; a gear plan pick made
  there stays with that spec. Click again: back. Hover the card: what is shown and what a click does.
- **Z6** Swap spec at the talent window: tooltips, arrows and the window follow the new active spec without `/reload`.
- **Z7** Settings: "Spec N (active)" and "Spec M" dropdowns; a choice in the second one changes only the other spec.
- **Z8** A quest turn-in with choices where the specs disagree: the other spec's pick gets a blue mark with its name.
- **Z9** Loot (or buy) an item that is an upgrade only for the other spec: no equip card, one chat line
  "... is an upgrade for your <Spec> spec (+N): keep it for when you switch."
- **Z10** Recording on: swap specs, wait 5 s out of combat: a new character sheet (the next upload shows both specs).

## Probe results (B1, fill in)

| Question | Answer |
|---|---|
| Key for spell damage and healing | |
| Equip: effects reported by `GetItemStats`? | |
| Armor key / DPS key | |
| Ratings in rating points? | |
| Same bonus under two keys (which)? Ever two different bonuses? | |
| Unlisted keys | |
| B2: any `TABLE` stats? Suffix id read for "of the ..." items? | |

## Results

| Check | What | Result |
|---|---|---|
| A2 | modules loaded | |
| A3 | spec after login | |
| A4 | question shows; wording (pending) | |
| A5 | No: both scores, remembered | |
| B1 | GetItemStats probe | |
| B2 | Live.Instance | |
| C1 | context, worn scores, /psg spec | |
| C2 | worn score = website | |
| D1 | tooltip line | |
| D2 | Shift: how? | |
| D3 | tooltip = website (suffix item) | |
| E1 | Yes turns Polestar's scores off (pending) | |
| E2 | nothing to ask | |
| F1-F2 | bag arrows (Bagnon) | |
| F3 | combat loot, no taint | |
| F4 | client bags | |
| F5 | alt bags / cached bank | |
| F6 | errors once per item | |
| G1 | question waits for combat end | |
| H1-H2 | merchant, buyback | |
| H3 | loot roll | |
| I1 | mail | |
| I2 | auction house | |
| J1-J7 | quest reward pick | |
| K1 | parts: codex, Nav API, route | |
| K2 | open/close (/psg, compartment, minimap button), positions kept | |
| K3 | look, kind icons, default size, nothing cut, resize grip, size kept | |
| K4 | header | |
| K5 | look ahead | |
| K6 | Sources checkboxes, kept per character | |
| K7 | Gear Plan rows (worn icons and names), hover, click | |
| K8 | picks, back to suggestion, per spec | |
| K9 | a pick whose sources are off | |
| K10 | equipping a pick, strip legend and dot tooltips, empty-slot art | |
| K11 | wishlist | |
| K12 | All gear | |
| K13 | Slot Upgrades, Show all | |
| K14 | Sources tab, waypoints | |
| K15 | Weights: bands, stepper, spec switch | |
| K16 | Settings switches, Ask again | |
| K17 | memory | |
| K18 | time | |
| K19 | Skyborne | |
| K20 | turn-in rebuild | |
| K21 | item tooltips in the window (suffix stats, one score block, Shift compare, current item) | |
| K22 | Polestar route: "in N steps", count drops after a step, other tab / next guide | |
| K23 | upcoming guide quests over BiS: "near quest", "BiS +N", Suggested, setting off | |
| K25 | near quest under half of BiS: BiS stays, tooltip names the quest; switch hover | |
| K26 | weapon swap: base from the bags ("in bags"), tooltips, no arrow on the base, bag/bank moves rebuild, prompt still asks, switch off | |
| L1 | arrows follow changes | |
| L2 | other character not asked | |
| M1 | mage: spec auto-detect, context | |
| M2 | mage: Weights tab (Frost, mage specs only) | |
| M3 | mage: tooltip (Frost spell damage; swords yes, maces no) | |
| M4 | mage: Gear Plan sane (first five rows) | |
| N1 | AH: button, panel, hide kept | |
| N2 | AH: scan, progress, counts, time | |
| N3 | AH: rows (suffix, slot, lvl N, gain, price, gain/g) | |
| N4 | AH: sorts | |
| N5 | AH: hover tooltip | |
| N6 | AH: click -> listings; manual buy works | |
| N7 | AH: Gear Plan "AH:" price and strip line | |
| N8 | AH: cancel, close mid-scan, own search | |
| O1 | our popups; then Skull from the target frame not blocked, taint.log clean | |
| P1 | equip prompt above Polestar; tooltip; follows; fallback place | |
| P2 | Equip: worn, chat line, ring/trinket slot; bind confirmation | |
| P3 | in combat: After combat, then Equip | |
| P4 | queue 1 of 2; Not now | |
| P5 | Never; Settings count and Clear | |
| P6 | switch off, minimum gain, quiet with Polestar's Gear on | |
| Q1 | new class: spec auto-detect, context | |
| Q2 | unsupported spec: message, Settings choice | |
| Q3 | Weights radios, Settings spec + healer line | |
| Q4 | tooltips by proficiency; druid polearm / shaman 2H answer | |
| Q5 | score = website | |
| Q6 | Gear Plan sane (two-handers for druid/shaman/paladin) | |
| Q7 | AH scan steps and rows | |
| S1 | melee/hunter/tank: spec, reference weapon, tank note | |
| S2 | slow vs fast weapon: speed line, score = website | |
| S3 | dagger / bow-gun-crossbow rules in the tooltip | |
| S4 | dual wield: better hand, no item planned twice | |
| S5 | Gear Plan sane (two-handers, daggers, ranged types) | |
| S6 | Weights tab: supported specs, speed rows | |
| R1-R10 | Recorder: question, state, pulls, mobs, sheet, meal, AFK, export/upload, reminder, no taint | |
| N13 | AH panel: "Scored for: <Spec> (source)", changes with Settings | |
| N14 | AH: last scan back on reopen (other character too), deal tag + tooltip, Deals sort | |
| U1 | /psg export gear: line, paste on the website fills the character | |
| V1-V3 | Update notices: hidden channel, older one sees one line + title line, off leaves the channel | |
| Z1 | Dual spec probe: other config id, points (__, __) | |
| Z2-Z10 | Dual spec: /psg spec, tooltip line, blue arrows, window switch, swap, Settings, reward mark, keep-it line, sheet | |
| X1-X4 | Crafting materials: Codex cost units, Auctionator price, row cost tags, Materials tooltip vs the profession window, names load | |

## Known limits (tell me if they bother you)

- Dual spec (0.8.1): the other spec is compared with the best items you own for it in your bags and on you;
  the bank is not read. The equip card scores your active spec (Settings > Spec changes it); the auction house
  panel starts on your active spec and its **Scored for** dropdown switches it to your other spec (or any
  supported spec) for that visit. Shift's "how?" breakdown is for the active spec only. The window's equipped
  strip keeps showing what you wear while it shows the other spec (its badges compare with the other spec's
  owned set).

- Crafting materials (0.7.24): prices are the cheapest of a vendor (Polestar's data, any vendor that sells it,
  an unlimited one before a limited one), Auctionator's or TSM's last seen auction price, and the addon's own
  scans (they record gear only, so materials rarely have one); an unpriced material made by a profession is
  priced from its own materials (at most 3 crafts deep). Materials you already have are listed, not taken off
  the total. Vendors of the other faction are not left out (the price is the same).

- Quests in Polestar (0.7.13) use Polestar.Lookup.Show, which Polestar does not list as public API:
  a Polestar update may change it (then Shift-click prints "Update Polestar to open quests in its
  Lookup" instead of opening it). Only primary professions count for crafted items (Cooking, First Aid,
  Fishing never hide anything); a client that reports professions only by name is matched on English
  names (other languages: nothing is hidden).

- Dungeon recording (0.7.14): Forever closes the combat log to addons, so heal and damage numbers are the
  game's damage meter's per-fight totals (no single heals, no crits); overheal only if the meter gives it
  (else -1); the biggest hit only when the game shows hit sizes to addons (flag u otherwise); your mana
  only if it is not secret (flag p; Forever kept it secret so far). Without an assigned tank role the tank
  is the party member who took the most melee damage that fight. Party members who share a class and
  whose names/GUIDs are secret cannot be told apart (flag c avoids guessing).

- Update notices (0.7.9) work only from 0.7.9 on (older versions neither send nor listen) and only while
  someone on a newer version is online. The hidden channel takes one of your chat channel slots (none
  free: no notices). Anyone can join a channel named PoleSimGear and send versions; a fake one is
  ignored unless it is at most one minor version ahead, and a squatter who sets a channel password would
  just switch the notices off.

- Recorder: Forever closes the combat log to addons, so kills come from UNIT_DIED / PARTY_KILL and the
  XP from the kill's chat line (its number only); a mob's identity can be secret in combat on some
  content (pull flag "s": the mob is counted but not described; since the recorder-fixes build such a
  kill still counts from its XP line, with creature id 0, while a grey mob's kill there, which pays no
  XP, is not counted). Active play = activity (moving,
  casting, fighting, looting, quests) with gaps under 2 minutes and the AFK flag off; standing still
  reading quest text for over 2 minutes counts as a pause. Creature types are the client's words (in its
  language).

- A drop of dungeon trash counts as "Dungeon" (as on the website), so some BoE greens show as dungeon
  drops with a small chance.
- Reputation, PvP, raid and "opened from an item" (container) sources are not listed.
- Crafted items are gated by "about level = skill / 5" (the website's rule), not by your profession.
- The tooltip compares one item with what you wear: a one-hander under a worn two-hander says it
  leaves the off hand empty, while the window pairs it with the best off hand (R9).
- Weapon sets mix bands with look ahead: a level-23 off hand paired with a one-hander you can wear now
  is scored with the weights of its own level, like every "coming up" row.
- Warrior and Paladin Protection (0.7.1): tank weights are less certain (Stamina, armor, avoidance).
  Prot Paladin's level-60 weapon speed weight is set to neutral (PoleSim's sim and wowsims/forever
  disagree on it); below 60 faster weapons score better until ~55.
- Weapon speed counts at most 0.6 s from the reference weapon (the range PoleSim measured): a 3.8 s and a
  3.4 s two-hander score the same speed part when the reference is 2.8 s. Within the range the speed
  weight is a straight line; PoleSim's check found the real gain flattening above the reference at
  higher levels (the line overstates a slower weapon by up to ~3% of its score).
- Hunters' melee weapon is scored as a two-hander (PoleSim plays them with one); dual-wielding hunters
  get no off-hand list.
- Relics (idols, totems, librams) score their stats only; their effects are not modelled, so every relic
  scores 0 today and the auction house scan does not search for them.
- Druid, Shaman and Paladin: the window suggests two-handers only (PoleSim plays them with one, as the
  website does); a shield or off hand gets a tooltip score and AH rows, not a Gear Plan row.
- Restoration and Holy weights are leveling weights (killing while questing), not dungeon healing.
- If the client leaves an item's equip bonuses out of its stats, the tooltip fills that whole group
  from PoleSim's item table (Shift shows "(item table)" on those lines).
- Tooltip (live stats) and window (shipped table) can differ when Forever changes an item before the
  table is regenerated; table weapon DPS is rounded to 2 decimals.
- Polestar's own reward highlight (vendor value, the coin) stays on even after answering Yes.
- If Polestar changes its internals, a part turns off instead of erroring: no route tags (guide),
  "Polestar's Codex is not available" (Codex), no question (settings), or an orange "some sources
  could not be read" line.
- One pick per ring and trinket pair: a pick replaces the weaker (or empty) one of the two.
- Progress counts upgrades available now (look ahead is ignored).
- The Sources tab ignores the Sources checkboxes (it has its own kind pills).
- At most 3 open-world drops per item (the likeliest).
- "elite" on a quest = the Codex lists hostile elites at one of its objectives for your side (it has no
  group-quest flag).
- Columns say "Gain" (the mockup's "Δ" may not be in the game font).
- The dropdowns and the right-click menu are our own popup (Blizzard's menus taint the unit menus).
- Auction house: the scan sees what the browse list shows (one row per item, its cheapest price); a
  browse row that stands for every suffix is scored with its best suffix ("any suffix"). Under a staff a
  one-hander is paired with the best off hand for sale (not with a Gear Plan item). After a scan the
  auction house's own list shows the scan's last search. Prices are not kept after the auction house
  closes.

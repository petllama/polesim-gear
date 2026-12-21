# PoleSim Gear

Version 1.1.0. WoW: Forever addon: PoleSim's simulated, level-banded gear weights in game. Item scores with a
"how?" breakdown, upgrade arrows, the best quest reward, and a gear planner window with where to get
each upgrade.

**Download:** the latest zip is on the [Releases page](https://github.com/petllama/polesim-gear/releases/latest) (or via the CurseForge app).
Unzip it into `World of Warcraft/_forever_/Interface/AddOns/` (a new install or an update that adds files — including 1.1.0 — needs a full game restart; `/reload` won't load new files).

**Support:** Join the [Polestar Discord](https://discord.gg/polestar) for PoleSim Gear questions,
feedback and bug reports. In game, open `/psg` → **Settings** → **Support / Discord** and press
**Ctrl+C** (**Cmd+C** on Mac) to copy the invite.

**Supported classes and specs** (weights from PoleSim's simulation of each spec leveling):

| Class   | Specs with weights                      | Default spec* |
|---------|-----------------------------------------|---------------|
| Priest  | Shadow, Holy, Discipline                | Shadow        |
| Mage    | Frost, Fire, Arcane                     | Frost         |
| Warlock | Affliction, Demonology, Destruction     | Affliction    |
| Warrior | Arms, Fury, Protection†                 | Arms          |
| Rogue   | Assassination, Combat, Subtlety         | Combat        |
| Hunter  | Beast Mastery, Marksmanship, Survival   | Beast Mastery |
| Druid   | Balance, Feral (cat), Restoration, Feral (tank)‡ | Balance |
| Shaman  | Elemental, Enhancement, Restoration     | Elemental     |
| Paladin | Holy, Retribution, Protection†          | Holy          |

\* The spec used before you have spent any talent points (below level 10). Druids, shamans and paladins
start on their caster spec (the website's import starts them on Feral, Enhancement and Retribution).
You can pick another in Settings (or `/psg spec`) at any time.

‡ Feral (tank) is PoleSim's bear-tank leveling build (questing in Bear Form). Its talents use the same
Feral tree as the cat build, so the addon can't tell them apart: Automatic always means Feral (cat), and
you pick Feral (tank) in Settings > Spec or with `/psg spec bear`; the choice is kept for the character.
It is listed once its weights ship; like the other tanks its weights are less certain.

† Tanks (since 0.7.1): Protection weights are less certain than the others: Stamina, armor and
avoidance rest on the least validated parts of PoleSim's model (the Weights tab says so). Prot Paladin:
block is a damage stat from 42 (Holy Shield, Reckoning), faster weapons score better until ~55, and the
level-60 weapon speed weight is set to neutral (PoleSim's sim and wowsims/forever disagree on it). Tanks
are planned with a one-hander and a shield.

**Weapons (melee classes and hunters, 0.7.0).** A weapon scores its DPS and its **speed**: at the same
DPS, abilities that add weapon damage hit harder with a slow weapon, so Arms, Retribution and
Enhancement value slow two-handers, Combat and Subtlety a slow main hand, and most dual wielders a fast
off hand. Speed counts against the weapon PoleSim fought with at your level (the "reference"; the
website's upgrade finder names it), at most 0.6 s either way, the range PoleSim checked; Shift on a
tooltip shows the speed part. Off-hand weapons have their own DPS and speed weights. Assassination and
Subtlety need a **dagger in the main hand** (Backstab, Ambush, Mutilate) and hunters a **bow, gun or
crossbow** (not thrown): other weapons are never an upgrade there and the tooltip says why. Dual wield
(rogues from 10, Fury warriors from 20, as PoleSim plays them): a one-hander compares in the hand where
it gains most, and a set never plans one item in both hands. Feral druids score weapon DPS only (the paw
ignores the weapon's speed).

**Which weights should I use?** Start with Open World Questing for solo leveling. It accounts for
damage taken and recovery between kills. On the Weights tab, switch to Dungeon DPS for group damage,
Dungeon Tank for tanking or Dungeon Healing for healing, where available. A quick boss kill with full
mana doesn't tell you how much mana you'll have left three pulls later. We're checking both before
recommending a single set for everyone. The explanation reopens in Settings → Leveling weights.

**Dungeon check:** Questing comparisons show the item stats you gain and lose. For an upgrade against
worn gear, look for estimated losses over 5% or 10% of maximum health or mana. When a reliable estimate
isn't possible, check the raw stats. The check excludes set bonuses. It doesn't change scores, arrows
or equip prompts. Even without a warning, check what you give up.

**Healing while leveling:** Even as Shadow you can compare Dungeon Healing without changing talents.
Keep useful Intellect, Spirit and healing pieces before selling your old gear. Switch back to Questing
when solo. Even healer specs use solo priorities in Questing, not dungeon healing priorities.

**Paladins:** PoleSim's spell power weight counts damage and Holy Light's healing, and every paladin spell
hits for Holy damage, so "+spell damage" alone scores like Holy spell damage and "+healing" at what spell power
adds through Holy Light (spell power minus Holy spell damage). The website scores them the same way.

Druid, Shaman and Paladin relics (idols, totems, librams) are scored by their stats only; their effects
(e.g. "Increases the damage of your Moonfire spell") are not, so they score 0 today. PoleSim plays Druid,
Shaman and Paladin (and Arms warriors, hunters' melee weapon and Fury warriors below 20) with a
two-hander, so the window suggests two-handers for them (no off hand list); tooltips still compare a
shield or off hand with yours.

**Works standalone — Polestar is optional.** PoleSim Gear ships its own open-source item source
database (`Data/Sources.lua`, GPL-3.0), so tooltips, upgrade arrows, quest reward marks, the equip
prompt, the auction house panel and all five window tabs (Gear Plan, Slot Upgrades, Sources, Weights,
Settings) work with no other addon installed. Waypoints use TomTom when installed, or Blizzard's
built-in map pin otherwise.

**Optional Polestar integration:** if Polestar is installed, PoleSim Gear automatically uses
Polestar's live Codex and unlocks guide-route tags ("in 12 steps", preferring upcoming guide quests),
Shift-click to open quests in Polestar's Lookup, Polestar's navigation arrow for waypoints, equip
prompt docking above Polestar's guide window, and gear-score coexistence. If `LibForeverData` is
installed without Polestar, PoleSim Gear also uses it as an optional spawn-coordinate fallback.

Scores equal the PoleSim website's armory for the same item, spec and level
(https://polesim.petllama.com/#armory): the data in `PoleSimGear/Data` is generated by
`forever/tools/gen_addon_data.py` in the PoleSim repository (not public).

**Releases are automatic:** pushing a new `## Version` in `PoleSimGear/PoleSimGear.toc` to `main` runs
the tests and publishes release `v<version>` with the zip (`.github/workflows/release.yml`); its notes
are that version's "**X over Y:**" paragraph in `docs/CHECKLIST.md` (`tools/release-notes.sh`).

## The window

`/psg`, the addon compartment button or the minimap button opens and closes it (Escape and the X close
it too; drag the title bar to move it, the grip at its bottom-right corner to resize it (780x500 up to
the screen; the place and size are kept per account), drag the minimap button around the minimap's edge). The header
shows your level and spec, your gear score (the sum of what you wear), the gear plan's progress and the
look ahead (upgrades up to 5 levels ahead). On the left: the Sources checkboxes (Quests, Dungeons,
Crafting, Vendor, BoE / World; kept per character; green world drops count as BoE / World even when
seen in a dungeon, Dungeons keep boss drops and blue+ items) and what to show (All gear, Upgrades only,
Wishlist). At the bottom: your equipped gear, with a dot on each slot that has a plan (green: a suggested
upgrade, gold: your pick; hover a slot for the item and its gain), and the stat weights in use.

- **Gear Plan:** one row per slot: your pick, else the suggestion: the best upgrade from an upcoming
  quest of your Polestar guide within 2 levels when it gains at least half as much as the best overall
  ("near quest", with the best overall's "BiS +N"; a smaller one is only named in the row's tooltip;
  Settings can turn this off), else the best upgrade, with its gain and source. Click a
  row for that slot's upgrades; right-click: back to the suggestion, wishlist, open the quest in Polestar;
  Shift-click a quest-sourced row: the quest in Polestar's Lookup. BoP crafts of a profession you can't
  take up any more (you have two others) are not suggested. Hover: the game's item tooltip (with
  its random suffix), then the "how?"; Shift compares with what you wear.
- **Slot Upgrades:** every upgrade of one slot, with its level, source, "in 12 steps" for a quest one
  of your open Polestar guides turns in ahead of you ("The Barrens, in 30 steps" for another tab,
  "next guide: X" for the guide yours goes on to; the item's tooltip says it too) and "needs: X first"; **Set as plan** makes one the slot's pick (per spec); "Show all (N)"
  when the list was trimmed. The star adds an item to your wishlist (in every list).
- **Sources:** where to go: dungeons, quest zones, professions, vendors and world drops, each with its
  upgrades; **Waypoint** sets Polestar's arrow to a quest giver, a dungeon entrance or a vendor
  (through Polestar's Nav API). Crafted items show what their **materials cost** ("Tailoring 100 · mats
  ~1g 20s"; "45s+, 1 unknown" when some have no price; Slot Upgrades and the Gear Plan too, where it fits),
  and hovering one lists each material with its count, price, where the price comes from (vendor from
  Polestar's data, AH from Auctionator, TSM, the addon's own scans, or "from materials" for a bolt or bar
  priced from what it is made of) and how many you have. Auction prices need Auctionator or TSM.
- **Weights:** your band's weights (step through the other bands) and the spec switch.
- **Settings:** minimap button, tooltip score line, upgrade arrows, the quest reward mark, preferring upcoming guide quests,
  comparing weapons with the best weapon you own (see below), the look ahead a new character starts with, the equip prompt (on/off, minimum gain, the never list),
  Polestar's gear-score question, and the spec (Automatic, or one of your class's specs with weights).

## Dual spec

Bought dual spec (level 40)? PoleSim Gear reads both specs' talents and keeps a Settings choice per spec
("Spec 1" / "Spec 2"; the active one is marked). Your other spec's gear usually sits in your bags, so it is
compared with the best items you own for it, worn or in the bags (the bank is not read).

- Tooltips: a blue "<Spec> (other spec)" line with that spec's gain under the usual lines.
- Bags, loot, merchant and mail: an item that is an upgrade only for your other spec gets a blue arrow and
  gain (green stays for your active spec).
- Quest rewards: the other spec's best choice gets a blue mark with its name when it differs.
- The window: click the spec card at the top left ("Shadow / Holy") to see the Gear Plan, Slot Upgrades,
  Sources and weights for the other spec; its gear plan picks are its own. Click again to go back.
- Auction house panel: the **Scored for** dropdown at the top right switches the AH list to your other spec
  (or any supported spec for your class) without changing Settings > Spec, comparing against the best items
  you own (bags included) and rescoring the current scan at once; resets to your active spec when the AH closes.
- Looting an upgrade for the other spec asks nothing, one chat line says to keep it.
- Swapping specs rescores at once; with recording on, a swap writes a character sheet.

## Weapon swapping

For players who carry more than one weapon set (a Feral druid fighting with a mace in forms and healing
with a staff out of form): with Settings > "Compare weapons with the best weapon I own (bags included)"
(on by default) the main hand, off hand and two-hander upgrades are compared with the best weapon set you
own, worn or in your bags (not the bank), scored for your spec and level by the same rules as worn items.
So wearing the healing staff no longer turns every mace into an upgrade "over the staff": the Gear Plan's
Current item shows the owned weapon marked "in bags" (hover says why), and Slot Upgrades, Sources, the
item tooltips ("compared with ... (in bags)"), the bag arrows and the auction house scan all use it. The
owned weapon itself gets no arrow; if it is new in your bags, the equip prompt still asks to wear it
(compared with what you had before it). The gear score in the header and the progress count what you
really wear. Untick the switch to compare with your worn weapons only.

## Equip prompt

New gear that reaches your bags (loot, a quest reward, mail, a purchase, a trade) and is an upgrade you
can wear now asks once to be equipped: a small card directly above Polestar's guide window (under the
minimap when that window is hidden; drag it there to move it) with the item, its slot and the gain in
green, **Equip** and **Not now**. Several upgrades queue ("1 of 3"). Hover the icon for the item's
tooltip. Equip puts it in the slot it replaces (the weaker ring or trinket); an item that binds when worn
still brings up the game's own confirmation. In combat the button says "After combat" and comes back when
the fight ends. Right-click the card: **Never for this item** (kept for the account; Settings > Clear
forgets the list). Items already in your bags at login, moved between bags or just taken off never ask.
Settings: "Ask to equip upgrades I pick up" (on by default) and "Minimum gain to ask to equip" (any, 1%,
3%, 5%). While Polestar's own Gear module is on, its "Wear it" banner asks instead and this one stays
quiet. `/psg ask` asks about every upgrade in your bags now.

## Your gear on the website

`/psg export gear` opens a small window with one line, already highlighted: **Ctrl+C**, then paste it in
the Armory at polesim.petllama.com (**Import > Paste from PoleSim Gear**). The website fills in your
class, spec, level, race and worn items (with their random suffixes) and shows your upgrades by slot or
the **Dungeon finder** (which dungeon near your level has the biggest upgrades for you); its **Copy link**
button gives a link to exactly that page.

The line (format `PSGG1`, plain text, safe in a URL as it is):

```
PSGG1:<class>:<spec>:<level>:<race id>:<A|H>:<items>
PSGG1:priest:shadow:24:5:H:,,9796.12761,6536.12720,,6568.12761,6562.12720,,,11965.12720,,,,6564.12761,1405,,5069
```

`<items>` = 17 entries, comma separated, in equipment-slot order 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13,
14, 15, 16, 17, 18 (head, neck, shoulder, chest, waist, legs, feet, wrist, hands, ring 1, ring 2,
trinket 1, trinket 2, back, main hand, off hand, ranged; no shirt, no tabard): `<item id>` or
`<item id>.<random-suffix bonus id>`, empty for an empty slot, trailing empty slots left off. The race id
is the game's (Skyborne 95 Alliance / 96 Horde). It holds no names (character, realm, guild) and no
enchants (neither the addon nor the website scores them). A later format would start `PSGG2:`; the
website says so instead of guessing. The website's reader: PoleSim `forever/web/armory.py`
`parse_gear_string`.

## Auction house upgrades

**DaylightUI:** PoleSim Gear automatically follows DaylightUI's auction house window. Click an
upgrade to search by item name on the **Buy** tab, or right-click a weapon set to search for its
other hand. Check the suffix and price before buying. Switching back to Blizzard's window restores
direct listing selection. No DaylightUI changes are needed. Starting another browse search during
a PoleSim scan stops the scan; let one finish before starting the next.

At the auction house a **PoleSim upgrades** button sits just right of the auction house's top-right
corner; it shows or hides the panel below it (kept between sessions). Its header has a **Scored for**
dropdown showing the active spec (and your dual-spec other spec, plus the class's other specs; hover for
whether the active spec came from your talents, Settings or the default): picking another spec rescores the
AH panel for it at once (compared with the best items you own, bags included) without changing Settings >
Spec, and resets to your active spec when the auction house closes. **Scan for upgrades** runs a few
browse searches, one at a time and as fast as the auction house allows (a priest or mage: 6, cloth,
neck/rings/trinkets/off hands and cloaks, then one per weapon type; more for classes with more armor
types (leather, mail from 40 for a shaman, plate from 40 for a paladin, shields) and weapon types; usable items, common to epic, up to
your level + the window's look ahead, searched to at least your level + 2 for the price history); **Cancel** stops it. Each item found is scored like the window
(against what you wear, rings and trinkets against the weaker one, weapons as one set: under a staff a
one-hander counts with the best off hand for sale) and listed when it is an upgrade: icon, name with its
suffix, slot, **lvl N** in gold for an item above your level (scored with that level's weights), gain,
the cheapest price, and gain per gold. Sort by **Gain**, **Value** (gain per gold), **Price** or **Deals**; the
**Slot** dropdown beside them shows one slot only (**All slots** by default; it lists the slots found with
their counts, e.g. "Rings (12)", keeps your choice while the auction house stays open and goes back to
All slots when it closes). Hover a
row for the game's tooltip with PoleSim's lines and the price; **click it to see its listings** in the
auction house, cheapest first. Buying is yours: PoleSim Gear never bids or buys.

While the auction house is open after a scan, the Gear Plan says **AH: <price>** on a plan item for
sale, and an equipped slot's tooltip names a scanned item that beats the plan (**AH: <item> +N
(<price>)**). The last full scan is kept for your realm and faction (every character there shares it):
when the auction house opens again the list is back, re-scored for the character there, with "Last scan
3 h ago" until you scan again; those prices are a hint (a click opens the live listings). Each scan also
keeps one price a day per item (the day's cheapest, 14 days; items unseen for 30 days are forgotten,
3000 items at most), from every item scored, upgrade or not. A row priced at most 60% of the item's
usual price (the median of 3 or more earlier days; today never counts) gets an orange **deal** tag and
a tooltip line "Deal: 45% below usual (median ... over N days)"; **Deals** sorts them first, biggest
discount first. Without 3 earlier days nothing is called a deal. Scans search 2 levels past your level
(or the look ahead, if more) for the price history only; the list stays within your look ahead. The auction
house's own list shows the scan's last search afterwards (search again as usual). If the browse list
gives one row for every suffix of an item ("... of the Owl", "of the Bear"), the row is scored with its
best suffix and says "any suffix"; its listings show each one's suffix (with the upgrade arrow).

## Update notices

Addons can't go online, so PoleSim Gear (0.7.9 and later) hears about a newer release from other
players' PoleSim Gear. When someone online runs a newer version, you get **one chat line per login**
("PoleSim Gear: version 0.7.10 is out (you have 0.7.9): update it in the CurseForge app or from
https://github.com/petllama/polesim-gear/releases/latest") and **"Update available: 0.7.10"** under the
window's title. No popup; in combat the chat line waits until the fight ends. Update in the CurseForge app or from the
[Releases page](https://github.com/petllama/polesim-gear/releases/latest).

How it works: about 20 s after login (out of combat, outside instances) PoleSim Gear joins a **hidden
chat channel** `PoleSimGear` (a temporary one: not saved with your chat settings, added to no chat
window, its join notices filtered out, so you never see it; it takes one of your channel slots, and if all
are taken it quietly skips). It says hello with its version once (at most every 30 minutes, so a
`/reload` says nothing); a player on a **newer** version answers once after a random 2-10 s (only one
answers: the others hear the answer and stay quiet; each answers at most every 5 minutes). The messages
are hidden addon messages.

**Privacy:** only the version number is sent (`hello 0.7.9` / `ver 0.7.9`), on that hidden channel: no
name, gear, level or recording (the game itself shows channel members to anyone in the channel, as for any
chat channel). A version heard counts only if it looks like a release (x.y.z), is newer than yours and at
most one minor version ahead (a made-up `9.9.9` is ignored); it is kept 7 days (account-wide, in your
SavedVariables).

**Turn it off:** Settings > "Update notices (joins a hidden PoleSimGear channel)" (on by default). Off,
PoleSim Gear leaves the channel (or never joins), sends nothing and so hears nothing. `/psg version`
prints your version, the newest one heard of (and when) and whether you are in the channel.

Versions before 0.7.9 neither send nor listen: the notices start working once players are on 0.7.9.

## Recording for PoleSim (opt-in)

PoleSim Gear can record how a character levels so PoleSim's model (fight lengths, kills per hour, rest,
regen, casts per kill) can be checked against real play. It is **off until you say yes**: on the first
load of a version with the recorder a PoleSim-styled dialog asks **"Help improve PoleSim's gear
weights?"** once for the account (**Yes, record** / **No thanks**); Settings > "Record leveling data for
PoleSim" changes the answer any time. Data is kept per character in your SavedVariables
(`PoleSimGearCharDB`), about the last 20 hours of active play.
If you previously opted in on 1.0.x, recording pauses until you agree to the expanded dungeon
observations. Existing recordings remain available. A previous refusal stays off.

**Recorded** (nothing named):
- a character sheet at login and at every level-up: level, class, race, base and effective Strength,
  Agility, Stamina, Intellect, Spirit, max health and mana, armor, attack power, ranged attack power, spell
  power per school, bonus healing, melee/ranged/spell crit, hit, spell hit, dodge/parry/block, the part of each
  attribute that comes from buffs, the game's mana regen out of combat and while casting, weapon damage and speed, worn item ids (with suffix and
  enchant ids), talents (node and rank);
- each pull: when it started and ended (seconds into the session), how many mobs fought you, each mob's
  creature id, level, creature type and whether it uses mana, your casts per spell, kills and the XP each
  paid, the gap since the previous pull;
- meals (Food/Drink: how long you sat, the aura's length, whether a pull interrupted it), deaths (level,
  the mobs and their levels, the fight so far, time until alive and until the next pull), XP and rested
  at the session's start, each level-up and the session's end, and pauses over 2 minutes (AFK flag, or no
  combat, movement or casting) so only active play counts;
- item data drift: at each character sheet, the worn and bagged items are compared with PoleSim's item
  table (the same check as `/psg drift`); only items whose stats differ from what the game shows are
  recorded: item id, random suffix id, the stat, PoleSim's value and the game's value (the client build is
  in the export already). Each difference once per character (again only if the game's value changes), at
  most 50 per export; items the game hasn't loaded yet wait for the next sheet. It lets the website spot data
  bugs (a hotfix PoleSim's table lacks) from many players at once;
- dungeon group fights (0.7.14), only while you are in a party inside a dungeon: per fight the dungeon and
  difficulty ids, the pull number in this visit, a boss encounter's id and whether it was won, the mobs
  (creature id, level, elite/rare/boss rank), the party's classes and levels by role (you, tank, others),
  your healing per spell split by target role (overheal when the game gives it) and your shields, the
  damage the party took per role (melee or spell, by mob id and spell id, the biggest hit) and deaths per
  role, your own mana every second (only when the game lets addons read it), your +healing, Spirit,
  Intellect and mana regen at the start, drinking time since the last fight and your casts with their
  time into the fight. Forever's combat log is closed to addons, so heal and damage totals come from the
  game's own damage meter, read right after each fight. Where readable, the recorder also notes your
  active resource and maximum, form, buffs, learned spells, weapon skills, ammo, pet family and activity,
  and cast outcomes with target roles. An unavailable sample is not a zero. A failed cast doesn't prove
  you ran out of mana. Up to 200 dungeon fights can be held; `/psg group` shows
  whether it is recording where you are and what the last fight could read. Party members are told apart
  in memory only (to sort them into roles); no name or GUID is stored.

**Never recorded:** names (yours, your realm, guild, party, other players or mobs), chat, gold, map
position or current health. Character sheets include maximum health and mana. Power samples are yours
only and limited to dungeon groups.

**Uploading:** every 2-6 hours of active recorded play (your choice: Settings > "Ask me to upload
every" 2 h / 4 h / 6 h, default 2 h, counted from your last upload; a new choice applies at once), at a
calm moment (out of combat, not in an instance, not casting, no other PoleSim popup, not at the auction
house, mail, a vendor or a trainer) a card asks e.g. **"2 h of leveling recorded. Upload it?"**: **Copy export**, **Later** (asks again after an hour
of play) or **Stop asking** (recording goes on; the Settings > "Ask me to upload every" switch turns it
back on). `/psg export` (or Settings > Export now) opens the export any time: one line of text, already
highlighted: **Ctrl+C, then paste at polesim.petllama.com/upload**. A big export comes in numbered parts
(Next). After sending, the website shows a 6-character code: click **I uploaded it** and type it in; only
then are the uploaded records removed from your SavedVariables (nothing is deleted otherwise, apart from
the 20-hour cap). If the window says **Oldest batch only**, upload all parts of that batch, confirm
its code, then run `/psg export` again for the remaining records. Old and new fights can share an
export. `/psg record` prints the state.

The export is compressed with LibDeflate (zlib licence, bundled in `PoleSimGear/Libs/LibDeflate`, loaded
through LibStub, public domain, `Libs/LibStub`). The recorder adds new files: **a full game restart** is
needed the first time (not just `/reload`).

## Commands

- `/psg`: open or close the window.
- `/psg spec`: the spec in use and your talent points; `/psg spec auto` or `/psg spec <name>` (e.g.
  `shadow`, `frost`, `balance`, `bear` for Feral (tank)) chooses it (only specs with weights; Feral (tank) is
  never chosen automatically). Automatic = the talent tree with
  the most points; a tie goes as on the website's import, to the spec name later in the alphabet (Frost
  over Fire over Arcane, Shadow over Holy over Discipline, Destruction over Demonology over Affliction,
  Restoration over Feral over Balance, Restoration over Enhancement over Elemental, Retribution over
  Protection over Holy, Protection over Fury over Arms, Subtlety over Combat over Assassination,
  Survival over Marksmanship over Beast Mastery); no points yet = Shadow for a priest, Frost for a mage,
  Affliction for a warlock, Arms for a warrior, Combat for a rogue, Beast Mastery for a hunter, Balance
  for a druid, Elemental for a shaman, Holy for a paladin.
- `/psg version`: your version, the newest one heard of, and whether update notices are on (Update
  notices).
- `/psg minimap`: hide/show the minimap button (saved for the account).
- `/psg ask`: ask to equip every upgrade in your bags now (the equip prompt, even for items there at login).
- `/psg polestar`: ask again whether to turn off Polestar's own gear scores (forgets the earlier answer).
- `/psg drift` (or `/psg drift <itemID>`): compares PoleSim's shipped stats with the game's live stats for
  everything you wear and carry (or one item) and lists the differences (`spi 4 -> 6`: shipped -> live),
  e.g. after a Blizzard hotfix; items the game has not loaded yet are requested: run it again.
- `/psg export gear`: your gear as one line for the website's Armory (Your gear on the website).
- `/psg export`: the recorder's copy-paste export (Recording for PoleSim); `/psg record`: recording on/off,
  hours recorded and since the last upload.
- `/psg group`: whether dungeon group recording is on where you are (in a party inside a dungeon) and what
  the last dungeon fight could read (healing, the tank's damage taken, mana or "secret").

## Development

- Tests: `luajit tests/run.lua` and `lua5.1 tests/run.lua` (LuaJIT = Lua 5.1 + bit, as in the client).
- Full load against the installed Polestar's real Codex (local only): `luajit tools/fullload.lua
  [level[:class[/spec]] ...]` (e.g. `18:mage/frost`; `TOP=5` prints the Gear Plan's first rows) opens
  every tab, list and action and reports errors, build time and memory; its auction house pass runs a
  scan against a fake browse server built from the shipped items and prints the top 5 by gain and by
  value.
- Install into the game: `tools/install.sh`. Package: `tools/package.sh`.
- Recorder export fixture for PoleSim's website tests: `luajit tools/record_fixture.lua DIR [seconds]`
  writes `export.txt`, `summary.json` and `code.txt` (copy them to PoleSim's
  `forever/web/tests/fixtures/record/`). The fullload run also records 200 pulls with recording on and
  prints the handler cost per event and the export size.
- In-game checks: `docs/CHECKLIST.md`.

Licence: GPL-3.0-only (see LICENSE and NOTICE.md).

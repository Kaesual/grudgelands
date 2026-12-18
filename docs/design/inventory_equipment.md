# Inventory, Character Screen & Equipment

Decided spec (last revised 2026-10-24; established 2026-08-06).
Implementation: WP15 (character screen +
bags), WP10 (workbench UIs), WP14 (offhand slot), WP35 (weapon slot +
hand count), WP38 (native swing capability/pointability bridge), WP39
(current-ray swing authority, shipped 2026-08-10).

## 1. The inventory window (the "i" key)

- Built on sfinv pages in one shared frame. The approved UI modernization
  (2026-10-24, merged in 0.60.1) uses a 20 × 13.5 body
  (`grug_inventory/ui.lua` `UI.frame_w`, `UI.frame_h`) and adds a compact header (1.5 units plus 0.54 per extra tab row)
  with icon/text navigation and a gold active underline. All non-map
  tabs share that frame; Map & Quests keeps its larger responsive window
  and uses the same navigation. See the [presentation contract](../technical/ui-presentation.md).
  Live page bodies, including Help's Sound controls, use real coordinates
  inside the header's container. Inventory capacity is unchanged.
- **Tabs, in this fixed order** (one table, `grug_inventory.TAB_ORDER`, not
  the mods' load order): **Inventory** (the homepage, what "i" opens) ·
  Character · Talents & Skills · Crafting · Social (Party & PvP until
  Round 67) · Map & Quests ·
  Help (0.45.1; before, Help came before Map) · Admin Mail (Round 48, only
  with the `mail_admin` privilege, [mail](mail.md) §6). The quest log is in
  the map window. Creative's tabs, for creative players, follow the table:
  one Creative entry in the row, and its category row only while a Creative
  page is open (Round 67 ruling 9).
- **Inventory views** (`grug_inventory.inventory_view(player, mode,
  context)`): `main[9..]`, then each equipped bag's content list in slot
  order, as one continuous 8-wide grid in a scroll area: each bag starts in
  the column right after the previous list's last slot, so only the very
  last row may be partial (one 12-slot bag makes one and a half rows; the
  user, Round 48 playtest, replacing the round's earlier "half-empty rows
  are accepted"), and the hotbar (`main[1..8]`) below it, outside the
  scroll area. Both are boxed like the Inventory tab (Round 45 playtest,
  `grug_inventory.LAYOUT`): an **Inventory** box with the grid and its
  scrollbar and the **Hotbar** panel, each labelled inside, top left
  above the slots. **Full** shows eight rows (the Inventory tab, layout
  below); **short** shows two (every other tab with an inventory), its
  Inventory box right above the Hotbar box; **station** shows four
  (`grug_inventory.VIEW_ROWS`; three in 0.49.1 ruling 6): the forms of the furnace, chests, the bookshelf, the vessels
  shelf, the Claim Stone and the profession workspaces (furnace and dual
  furnace) put their own content at the top (the node and workspace forms
  in a box labelled with the station's name) and the station view below it (`grug_inventory.station_formspec`, `STATION` geometry,
  built per viewer). The Hotbar box is at the same
  place in every tab, so it does not jump on a tab switch; page content
  ends above the short Inventory box (`VIEW_GEOMETRY.top`). The scrollbar's
  thumb shows the visible share of the rows, so it can be dragged. A page asks the frame for its view and never draws `main`
  itself; Help and Social show **no** view (Round 44 lane PP): their
  content has the whole window. The scroll position is kept per view and sent back with every
  rebuild (the client forgets it on a resend), so equipping a bag, sorting
  or a station form's re-show (a burning furnace's) keeps the place; a pure
  scrollbar event re-sends nothing. No listring in
  the views: shift-click has no job inside one inventory. On a page whose
  rings send `main` to another list (the Crafting tab's target slot or
  overflow, the creative list, a station form's list), each bag the view
  shows rings to the same list (Round 45 playtest, `ui.lua` `bag_rings`).
- **Hotbar layouts A and B** (Round 50 rulings 1–3, `grug_inventory/hotbars.lua`):
  every character has two eight-slot hotbar layouts. The shown one is
  `main[1..8]`, the hotbar the engine draws; the other one waits in the
  player list `grug_hotbar_store`, which no form draws, and player meta
  `grug_inventory:hotbar_layout` names the shown one ("A" or "B", missing =
  A). Every character, new or existing, starts on A with its hotbar as it
  was; B starts empty. A **switch** exchanges the two rows whole in one
  step (counts, wear, metadata and empty slots kept); it is allowed at any
  time, in combat too, and first cancels a pending cast, eating, the bow's
  draw and held input like a stun does (a fresh press is needed; a held
  swing loop ends, the weapon's due time stays; cooldowns and paid costs
  stay, and the cooldown overlay follows the skill to its slot on the new
  layout); one switch per 0.25 s at most, an anti-spam limit, not a
  cooldown. The control is two small buttons, **A** and **B**, the shown
  layout using the selected theme role and the other the normal role, right of the
  hotbar's slots in every inventory view (so on every inventory page, every
  station form and the mail's Write tab) and in a **Hotbar** row of the
  quickbar (E), headed **Active Hotbar**. A switch re-shows the form it was made in, at its scroll
  position. The cursor's picked-up stack is the client's selection of a
  slot, not a server move: a switch moves nothing in flight; the picked
  stack goes with its layout and the cursor then holds what that slot holds
  now. The hidden list takes no item automatically (it is not in the give
  order), is never sorted, and refuses every inventory action, so it is
  edited only while shown. Consumers count and take from it last (§3, the
  give order); a soulbound item may lie in it (a switch carries the Claim
  Stone there); death and the map reset leave both layouts as they are.
- **The Inventory tab** ([UI rework spec](../planning/ui-crafting-rework-plan.md) §3.2;
  boxed layout since the Round 45 playtest, `grug_inventory.LAYOUT`):
  each area has its own box with its label inside, top left above the
  slots. On the left the **Inventory** box (the full view's eight-column
  grid and scrollbar, at most 24 + 4 × 20 = 104 slots in 13 rows; bags hold
  at most 20 slots since 0.62.0) with **Sort** on its heading; on the right,
  stacked and ending at the Inventory box's bottom, the four **Bags** slots,
  the four-slot **Potion belt** (`grug_potion_belt`, potions and elixirs
  only), the **Money** box and the Trash box (below); the **Hotbar** panel
  (the same translucent theme as the other inventory areas) is centred
  under both columns. The Money box holds the balance (e.g. "123456g 99s
  99c"), **Withdraw** (opens the Bag of Coins dialog,
  [economy.md](economy.md) §1), the Bag of Coins **deposit slot** and its
  **Auto deposit** checkbox (deposit coin bags automatically on pickup,
  Round 46). A balance
  change re-sends the Inventory page while it is the selected page (also
  with the window closed, so it opens current); money has no gameplay HUD.
  Sort orders
  `main[9..]` and the bags (never the hotbar); after a sort it ignores clicks
  for 2.5 s, with no countdown and no resend. The old Bags tab (one bag at a
  time, a 32-slot bag cut to 24) is gone.
- **The Trash box** (Round 69 rulings 1–2, `grug_inventory/trash.lua`): the
  last box of the Inventory tab's right column, as high as the Potion belt
  box and ending at the Inventory box's bottom; the Money box above it ends a
  gap earlier. It exists in this tab only, never on another tab, a station or
  a container. One slot with a ghost icon and two lines of text beside it. An
  item dragged in (a whole stack or part of one; no listring, so shift-click
  never reaches the slot) is gone at once. The box then says "Destroyed:" with
  the item's name and offers **Undo**, which returns that stack with its
  metadata and wear through the give helper until the next discard or until
  the player leaves. What does not fit stays undoable, with a hint. The state
  is runtime only: one detached list per player, always empty, and the last
  stack in memory; an action log line records each discard. Soulbound and
  bound items are refused by the guards every detached inventory has, and the
  box shows a hint in the danger colour for six seconds. A bag leaves by the
  bag rules: its contents move into the inventory first, and without room it
  stays, with the rules' feed line.
- **The Character tab:** model and eight labelled native equipment slots
  on the left with the **cloak picker** under the model, between the slot
  columns (Round 88; in every mode), the selected Stats/Effects/Achievements
  panel on the right, both above the short inventory view. The mode lives
  only in runtime context; Stats is the default. The original model preview
  remains mouse-rotatable. Stats shows the actual combat values and the
  Claim Stone status; the professions overview stays in Crafting.
  Effects retain their coarse remaining-time labels. Achievements retain
  their real catalog and bottom pager, with full tooltip descriptions.
  The Scout quiver and the Return home control remain in the equipment
  area, including travel state ([home_travel.md](home_travel.md)).
  **Shift-click** moves between the inventory and the equipment: every list
  the page draws rings to `grug_shift`, a one-slot list no page draws and
  that never holds anything (whatever another writer leaves there goes back
  through the give helper at join), whose allow callback applies the move itself
  (`equipment.lua`; a listring alone reaches only one next list and fills
  `main` from the hotbar). From `main` (hotbar included) or a bag a piece
  of gear goes into its slot — an empty slot of its kind first, else it
  swaps with the equipped piece, which takes the source cell — under the
  drag's equip rules and refusal lines; arrows go into a Scout's quiver.
  A two-hander shift-clicked over an occupied offhand swaps both hands
  (Round 66 ruling 1): the old weapon takes the two-hander's cell as above,
  the offhand piece goes into the inventory in the give order; nothing
  moves, with one "No room in your inventory for …" line, unless it fits
  there (the source cell counted as the swap leaves it). One
  equipment-change notification for both hands (the list nil).
  From an equipment slot or the quiver the item goes into the inventory in
  the give order (`main[9..]`, the bags, the hotbar last), or stays with a
  feed line when it does not fit. Anything else does not move.
  The balance, **Withdraw** and the deposit slot are on the Inventory tab
  (the deposit since Round 44, balance and Withdraw since the Round 45
  playtest).
  **The Stats mode** (Round 88, the user's ruling 8) is a list column and a
  detail box. The list, in groups with thin separators: **Maximum HP**,
  **Maximum mana** (**Maximum rage** for the Warrior) | **Strength**,
  **Intelligence**, **Dexterity** | **Armor**, **Dodge** | **Crit**; name
  left, value right. A row is a button (the navigation hover and selection
  textures); hovering Strength, Intelligence or Dexterity shows one line of
  its effect. **Maximum HP is selected whenever the page opens** (entering the
  tab, a mode button, the window's close); the selection is runtime context
  like the mode, never stored. Under the list: the Miner's Guild rank and
  balance and the Claim Stone status. The detail box (scrolls when longer)
  shows the stat's name and value, one sentence of what it does, **Effect**
  (its direct effects: maximum pool, melee damage, spell power, healing and
  absorbs, Crit and Dodge from Dexterity, Armor's reduction against enemies
  of the character's level −5, ±0, +5 and +10), then smaller **Where it comes
  from** (the pools as the calculation, base pool × class factor × each
  percentage; the others as base, level growth, each equipment slot with its
  item, talents, effects and the Dwarf's factor, then the total; a source the
  page does not know shows as "Other sources", a chance over its cap as the
  cap line) and the rule in small print. Every number comes from the
  accessors combat reads. The Damage reduction row of Round 28 ruling 21 went
  into Armor's detail. General formulas and the B/C/G/T/S legend belong to
  Help.
- Talents uses the shared frame and real coordinates for its page content.
  The existing class talent graphs and their backgrounds, details and skill
  catalogue retain separate areas; combat statistics belong to Character.
  Available/locked controls retain their sizes and wrapped tooltips. Clicking an available
  talent buys one rank immediately. Respec retains confirmation and its price.
- Help is a short player guide in eight sub-pages chosen by buttons at its top
  (the selection lives in the sfinv context; Start is the default): **Start**
  (first steps, levels and zones, capitals, protected ground), **Story &
  Craft** (tooltip "Quests & Professions"), **Basics** (ores by depth and pick tier, smelting, recipe
  discovery, skills, bags, food, repair, riding, home travel, death, parties),
  **Materials** (Round 67 ruling 16: a search field with × and Search,
  the paged list of every item that has a source in the source index or is
  a recipe ingredient, 20 rows a page with "Page x of y" and the count
  found; a click on a row shows its icon, name and "Where it comes from",
  the source lines of the recipe details pages, in a read-only text area
  that scrolls on the client; the state lives in the sfinv context),
  **Mail** (Round 48: mailboxes, postage, limits, writing to the admin),
  **Formulas** (the general pool/attribute/armor/mana formulas and the
  B/C/G/T/S legend), **About** (Discord, GitHub issues and repository,
  support link) and **Sound** (music and ambience on/off and volume per
  player, the same as `/music` and `/ambience`; Round 34). Body text is a
  scrolling `hypertext[]`; links are read-only `textarea[]` rows the player
  can select and copy, each with a `button_url[]` that asks before opening a
  browser.
- Creative includes a searchable, paged Food category derived from registered
  edible-food groups, including raw ingredients and cooked results.
- **Every equipment slot says what it is, without hovering** (decided
  2026-08-09, WP38). Eight identical empty cells plus a hover tooltip is
  not enough. Preferred: a **ghost icon per empty slot** — the slot's type
  drawn dimmed inside it (reuse the `grug_gear` art where a slot has a
  natural match: head/chest/legs/feet, weapon; offhand and trinket need two
  new 16 px silhouettes). Two constraints found while specifying it:
  - `listcolors[]` is **per formspec, not per list**, and the Character
    page also carries sfinv's main inventory and hotbar lists. Making slot
    backgrounds transparent so a ghost drawn *before* the `list[]` shows
    through therefore strips the cells from the main inventory too. So:
    draw the ghost **after** the `list[]` and **only for slots that are
    actually empty** — nothing to cover, no `listcolors` change, no effect
    on any other list. It needs the formspec re-sent on equipment change
    (`sfinv.set_player_inventory_formspec` from the existing
    `register_on_equipment_change` hook), which is a rare event.
  - **Runtime check that decides the approach**: an `image[]` over a
    `list[]` slot must not swallow the click. If it does, fall back to
    one- or two-character `label[]`s ("H", "C", "L", "F", "W", "O", "T1",
    "T2") — legibility beats prettiness here, and the existing hover
    tooltips carry the full name either way.
  - The two hand slots take their ghost and label from the class
    (Round 28): Warrior sword / shield ("Weapon" / "Shield"), Mage and
    Priest staff / spellbook ("Weapon" / "Caster offhand"), Scout bow / sword
    ("Ranged" / "Melee"). The Scout's quiver slot shows a dimmed quiver.
    Since Round 44 every slot's name is also printed beside it in the gear
    box; the tooltips stay.
- **The Crafting tab** (Round 45, [UI rework spec](../planning/ui-crafting-rework-plan.md)
  §2.16–2.22, §4.2–4.5; real coordinates; the short view below; since
  Round 57 **layout C**, [Round 57 plan](../planning/round57-plan.md)
  rulings 1–2 and 7: the list on the left, one wide box on the right, the
  right column gone): the 3×3
  grid and the recipe books are gone. Along the top the **area tabs**:
  Basic (the default), Cooking, Alchemy and the two primary slots ("Primary
  1" and "2" while empty; Round 69 ruling 7, the professions overview
  follows), beside them the chosen area's tier progress
  ("Tier 3 · 7/15" with a small bar, "Tier 6 · highest", "Not learned",
  Basic has none). An empty primary slot or an unlearned profession shows an
  empty list with how to learn it.
  - **Left, the list** (`professions.md` §1.2): the area's recipes up to
    the player's profession tier there (Basic: all), ordered by tier, then
    name; **one row per output** (Round 67 ruling 10) at its first recipe's
    place; 10 rows per page with "Page x of y"; a row is
    the output's icon, its name (a clipped name shows in full as its
    tooltip) and **×N**, the crafts the ingredients allow by the job's rule
    (stacks without metadata only), counted in one pass over the inventory
    per build, for the recipe the row shows: the chosen one, else the first
    the inventory makes now, else the first; a click opens that recipe. **Search** (the button or Enter) filters by the output's name
    on the server, at most once a second (a quicker request is ignored
    without a resend); **×** between the field and Search (0.45.1) empties
    the field and shows the whole list from page 1 at once, outside that
    limit; **Craftable only** keeps the rows whose shown recipe the
    inventory makes (by default the first it makes; a recipe the player
    chose counts as itself) and **Favorites
    only** beside it the outputs marked with the star (Round 57; both on:
    the craftable favourites; an area without one says how to mark one).
    The favourites belong to the output (Round 67), saved per character
    (player meta `grug_jobs:favorites`, the output names; a recipe id saved
    before reads as its output). The tab opens
    with no text field focused, so "i" closes it (0.45.1): every build
    sets the focus to Search (`set_focus[…;true]`), except the answer to
    Enter in a text field, which leaves the focus there; closing the
    window after such an answer resends the page once.
  - **Right, the crafting box** in three stacked areas (Round 45 playtest
    fix 3), above the job strip. **Top:** the chosen recipe's output (its
    name in up to two lines, area, tier, "makes N") and at the top right
    **Details** with an info icon (Round 67 ruling 15; it opens the recipe
    details page below) left of the favourite **star** (★ gold when marked,
    ☆ grey when not; a click toggles it). **Middle:** the made item's description
    as its tooltip reads, without the name line and without colours, in a
    read-only text area that scrolls when long (a scroll sends nothing) and
    takes the room the rest leaves; left out when the tooltip is only the
    name. Gear (weapons, armour, offhands, trinkets, tools) shows the item
    the job makes (Common, no enchants, the tier's base item level, stats,
    requirement); a raw dish shows the cooked dish of its furnace recipe and
    "Must be cooked in a furnace to become edible."; anything else its own
    description. Below it "Ingredients (have/need)" (with the
    **variant switch** "Recipe i/n ◀ ▶" at its right when several recipes
    the list shows make the output, Round 67 ruling 10: ◀ and ▶ step
    through them and wrap round), the
    ingredients with icons and have/need for the
    field's quantity, "Max: N" ("(inventory room)" when the room limits it), the
    warnings, the note of the last refused action and the XP hint:
    "Crafting this will give you a <profession> experience point" in green
    when the job counts toward the tier, grey with "not" for a lower tier,
    the highest tier or a full tier count. A group entry (0.45.1) with up
    to three members writes them out ("Carrot or Cassava", "A, B or C"; a
    single member is its name), with four or more it reads as the group's
    hand-kept name ("Any wool", "Any stone", "Any planks", "Any fruit",
    "Any berry"; a group without one keeps the generated "Any <Group
    Name>"); its icon is the member the player carries most of (the stacks
    have/need count), else the first by name; the tooltip lists every
    member. Where the player carries two or more kinds of a group entry
    (Round 46, the user's request), a **dropdown** replaces its name:
    "Automatic" (the first matching stacks in the take order), then each
    carried kind with its count. The choice drives Max, the list's ×N of
    the recipe, **Craft** and the take; it is page state only (never
    saved), choosing another recipe starts it on Automatic, and a chosen
    kind no longer carried, or a group left with one kind, falls back to
    Automatic on the next build. **Bottom:** one row: the **quantity row**
    "Quantity [−][field][+] [Max]" (stackable outputs only, default 1) and,
    right-aligned beside it, the big button **Craft**, which reads **Queue**
    while a job runs (Round 67 ruling 14: no count; the field says it), with
    the fixed muted hint "×N per craft" left of it for a recipe that makes
    more than one. A missing station
    reads "Requires: <station> nearby", a missing profession tier its reason
    and a full queue "The crafting queue is full (5 jobs)."; each draws the
    button greyed, and a click on it only rebuilds the page (checking the
    station again). Without a chosen recipe the box shows the professions overview
    (per known profession its tier, "Crafts: n/m toward tier N+1",
    "Highest tier reached." at T6 and the level-cap note, as the Character
    tab did until Round 45; rows that do not fit point to the area tabs).
  - **The enchant and upgrade boxes** (Round 45 lane EU, spec §2.24, §2.26,
    §4.6): a learned primary area shows the buttons "Enchant an item" and
    "Upgrade an item" below its list (ordinary buttons; the open box's one
    in the gold selection colour); a recipe row or an area tab returns to
    the recipe box. Both boxes end above the job strip, like the recipe
    box. Both boxes draw the **target slot** `grug_craft_target` (one piece
    of equipment; shift-click moves an item of `main` into it and back out
    through the shift-click inbox, §3; placing or taking it resends the
    page). The **enchant box**: the slot, an arrow,
    the preview (the result's image, its computed description as the
    tooltip) and right of them "Valid enchants": the profession's enchants
    valid for the item up to the
    profession tier, best tier first, each with the value it gives on this
    item ("T5 prefix: +11 Strength"); below them the chosen one's materials with
    have/need, the enchant it replaces ("Replaces prefix: +21 Strength
    (T7)", Round 56; orange with the overwrite warning "Replaces T7
    Strength with T6 Strength." as its tooltip when that is a higher
    tier), the XP hint (at the station) and, right-aligned in the bottom
    row, **Enchant now** (5 s), which reads **Queue Enchant** while a job
    runs; with an enchant chosen, **Details** at the top right opens its
    details page. The **upgrade box**: the slot, the item level and the cap
    ("Cap 30 (Weaponsmith tier 3)"), the resulting item level, the
    materials for N levels, and the bottom row **+N levels** with **Max**
    (to the cap, as far as the materials pay) and **Upgrade now** (**Queue
    Upgrade** while a job runs); a result that needs a higher level
    than the player's shows the permanent warning "The target item level
    exceeds your level, you won't be able to use this item before you have
    reached level N." and the yellow **Upgrade anyway** (**Queue
    anyway**). The server learns
    N only with a click, so a click for an item and count not yet shown
    with the warning shows it and the next one starts (spec §4.3); a count
    above the cap or the materials is lowered with its note. An item at or
    above its cap reads "Already at the cap (item level C)." and takes no
    level. While the item can take a level, **Details** at the top right
    opens the upgrade's details page (one level's materials, a weapon's
    Stick included). A job's line (below the bar, in the queue view) reads "Steel
    Sword: Strength T3" for an enchant and "Steel Sword +3 levels" for an
    upgrade. An item left in the slot
    goes back into the inventory at join and when a profession is unlearned
    (the give helper, then the overflow; with no room anywhere it stays in
    the slot).
  - **The quantity field** (spec §4.3): Enter recalculates and never starts;
    Craft above the maximum lowers the field to it with the job's note
    ("Not enough ingredients — quantity reduced to N") and starts nothing;
    the field echoes the last value the server knows on every resend.
    **−** lowers it by one only above 1 (from a value above the maximum
    straight to the maximum, at least 1), **+** raises it by one only below
    the maximum (0.45.1); a value that is not a whole number of 1 or more
    counts as 1, so − makes it 1 and + makes it 2.
  - **The job strip** at the box's bottom (Round 57 layout C), the same
    under every box (another recipe, the overview, the enchant and upgrade
    boxes, the queue view, the details page): a rule; while idle "No job
    running"; while a job runs the **progress bar**, one `animated_image[]`
    of 64 fill and 32 full frames (`grug_jobs_progress_bar.png`, generated
    by `tools/r45_ui/gen_progress_bar.py`) that runs 1.5 × the job time and
    starts at the frame of the elapsed time on every build, so it is full at
    the end and stays full through a late resend; beside it the small
    **stop button** (■; it stops the running job, professions.md §1.2);
    exactly one line below it naming the job ("Aspen Wood Planks ×40"),
    **no countdown** (the bar is the client's animation; the page is never
    refreshed by the second); at the right **View Queue [N]** (N the
    waiting jobs), in the gold selection colour while the queue view is
    open. Recipes stay browsable while a job runs. Above the strip, only
    while it holds something, the **overflow** (Round 47): "Overflow —
    empties into your inventory by itself" and one row of its take-only
    slots (shift-click moves a stack into the inventory in the give order,
    through the shift-click inbox, §3); a list grown beyond six slots shows
    five and "+N more".
  - **The queue view** (Round 57, wireframe "Variant C open"): opened by
    View Queue in the box: "◀ Back to recipe", "Crafting queue", "N of 5
    slots" (the running job included), then each waiting job in order with
    its icon, its line, its area ("Basic", "Weaponsmith · enchant") and
    **✕**, which cancels it and returns its ingredients and target item;
    below, "Ingredients and the target item are taken when a job is queued;
    ✕ returns them. The queue keeps running while you are offline." No
    reordering. A recipe row, an area tab or a box button also leave it.
  - **The recipe details page** (Round 57 ruling 5, wireframe "Recipe
    details"): a box like the others, so the job strip stays under it. The
    top row: **◀ Back** and "Recipe details: <name>". Then the made item's
    icon (its tooltip), name and "Tailor · T1 · Tailor Bench · makes 1",
    and **Select this recipe** for a recipe the player knows (Basic: its
    ingredients held once or unlocked; a profession recipe up to the
    player's tier) other than the chosen one: it chooses the recipe in its
    area tab and closes the page. Then one box per ingredient: its icon
    (tooltip: the item's own tooltip and its sources), "<name> ×N", "you
    have H" (orange when short), **Open ▶** when it has a recipe (never an
    exact inverse such as bars from their block; recipes that cycle back,
    the dye mixes, only when no other remains; the first the player knows,
    else the first) and, for a group entry, **Kinds ▶**;
    below, one line per kind of source, generated from the registered data
    (`grug_jobs/sources.lua`): the recipes ("Basic recipe", "Tailor T2
    recipe at a Tailor Bench"), the furnace ("Furnace: from Iron Lump"),
    the dual furnace, vendors ("Sold by every Quartermaster and 12 shops in
    the capitals, from 1c"; a race Quartermaster stands in every town and
    capital, the faction Quartermasters and the profession shops in the
    capitals), drops with their level bands ("Drops from: Fern Poacher,
    Grain Pilferer and 6 more (L1–10), leaders …, Bog Ooze"), herb and
    wild plant zones with their levels and the Alchemy tier a healing herb
    needs, mining ("Mined: Iron ore in T1–T4 rock (surface to y −700),
    Bronze pick"), trees, fishing, farming, natural ground, and one fixed
    line for the Water Bucket ("Fill an Empty Iron Bucket at water"); an
    item without any source reads "No known source.". While the box has
    room, the ingredient's own recipe follows as small chips with
    tooltips. A group page ("Kinds of: …") lists the group's kinds, each
    with its first source line and Open ▶, paged when long. An enchant's
    or an upgrade's page (from **Details** in its box) shows the operation
    ("Enchant: T2 prefix Strength", "Upgrade: T2, one item level"), the
    profession, tier, station and time, and the boxes of its materials.
    **Open ▶**, **Kinds ▶** and **◀ Back** walk a stack of pages in the
    page state (never saved); ◀ Back from the first page returns to the box
    it was opened from, and every opening starts a new stack. Navigation
    exists only on this page. The index is built once, at the page's first
    use.
  - **Sends:** a click answers with one resend; a job sends the page at its
    start, its end (only while the player's current page is Crafting; the
    next waiting job starts with it, so the bar restarts) and a
    cancel; a craft delivered into the inventory sends nothing (the lists
    update on their own), the overflow appearing or emptying sends it once;
    a pure scrollbar event of the view sends nothing.
- Armor visuals on the player model: composed with the character's look
  ([character_visuals.md](character_visuals.md) §1, §3).

## 2. Equipment slots (MVP)

- **Head, Chest, Legs, Feet, Weapon, Offhand** (weapon slot: the block
  below; offhand mechanics: `combat_stats.md` §7 / WP14). Armor keeps its
  own column on the character page; **Weapon and Offhand sit next to each
  other** so the pair reads as "hands".
- **The hand slots are per class** (Round 28 ruling 25). The two lists keep
  their names (`grug_weapon`, `grug_offhand`); what each one accepts, its
  label and its ghost image depend on the class
  (`grug_inventory.HAND_RULES`):

  | Class | Weapon slot | Offhand slot |
  |---|---|---|
  | Warrior | "Weapon": sword, dagger, Battle Axe | "Shield": shields (only Warriors equip shields) |
  | Mage, Priest | "Weapon": staff, wand, dagger | "Caster offhand": spellbooks |
  | Scout | "Ranged": bows | "Melee": sword or dagger |

  Why: the Scout has two kinds of skills, and with one weapon slot its melee
  skills swung with the bow. A visible per-class offhand makes each slot's
  purpose obvious, and then it is fair that **both slot items always count
  toward stats for every class** (`grug_quality` sums every equipment slot).
  A wrong item is refused with a message that names the slot it belongs in.
  A character without a class (still in creation) equips nothing in its
  hands.
- **The Weapon slot** (decided 2026-08-08, shipped with WP35). The item in
  a hand slot is the **single, fixed source of damage and appearance** for
  every skill that reads it (`combat_stats.md` §2, `classes.md` §2b): Strike
  and every melee skill read the **melee slot** — the Scout's Melee offhand,
  everyone else's Weapon slot — the Scout's bow skills read Ranged, every
  other skill reads the Weapon slot, and shield-type skills would read the
  offhand. There
  is **no fallback to the wielded item**: an empty slot means the connected
  skills carry no item, look as they did before the slot existed and hit
  for the bare-handed baseline. **Weapons are therefore no longer hotbar
  items** — a sword lying in the hotbar drives no skill and no skin.
  - Ability stacks preserve native held-LMB hand digging and animation while
    publishing zero native combat damage. A held press is gathering (hand
    digging, pickup) or combat locked on a foe; a press on a hostile starts
    in combat, and a gathering hold turns into combat when a hostile comes
    into the crosshair and reach while an attacking skill is selected, and
    back once that foe is gone (Round 32); abilities never borrow tool
    digging power. Combat never digs and gathering never attacks.
    The equipped weapon supplies combat damage and cadence; the skill token
    takes no equipment wear. See `classes.md` §2b for click arbitration,
    cooldown fallback, right-click actions and accepted engine limits.
  - **Eligible items carry `grug_equip_weapon`**: sword, dagger, Battle Axe,
    staff, wand and bow across the six metal tiers. Wood/Stone weapons are
    absent. All gathering tools, including Woodcutting Axes, are excluded.
  - **A fresh character starts with its class's weapon already in the slot**
    (decided 2026-09-15, playtest round 2). A **Warrior** gets the Bronze Sword,
    a **Priest** and a **Mage** the Bronze Staff, and a **Scout** the Bronze
    Bow in Ranged, the Bronze Sword in Melee and 200 arrows in its quiver
    (Round 28); the grant fires once per
    character when the class is chosen — not at faction choice, where no class
    exists yet — and writes the equipment list server-side through
    `grug_inventory.equipment_changed`, so the ability skins and the visible
    weapon follow exactly as they do for a manual equip. It obeys the
    two-handed rule below rather than bypassing it, and falls back to `main`
    (with a message-feed line saying so) if the slot cannot take the item. The starter
    torches stay in `main` (hotbar slot 8, the apples on 7, Round 49 ruling
    10); torches are not offhand items (no carried light,
    `combat_stats.md` §7).
  - **Class-family permissions:** Warrior: sword, dagger, Battle Axe;
    Scout: bow, sword, dagger; Mage and Priest: staff, wand, dagger. The
    hand-slot table above says which slot takes which family. Level and
    occupied-hand checks also apply; the level check covers every slot (below).
    Base items require their item level (1 / 11 / 21 / 31 / 41 / 51, the
    ladder of Round 45; T1 needs level 1); found items retain their own
    requirement. Common `Usable by`
    tooltip text lists permitted classes; it never changes with the viewer.
    For hand pieces it comes from the same hand rule that decides equipping
    (`grug_inventory.hand_accepts`, 0.53.1), so a shield reads "Usable by:
    Warrior" and a spellbook "Usable by: Mage, Priest"; armour keeps its
    rank gate, trinkets read "All classes".
    Broken items remain visibly equipped but provide no usable combat weapon.
  - **No migration**: weapons stay valid `main` items and nothing of a
    character's is moved behind its back. A character that owns a
    slot-eligible weapon, has finished character creation and has the slot
    empty gets a **one-time chat hint** instead (kept in chat: it is too
    long to read in the message feed). Since the starter grant above
    fills the slot at class choice, a fresh character never sees that hint;
    it survives for a character that took its weapon back out.
- **Hand count — the mechanism for `combat_stats.md` §7's two-handed rule**
  (decided 2026-08-08): every weapon declares `_grug_hands` —
  **Battle Axe 2, staff 2, sword 1, dagger 1, wand 1, bow 1** (the bow is
  one-handed since Round 28: only the Scout uses it, beside its Melee
  blade).
  An item **without** the field counts as
  one-handed, which is what keeps the rule additive for shields and every
  future offhand item.
  - The rule is one sentence in **both** directions: **the two occupied
    hands must add up to at most two hands.** A two-handed weapon refuses
    an occupied offhand, and an occupied two-handed hand refuses anything
    into the other slot.
  - Enforced in the **same `allow_put`** as the armor rank,
    as a **refusal with a message-feed line that says why** (throttled — the
    allow callback fires repeatedly while a stack is dragged) — never by
    clearing the other slot. The drag refusal of a two-hander names the way
    that works: "<Staff> is two-handed: take <Spellbook> out first, or
    shift-click the <Staff> to swap both." The Character page's shift-click
    is the one place both hands change in one step (§1, Round 66 ruling 1):
    it is the game's own move, not an allow callback.
  - **The blocked offhand** (Round 66 ruling 2): while a two-hander is
    equipped, the empty offhand slot on the Character page shows that
    weapon's image, dimmed further than a ghost (one multiply and a lower
    opacity), with the tooltip "Blocked: <Two-hander> is two-handed"
    (Warrior's Battle Axe, Mage's and Priest's Staff; the Scout has no
    two-hander).
  - **The refusal on the page** (Round 66): the open inventory window
    covers the message feed, so every equip refusal the throttle lets
    through (armor class, level, hand slot, two-handed rule, no room) also
    shows on the Character page for 6 s, in place of the gear box's
    "Equipment" heading, and the page is re-sent when it runs out. A
    re-send during a drag moves no item: the client's selection names a
    list and a cell, never a held copy, and the server applies or refuses
    every move. Two-handers also carry ", two-handed" in their
    generated stat line, so the trade is readable before the refusal ever
    fires. Rationale: the consequence is a gameplay rule, not a
    technicality — carrying a shield or spellbook costs you the
    two-handed weapon.
- **2 Trinket slots** — **no longer reserved** (decided 2026-08-08).
  UI, meta and the group-filtered `allow_put` shipped with WP15; what
  was missing was an item family, and **trinket items now ship in the
  MVP** as the **Goldsmith's** exclusive family (professions.md §2,
  items_crafting.md §3.6b). A passive trinket has **one selectable primary-
  attribute prefix channel, one selectable HP/Mana/Crit suffix channel and
  one authored trinket special** (items_crafting.md §6.2). Goldsmith base items have empty enchant channels;
  applications have fixed tier values. It has no base-stat line, armor,
  durability, refinement state or extra ordinary-special channel. Trinkets carry **no armor class and no class
  rank binding** — every class wears both slots, and they add no armor
  rating (combat_stats.md §2), so they do not contribute to armor. The
  Unique quality tier keeps the
  ship-the-frame-first strategy on its own; the trinket slots no longer
  share it. Any two trinkets may occupy the slots, the same registered
  identity twice included (0.53.1); each special's authored two-slot
  stacking rule controls their combined effect (items_crafting.md §6.2).
- **Equipment effect channels are separate per stack** (integrated
  2026-08-12; cultural finishes and PvP specials removed in Round 33):
  ordinary equipment has at most one prefix and one suffix, with no repeated
  stat; trinkets retain their fixed exception. Ordinary stat caps apply
  after all equipment sources have been summed; Character displays effective
  Crit/Dodge and armor rating/reduction, with formulas and caps explained in Help.
  The complete effect, replacement, recipe and tooltip rules live in
  `items_crafting.md` §6.
- No ring/neck/shoulder slots in the MVP.
- Slots are **player-inventory lists** with group-filtered `allow_put`
  (decided during WP15 — auto-persisted, simpler than the 3d_armor
  detached-inventory pattern originally sketched here). Every tracked
  equipment write goes through the one equipment-change notification: caches
  invalidate first, equipment-derived stats recompute before consumers render
  them, and the open Character page refreshes exactly once. Join uses that
  notification after `sfinv` and `player_api`; a genuine nested equipment
  write may cause the documented second notification pass.
- **The level requirement is implemented here** (Round 33, every equipment
  slot): the same `allow_put` filter asks `grug_core.can_use_item_level` —
  the stack's own `grug_req_level`, else the definition's `_grug_req_level`
  (min(item level, 60); 1 for T1 items) — in every equipment slot, rejects
  the item when that value exceeds the character's level, and says so in the
  message feed, naming the slot (`grug_inventory/equipment.lua`). Items
  without a positive level are unrestricted. The tooltip ends with
  "Requires level N" above level 1 (`items_crafting.md` §6.1). Rejecting
  the equip is deliberate — letting the item sit in the slot without effect
  would be an invisible failure.
- **Armor classes are bound to the character class** (decided
  2026-08-07 in WP7 — the mechanism `combat_stats.md` §2 and
  `items_crafting.md` §3.1 both assume but never named):
  - Every armor item carries an **armor class**: **cloth 1 < leather 2
    < metal 3** (item group `grug_armor_class`). Items without the
    group are unaffected.
  - Each character class has a **maximum rank** and may wear its own
    rank **and everything below**: **Warrior 3, Scout 2, Mage 1, Priest 1**. A
    character without a class counts as cloth (rank 1). This
    below-inclusive rule is load-bearing since 2026-08-13: leather
    (rank 2) ships as the **Warrior's light avoidance set**
    (`items_crafting.md` §3.8) — a Warrior chooses between metal's
    rating-based mitigation and leather's avoidance pool, not between wearing
    and not wearing.
  - Enforced in the **same group-filtered `allow_put`** as the rest of
    the slot rules, with a throttled message-feed refusal (the allow callback
    fires repeatedly while a stack is dragged).
  - A **class change unequips** every piece above the new rank back
    into the main inventory — the filter can only ever refuse an equip,
    so worn gear would otherwise survive a respec untouched. If the
    inventory is full the piece stays worn and the player is told to
    make room.
  - Why the rule exists: without it nothing stops a Mage from buying plate,
    and the rating budgets that `combat_stats.md` §2 uses for the tank/squishy
    spread collapse into "everyone wears the best armor they can afford".

## 3. Bags (classic MMO model, LotT implementation pattern)

- **Base inventory stays 32 slots** (must not feel cramped); **4 bag
  slots** extend it. Cloth and leather each have four named variants, at
  profession tiers T1 / T2 / T4 / T5: **8 / 12 / 16 / 20** slots (`bagslots` group; bag slots + contents are
  player-inventory lists, see above; halved to 4 / 8 / 12 / 16 in Round 48,
  four slots more each since Round 62). Four of the
  largest therefore add 80 slots, 112 in all (the full view's scroll grid
  then has 13 rows: `main[9..]`'s three and ten of bags). The parallel cloth/leather catalog is an explicit one-item-per-concept
  exception; neither material grants stats, affixes or extra capacity.
- A bag's size is its `bagslots` group (`grug_inventory/bags.lua`): each join sizes an
  equipped bag's content list to it and only grows it, so a larger size needs no
  migration step and a smaller one does (the 0.48.0 step).
- Cloth bags are Tailor products and leather bags are Leatherworker products.
  The **small 8-slot cloth bag is the
  exception and stays vendor-sellable** (the Small Bag, 20c since Round
  48): it is the floor tier of its item category (professions.md §4), so
  it is bought, not crafted-only.
- **The give order** (Round 44, spec `ui-crafting-rework-plan.md` §2.4):
  every item source — pickup, dug blocks, loot, boss loot, purchases, quest
  rewards and drops, fishing, harvests, refunds, equipment returns, station
  results, coin withdrawals — goes through `grug_inventory.give`: arrows to
  a Scout's quiver first, **potions and elixirs to the potion belt first**
  (Round 70: a matching stack, then a free belt slot, before anything
  else; what does not fit goes on in this order), then partial stacks of
  the same item anywhere,
  then the empty slots of `main[9..]`, the bags in slot order and the
  hotbar last, so a hotbar slot freed for a skill stays free; never the
  inactive hotbar layout (§1), not even its partial stacks. A soulbound
  item (the Claim Stone) follows the same order (Round 49 ruling 3: it may
  lie in `main` and every bag, nowhere else). `grug_inventory.fits` answers
  the same question without changing anything; a source that refuses
  instead of dropping (purchases, the Claim Stone, station results) says
  the inventory is full only when the whole inventory is. Quest rewards
  are the one source with their own all-or-nothing settlement: they follow
  this order, belt first included, after the hand-in's items are taken.
- **A usable item picks up drops** (Round 70). An item with `on_use` (hoes,
  potions, elixirs, books, guild consumables) never punches, so the press
  on a dropped item would use the item instead: every `on_use` first hands
  a pointed drop to its pickup (`grug_inventory.pick_up_pointed`), a broken
  hoe too. A press that takes any of the drop does nothing else; one that
  can take none (a full inventory) goes on to the item's own use. Food's
  click on release (a short right-click, or a short tap at an object on a
  touch screen) hands a pointed drop to the same pickup and does nothing
  else there, a full inventory included (0.84.1).
- **Consumption and the inactive hotbar layout** (Round 50 ruling 3):
  every consumer keeps its own order and takes from the inactive layout
  last. Crafting ingredients (§4) walk their own slot order in
  `grug_jobs` (the bags, `main` past the hotbar, the hotbar, then B) and
  never the potion belt: no recipe takes a potion. The others count and
  take over the same lists (`grug_inventory.consume_lists`, since Round 70
  with the potion belt at the very end, so what lands there stays sellable
  and a quest finds it): arrows (the quiver, `main`, the bags, then B),
  quest items (counted for progress and
  turn-in; rewards never land in the inactive layout), the Claim Stone's
  activation fuel, the Fallen Crown and the vendor's sell list (its rows
  and lot selling, with no marker on the inactive layout's rows; Round 56
  ruling 8 replaces Round 50's "left out"); the repair quote includes it.
  The gear the Crownbinder offers to crown comes from the shown side only.
- **Shift-click from another inventory** (Round 45 playtest) follows the
  give order too: chests, furnaces, the bookshelf and vessels shelf, the
  creative inventory, the crafting overflow and the target slot ring
  each list to `grug_inbox`, a one-slot player
  list no page draws (`grug_inventory/inbox.lua`). It takes exactly what
  `grug_inventory.room_for` says the give helper can place (`main[9..]`,
  the bags, the hotbar last; arrows into a Scout's quiver first, potions
  into the belt first) and hands
  it out at once, so it is always empty; a stack that only partly fits
  leaves the rest in the source, and when nothing fits nothing moves and
  the feed says "No room in your inventory." Bound skills and soulbound
  items never pass it. Shift-click from `main` (and, on the inventory
  window's pages, from a bag) still goes to the other inventory's first
  list; on the creative page that list refuses it, so nothing moves.
- **Bag rules** (Round 44, spec §2.3): a bag may sit inside another bag but
  never in its own content list (an unequipped bag is always empty: the
  contents belong to the slot). Swapping to an equal or larger bag keeps the
  contents. Taking a bag out (drag, drop or into another inventory) or
  swapping to a smaller one first fills the cells the smaller bag keeps,
  then moves the rest to `main[9..]`, the other bags and the hotbar, in the
  same server callback and before the list shrinks; when the rest does not
  fit (counted without the bag's own list and without the slot the bag
  lands in) the move is refused with one feed line. A bag moves between two
  bag slots only when both are empty.
- **Sort** (Round 44, spec §2.5): `main[9..]` and the bags as one sequence,
  the hotbar never: weapons (offhands included), trinkets, armour,
  consumables (arrows, food, potions), then the rest; inside a category the
  higher tier first (gear bracket, food tier, else the item level's tier),
  then the name, then the higher quality. Stacks merge only when name, wear
  and metadata are identical; free slots end up contiguous at the end; a
  soulbound item is sorted like any other (Round 49). The same sort can lay
  everything out into smaller target bag sizes
  (`grug_inventory.sort(player, sizes)`, Round 48): what does not fit is the
  end of the order and is handed back to the caller, never a soulbound or
  bound item; only the migration step 0.48.0 uses it. The same order sorts
  a chest's whole list (Round 67 ruling 27, `grug_inventory.sort_list`;
  storage containers below).
- **Storage containers** (Round 67 rulings 27–33,
  `default/containers.lua`): chests, locked chests, bookshelves and
  vessels shelves come in three tiers on the same models, only the
  textures differ (names: Chest, Steel-Reinforced Chest, Abyssal Chest;
  Locked Chest, Locked Steel-Reinforced Chest, Locked Abyssal Chest;
  Bookshelf, Steel-Reinforced Bookshelf, …):

  | Tier | Slots | Recipe (on top of the base one) |
  |---|---|---|
  | Base (Chest, Locked Chest, Bookshelf, Vessels Shelf) | 32 | — |
  | Steel-Reinforced (T3) | 64 | 8 Steel Bars |
  | Abyssal (T6) | 96 | 8 Steel Bars and 8 Abyssal Steel Bars |

  The base recipes: Chest 8 planks; Locked Chest 8 planks and 1 Iron
  Bar (the chest + Iron Bar recipe is gone); Bookshelf 6 planks and 3
  books; Vessels Shelf 6 planks and 3 vessels. The shelves have 32 slots
  from Round 67 on; one made before (16 slots) grows to 32 the first time
  it is opened, its items kept. A container drops its own tier.
  - **The form:** the container's box shows its list 8 wide, four rows at
    a time; more rows scroll inside the box like the inventory views (the
    position survives the resend after a sort, a label or an upgrade).
    Drag and drop and shift-click work as before. Below the list one row:
    on chests a **label** field with **Save** (Enter saves too) and
    **Sort**; on every container below Abyssal **Upgrade ⟨bar⟩×8**.
  - **Sort:** the chest's whole list in the inventory's order (above),
    with the Inventory tab's cooldown; not on shelves.
  - **Label:** chests only, at most 40 characters, written on the chest's
    front below the lock (since Round 68): three lines of
    13 characters, wrapped at spaces, what does not fit cut off; dark ink
    on the Wooden tier, light ink on the two metal tiers. It stays when the
    lid opens and follows an upgrade. Pointing at the chest shows only its
    name (a locked chest's with its owner), never the label (the user,
    2026-10-31). Who may edit
    it follows the claim rules for building ([housing](housing.md) §6.1):
    in the open world anyone; in a claim the owner and the Everything
    level (a draft or inactive claim protects nothing). Whoever may not
    edit it sees the label as text.
  - **Upgrade:** charges 8 Steel Bars (to Steel-Reinforced) or 8 Abyssal
    Steel Bars (to Abyssal) from the carried lists and the inactive hotbar
    layout, then turns the container into the next tier in place: contents,
    label, owner and facing stay, the list grows. An open chest stays open,
    and its lid closes on the new tier for every viewer. The same right as
    the label.
  - **Locked chests:** only the owner may label, sort or upgrade one; in
    an account claim its members, and in an active personal claim the
    claim's owner takes over a chest whose owner holds no permission there
    ([housing](housing.md) §6.3).
- **Bag content lists follow their bag:** the bags' join callback sizes
  each equipped bag's content list up from its bag (8 / 12 / 16 / 20),
  keeping its items, and never shrinks a list over items (`set_size` would
  delete them); an unequipped bag is always empty. The one-time resort of
  0.48.0 is in the [upgrade contract](../technical/upgrade-contract.md) §5.8.
- **The potion belt** (`grug_potion_belt`, 4 slots, Round 44): potions and
  elixirs only (group `grug_potion`), created for every player; filled here
  by hand and first of all by the give order (Round 70: crafted, picked
  up, looted, bought, mailed or a quest reward, above) and drunk from the
  quickbar (below).
- **The quiver is a Scout-only slot** (Round 28 ruling 26), drawn under the
  equipment slots in the Character page's gear box with the arrow total
  beside it on one line ("Quiver 181/500"); a Scout's "Home:" line sits on
  the same row, right of it (Round 88, so the two never overlap). There is
  no quiver item and no Leatherworker quiver recipe; non-Scouts have no quiver
  slot. It holds up to **500 arrows**; arrows stack to **100** in any
  inventory. Internally the list `grug_quiver_content` carries five stacks of
  100, but only its first cell is drawn and it always holds min(total, 100):
  **clicking the slot takes up to 100 arrows as one stack**. The native cell
  shows the first stack's count; the adjacent label shows the true total
  (e.g. 181). The UI modernization removes the old opaque count-cover/image
  workaround so native hover and transparency remain intact. Arrows enter by
  **drag** (onto the slot), **shift-click** (from the inventory) and **pickup**
  while the quiver has room; anything else is refused. A shift-click on the
  slot moves its up to 100 arrows into the inventory in the give order,
  never back into the quiver. Shots draw from the
  quiver first, then `main` and the bags, the inactive hotbar layout last
  (Round 50); a talent refund returns to the
  quiver first. A
  drag of part of a stack onto the slot while it shows a full 100 moves the
  whole stack in (the engine treats that drop as a whole-stack swap).
  No item drop on death, so the quiver keeps its arrows like the equipped
  items do.
- No item drop or XP loss on death (Round 18).
- An item on the ground (dropped, thrown or mob loot) that is inside water rises
  to the surface and rests there without drifting; out of the water it falls
  as usual, and lava is unchanged (Round 56).

## 4. Crafting model (Round 45)

- **Recipe lists, no grid** ([professions.md](professions.md) §1.2,
  [UI rework spec](../planning/ui-crafting-rework-plan.md) §2.16–2.36): every
  craft is an ingredient-list recipe of one area. **Basic** is the area for
  profession-free recipes (tools, blocks, planks, torches, dyes, bolts,
  leather grades, graded wood, arrows, …); gear (weapons, armour, offhands,
  trinkets) and bags are recipes of their profession. Basic lists a recipe
  once every ingredient was held, sticks, the wooden tools and the fishing
  rod from the start (Round 47 ruling 19, Round 66 ruling 7,
  [professions.md](professions.md) §1.2); a profession
  area shows its recipes up to the player's profession tier (capped by the
  level band; the user, 2026-10-09, playtest fix PT3).
  The player's engine `craft`
  list has size 0 (a join shrinks it while it is empty).
- **Crafting jobs and the overflow** ([professions.md](professions.md)
  §1.2): ingredients leave the bags first, then `main[9..]`, the hotbar,
  the inactive hotbar layout last (Round 50; stacks without metadata only,
  and ×N counts the same slots); a job starts only when its whole result
  fits into the inventory once they are taken, and each finished craft goes
  into the inventory through the give helper (Round 47 ruling 18). What no
  longer fits lands in the overflow `grug_craft_out`, four take-only slots
  created for every player at join (nothing is put, moved or swapped into
  it; since Round 57 it grows by a slot when they are full instead of
  dropping anything, and shrinks back when drained), which drain into the
  inventory through the give helper when there is room; a cancel's refund
  goes through the give helper too.
- Professional components such as settings are never Basic inputs.
- Named enchant application and replacement need the owning profession's
  station nearby. Weaponsmith and Armorsmith share one Forge; Leatherworker
  uses the Tanning Rack, Tailor the Tailor Bench and Woodcarver the Carving
  Bench. Since Round 45 they are jobs on the one stack in the target slot
  (§1, "The enchant and upgrade boxes"): the item stays in the job until the
  result reaches the inventory, and its other metadata and wear are
  kept. An enchanted weapon, offhand or armour piece shows its
  prefix and suffix colours (character_visuals.md §5a) on its own inventory
  image, which also draws it in hand and when dropped and is rebuilt whenever
  its affixes change; a plain stack carries no image of its own.
- **Stations:** a profession recipe needs its station within 4 nodes when its
  job starts (`professions.md` §1.5). Only **furnaces and dual furnaces** keep
  a dialog with lists. Their fire runs down over the current fuel's burn
  time and their arrow fills over the current item's cooking time, each as
  an animation of its own; the form is re-sent only at a change of state
  (an item done, a new fuel, start, stop, the output full, the player's own
  click), not every second (0.49.1 ruling 7). The forge, the four benches and the brewing stand are
  proximity stations without a dialog, lists or a right-click action (Round
  45). No station repairs: repair happens only in towns (Round 46,
  [durability_repair.md](durability_repair.md)).
- Authored capital/POI furnaces and dual furnaces are personal workspaces
  keyed by player and physical station: durable inputs, outputs, fuel and
  processing state per player. Player-placed ones share node inventories;
  inside an active Claim Stone claim, access follows the claim's permission
  list (`housing.md` §6), with no station-specific owner or ACL; outside
  protected areas they have no individual owner. The station UI shows its mode
  with a short explanation. Authored loot chests are outside this model.
  Closing a UI loses no contents. A map reset does not keep them: what a
  player leaves in a public workspace goes with the old map, as the
  pre-reset pass packs only the containers in housing claims (Round 81
  ruling 8, [upgrade contract](../technical/upgrade-contract.md) §3.5).
- Player-placed furnaces, dual furnaces, brewing stands and profession
  stations can be dug at any time by anyone the normal protection allows
  (Round 28 ruling 18): in the open world there is no extra rule, inside a
  claim the claim's rights apply and in foreign home territory the territory
  rule applies. Digging drops every node list **and** every player's saved
  workspace record together with the station itself (to the digger's
  inventory, overflow on the ground), exactly what an explosion releases —
  also the old contents of a bench or brewing stand from before Round 45.
  A station is never undiggable because it still holds items, including
  other players' invisible leftovers. Authored public stations stay
  undiggable and blast-immune.
- Personal processing state, fuel, inputs and outputs persist in the physical
  node. Elapsed server game time may catch up lazily after unload/restart but
  does not promise work during shutdown. Automatic furnace and dual-furnace
  completion is universal and gives no profession progress.
- Learned profession and T1–T6 profession level gate professional recipes and
  operations. Basic recipes have neither gate and award no profession
  progress.
- Claim permission never grants a recipe, profession tier or material the
  character has not unlocked.

## 5. Buff/debuff display (decided 2026-09-17)

Every ordinary timed player effect registers centrally with an id, label,
buff/debuff/neutral category and expiry (`grug_core.set_status`; the icon
table is `grug_core.status_icons`). The registry is runtime-only: a relog
drops ordinary buffs and debuffs. A mechanic that must survive a relog keeps
its own authoritative persistence.

**Status icon row** (Round 26 Lane I, the status-icon package of WP audit
D10; [plan](../planning/round26-capitals-housing-cleanup-plan.md) rulings
17–23, [effect list](../planning/status-icons-2026-09-29.md)). It replaces
the Round 19 top-centre text list:

- **Place:** bottom centre, a row of 40 px icons directly above the breath
  and skill rows, so the top centre belongs to the target frame alone.
- **Look:** 64 px art on the dark skill-icon plate, with a frame drawn by
  code: green for buffs, red for debuffs, gold for neutral states. The
  caption under each icon is the countdown or the value (for example a
  shield's remaining absorb).
- **Duration cover** (Round 89 ruling 1): every timed effect's icon darkens
  clockwise from twelve o'clock as its time runs, clear at the start and
  fully covered at the end, with the hotbar's 50 % black cooldown cover
  (mirrored, 72 steps); the caption stays as above. Untimed effects have
  none, and neither do the heartbeat statuses Scorched and Dragon's Wrath,
  which their cause sets again every second for as long as it lasts. The whole
  duration is known from the effect's start; for an effect reported by its
  owner at display time (the movement flags, the PvP flag, the potion
  cooldown, the Deserter's Mark) it is what the row saw when it first
  showed it. Such a cover, and the Miner's Guild effect's, which is set
  anew at the join, starts clear after a relog. A refresh (a later expiry)
  starts a new cover. The shield's cover runs to the end of its longest
  absorb; when the shield is used up first, the icon goes before it is
  fully covered.
- **Capacity:** at most 10 icons. When more statuses run, debuffs keep their
  slots first, then neutral states, then buffs.
- **No cooldowns** on the row (ruling 21), with one exception since Round 78
  (ruling 2): the shared potion cooldown shows as the neutral status
  "Potion cooldown" with its countdown (the potion's image on the plate),
  also after a relog while it runs; its refusal messages remain.
- **Registered statuses:** food (the eaten item's own image, else the
  generic food icon), elixirs, draughts, mounts (land or flight; an untimed
  status, so the row caption is empty and the tier name and "+N% speed"
  appear only on the Effects tab), one shield icon for every absorb source,
  move immunity, Sprint, Sidestep and Mend (their skill icons), Rime
  Mantle, Unbroken and Haven, the seven readiness windows of Round 53 (Cold
  Shock, Retort, Clear Conscience, Follow the Line, Parry, Ruination, Close
  Dance; a window shows its skill's icon, a window node's its talent
  icon), poisoned, slowed (one icon for every slow), rooted, stunned
  and scorched (1.5 s per Dragon Scorch tick); the neutral (gold) PvP flag
  (Round 31, `grug_pvp/hud.lua`, a status source read from
  `grug_pvp.state`): "Contested Territory" or "Enemy Territory" (untimed)
  while the location flags the player, "PvP flagged" with the countdown while
  the button or PvP contact does.
- **The combat state is not a status.** It never takes a row slot or appears
  on the Effects tab: `grug_core/combat_hud.lua` draws a 32 px gold-framed
  crossed-swords icon right of the health bar, where the "Combat" text was.
- A food status is named after the dish itself; its effect, for example
  `+2% HP/5s` or `+6% HP, +6% Mana/5s, +2% Mana pool`, is the detail line on
  the Effects tab. The item tooltip explains that secondary bonuses remain
  active while the regeneration ticks pause in combat.
- One throttled pass every 0.5 s owns timed ticks, expiry and display refresh, and
  changes a HUD element only when its content changed; an idle player
  generates no repeated HUD packets. A poison chain ends on death.
- **Character page modes** (Round 44: a mode box beside the gear box, see
  §1): "Stats" (the stat list and the selected stat's detail, the Miner's
  Guild and the Claim Stone status; §1 "The Stats mode"; the **Return home** button with its
  cooldown in whole minutes sits in the gear box in every mode, re-sent when
  the text changes, [home_travel.md](home_travel.md)),
  "Effects": icon,
  name, remaining time and a detail line per status in one column (seven
  rows and "... and N more" when there are more than eight), refreshed about
  once a minute or on change while that mode is open. The professions
  overview (Round 28 ruling 23: per known profession, Cooking and Alchemy
  first, then the primary slots, its tier, "Crafts: n/m toward tier N+1"
  (`professions.md` §1 counts; "Highest tier reached." at T6) and, while
  the character's ten-level band caps the tier, the note "Capped by your
  level: tier N+1 comes at level 10N+1", Round 88) lives in
  the Crafting tab's box (§1). "Achievements" sits after Effects, and
  the **cloak picker** sits under the model in the gear box (every mode since
  Round 88; [character_visuals.md](character_visuals.md) §5b).
- **Class icons** (Warrior, Mage, Priest, Scout) appear in the party HUD
  list, in the Social tab's party and clan rows and on each row of its
  online players' list, with the race icon beside it (`parties.md`).
- Specialized displays such as the target frame remain separate. Effects
  keep using the one central registry rather than per-consumer status
  stores. Art provenance: `tools/r26_icons/` and the `LICENSE-media.md` files
  of `grug_core` and `grug_classes`.

## Message feed and level-up banner (Round 28 ruling 20)

Gains the player just earned and short combat notices appear near their own
bars instead of in chat (the top-left chat was easy to miss). There is **no chat copy** of any of
them.

- **Place:** bottom centre, stacked upwards from 6 HUD units above the status
  icon row, which itself sits right above the skill-name row; the row is
  reserved even when no status runs, so the feed never moves. Line pitch is
  20 GUI units converted to HUD units, and the feed rises with the icon row
  at larger GUI scaling (`grug_core.hud_layout.feed_line_offset`).
- **Lines:** at most 3, newest at the bottom; each lives 2.5 s and is drawn
  at 45 % brightness for its last 0.5 s (HUD text has no alpha fade on every
  client). A line is never wrapped; a caller may give a line a longer life
  (since Round 91.1 only the Nether portal's refusal: its requirement, when
  Isquarre rises and the next story quest, one line each, 15 s). Colours by kind: loot white, XP purple (`#aa66ff`), quest yellow
  (`#ffe080`, also talent points), fishing light blue, combat notices grey
  (`#aaaaaa`), other notices and refusals the neutral notice colour
  (`#f0e6c8`).
- **Content:** XP gains as "+N XP", every grant within 1.5 s of the previous
  one summed into the same line; items picked up off the ground (mob drops,
  dropped items) and boss loot entering the inventory as "+3 Light Leather",
  summed per item while that line is shown (also queued boss loot delivered
  on join and quest reward items at turn-in); quest progress as one line per
  quest, every objective as "<name> n/m" joined by ", " ("Barley Piglet 3/10"),
  a quest's newer line replacing its own older one, cut to the widest
  tracker line (38 characters, "..."); fishing catches as
  "Caught <fish> (+N XP)" (junk: "Caught <item>"); combat notices
  "You dodge!" and "Dismount before attacking." (a mounted attack, at most
  once a second); and since Round 32 the personal notices: potion and food
  refusals (level, potion cooldown, full health, no mana pool, not
  poisoned), equip refusals (armor class, weapon level, hand slot,
  two-handed rule, no room; also shown on the Character page, §2), the
  class-change unequip notices, the starter-weapon
  line at class choice, the raw-weapon hint, mount notices (dismount
  reason, flight-boundary warning, summon refusal, a mount not bound to
  this character), talent points earned or
  returned, and "Boss loot is waiting: free inventory space, then
  rejoin." (queued boss loot is handed over at the next join). Each
  notice group keeps one keyed line that a repeat refreshes (`potion`,
  `food`, `equip:<reason>`, `class_change:*`, `starter:<slot>`,
  `weapon_hint`, `mount`, `talents`, `boss_loot`, `combat:*`).
  Still in chat: death messages, rare sightings for the faction, the dragon
  arena's warnings, a boss's return warning and the one-time no-weapon hint
  (too long for the feed's 2.5 s).
- **Level-up** is a separate large centre announcement ("Reached level N!",
  double font size, 3 s), not a feed line. A level that earns talent points
  (every even level) adds a second line, "You gained +1 Talent Point", or
  "+N Talent Points" when one grant crosses several (Round 36 §2.14.4).
- **API** (`grug_core/feed.lua`): `grug_core.feed(player, kind, text, key)`
  (a line with the key of a shown line replaces it),
  `grug_core.feed_xp(player, amount)`, `grug_core.feed_item(player, item,
  count)` and `grug_core.banner(player, text, color)`. `grug_xp.add_xp`
  posts every positive grant itself; a caller that names the XP in its own
  line passes `quiet`.

## 6. The skill catalog and bound representations

Since Round 44 (`docs/planning/ui-crafting-rework-plan.md` rulings 8 and §3.4)
the skill catalog is one row under the talent trees on the **Talents &
Skills** tab (`skill_trees.md` §3.5), on the hotbar's columns in a
**Skills** box like the Hotbar box (Round 45 playtest), with the short
inventory right below so tools and food can leave the hotbar. It lists every
currently unlocked active ability, nothing else: mounts and boats left it
(they are in the quickbar). Since Round 52 (C13) the row scrolls
horizontally, so any number of skills fits: past eight a scrollbar under the
slots (the box 0.3 higher than the Hotbar box) moves it a slot per step, and
the position is kept in the sfinv context, so a refresh does not jump back.
The box (1.8 high) ends 0.1 above the short inventory and starts at about
y 7.24 in the page's real coordinates; the talent text above it ends at
7.15, and the new talent page of round K keeps its trees in 13 × 5.5 units
from y 0.95 to 6.45 (`skill_trees.md` §3.12). Its detached list is an infinite source and an
infinite destination: a drag onto a free hotbar slot copies the skill there
as a fresh stack, and dragging the carried copy back onto its own icon
removes that copy (the engine undoes the swap such a drop asks for). The
hint reads "Drag skills onto the hotbar. Drag one back here to remove it."

**Skills live on the hotbar only** (`main[1..8]`, and the inactive hotbar
layout, §1, which only a switch fills). Ability representations
carry `grug_ability` and `grug_bound_skill`; a move inside the inventory may
take a skill only onto a hotbar slot (a swap that would push one off the
hotbar is refused), and a put from the catalog lands only on a hotbar slot
and only while the player carries no other copy in `main`, `craft` or an
owned bag: a copy on the inactive layout does not count, so a skill may lie
once on A and once on B (Round 50; both share one cooldown). Bags,
`main[9..]`, the potion belt, crafting, equipment and the quiver refuse
skills. The kit cleanup (`grug_abilities.normalize_kit`, at join, a class
choice and a talent change) removes locked skills and second copies from
both layouts at once, counting copies per layout. A grant goes onto a free
slot of the shown hotbar layout, never into `main[9..]`, a bag or the
inactive layout: the base kit at character creation (in kit order) and
after a class change (its kit slot, else the first free one; Round 50 D1).
A talent unlock places nothing (Round 50 D1): the skill waits in the
catalog and the feed says "<Skill> unlocked. Drag it from Talents & Skills
onto your hotbar." (`skill_trees.md` §3.4). For the kit, with no free hotbar
slot a non-skill item makes room (Round 49 ruling 10): the rightmost one the rest of the
inventory can take moves there through the give helper and the skill takes
its slot; a skill never moves. No feed line names the item that moved (the
user: none wanted, Round 49). With no room anywhere the skill waits in the
catalog. A
stray skill from before Round 44 outside the hotbar may still be moved onto
the hotbar or back onto its icon; removing the others is the 0.44.0
migration step, not the login.

The retired mount items (`grug_bound_skill` without `grug_ability`; nothing
hands them out since Round 44, the quickbar below replaces them) keep `main`
and the owned bag contents until the 0.44.0 migration step removes them. All node
metadata inventories and other detached inventories refuse bound stacks.
Source takes remain allowed so Q/drop reaches the item's deletion-only
callback. Entitlement, cooldowns, charge, resources and active mounts are
independent of the disposable item stack.

## The quickbar (E, Round 44)

Spec `docs/planning/ui-crafting-rework-plan.md` ruling 9 and §3.5
(`grug_quickbar`). The rising edge of aux1 (E by default; `grug_keys`) opens
a small window on the left of the screen, four inventory-sized slots wide
(5.75 × about 8–11 units, with the emotes since Round 78):

- **Mounts and boats:** one image button per purchased tier (every owned
  riding tier and boat, four to a row, the model's icon, a tooltip with the
  model, tier and speed); the tier being ridden is framed green and its
  button dismounts. Without any: "No mounts or boats yet." The buttons call
  the mount's own summon path with its gates (`mounts.md` §3). While riding,
  a full-width **Dismount** button below them dismounts like a click on the
  framed one (0.45.1).
- **Potion belt:** the four belt slots; a filled one is an item button (the
  count in the item string; a list slot would pick the stack up), an empty
  one draws only the slot. A click uses the potion through its own `on_use`,
  so the shared 30 s potion cooldown, the full-health and level refusals
  hold; the stack shrinks in the belt.
- **Return home:** with a home, "Home: <name>" and the button "Return home
  (<state>)" with the Character tab's state text; the same travel request
  and its gates (combat, the cooldown, a running return).
- **Hotbar:** the A and B buttons of the hotbar switch (§1); a switch keeps
  the window open and shows it again with the new layout marked (Round 50).
- **Emotes** (Rounds 78 and 80): one icon button per emote the character
  has, four to a row in the mounts' slot size, below the hotbar switch:
  Wave, Dance, then reward emotes in catalogue order (Cheer for a character
  whose website account holds it). The icon is a still of the player model
  (upper body), the tooltip names the emote; a click plays it once
  (`character_visuals.md` "Emotes"). While riding, Wave and Cheer play
  seated and Dance is greyed out: dimmed icon, tooltip "Not while riding.",
  a click does nothing and keeps the window open.
- A click acts once and closes the window. It is sent once per opening and
  refreshed only by a hotbar switch; it does not open while dead or during character
  creation. The client releases every key while a menu or the chat is open,
  so E cannot open it over another window. Help names the limits: a rebound
  aux1 key, "Aux1 key for climbing/descending" sinks in water and climbs
  down ladders while E is held, and "Toggle Aux1 key" opens the quickbar on
  every second press.

## Navigation pages

The quest log and the "Show minimap" switch (our own minimap, default on,
`world_map.md`) live in the map window (Z or the Map & Quests tab). The PvP
section of the Social tab (`grug_pvp/page.lua`) holds the "Flag me for PvP"
button, the current state (safe, or flagged with the reason and the seconds
left; PvP combat) and the PvP statistics; it is re-sent only while its text
changes, checked once a second and at most once per 2 s. The quest and party
HUDs each own a saved toggle, default on; empty quest logs and players
without a party have no corresponding HUD. Party rows show name and HP only,
with explicit offline state. HUD allocation uses the shared layout authority
so party, quest and transient notices do not overlap existing combat bars,
target information or status effects.

## Readability and interaction clarity

Armor hover descriptions explicitly state Cloth, Leather or Metal, including
named enchanted variants. The combat state is shown while the living player
is in combat as a 32 px gold-framed crossed-swords icon beside the life bar
(`grug_core/combat_hud.lua`), not a "Combat" text and not part of the status
row (§5).

Weapon-slot tooltips and contextual raw-weapon hints explain that equipped
weapons provide combat stats while hotbar skills execute attacks. No automatic
equipping or hotbar-weapon combat fallback. The top inventory row is explicitly
highlighted as Hotbar. Selected page controls use a visible border/tint rather
than a `>` prefix. The skill catalog explains placing and removing skills
(§6).

## UI modernization approved direction

User ruling, 2026-10-24
([UI plan](../planning/ui-modernization-plan.md)). Atlas 03 is the accepted
visual direction: dark translucent panels, small rounded corners, restrained
brass accents, original game art and readable text. Window dimensions may
change for appearance/usability. Non-map inventory tabs share one frame size;
Map & Quests is larger and retains the shared navigation; this overrides
any fixed window dimensions stated above. All allowed tabs stay visible, using two
rows when necessary. Slot sizes/capacities, native inventory input, page
lifecycle and permission checks remain.

Existing controls may be rearranged; underlying functionality and mechanisms
remain. No item inspector or inspection mode. Character creation stays on one
page. Achievement pagination is at the bottom; Active Hotbar has a heading;
coin denomination fields share one row. Use real talent trees, backgrounds,
professions and item data. Do not add item lore, ordinary-letter category
icons or the redundant mining-effect-slot note. The Scout quiver total uses
its existing adjacent label without the opaque count-cover overlay.

Crafting/furnaces preserve client-side animation strips and existing timing,
buffering and change detection. No new processing percentages or second
counters; arrival preparation keeps its existing percentage/ETA and a static
bar. Keep coarse Effects duration labels. Map scrolling remains native and
client-side. Reversible implementation details may be decided independently;
fundamental changes wait for the user.

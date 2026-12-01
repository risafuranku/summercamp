# Developer mode

A camp to try the game's mechanics in: nothing comes by itself, the developer calls up guests,
events and nights, sees inside the simulation with a magnifier, jumps into Builder 98 from
anywhere, flies a free camera through the rooms, and leaves a "record" (a screenshot drawn on,
the game's state, a note) of whatever is wrong. Made to polish every mechanic to its final form.
The same idea as Tramhattan's (`C:\grimroot\tramhattan\docs\vyvojar.md`).

## The brief (Richard 1. 12. 2026)

„Co udělat dev mode i do summercampu? Mohl bych se přepínat do 3D builderu tlačítkem aniž bych
chodil na recepci, mohl bych instantně přivolat hosty na recepci, mohl bych je instantně
vyhodit, spouštět různé eventy, mít taky přehled o interních procesech, zabudovat nějak i to L
debug menu.. Začneme postupně polishovat všechny mechaniky a části hry do finální podoby. Taky
nějakej freelook abych si mohl procházet interiéry, a přidej na nějaké tlačítko "záznam" -
udělá se snímek obrazovky, zapíšou se nějaké debug data o tom co se ve hře zrovna dělo, a
otevřeš mi textové pole abych zapsal co je špatně, co se mi nelíbí. ESC to zrušim, enterem
odešlu, myší můžu ještě kreslit a kroužkovat na obrazovku jakože elektronická tužka když
potřebuju něco zvýraznit“

With it the Tramhattan brief of the same morning: developer mode in the main menu under the
button that starts the game, and a tick in co-op that puts every player in it.

Clear from the brief: a main-menu line and a co-op tick for all; Builder 98 in 3D from
anywhere; guests called to the reception at once and sent away at once; events started at
will; a view of the internal processes; the L debug menu folded in; a free camera through the
interiors; a record key (screenshot, the game's state, a text box: Esc cancels, Enter sends,
the mouse draws on the picture like a pen).

## Decisions 1. 12. 2026: round 1 (the core), question -> answer word for word

- *What camp does it start?* „Nic samo, přepínače (Doporučeno)“: a new sandbox, the whole plot,
  money without end. No guest writes by themselves, no night and no event comes by itself;
  switches in the panel turn on the bookings, the nights, the weather and the events when they
  are to be tried.
- *How are the tools worked?* „Panel na klávesu (Doporučeno)“: a key opens a panel over the
  game with tabs (Guests, Events, Night, World, Time, Switches), the mouse is freed, the game
  runs on behind it. Today's L menu moves into it.
- *What does "Builder" do away from the reception?* „Jen Builder ve 3D“: Builder 98 alone in
  its 3D view over the whole screen, without Okna 98 and the other programs.
- *How is the inside seen?* „Lupa a štítky (Doporučeno)“: the magnifier clicked on a guest, a
  building, an enemy, a hand or a stand opens a panel on the right with sections that unfold:
  needs, mood, plan, why, what they did today. With it a switch for small labels with the state
  over every guest and building.

## Decisions 1. 12. 2026: round 2 (the rules), question -> answer word for word

- *Guests called up, where do they appear?* „Hned u závory (Doporučeno)“: the kind of guest and
  the party's size chosen, they stand at the barrier at once and wait for their check-in at the
  reception like any arrival (the reception is tried with them).
- *A night enemy started by day?* „Přetočí čas na noc (Doporučeno)“: the clock jumps to the
  night's start and the enemy comes as it would (the night looks and sounds as in the game).
- *Freelook?* „Letíš skrz zdi, přenos (Doporučeno)“: the camera flies freely through walls and
  ceilings, the game runs on; a key moves the warden to where the camera is, or the camera goes
  back to the warden.
- *Is a developer camp saved?* „Zvlášť s cedulkou DEV (Doporučeno)“: saved like the other camps
  with a DEV mark in the list, and loaded again in developer mode (a prepared test to come back
  to).

## Decisions 1. 12. 2026: round 3 (the record, reach, co-op), question -> answer word for word

- *Where is a record kept?* „vymysli ty kam se to ukládá, tak aby k tomu agent mohl snadno a
  čitelně“: decided below (Records).
- *Developer mode outside the working copy (the launcher's build)?* „jo klidně může bejt“: in
  every build, the launcher's too.
- *The other warden's record in co-op?* „záznam druhého hráče se ukládá k hostitelovi“: it is
  sent to the host's machine and kept there with the host's own.
- *Does the game stop while the record is written?* „ano“.

Decided without a question (Richard can change it): the keys F1 the panel (and L outdoors, the
old debug menu's key), F2 Builder 3D, F3 the magnifier, F4 freelook, F12 a record (Print Screen
is Windows' own snipping tool on Windows 11); infinite money and "nobody can hurt you" are
switches in the panel, on from the start; in co-op the host ticks developer mode on the
camp's application and it holds for every warden; what a client does in the panel is asked of
the host (the host simulates); the magnifier, the labels, freelook and the record are each
warden's own.

## Records

Each record is a folder of its own, named by its time, that an agent reads like a playtest
note:

```
zaznamy/                         the repo's root, gitignored (pictures do not belong in git)
  2026-12-01_14-32-05_richard/   <date>_<time>_<warden>
    zaznam.md                    the note first, word for word, then the game's state in plain
                                 lines: day, hour, weather, where the warden stood and looked,
                                 the room or station open, the guests and places near, the
                                 night (director, enemies), the last log lines, fps
    snimek.png                   the screen with the pen's strokes
    snimek_cisty.png             the screen without them
    stav.json                    the same state for a script
  hotove/                        records an agent has dealt with (moved here, with the commit's
                                 hash in its zaznam.md)
```

Run from the working copy the game writes into `<repo>/zaznamy/`; a built game (the launcher)
into `user://zaznamy/` (`%APPDATA%\Godot\app_userdata\<config/name>\zaznamy\`). An agent looks
in both. A co-op client's record goes to the host's machine and is written there (its warden
in the folder's name).

## Made (1. 12., step 1: the camp, the switches, the panel)

- **The camp**: the title's guest book has DEVELOPER MODE under NEW CAMP (`main_menu.gd` "dev":
  a new sandbox named "Developer camp" with the rule `dev`); the co-op application has a
  Developer mode tick under the mode (`page_form.gd` DEV_ROW, co-op only). `main._start_new_camp`
  lays `dev_mode.RULES` over the form's: no bookings, nights, weather, events or wear of
  themselves, money kept at a million, nobody hurt, the whole land. Saved with the camp's rules;
  the camp's card says DEV in red (`title_desk.camp_card`, `profiles.create_camp` "dev"). A
  co-op client has the rules from the world it joins and from the pulse ("rules"), so a switch
  flipped mid-game holds on every machine.
- **The switches** are the camp's rules (`main.CAMP_RULES`): `bookings` (`email_manager._bookings_on`:
  no booking writes, the first one neither), `threats`, `weather` (off: the weather held at
  `fixed_weather`, clear or what the World tab chose), `events` (off: `day_events.planning`
  false, but an event started by hand still runs), `wear`, `dev_money`, `dev_unhurt`
  (`main.damage_player`).
- **The panel** `scripts/dev/dev_panel.gd` on F1 (L outdoors; L in any camp of a debug build:
  the old `ui/debug_menu.gd` is gone, its letters are the Clock, World and Night tabs). Laid out
  again the same day (Richard: „je to hrozně nepřehledný to menu F1“): the tabs a column on the
  left, each tab short headed sections of buttons of one width in a grid (`_grid`), a switch a
  whole row with ON/OFF before its name (`_switch`). Tabs: Guests (a kind, a party of 1-15 for
  1-7 nights called to the barrier, the guests six a page each with Send away), Hire (+3 / +10
  asking for work), Bag (every item, with its picture, one a click), Events (the six day events,
  the tour and the sponsor letters), Night (the seven enemies: by day the clock goes on to 21:00
  first; to morning, the night's log, the director), Clock (+1 hour, night / morning, morning,
  noon, evening, night: an hour at a time so the mail rolls; x1, x4, x16), World (the weather,
  to the gate, hurt me), Tools (Builder 98, the magnifier, freelook, a record, with their keys;
  the labels, frame time), Switches. A button's words are translated before the capitals
  (`_button`: an upper-case "BAG" is the bus ride's "ZAVAZADLO"), and the tab words are the
  panel's own where cs.po has the word for something else ("Hire" not "Staff", the PC's "Lidé";
  "Clock" not "Time", the settings' "Přesný čas").
  Your legs and look are held while it is open (`main._update_player_control_lock` asks
  `dev_mode.holds_player`), the mouse is free.
- **Where it runs**: `dev_mode.act` runs a camp's action (`dev_actions.gd`) where the camp is
  simulated; a client sends it as the co-op request "dev" (`coop_camp.request` ->
  `dev_mode.run_remote`, a developer camp's only). The gate, hurt me, the frame time, the
  night's log and the director are your own machine's.
- **Guests**: `dev_actions.call_party` writes the booking letter as the hour's roll would and
  `guest_manager.dev_call_party` books it with its arrival now: at the barrier at once, waiting
  for a check-in. `guest_manager.dev_send_away`: from the barrier gone without a review, from
  the camp checked out now (paid, out by the gate).
- **Checks**: `tools/dev_check.tscn` (headless: the rules, no bookings with the switch off, a
  party called, waiting, sent away both ways, a switch, every tab built), shot driver scenario
  `devmode` (the title's line, the camp, every tab, the party at the barrier),
  `godot/tools/dev_coop.py` (two machines: the client's party and switch in the host's camp).

## Made (1. 12., step 2: Builder 98 over the screen)

- **F2** in a developer camp (`dev_builder.gd`): the office PC's Builder 98 (`builder_module.gd`,
  every rule and co-op request as on the PC) in a SubViewport the PC's 480 lines high and as wide
  as the screen's shape, scaled up to the screen (a container's `scale`: Godot turns the clicks
  back into its pixels). It opens in its 3D view (`Shell.stored("builder_3d")` is always true) and
  closes with F2, Esc or its own Exit; the warden stands where they stood, the game runs on.
- Builder 98 finds its computer by climbing to a node with `stored`: `dev_builder.Shell` stands in
  for `os_shell` (what it remembers goes to the office PC's shell when the office is built; its
  message and question boxes in Okna 98's grey, `os_theme.box("window")`).
- Shown in the shot driver's `devmode` (`dev_09_builder`, `dev_10_builder_tool`).

## Made (1. 12., step 3: freelook)

- **F4** in a developer camp (`dev_freelook.gd`): a camera parked as main's `debug_camera` in the
  warden's world, from the warden's eye; the mouse turns it, W A S D fly where it looks, E up, Q
  down, Shift four times as quick; through walls, floors and roofs. **T** puts the warden on the
  floor under it facing its way and ends it; F4 or Esc end it with the view back at the warden.
- **Trap**: the reception (and other buildings you do not walk into) is one solid box to the
  warden's body; put inside it the physics squeezes them out onto the roof. T tests the body's
  capsule (`player_controller._collider`: made in code, unnamed, not found by name) and takes the
  nearest spot round the camera where it fits, in rings of 0.75 m (from the reception's office:
  its porch).
- Shown in `devmode` (`dev_12_freelook_up`, `dev_13_freelook_in`: the office from inside,
  `dev_14_warden_there`).

## Made (1. 12., step 4: the record)

- **F12** in a developer camp (`dev_record.gd`, a layer that runs while the game is paused): the
  screen as it was (the viewport's last frame) and the game's state that moment
  (`dev_state.gather`) are taken; alone the game stops (`get_tree().paused`), in co-op it runs on
  for the others and your screen is the picture. The left button draws in red, the right takes the
  last stroke off; the line at the bottom takes the note. Enter: the line hidden, the next frame
  (picture and strokes) taken as `snimek.png`, the clean one as `snimek_cisty.png`, kept by
  `dev_records.write` ("Record kept."); Esc throws it away.
- **What a record holds** (`dev_state.gd`, also for the magnifier): the day, the clock, night or
  day, the weather; where the warden stands (position, tile and what is on it, facing, health, in
  a room, freelook, Builder); the camp (sandbox, the rules, the till, the save); co-op (host,
  client, alone, the others); every party (id, name, kind, size, status, mood, what they are doing
  and where, the worst need, the thought); the places and their hands; the night (enemies about,
  the director's line); the last twelve HUD messages; fps and the process and physics times and
  draw calls; the last forty lines of `user://logs/godot.log` (the errors).
- **Where**: see Records above; `SUMMERCAMP_ZAZNAMY` points a test's elsewhere (the shot driver
  and `dev_coop.py` use it: never into the warden's own `zaznamy/`).
- **A co-op client's record** goes to the host as the request "dev_record" (the pictures as JPEG
  to keep the line light) and is written on the host's machine (`dev_mode.keep_remote`).
- **Trap**: a Control placed in a CanvasLayer with anchors set before it is in the tree takes the
  window's size on top of its position (the note's line sat off the screen): add it first, then
  place it.
- Checked: `dev_check` (the folder's name from a Czech name, a zaznam.md), `devmode`
  (`dev_15_record`, `dev_16_after`), `dev_coop.py` (the client's record on the host's machine, none
  on its own).

## For an agent: dealing with records

Read `zaznamy/*/zaznam.md` oldest first (and the built game's `%APPDATA%\Godot\app_userdata\
<config/name>\zaznamy\` when Richard played from the launcher), look at `snimek.png` (the red pen
marks the place), reproduce from the state, fix as a playtest note (skill playtest), then move
the folder into `zaznamy/hotove/` with the commit's hash added at the end of its zaznam.md.

## Made (1. 12., step 5: the magnifier and the labels)

- **F3** in a developer camp (`dev_lens.gd`): a magnifier's mark in the middle of the view (the
  warden's or freelook's); the left button picks what it is on and a panel on the right shows it,
  read again twice a second. Keys 1-5 fold and unfold its sections (the mouse is the eye's in
  first person). F3 or Esc puts it away.
  - a party: name, kind, size, status; Needs (mood and the six needs, red under 30, amber under
    60); Now (the activity, where to, why: its need, until when, queued; the thought); Today
    (visits, complaints, minutes unhappy, the tile); Stay (nights, the price a day, arrived,
    leaves, the lodging);
  - a night enemy: where, its state, difficulty, how long out;
  - a building: its type and tile; State (kept and clean, a failure); Room (a lodging's status
    and what is left to make up); Place (a business's books).
- **Picking**: the guests and the enemies are sprites with no body, so the nearest one within a
  small angle of the view's middle (wider close by), nearer than what the view's ray hits; a
  building by the ray, climbing to the node with "grid_origin". Hidden figures (inside at the
  desk, asleep) are not picked.
- **Labels** (the World tab's Labels, `dev_labels.gd`): a few words over every party (name, mood,
  what they do and why) and every building within 45 m (its type; what is wrong: dirty, a
  failure, a room not made up; paths, fences and lamps say nothing while nothing is wrong). Flat
  over the picture in the UI's pixel letters at a whole scale, put where their thing is seen each
  frame (`Camera3D.unproject_position` scaled from the world's viewport to the window).
- **Trap**: a pixel font as 3D text (`Label3D`, fixed size) comes out smeared at the sizes a
  distance makes; words over the world go in a CanvasLayer at a whole scale.
- Shown in `devmode` (`dev_17_labels`, `dev_18_lens_party`, `dev_19_lens_building`).

## Made (1. 12., step 6: what the panel lacked)

Richard: „chybí možnost "odemkni všechny věci v builderu", "spawni zaměstnance" jakoby do
náběru… přidat věci z jednoty do inventáře“.

- **Everything in Builder 98**: the switch `dev_unlock` (on in a developer camp). Atlas has
  `all_open` (`reviews/goggle.gd unlocked`), and `builder_module._locked` asks it first, so the
  blueprints of every tier, the room upgrades and the mega gnome are open. `dev_mode._process`
  sets it twice a second on every machine (a client's rules come in the pulse), false in a camp
  that is not a developer's.
- **More asking for work**: `actions.dev_asking(n)` keeps `biz.dev_asking` (up to 30 more);
  `business_rules.asking(biz)` is ASKING and those, and every applicants list asks it (the
  boss's hiring, the staffroom's, each place's), so the extra people are there today and every
  day after, in the same lists as anyone else.
- **Into the bag**: the action "item" is your own machine's (`bag.add_item`, the first pocket it
  fits; a full bag takes nothing).
- **Checks**: `dev_check` (the tabs' buttons, three more asking, Builder 98 open at tier 0 and
  shut again with the switch off), `dev_coop.py` (Builder 98 open on both machines), shot driver
  `devmode` (every tab in both languages, the bag's matches and Kofola counted in the log).

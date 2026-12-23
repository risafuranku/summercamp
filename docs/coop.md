# Co-op and instances

Two to four wardens, the host's authority, and the split screen's instances.

*Moved out of AGENTS.md on 23. 11. 2026 (one file an area: add what you learn here, not to AGENTS.md).*

## Traps

- Liblice. The counter, pew and motel paths are in the room's coordinates.
  When the viewport shares the landscape, put the other wardens in world space
  with `_root.to_global()` and turn their facing by the same basis. The room can
  be a kilometre from the map origin. `TownRoom.stand_mates` handles fixed places.
  `RoomMates` walks in local space and converts at the last step. At a shared spot
  it uses a free position beside the spot or on an adjacent walk. A quick return
  through a door replaces the outgoing figure. While asleep, stop the upright
  figure's process as well as hiding it.
- `at_stop` on the warden state keeps the player visible while using the timetable
  or ticket machine. `in` still protects the close-up as before. Use the assigned
  slot along the kerb on exit. All joining players once used the same offset.

- The inspection is for a story camp, including a hosted save. Open books travel
  with the host's figures in the reliable `books` fact and the join snapshot.
  Each warden reads the same counts in their language. Both trees pause while
  the page is up. Coop stays awake to receive `books_shut` or a disconnect.
  Resume with the mouse mode and HUD visibility from before reading the page.

- **Co-op is for up to four** (`Coop.MAX_WARDENS`; 19. 10.): the other wardens are
  `Coop.others()` (peer ids, the host is 1), each with `state_of` / `look_of` / `name_of` /
  `figure_of`; in a handler of something that came in (`coop_request`, `coop_play`,
  `coop_sync`, `coop_inv`, `coop_habit`) `Coop.sender` is who sent it. Who is in the camp
  is the host's roster (`Coop._roster`): a joining machine takes the other joining ones
  from it, not from the relay's peer_connected (a fifth, told the camp is full, never
  shows up there; a hello before the roster is kept, `_early_looks`). Everything goes to
  everyone (the host relays: SceneMultiplayer's server relay); something meant for one
  warden carries their id and the others drop it (the lift, a pipe knock, a light for a
  cigarette, an item picked up). `partner_*` / `remote_figure()` / `partner_name()` are the
  first of the others only, left for what has no need to count. A thing for "the other
  warden" in a room, on the bus, at an attraction, in a Lesna place, in the pipes, on the
  map is one figure per id (look how `interior_manager._coop_figs` does it). The night
  calls a warden "host" or "p<peer>" (`coop_night.who_of`); each has a stand-in, a
  sanity and their own private enemies. `tools/coop4_check.py` runs four copies.

- **Co-op: the joining machine simulates nothing** (`Coop.sim_here()` false): no clock,
  weather, billing, nights, arrivals or saves of its own; main gates them in `_process`
  and the handlers. A new system that changes the camp must check `Coop.sim_here()`.
  The camp is sent as the save snapshot, so whatever the camp is must be in it (and
  survive `save_codec.gd`: it drops keys it does not know, as it did the old cabin's
  `derelict`).

- **The same camp needs the same dice**: `world_generator.world_seed` seeds the lake,
  fences, corn, litter and horizon; a tile's tree comes from `_tile_rng(coord)`; trees and
  corn are saved (`nature`). Draw new world dressing from `_rng` inside
  `generate_base_world` (or a tile's own dice), never `randf()`. Duplicate node names get
  Godot's `@<Class>@NNN` (4.7: the class's name, not the node's: a second "Sill" is
  `@MeshInstance3D@123`): tell kinds apart by group or meta, not by name.

- **Co-op in a room**: the room you are in is yours (built on your machine where its building
  stands), so the other warden there is a second
  `remote_player.gd` (manual) in the open interior's room,
  put there by `InteriorManager.coop_partner` from the room the other machine reports
  (`coop_room()`: key, kind, part, the job in hand, and "ws", what is begun in it and not
  done: job -> its steps, `rooms/mess_wear.gd`; `interior_tasks.coop_work` does the same to
  your picture of it; `tools/clean_coop.py`). Work out in the camp goes with the state as
  "aw" ([kind, how far, event id], `camp/outdoor_work.gd`). A new kind of room needs
  `_room_part` and `_room_tasks` to answer for it, or the two never meet in it.

- **Co-op: the joining warden's hands** go to the host: `Coop.send_request(kind, data)` →
  `main.coop_request` does it in the host's camp, and it comes back (a build as a fact,
  the rest with the camp pulse). Something new that changes the camp from the joining
  machine must forward like this (look at `email_manager._coop_send`, `desk_room.gd`,
  `maintenance_controller.gd`); on that machine GuestManager and the mail simulate
  nothing (`Coop.sim_here()`), and its builder authority is unhooked from
  `RequestBuild`/`RequestDemolish` (`main._coop_forward_builds`): replay facts by calling
  the authority directly, never by emitting the request. That machine's E and click go
  through `main._coop_client_interact`, whose `_coop_client_room_target` lets through only
  the kinds it names: a new kind of thing to click must be added there (the barrier, the
  bus and Lesna were missing until 18. 10.).

- **Co-op nights** (`coop_night.gd`): an enemy brain hunts whatever `_player` it holds:
  the host swaps in the other warden's stand-in (`coop_proxy.gd`: a body, Head/Camera3D,
  their torch) with its own damage / allow / notify callables. A brain that reads or sets
  something new on the player must find it on the stand-in too. The other machine draws
  every Sprite3D, Light3D and playing AudioStreamPlayer3D under a brain's `_root`, so
  keep an enemy's look inside its root; anything else of the host's that the other should
  see (a caller like the electrician) goes in the `coop_mirror` group. The sanity is never
  to be shown or named.

- **Co-op scares are the quarry's alone** (21. 10.: "the other must not glimpse it"):
  - while a brain's `is_private_now()` says so (the strike, right behind them, at their
    window, close), `coop_night._is_private` hides it on every machine but its quarry's
    (the host's root hidden and muted, left out of the others' pictures);
  - a sound only the quarry hears is `_sound_quarry` (meta `coop_quarry_only`);
  - the quarry's screen is reached through `_fx()`: on the host's own warden it is
    nightmare_fx, on a stand-in it is `scripts/coop/remote_fx.gd`, which sends the same
    calls (`Coop.send_night_fx` → `coop_night.on_fx`, which holds levels and close-ups and
    applies them each frame);
  - never set the camera or the player directly in a scare: `_view_begin`, `_set_yaw`,
    `_set_pitch`, `_set_roll`, `_view_end`, `_move_player`, `_play_2d_remote` (a sound in
    their room), `_quarry_indoors` (their room, not the host's). The stand-in forwards
    `flashlight_stutter`, `held_speed_mult` and `set_controls_enabled`;
  - a texture made in code that has to show on the other machine carries meta `fx_src`
    (`scripts/night/fx_tex.gd` makes and remakes it: `flip_head`, the Silent Man's
    `dissolve`); an AtlasTexture travels as is (one that cannot go is left out of the
    picture: on the other machine the sprite is simply gone);
  - an enemy's own thing on their screen goes as `remote_fx.ext(what, args)` → `coop_night._on_ext`
    (the Photographer's polaroid is taken there, of them: `polaroid.take_of`; his flash through
    their window). Their health is their warden state `hp` (`_player_health()` reads it, so a
    kill is played on the right one); their room's windows at night are `pw` (where, which
    way, the curtain, how squarely they look at it), `tools/coop_photo.py` checks it;
  - `tools/coop_scare.py` checks it: a strike on either warden is on their screen and
    nowhere on the other's; `tools/coop_quiet.py` the Silent Man (his catch, the hold at
    the neck, coming apart in their light, his neck round a corner: theirs alone; his
    catch on the host not on the other's). A scare made for where the quarry stands (the
    neck round a corner) is private too: from anywhere else it reads as a prop.
  - a job of the night that is not an enemy (the corn) reaches a warden through
    `scripts/night/night_warden.gd`: `all(main)` is every warden out now, this machine's own
    and the stand-ins, and each has `sees`, `fx`, `hear`, `hurt`, `told`, which go to that one
    machine. (A `send_night_event` without a peer goes to everybody: until 22. 12. a hit in the
    corn hurt every warden, and the boy whispered only on the host's.)
  - someone drawn from every side (`figures/doom_figure.gd`) goes over as who they are, what
    they do and which way they face (`"fig"` in `coop_night._snapshot_root`), and every machine
    draws them from where its own warden stands; something flat on the ground goes by its
    name (`coop_decal`). What the host leads about that every machine has one of (the field's
    scarecrow) is hidden here while the host's is shown (`coop_night._lead_about`).
    `tools/corn_coop.py` checks it.

- **Co-op till**: the other machine's money is the host's plus its own changes not yet
  counted there (`main._coop_follow_till`: any change of `state.money` on that machine goes
  over as a numbered "till" delta, the host's clock says up to which it counted). So
  spending or earning on that machine needs no forwarding of its own.

- **Co-op: things both machines change** (the office's lights, curtains and set, the desk's
  register and key hooks, the barrier) go both ways through `Coop.send_sync(kind, data)` →
  `main.coop_sync`; main polls them (`coop_sync_poll`, 0.3 s) and sends only what changed
  here. The host's events and arrivals reach the other machine through the pulse, so
  anything that rebuilds on a pulse must keep what is still open (the raccoons' bin loop
  restarted every second).

- **An order in Builder 98 is the host's** (at once since 23. 12., docs/pc.md): the other's goes
  to the host as request "build" with a fourth `true` (they pay as at their own PC), the building
  comes back as fact "build" [type, at, rot] and stands on every machine in the same moment.

- **Whoever did the work is not told it is done** (Richard 23. 12.: „nedávej upozornění tomu kdo
  uklidil ubikaci, že je ubikace uklizena“): one place knows who did it
  (`scripts/camp/work_news.gd`, `main.work_news`). `tell(what, data, who)` for anything finished
  by hand (a room cleaned, guests moved in, a thing mended, a bill, a job of the night): the doer
  hears nothing, the other wardens get the line in their PDA ("work_done" fact from the host).
  `doer()` is whoever's request the host is carrying out right now (`Coop.sender`), else this
  machine; work nobody did (the staff, the clock) is `NOBODY` and everyone hears it. The PDA's
  group carries which one ("room:17:4"), so two rooms are two lines. Test:
  `python godot/tools/news_coop.py`.

- **A station another warden works is drawn as they have it** (Richard 25. 11.: „nevidím jak
  COOP hráči připravují kukuřici… jak se jím tam hýbe pod rukama“, for every business;
  `business/station3d.gd`): while you work a station, `coop_view()` (what you carry, the
  station's own work named by `_coop_vars()` and the sprites by `_coop_sprites()`) goes out
  as sync kind "sview" ([building, station, view]) ten times a second when it changed and once
  as you step away, and whoever worked it last sends it again once a second, at it or not
  (`COOP_KEEP_SEC`): sent only on a change it never reached a warden who came in later or whose
  station was not built yet (the bowling's tray stayed empty for the other one now and then);
  the others' station of that name (group `stations3d`) takes it
  (`coop_take_view`, not while they work it themselves), draws it and puts the sprites back
  after each of its own `_show()`. A sprite drawn at the worker's pointer (`held_at`) goes
  as a sprite, never by the variables alone: drawn again on the other machine it would follow
  that machine's pointer. One of a set is named "<variable>:<index or key>" (the pub's bottle
  in the hand "_bottles:rum", the keg rolled by hand "_spare_kegs:2"). What is done (served,
  in stock, washed) is in the place's shared state (podniky_coop); the work in progress goes
  with the view (17. 12.): the pub's sink (the mug in the water, its dirt, the mug in the
  hand), the back bar (the glass, the bottle tipping, the pour), the keg (the head twisted,
  the kegs rolled), the darts in the board and in the air, the cards on the table, the
  slot's lever (its reels go by the shared spin on every machine); the bistro's sink, stove
  (the slice or basket in the hand, the slices turning), pot (the spoon, the bread sliding
  off), breading, peeler and cutter, soup bowl at the pot, the bottle at the hatch, the
  meat machine's sack; the Jednota's deli scale, the storeroom's carton, the box off the
  trolley, the cigarettes fetched at the till. Its sounds go too (17. 12.): a `sfx()` while
  you work a station goes as sync "ssfx" [building, station, path, db, pitch] and the others'
  station plays it from itself (`coop_hear`, AudioStreamPlayer3D, as loud as the worker's at
  2 m, not while they
  work it or are not in that place); what flies off the work (a splash, salt, shreds of leaf:
  `burst`) goes as sync "sbit" [building, station, kind, at, dir, share] (22. 12.); a sound every machine makes by itself (the slot's reels
  off the shared spin) is played only while nobody works the station and is not sent. A
  running sound (the peeler's drum, the gas at the keg's valve, the fryer) the others in the
  room hear from the station by its `_room_loop()` (from the view taken or the shared state);
  the worker hears the station's own close-up loop.
  The corn stand:
  the board, the cobs aside, the cob being husked, the drink, what is in the hand. The
  bowling: the bufet's tray and the glass under the tap, the pit's pins (lane.coop_pins) and
  the one in the hand, the desk's pairs laid out, the cellar's jam and crank. A sprite's
  picture goes as its `tex_key` meta (sprite(): "path|metres"; a station's own picture
  answers its key in `_coop_retex`). At the corn stand each warden stands at the station they
  work (`stand_view.coop_spot`, pose "cook"; coop_camp asked the view for a `_stand` it never
  had, so nobody was seen at work there). Tests: `python godot/tools/stand_coop.py`, the
  bowling `python godot/tools/bowling_coop.py` (a new bowling has no snack bar until its menu
  is bought, and one comes in at the shoe counter: step off it to see the others' work there).

- **What another warden can see is synced, always** (Richard 24. 11.: „nevidím syncnutý
  šuplík při checkinu… takovýhle client side chyby se už nesmí nikdy opakovat!“): a thing
  that moves where the other can see it (a drawer, a door, a lid, a light, a screen) is
  state with a sync kind, never only a local animation, and it is not done until a test for
  two has seen it on the other machine. The check-in drawer: `desk_room.coop_drawer()`
  ([out, number]) as `coop_camp.sync_things` "drawer"; a change here is numbered one past the
  last seen, a newer one that comes in is taken, two with the same number go the host's way
  (both at once). It slides for whoever is in the office (`desk_room.tick_drawer`, every
  frame from `building_interior._process`, at the PC too), stands where it is for whoever is
  not (`tick_unseen`), and a machine that builds it later builds it where it is. Its key
  board is the desk's picture, drawn once while nobody sits there here
  (`checkin_desk.refresh_picture`: on a machine where the desk never opened it was black).
  Test: `python godot/tools/desk_coop.py`.
- **The same without a sync kind of its own, when the thing belongs to a place in the books**
  (22. 12.): the staffroom's TV, lockers, fridge and coffee stand in `biz.staff.room`
  (`actions.staff_room(thing, value)`, sent as "s_room", back round with the pulse).
  `scripts/staff/staffroom_things.gd` moves the room to what the books say and makes the
  sound, a click here and a click on the other machine the same way; what swings to by itself
  (the fridge, the mug under the jug) is a count of times, not an open/shut. A click of yours
  stands for `MINE_MSEC` against a pulse that left before it arrived, else it flicked back.
  Test: `python godot/tools/staff_coop.py`.

- **Co-op business books** (`GameState.biz`) belong to the host. The pulse carries them.
  The joining machine's `actions.biz_*` calls use `biz_remote` to send a `biz` request.
  The till carries sales, so the host applies `biz_sale(..., credit=false)`.
  For supplies the customer submits one `order_batch` with all places, due day and
  maximum price. Only the host checks the final space, day, cash and one shared van fee
  and charges the whole order. An order cannot raise a client till delta.
  A reliable `supply_receipt` goes to the buyer's PDA and releases the pending draft
  in the book or Boss 98. A rejected draft stays editable while the sheet is open.
  Run both machines on the same revision. The former prepaid per-line order changed.
  New mutations of the books belong in actions.gd with `_biz_tell`.
  The `pub_light` request carries the site key and the desired switch setting.
  Refresh the active pub from that instance's books after the host applies the
  request and after a client receives a pulse. Only the player using the switch
  sends a change. `local_split_check.tscn -- --pub` checks both directions on
  loopback, including the pendants seen through the glass.

- **Two in the pipes** (`scripts/pipes/pipe_mate.gd`): the crawl's network is seeded by
  the sewer and the day it broke, the holes by the raccoon level; the second one down
  takes both from the first (warden state "pipe": sd, lv, fx). `_try_move` and
  `_back_up` ask `mate.blocks`. Anything that changes the network's generation must keep
  `preview_network` (the chamber's terminal) and `open_repair` in step.

- **Co-op back office** (`main.coop_camp_pulse` "books"): reviews, transactions,
  satisfaction, karma, the electricity bills and the bazaar are the host's; the other
  machine's `request_pay_electricity_bill`, `request_maintenance_crew` and `bazaar_list`
  check there and ask the host (`Coop.send_request`), spending nothing themselves (the
  till follows the host's). Anything new that pays or charges from a PC program must
  do the same, or it is paid twice or lost at the next pulse.

- **Co-op radio** (`building_interior.gd`): the host's set is the one; `_play_radio_next`
  does nothing on the other machine, which plays what `coop_radio_state` says (main's
  `_coop_sync_things` "radio", sent when the piece or its 4 s step changes): a song by
  path, the station by its pips, an interlude by its pieces (`radio_dread.interlude_desc`
  / `coop_play_interlude`). Anything new that plays on the radio must call
  `_radio_on_air` or the other machine will not hear it.

- **Co-op knocked down** (`main._coop_come_to`): health 0 with a partner does not end
  the game: `_coop_down` (controls off, damage ignored, warden state "dn", the figure
  lies prone on the other machine, `coop_night._is_out` false); the other's E sends
  "lift" (`Coop.send_play` -> `main.coop_lifted`), else `COOP_DOWN_WAIT` and the office
  step. Anything that hurts the warden must go through `damage_player`.

- **Co-op bus** (`bus_ride.gd`, `town_trip.gd`): each machine runs its own ride, but
  the one with the lowest peer id on that bus leads (`_leader_state`): the others follow
  its distance and its life clock ("tr", "rt": `_follow`), go when it goes
  (`_leader_went`), take STOP from anyone (`_merge_stops`, "sa"/"sw") and seat Vacek where
  it did ("bs"); checked with two copies on one machine (the same line, the same second).
  The warden state's `bus` ({st, s, go, ...}: stop, seat, under way) is what the other sees. A
  partner aboard and not gone turns that stop's bus into a "hold" special
  (`_coop_hold`); seated, the ride sits in HELD till `_mate_ready`. When the bus goes with
  one alone, the other's stop gets a "drop" and `_coop_gone` keeps that run off it. The
  passengers are seeded (stop, day, half-hour) so both rides match, and so is what they do
  (`_life_rng`, timed from the doors shutting: both buses go together); a seated figure
  needs a `*_sit.png` beside its sprite (wardens: the "sit" pose in `warden_looks.gd`).

- **Co-op sleep** (`camp_office.gd`): lying down sets `in_bed` (sent as the warden
  state's `z`); the host passes the night only when both are in bed and its own eyes are
  shut (the sleep sequence's DARK), and stops it if either gets up; the other machine
  waits in the dark for the host's clock to show the night passing (`sl`) and then not.
  Anything else that sleeps (the motel) must go through `start_sleep` /
  `is_sleeping_through` too.

- **Over the shoulder**: the one at the PC sends a small JPEG of the CRT viewport
  (`building_interior.coop_screen_frame`, only while the other is in the office) and the
  other puts it in the CRT glass shader's `screen_tex`; it falls back to its own PC's
  viewport when frames stop for 0.8 s. Reading the viewport stalls the GPU a moment:
  keep the rate low. A click on the PC another warden sits at takes you up behind their
  chair, over their right shoulder (`building_interior._look_over_shoulder`, SHOULDER_*;
  Richard 24. 11.: „můžu nahlížet blíže přes rameno, když kliknu na PC a sedí u něj“; it was
  a line that it was taken); Esc, Space, a click or their getting up take you back.

- **The other warden in the office is where nobody walks through the counter** (playtest
  24. 11.: „vidím jak projde skrz pult když jde k počítači… vždy půjde tak aby mi šel za
  zády, mimo záběr“, „divně posunutý sprite do výšky“). Both wardens have the same eyes
  there, so their figure stands behind yours at the back of the office
  (`interior_manager.COOP_OFFICE_SPOTS["office"]`); at the check-in desk on their feet at the
  counter's right end turned to the guests (`COOP_DESK_SPOT`: the hips-up "write" picture
  stood on air there, and at the desk itself they would stand in your face); at the PC on
  its chair. From one place to the next they walk (`remote_player.walk_way`, every frame,
  1.4 m/s) the way `_coop_office_route` gives: behind your back from one side of the room
  to the other (`COOP_BEHIND_L/R`), round the counter's right end to its front
  (`COOP_BACK_END`), never across it. Test: `python godot/tools/office_figs_coop.py`
  (standing, at the desk, desk to PC and back, a picture every 0.15 s, the shoulder).

- **Warden looks** (`warden_looks.gd` over `scripts/coop/looks/`): a warden is a head, a top,
  trousers and boots, any with any, and the jacket's colour. It is still one number and a
  colour everywhere (profiles, `_hello`, the bus, the map): `warden_look.gd` keeps 0..3 for
  the four as they were drawn, so old saves and an older machine look the same, and packs a
  mix into one int (`1<<24 | head | top<<6 | trousers<<12 | boots<<18`); `valid()` turns a
  part this machine does not have into one it has. What there is: `warden_wardrobe.gd`
  (data only, `assets/textury/npc/looks/`, how it is made: art.md). Putting it together:
  `look_composer.gd`, on a worker thread: a whole warden is about 100 pictures, 30-80 ms.
  Whoever draws one that walks about calls `warm()` and changes when `ready()`
  (`remote_player._wear`: until then what they had on, or nothing if they have just come);
  asking for `figure_set()` without it waits on the frame. Eight whole wardens are kept.
  The Czech speaks of a warden by the head (`WARDROBE.she`).
  Checks: `looks_check` (every part in every pose, old saves, the names' width),
  `python godot/tools/looks_coop.py` (three wardens, the third later: each drawn pixel for
  pixel as on their own machine).
  `Texture2D.get_image()` hands back the texture's own image: duplicate it before changing
  it, or every colour after the first comes out the same.

- **Co-op on the bus**: the ride's state carries the bus's place (`bus_ride.coop_state` "bt", "v", "d"); the other machine shows it as `town_trip._mate_bus` (eased between the 15 Hz states, taking over from the stop's bus that pulled away with them). `town_trip.debug_mate` feeds it a state for screenshots.

- **A co-op client's clock runs by itself** (`main._coop_run_clock`): the host's word four times a second only corrects it, softly, and over midnight at once. The bus, the road and the guests on them are worked out from the clock every frame.

- **The radio's night is the host's:** `dr`, `tn` in `coop_radio_state`, each event goes over with a seed (`radio_ev`), a client draws none of its own.

- **The game runs as instances** (TODO.md SPLITSCREEN, scripts/instance/instance.gd): a
  split screen is a co-op host and a local co-op client in one program, each with its own
  main and its own Coop, CoreRoot, EventBus, GuestManager and EmailManager (the host's are
  the autoloads at /root, a local client's are children of its branch). In code that runs
  for an instance never write the autoload's name before a member: `INSTANCE.core(self)`,
  `INSTANCE.bus(self)`, `INSTANCE.guests(self)`, `INSTANCE.mail(self)`, `INSTANCE.coop(self)`
  (a RefCounted helper: its owner node instead of self; an enemy brain: `_world_root`), and
  never `get_tree().current_scene` for main: `INSTANCE.main_of(self)`. Constants stay
  (`Coop.Role.HOST`). One instance costs nothing (`INSTANCE.count` is 1). The scripts that
  routed the old calls: tools/refactor.

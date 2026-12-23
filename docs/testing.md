# Running, checking and seeing the game

Every harness, the screenshot driver, co-op runners and how to keep out of the user's way.

*Moved out of AGENTS.md on 23. 11. 2026 (one file an area: add what you learn here, not to AGENTS.md).*


Godot **4.8** since 17. 12. 2026 (the .NET build, export templates `4.8.stable.mono`). Portable
binary on the dev PC: `C:\Users\arnold\Downloads\Godot_v4.8-stable_mono_win64\`
(`Godot_v4.8-stable_mono_win64_console.exe` headless: the tools' default, `GODOT` overrides it).

```bash
godot --headless --path godot --quit-after 400            # smoke
python tools/checks.py --only title_check                 # real title, isolated profile, clicks, keys, camera at 30/60/144 Hz and cleanup
# Hidden desktop, empty APPDATA, Dummy audio, 1280x720 or 1920x1080
#   res://tools/title_check.tscn -- --out=DIR --lang=cs --resume
#   Also start a sandbox, save outside and resume seed 81723 from the photo in the guest book.
#   Add --full-hd to assert a 1920x1080 canvas after startup on a small hidden desktop.
#   The check exercises a covered form and a failed call locally. No network connection is made.
godot --headless --path godot res://tools/hud_layout_check.tscn
godot --headless --path godot res://tools/guest_sim_check.tscn
godot --headless --path godot res://tools/upkeep_check.tscn
godot --headless --path godot res://tools/billing_check.tscn
godot --headless --path godot res://tools/pipes_check.tscn
godot --headless --path godot res://tools/uncanny_check.tscn
godot --headless --path godot res://tools/radio_game_check.tscn
godot --headless --path godot --script res://tools/radio_dread_check.gd
godot --headless --path godot --audio-driver Dummy --script res://tools/radio_tiers_check.gd
godot --headless --path godot --audio-driver Dummy res://tools/chase_check.tscn
godot --headless --path godot --audio-driver Dummy --script res://tools/steps_check.gd
godot --headless --path godot --audio-driver Dummy --script res://tools/bus_turn_check.gd
godot --headless --path godot res://tools/look_check.tscn
godot --headless --path godot res://tools/mail_check.tscn
godot --headless --path godot res://tools/arrival_check.tscn
godot --headless --path godot res://tools/enemy_check.tscn
godot --headless --path godot res://tools/nightjobs_check.tscn
godot --headless --path godot res://tools/dayevents_check.tscn
godot --headless --path godot res://tools/booking_check.tscn   # a booking from its letter to GuestRack on the PC alone; -- --shots=<dir> [--lang=cs] (windowed, 640x480, 20 s, no camp in memory)
godot --headless --path godot res://tools/os98_check.tscn      # add -- --shots=<dir> (windowed) for screenshots
godot --headless --path godot --script res://tools/weather_check.gd
godot --headless --path godot --script res://tools/retention_check.gd  # optional -- --sample=TEST_SAVE, rotating a full folder
godot --headless --path godot --script res://tools/week_check.gd
godot --headless --path godot --script res://tools/omens_check.gd
godot --headless --path godot --script res://tools/corn_check.gd
godot --headless --path godot --script res://tools/checkin_check.gd
godot --headless --path godot --script res://tools/season_check.gd
godot --headless --path godot --script res://tools/director_check.gd
godot --headless --path godot --script res://tools/bazaar_check.gd
godot --headless --path godot --script res://tools/goggle_check.gd
godot --headless --path godot --script res://tools/builder98_check.gd
godot --headless --path godot --script res://tools/lang_check.gd    # the Czech lookup, every translation keeps its values (§8)
godot --headless --path godot --script res://tools/bistro_check.gd
godot --headless --path godot --script res://tools/bowling_check.gd   # real ten-pin: the card, the ball's way and back, the deck (pocket, nose, splits)
godot --headless --path godot res://tools/business_check.tscn   # the books: lots, going off, gear, one order, wages
godot --headless --path godot res://tools/seats_check.tscn      # guests, four rotations and three camera positions
godot --headless --path godot res://tools/stride_check.tscn     # one sprint stop at 30, 60 and 144 Hz, redraws and zero head bob
godot --headless --path godot res://tools/staff_check.tscn      # the hands: ways, applicants, shifts, away, theft, the kitchen's crew
godot --headless --path godot res://tools/pub_check.tscn        # the pub: the tap from the books, Papa's serve, the hands, the stations
godot --headless --path godot res://tools/stand_check.tscn      # the corn stand: the pot, the bowl, the orders, Papa's serve, the hands, the stations
godot --headless --path godot --fixed-fps 60 res://tools/supply_check.tscn   # Boss 98, paper book, AutoRestock during editing and late receipts
godot --headless --path godot --fixed-fps 60 res://tools/cashier_check.tscn  # two baskets, fast clicks, hold and drag, cash and change, rotated shop
godot --headless --path godot --fixed-fps 60 res://tools/deli_check.tscn  # the deli in the real shop: a click is a slice, a hold stops in the green, a slice back, a short parcel, two slips, the buyer at the scale till the parcel
godot --headless --path godot res://tools/jednota_check.tscn    # the Jednota: the rack, the queue, the till, boxes, the hands, the stations, it pays
godot --headless --path godot res://tools/proto_check.tscn      # PROTOTYP 540: awake hours, the sack's nights, fed, the meat in the stock
godot --headless --path godot res://tools/pa_check.tscn         # the PA poles (24. 11.): the building, pa_rules, a light sleeper by a pole after ten
godot --headless --path godot res://tools/dev_check.tscn        # developer mode (1. 12.): its rules, no bookings with the switch off, a party called to the barrier and sent away, a switch, every panel tab
godot --headless --path godot res://tools/sponsor_check.tscn    # the sponsors (1. 12.): in turn, the letter accepted once, a board given its deal, views on the way past and none in the woods, mood by it, Monday's pay (kept, earned, never twice), the deal ended with the board; shot driver scenario `sponsor` shows the letter, the catalogue, the board and the agency's page
godot --headless --path godot res://tools/offer_check.tscn      # the week's offer (25. 11.): its day, due once in office hours, a tour's size for the beds, the agency's letter (cs too), on the 380, week_offers sends once
godot --headless --path godot res://tools/goal_check.tscn       # a camp's goals (25. 11.): chosen, progress, the score, nights without a lost guest, a goal met once, the camp's numbers
godot --headless --path godot res://tools/mess_check.tscn       # every kind of mess worked away (22. 12.): pixels go at every step, those by the tool first, none left at the end, the same picture from the same steps on another machine
godot --headless --path godot res://tools/plot_check.tscn       # a sandbox's land (25. 11.): the plots, the strips, their price, a strip bought, nothing built or bulldozed off it
godot --headless --path godot res://tools/box_check.tscn        # the van's boxes (25. 11.): unloaded onto the pallet, taken (nobody else's), set down, back on the pallet, carried in (on the shelves)
godot --headless --path godot res://tools/build_check.tscn      # building (23. 12.): an order stands at once, paid once, taken down again, an old save's half-built house is finished on loading
godot --headless --path godot res://tools/reception_check.tscn  # on foot about the reception (23. 12.): from the counter and both windows to each other, to the PC, the desk and the rooms behind, by a click on the thing itself, none through the counter
godot --headless --path godot res://tools/hands_check.tscn      # what you hold has the mouse first (23. 12.): in the camp and every kind of room a click on the PDA opens its program, one in the bag picks a thing up, the room behind neither turns nor points
godot --headless --path godot res://tools/podniky_check.tscn    # the businesses' polish: thirst, the Jednota's bag, the rush, corn drinks, the grill, the bufet, the deli, the Z mark
python godot/tools/podniky_coop.py [OUT_DIR] # the four places for two: a drink, a bill, the slot, the grill, the bufet, the deli done on one machine and seen on the other
python godot/tools/pub_coop.py [OUT_DIR] [--headless]    # the pub for two: the host's beer served on both, the tap refused to the other, their mug washed and the keg's head off at the host's, their mug in the sink's water seen in the host's sink
python godot/tools/bistro_coop.py [OUT_DIR] [--headless] # the bistro for two: the host's pans on both, the stove refused to the other, their pot and chips at the host's, their plate in the sink's water seen in the host's sink, a plate served
python godot/tools/jednota_coop.py [OUT_DIR] [--headless] # the Jednota for two: the host's till, the other's box and till, the host's slices and parcel at the deli seen in the shop (--headless when the PC is short of memory)
python godot/tools/mix_listen.py [--only camp,night,storm,rooms,office,bus,girl,menu]   # the mix measured where it plays, headless: each bus by ear, dB(A), and what sounds loudest (docs/audio.md)
python godot/tools/coop_check.py [OUT_DIR]   # co-op: two windowed copies (host + client on 127.0.0.1), camps compared; looks, a build, a room's jobs both ways, the boat
python tools/checks.py --only looks_check  # what the wardens wear: every part in every pose and side, mixes, old saves, the names fit the page, how long putting one together holds a frame
python godot/tools/looks_coop.py [OUT_DIR] [--window] # the wardens' clothes for three, without a window (--window: one, for a picture): mixes seen both ways, a change in the camp, the third joining later: every figure pixel for pixel as on its own machine
python godot/tools/boat_coop.py [OUT_DIR]    # the boat for two: the other rows out (their oars stroke on the host's lake), rides in the host's bow, both ashore apart, back in the bow, both out
python godot/tools/coop_photo.py [OUT_DIR]   # co-op Photographer on the joining warden: the white and their polaroid, the run at their back, at their window, the last picture: theirs alone
godot --headless --path godot res://tools/post_check.tscn      # the second monitor: the order paid, the van on the clock, the postman at the counter, the slip, two screens and the swap, the keys, the save, the postman who gives up
python godot/tools/post_coop.py [OUT_DIR]   # the second monitor for two: ordered on the joining machine (paid once), the host's van and postman on both, signed for there, the monitor on both
python godot/tools/corn_coop.py [OUT_DIR]   # the corn maze for two: the host in the camp, the other in the maze has the guest, the sleeve, the scarecrow's face and the hit, the boy's whisper and his face, and the host none of it
python godot/tools/desk_coop.py [OUT_DIR]   # the reception's counter for two: the check-in drawer the host pulls out and in goes out and in on the other machine (in the office, and out of it: it is out as they come back), the other's pulled out at the host's, two at once go the host's way
python godot/tools/dev_coop.py [OUT_DIR]    # developer mode for two: the host's developer camp on the other machine, its party and switch from its panel in the host's camp and on both, its record kept on the host's machine
python godot/tools/sponsor_coop.py [OUT_DIR] # a sponsor for two: the other accepts the letter (the deal in the host's camp), the host builds the board, the deal and the brewery's poster on both
python godot/tools/tour_coop.py [OUT_DIR]   # the week's tour for two: the host's letter in the other's CampMail, accepted there, booked in the host's camp on the 380, come on both
python godot/tools/goals_coop.py [OUT_DIR]  # a camp's goals for two: the till's goal met on the host is met and celebrated on the other machine
python godot/tools/lamps_coop.py [OUT_DIR] [--headless]  # the camp's lamps for two: at dusk and after a power cut the same lamps catch in the same order on both machines, within a second
python godot/tools/plot_coop.py [OUT_DIR]   # a sandbox's land for two: the other has the host's plot, buys a strip (the host pays, grown on both), a cabin off it is turned down
python godot/tools/box_coop.py [OUT_DIR]    # the van's boxes for two: the other takes the host's pub's box (the host cannot then), carries it in: on the host's shelves, gone on both
python godot/tools/books_coop.py [OUT_DIR]  # read the inspection in English and Czech, resume, race two orders for one shelf and pay one fee
python godot/tools/news_coop.py [OUT_DIR]   # who is told of finished work, for two: a room cleaned, guests moved in, a thing mended on one machine is news on the other only
python godot/tools/clean_coop.py [OUT_DIR] [--headless]  # cleaning a room for two: half mopped by the host it is mopped in the same places on the other machine, to the pixel; finished by the other it is done on both
python godot/tools/bowling_coop.py [OUT_DIR] # the bowling for two: the host at each station, the other in the hall sees it: the bufet's tray, the beer under the tap and onto the tray, the pit's pin in the hand (where it is held) and in the pit, the counter's lane, the cellar's crank
python godot/tools/office_figs_coop.py [OUT_DIR] # the other warden in the office as the host sees them: standing, at the desk (on their feet), to the PC behind your back (a picture every 0.15 s), the shoulder at the taken PC
python godot/tools/voice_coop.py [OUT_DIR]  # the voice for two: the walkie in both bags, V the own voice ("local"), a click the walkie ("radio"), the choice kept, the megaphone set at the three horns nearest (the packets: no microphone here)
python godot/tools/window_coop.py [OUT_DIR] # the reception's windows for two: from outside the joining warden sees the host at the PC, in the back room, the curtain drawn, the lights out
python godot/tools/sleep_coop.py [OUT_DIR]  # to bed for two: a tent each (host first, client first), office and tent, one kept awake; the night passes for both at once, both wake at the alarm
python godot/tools/down_coop.py [OUT_DIR]   # a warden knocked down at night: their torch left lit in the grass, seen by the other at 4, 10 and 18 m (and with yours off); theirs is your torch at 0.85 (remote_player.THEIR_TORCH, the numbers player_controller's own)
python godot/tools/rooms_coop.py [OUT_DIR]  # the rooms seen from the camp for two: the door swings before the warden is through it, their figure goes from window to window in the room
python godot/tools/coop_mail.py OUT [SAVE] [--headless]  # mail for two, a letter accepted on the joining machine booked in the host's camp at the hour its form said; in a camp hosted from a save (a sandbox camp saved, or a copy of SAVE in the host's own APPDATA): bookings keep coming, both inboxes alike
godot --headless --path godot --script res://tools/night_swell_check.gd   # the nights by the guests: a step at a time, up and down, what the night may have
# windowed, --audio-driver Dummy, -- --out=DIR: res://tools/theatre_check.tscn   what comes down from the god cursor against the rooms in buildings: the cabin's leaf, two vans
# windowed, --audio-driver Dummy, -- --out=DIR: res://tools/env_shots.tscn   the camp's light through a day (dawn to night), fog, rain; --part=twilight: 5:24-6:30 and 18:53-20:06
#   --part=shore [--morning|--evening]    seed 98, both bearings, sunrise and sunset, fog and rain (daylight_check runs headless)
# Playtest 4. 11. checks (windowed, --audio-driver Dummy, -- --out=DIR):
#   res://tools/dvere_check.tscn     every building's door in and out on foot (pictures of the doorway, frame times)
#   --timings [--part=cabin_1,tent_1]  seed 98, no screen readbacks, real frame time, pipeline and approach draw counts
#   res://tools/okna_check.tscn      the cabins'/caravans' windows from afar (the baked room cubes) against the live view; --part=dump|debug
#   res://tools/hlasky_check.tscn    the pager's and feed's lines as the player reads them, "EN" for any still English (-- --lang=cs --lang-audit)
#   res://tools/hover_check.tscn     the reception's glints from behind the counter and from the bench (run alone: it moves the real pointer)
#   res://tools/kukurice_hover.tscn  the corn stand's glints under the pointer
#   shot_driver --scenario=torch_cone      the torch at the office's front at night: the new beam, then the old one, the same frame
#   shot_driver --scenario=at_desk_notice  the pager's "is at reception" at the counter, not at the barrier
#   shot_driver --scenario=settings_tabs   the configuration's tabs: the title's printouts, then the pause menu's plate
#   res://tools/stand_look.tscn      the corn stand's eyes (24. 11.): the way in round the counter's end, W let go (the look stays), Q/E (it goes with you), Space tapped (serves) and held (away)
#   res://tools/kroky_check.tscn     the walk's steps: per second, the head's dip, nod and roll
# The polish pass of 4. 11. (evening; windowed, --audio-driver Dummy, -- --out=DIR):
#   res://tools/pruchod_check.tscn   a first day and night as a new warden plays it: a picture at every turn, the worst frame of each stretch
#   res://tools/trhnuti_check.tscn   every frame over 40 ms from a new camp's first frame (script time, pipelines), the autosave's,
#                                    the line's and the land's parts; --part=night: each thing made and seen; --part=nightstart: 20:00 with every kind in
#   res://tools/soak_check.tscn      --days=3 --speed=12 --seed=98. Check in 12 parties (18 guests, all six kinds).
#                                    Seed the map, guests, weather and night roll. Each hour logs occupancy
#                                    and enemies. The unattended warden pays the electricity bills at 10:00
#                                    so the UPS does not end the run on day six. No changes to billing in
#                                    gameplay. At noon the clock returns to normal for 3 s of frame times,
#                                    draw CPU/GPU, geometry and memory. --repeat-view puts the warden back on
#                                    the mark each noon after a scare. Compare like views, weather and occupancy.
#                                    Check for SOAK: done, SOAK invalid and SCRIPT ERROR.
# Where a frame goes (6. 11.; windowed unless said, --audio-driver Dummy, -- --out=DIR --part=...):
#   res://tools/onesun_check.tscn    vptime: at the PC, in the reception and in the camp, each viewport's time on the processor and
#                                    the graphics card and what it draws ("VP ..."), each node's own _process, biggest first
#                                    ("NODE ..."), the reception's jobs of a frame ("PART ..."). Start here when the game feels slow:
#                                    TIME_PROCESS is the worst frame of the last second, not an average. knockout: each child of
#                                    Main stopped in turn (+-4 ms of noise: a first look at best). hover (headless, the real mouse
#                                    stays put, the mouse is what the game is told): the cursor over the cabin's catalogue and
#                                    switch, on the way out, the tent's way out; cabinswitch: the switch in all three cabins.
#   res://tools/trhnuti_check.tscn   walkout: up from the PC, out and in by the door. firstrooms: menu, new camp (seed 98), tent,
#                                    cabin, caravan, pub, restaurant and toilets twice each. Checks entry and exit, records frame
#                                    times, pipeline specializations per visit, memory, active views and pictures.
#                                    Optional --rooms=pub,restaurant --hour=21.5. Add --torch to check the bulb in the room
#                                    and back outdoors, both walking in with the torch on and switching it on inside.
#                                    --lamps with --rooms=pub,restaurant,vecerka,toilet_block checks the wall switch,
#                                    power cuts, and the late-shift flicker. The shop is built only when requested.
#                                    --part=lateexit leaves during a blackout, checks that the effect has been freed,
#                                    then visits the same pub again this evening and the next.
#                                    bizrooms: what a business's room
#                                    costs at its door, cold and warm, and which files it loaded ("TRHNUTI make up", "LOADED").
#   res://tools/noc_check.tscn       the night and the month's end played one by one (run with its own APPDATA, it saves): the Antlered Man seen and lost at a door, no window looked at from the PC, the PC on its UPS with a bill unpaid, the boy's job, the granny's bulbs, a catch holding you, dawn, your health in a save, the black after the bite: "NOC: PASS"; --part=report: the books with everything on them, at any --resolution, measured and shot
#   res://tools/smycka_check.tscn    the core loop's holes played one by one (the checklist's bill, the corn stand, Mirek writing again, a building bulldozed, a guest storming off, deleted letters, the line at the desk, the left button on a door, the torch by day, a night loaded): "SMYCKA: PASS"; --part=hands (the made bed by day, the catalogue's grey line, the stand's Z report, the left button at the fire, E and Space on the far shore), --part=books (every page of every place's books as shots, --lang=cs)
#   res://tools/smrk_check.tscn      a walk into a spruce: held off at its branches' tips, crouched in under it, eased out standing up; what the branches cut off on the map
#   res://tools/smrt_check.tscn      dead and back: a warden's camp saved, killed, LOAD LAST SAVE straight in (run with its own empty APPDATA: it makes a warden)
#   res://tools/provoz_check.tscn    the camp running without you (8. 11.): every building and a full crew, then days on a fast clock with nobody at the keys (--days=N --speed=K, --hands=none for the camp alone, --accept=1 to answer the letters as a player would): an hourly line "PROVOZ d3 14:00 ..." (cash, letters, who is where, the plates as they stand with their "(who)"), a day's sums, the screen and the plan at set hours, CampStat's pages; --part=office (the hand at the reception, three ways you look), --part=books (the staffroom's book, a place's ORDER page, Personal 98, CampStat's first page; with --lang=cs)
#                                    --money: at 11:00 on the last day every book and office program with the real days in them (--days=3 --lang=cs, 1366x768)
#                                    --part=boss: every page of Boss 98 in a minute, on a made-up week (--lang=cs)
# W26 one world (5. 11.; windowed, --audio-driver Dummy, -- --out=DIR --part=...):
#   res://tools/onesun_check.tscn    sweep: the reception by the hour, three views held still; ratio: the sun's square on the counter
#                                    and the back door, with and without the sun (scratchpad patch_stat); out / glass: the reception
#                                    from the camp; rain: 35 s of rain inside; weather; lights (every light near the room); perf (what
#                                    each viewport draws); cabin (--quick: noon only): cabin_1 inside and out;
#                                    recgraze, recwalk: the reception along its walls, roomsgraze (--rooms=pub,cabin_2): the other
#                                    buildings, with their room and without, then python godot/tools/room_diff.py DIR [type_];
#                                    recwin: into its windows by the hour after walking out; rechis: somebody's own last camp;
#                                    recrain: the rain on its glass, a held flash; bizday: the businesses' windows by the hour;
#                                    wedges; unpair (--build=cabin_walk ...: free_lights names the light of the engine's message);
#                                    svcwalks (--rooms=toilet_block,shower_block,power_generator,sewer): in and out of both toilet
#                                    doors, the showers, the generator (and its switch room), down the sewer, frame by frame;
#                                    townrooms (--rooms=jednota,pub,kiosk,motel,wc,chapel): Liblice's places by day and night, from
#                                    the street, inside looking round and out, the motel's corridor and number four, outside after;
#                                    towndoors (--rooms=jednota,pub,kiosk,chapel,wc,motel): into each on foot through its door and
#                                    out again, frame by frame (door_anim's leaves printed: hung, angle); moteldoors: the motel's
#                                    doors inside on foot, reception > corridor > number four > its bathroom and out > corridor >
#                                    reception (--timed: no pictures, "ONESUN click" each click's hold, "ONESUN frames");
#                                    motelwarm: what the motel's inside reads the first time (land_warmup.MOTEL)
#   res://tools/y_check.tscn         nightlit (--lodge=): a lit lodging from 9 to 70 m; duskpath (--from=18.55): the path at eye
#                                    height, then python tools/dusk_flicker.py and dusk_frames.py DIR (every frame at 18:48);
#                                    callrec, feverrec: for --write-movie (--fixed-fps 30), frame marks in the log
```

- On some PCs the headless run segfaults once the title screen is up (1. 11., at HEAD too:
  the dummy renderer): check the scripts with a windowed shot-driver run instead
  (`--audio-driver Dummy`, a `--steps` file that starts a new game; it also segfaults at
  exit there, after "SHOT DRIVER: done"). `--check-only --script` cannot tell (no autoloads).
- **Grep the smoke output for `SCRIPT ERROR` / `Parse Error`.** A tail of the log can hide
  a parse error: the game still prints its normal startup lines after a failed script.
- Harnesses that need autoloads must run as **scenes**, not `--script`.
- Benign at exit: "N resources still in use" / leaked ObjectDB (audio thread race).
- A check that runs the world must give Main the current scene. Move the driver
  beside it as in `radio_game_check.gd` or `shot_driver.gd`. As a child of a
  test scene, the camp can read the driver's missing menu flag every frame.
- When booting a camp from a test, wait for both `_startup_bootstrap_complete` and
  `_menu_mode`, then request the new game once. The menu stays up through loading.
  Repeating the request each frame starts several worlds and connects the office
  signals more than once. See `radio_game_check.gd`.
- Benign headless only: `Parameter "t" is null` (texture_2d_initialize) and `Parameter
  "material" is null` (material_get_instance_shader_parameters), a handful a run, no script
  frames: the dummy renderer's; a windowed run has none.

Scenario `bookingcard` (24. 11.): a letter from each kind of guest and a tempting big party in
CampMail, each card shot on the CRT (`card_*.png`); with `--lang=cs` the Czech, which wraps
more. Quicker, without the camp: `booking_check` with `--shots`.

Scenario `pda` (24. 11.): a message buzzing in with the PDA away (its picture in the corner), the
PDA up and each app (home, messages, plan, tasks, clock, snake), the backlight at night, down,
and with the bag as TAB opens it (the bag on the right). Scenario `pa_pole`: a PA pole built by
the office, seen by day, from afar and at night; `PA` evals say it plays the reception's set, and
a forced night drift (static, a voice, the radio ducked and back).

### The money over a month: economy_sim

`godot/tools/economy_sim.tscn` (24. 11. 2026) plays a sandbox month on the real rules
without 3D and without the nights: EmailManager's bookings, every party accepted, let in
and every room made up at once, GuestManager's payments, the electricity bill paid the day
it comes, and the camp built each morning from what it earned (`--play=careful`: beds and
what the guests need; `--play=lazy`: tents and one toilet). It prints the cash, the guests'
money, the power bill, beds, how full, the mood and the reviews day by day. It is the
balance's measure, not a check (asserts nothing, not in `tools/checks.py`), and slow: a
month is 10-20 minutes, so run it in the background.

```bash
godot --headless --path godot --audio-driver Dummy res://tools/economy_sim.tscn -- --play=careful --days=31
```

What it cannot see: the nights (a hurt warden, enemies that keep guests in), the Atlas
stars pulling the bookings (no main scene), the businesses, a player slower than the
diligent warden. Numbers of 24. 11. are in the diary (`context/summercamp.md`).

### Seeing the game: the screenshot driver

```bash
godot --path godot --resolution 1280x720 res://tools/shot_driver.tscn -- --scenario=<name> --out=<dir>
```

A windowed run (the driver, and every check built on it) keeps out of the way of whoever sits
at the PC (the user, 12. 11.: "every test opens a window and I have to alt-tab to get my mouse
back"): its window cannot take focus and starts minimised, then sits in the screen's bottom
right corner (`shot_driver._stay_out_of_the_way`; `--keep-focus` after `--` turns that off for
a run you watch). Screenshots need a window: headless draws nothing. Frame times measured in the
corner came out longer (`dvere_check` 12. 11.: medians about twice those of a run in front):
measure smoothness with `--keep-focus`.

**Every windowed run goes on a desktop of its own** (the user 22. 11.: "it drives me mad how you
keep jerking my mouse while I am working"): a test window that captures the mouse for the look clips
and centres the real cursor even unfocused and minimised. `python tools/hidden_desktop.py --log LOG --
<godot> <args>` runs one there and waits (a second Windows desktop: its own pointer and keys, never
shown, it still renders, the shots come out the same); the two-machine runners (`godot/tools/*_coop.py`,
`coop_check.py`, `coop4_check.py`) start their copies there (`HIDDEN.popen`). Headless runs need none.

Scenarios: `boot menu views hud quest pause gameover crt crtmap weather upkeep blood night backroom shed boat
saveload guests pipes senses uncanny look gate prep prepcabin mess blockclean day night2 night3 breaker probe`.
A night's shots need `["torch", true]` (the torch's own switch, F): since 14. 11. nothing turns it on by itself, and without it the enemies' shots are black.
Useful steps for the new loops: `topdown` (a camera above the camp, no fog), `open_room`,
`aim_task` (turns the head to a room task and puts the cursor on it), `clean_room` (does every task in the interior's current room), `lmb`, `until` (wait for an Expression on Main), `gm` (call a
GuestManager method: `eval` cannot reach autoloads), `prep_all`. Steps include `build`, `book`, `hours`, `player`, `money`, `press`,
`condition`, `break`, `look_at_enemy`, `crt_screen` (saves the terminal's own frame),
`eval` (Expression against Main; autoload names are not reachable from it).
Check visual changes at 1280x720 **and** 1920x1080. For the second add `--full-hd` after `--`: a small or
hidden desktop cuts `--resolution 1920x1080` to 720p without a word (22. 12.: 274 pictures, all of them
1280x720). The log says `SHOT DRIVER canvas ... window ...`; look at a picture's size too.

**Tuning a look: one boot, many tries** (22. 12.): `-- --steps=FIRST.json --follow=NEXT.json` keeps
the game up after the first steps and runs NEXT.json each time it is written (`[]` ends it, so do
15 minutes without a new one). `["gd", FILE]` calls `run(main, driver)` of a script outside the
project: another palette, other numbers in a light profile, before any of it goes into the game.

Films of the businesses' work (the camera to a station, frying, a beer, the till, PROTOTYP 540):
`godot --path godot --write-movie <out>/<movie>.avi --fixed-fps 30 res://tools/movie_driver.tscn -- --movie=till|fry|tap|proto --out=<out> --size=1280x720`,
then `python tools/movie_cut.py <out>/<movie>.avi` keeps only the work (its `mark` steps) as `<movie>_cut.avi` and
a small animated `<movie>.webp`. The business shot drivers (`jednota_shots`, `proto_shots`) take `--size=WxH` too.

## Traps

- **Bash heredocs with long inline Python sometimes fail**; write the script to a file.

- **The shot driver's mouse steers interior looks**: warp it to the centre
  (`get_viewport().warp_mouse(...)`) before shots of a look-around view. A station's view
  (station3d `_look`) turns the head toward a pointer left at the edge: the bowling's station
  shots looked at the wall until `bowling_shots` warped it first (24. 11.).

- **The hidden desktop's 1280x720 window has a 1264x681 client area**: the HUD's scale is 2
  there, not 3 (a real 720p window is the same; fullscreen is 3). The PDA keeps 3 at least.

- **Testing co-op on one PC**: a copy of the game takes ~50 s to boot beside another, and
  the joining one stops answering for tens of seconds while it builds the camp (ENet is
  told to wait a minute, `Coop._patient`). The console binary starts the game as a child:
  end the tree (`taskkill /T`), or a stray copy keeps the port.

- **The shot driver's eval is a Godot Expression**: no assignment (use `.set('prop', v)`)
  and no autoloads (`CoreRoot` is not visible); a subclass of `tools/shot_driver.gd` that
  sets `_steps` in `_ready()` after `super._ready()` runs ad-hoc scenarios.
  Nor type constants: `Vector3.UP`, `Vector3.ZERO` are a parse error (a warning in the log,
  the step does nothing): write `Vector3(0, 1, 0)`. One step a frame: fields an enemy's tick
  checks together (`_neck_from`, `_neck_until`) are set in an order its tick survives.

- **Measure frames** with `res://tools/frame_cost.tscn -- --out=DIR --full --sample-only --seconds=8`
  using the hidden desktop above. Default seed 98, clear sky, ten guests and two enemies at
  night. Add `--day` for ten guests by day. Check-in happens after advancing the clock, since
  skipping a day without services used to drive everyone away. The test rejects an empty or
  wrong-phase sample. Enemy motion can still vary. Compare alternating old and new builds on
  the same machine and record competing work. After warmup, real intervals without VSync or
  a cap go to `frames.txt`. Drawing costs, counts and resolution are measured separately,
  for two seconds when stationary. With `--sweep` the warden turns once in each pass at
  the same speed. Look for `COST draw sweep 4/4`. Older logs measured the drawing at the
  starting view only. Do not compare those counts to a rotating view.
  Include views enabled during the turn, such as LakeMirror. COST coverage shows
  their active frame counts. The total averages their cost over the entire sample.
  For movement instead, add `--walk` to `--full`. The two passes each take eight seconds
  regardless of `--seconds`. They use the actual lateral movement actions in front of the tents
  and check distance and return to the start. Keep a separate run for `--sweep`.
  Add `--menu-wait=7 --verify-rooms` to linger on the title, check that closed rooms have
  stopped drawing and all 54 finished views have released their shadow atlases. It saves
  one window face per lodging tier. The normal texture candidate count is zero.
  Compare with a run without the wait.
  Use `--quick` instead of `--sample-only` for script cost too. Omit both to time individual
  systems by switching each off and on four times.
- **Headless checks** in `tools/checks.py` include `retro_check` for updates, material retirement
  and a fresh scene after cleanup, and `cover_check` for an edit, its reversal, an unaffected
  neighbouring patch and a silent terrain change. `texture_check` checks that all the named
  textures resolve without an image scan and are reused by the next room.

- **Python in the Bash tool**: the tool turns a doubled backslash into a single one before
  bash sees it, so an escaped backslash at the end of a line in a heredoc reaches Python as
  a line continuation (the replacement silently changes nothing); write such scripts with
  the Write tool to a .py file instead.

- **Frame times on the dev PC**: it has 16 GB and Unity, Grok Bot and other sessions' Godots
  run beside you. Look at the free RAM and the other processes first: at 3 GB free one run
  had an 81 s frame (paging). A frame-time failure only counts when it repeats on a quiet PC.

## Field calls and Liblice

Run `res://tools/field_check.tscn` on the hidden desktop with an isolated APPDATA,
a rendering device and `-- --out=DIR --lang=cs`. Check the log for `FIELD` errors
and timeouts as well as `SHOT DRIVER: done`. Use separate output folders.

- The default route opens a card, checks the pin and route, changes a live location,
  resolves it, drops a manual pin, resets the session and opens a busy camp plan.
  Check the whole route on the LCD, cycle to the next call, zoom out, reframe, then
  return to the correct page of the board by its key. Try approaches to a blocked door from all four sides.
  Look for FIELD pan 4/4 (four consecutive frames without rebuilding the paper),
  immediate reversal at the boundary, and a fast press and release with no motion event.
  Two simultaneous parties and a lamp should produce three messages and three
  unread in all. A job the staff has in hand is silent, left to the warden it buzzes once. The selected party must survive a countdown change, return to its
  message's page after sixteen new ones and lose the pin when only that party checks in.
- Add `--town` for the 380. At the morning stop the local map has six targets and
  the public bus leaves at 10:22. Pick the motel label, check the pavement route,
  switch to the line and check the stop. The rest covers receipt correction
  and payment with one fast coin click followed by automatic counting. The pocket
  shot has one slot for three items. Restore the bag before returning the middle
  item, then check both delivered items and the exact debit. The pump test switches
  nozzles, uses the trigger and checks the wallet through the real job handler for
  five orders. These cover litres, tank cutoff, wrong grade, overfill and money.
  The motel TV test deliberately leaves stale door
  hover in place before clicking the set. Confirm the bathroom, light and corridor
  shots. The light and tap shortcuts must leave the eye at the basin.
  `motel_visit_check` measures the actual turn to bed and back after looking
  around, then interrupts the bathroom door on the way in.
  Both presses on key 4 must use the same rectangle. FIELD CAMERA takes the real
  room's waypoints and steps 30 walks at each of 30, 60 and 120 Hz. Yaw and pitch
  are peak angular velocities in degrees per second, independent of render FPS.
- `pump_check` removes an earlier car mid-fill and checks that the original
  driver resumes at 3.20 litres, pays once and pulls out. The final customer
  finishes at closing with little money in the wallet. In a rendered run pass
  `-- --lang=cs --out=<dir>` to see the meter and receipt and exercise the timeout.
- Run `res://tools/y_check.tscn` with `--y=wc` to see the left toilet and low stock
  in `wc_notices`. This scene inherits `onesun_check.gd`. Its hover probe reads the
  `HandCursor` attached to this warden's screen. `_shown` belongs to that instance.
- `village_sound_check` keeps one voice per audible loop when a level changes.
  With `-- --listen` it also samples the game's effects bus under the Dummy
  driver and checks for silence back at the camp and after leaving a room.
- `motel_visit_check` checks the lifetime of the hall, lobby, all four bookable
  rooms, a second visit to number four and quitting with a room open. The walker's
  callback, the room quirks and its radio can keep their parent view alive.
  Do not retain them after `close()` or while quitting in the middle of a visit.
  It also checks clearance to the street and both ends. With `--out=DIR`, compare
  the wall at three angles in rooms 4 and 12 and at reception in the same world.
- `town_pairs_check` puts four wardens at a bus door and a motel junction. It
  checks room positions and walking directions at the origin and in two translated,
  rotated rooms, including a return before the outgoing warden reaches the door.
- For two rendered instances use `godot/tools/motel_coop.py`. It checks the street,
  timetable, sight of the other player in all three shops, separation at the desk,
  corridor and room, light with both wardens drawing the curtain in turn,
  and a sleeper with no upright double. The headless camera check
  uses the same 16:9 view as the windows. Inspect the shop shots for clear tills.
  The player’s PDA and waypoint stay local. Purchases, keys and doors use the
  existing shared simulation.

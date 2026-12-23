# Sound

Buses, 3D sound, the mixer and the sounds' own rules.

*Moved out of AGENTS.md on 23. 11. 2026 (one file an area: add what you learn here, not to AGENTS.md).*

## Traps

- For the village, hamlet and motel, use `scripts/audio/loop_player.gd` on
  a dedicated ambience player. Calling `play()` on each frame, door update
  or packet restarts the sample. Local loop copies lose `resource_path`,
  so keep their source on the copy. Run `village_sound_check` with
  `-- --listen` in real time to check the SFX mix, including silence on return.
- When a camp changes, the old lamps and other sources leave the tree before
  Godot frees them. In `world_sounds.gd` use `_in_camp` on cached sources before
  looking up their position or starting a sound. `radio_game_check` polls a lit
  lamp between removal and deletion, when the old instance is still valid.

- **Music and effects are two channels** (`scripts/audio/mixer.gd`, buses "Music" and "Sfx" into
  Master; UNDO.games' bar sets them apart). A bus the game makes is sent on by its name: the
  songs' buses are listed in `MIXER.MUSIC_BUSES`, every other bus is effects; a player left on
  Master is effects. Music on a player of its own: `bus = MIXER.MUSIC`.

- **A SubViewport hears no 3D sound unless `audio_listener_enable_3d` is on** (Godot's
  default is off). The camp's (main.tscn) had it off until 21. 10.: every
  AudioStreamPlayer3D in the camp (the enemies, world_sounds, the radio outside, the
  co-op voices) was silent and nobody could tell from the code. A new viewport with 3D
  sounds turns it on (the office room's only while it is open, else its sounds play
  outdoors); a sound heard through a building's walls goes on `world_sounds.wall_bus(...)`
  (a low-pass bus; the 3D player's own filter only works with distance).

- **A node outside the camp's SubViewport has no camera of the camp** (25. 11.): an autoload's
  child (the co-op voice under `Coop`) asking `get_viewport().get_camera_3d()` gets the
  window's viewport and null; the megaphone out of the PA horns was silent from the day it was
  made for that. Ask the camp (`main._world_3d.get_viewport()`) or the player's position
  (`pa_horns._ear`).

- **Work by hand has one voice for each pair of hands** (22. 12. 2026; playtest 25. 10.: "do not
  spam sounds over each other"): a stroke's sound is short (0.3-0.6 s, three or so takes of it,
  never the same twice in a row) and takes over from the last one on the same player:
  `interior_tasks._stroke_sound` in a room, `camp/outdoor_work.gd` out in the camp, where the
  other wardens' strokes come from where they stand. The takes are levelled by their loudest
  50 ms, not by their average: a stroke among silence came out twice as loud as the rest.
  Prompts `tools/audiogen/prompts_rooms.tsv`, `prompts_outdoor.tsv`.

- **Footsteps are a deep dull thud and nothing else** (Richard 22. 12.: „jenom hluboký dun dun
  většinou, ať to neruší“; the sharp ones sounded „jak kosti nebo šípy“). One module for everybody's:
  `scripts/audio/step_sounds.gd` (`take(surface)`, `land()`, `surface_at(...)`), your own on the
  bob, the other wardens' a stride apart in 3D, the ones behind you at night. The takes are made
  by `tools/audiogen/steps_deep.py RAW_DIR` from the raw recordings (rows `prompts_steps.tsv`):
  between about 95 and 700 Hz, the start softened, a little drive so a laptop plays them too,
  levelled by ear (-36 to -30 dB(A)). Nothing over 1 kHz. The walk across a room
  (`rooms/steps_wood.mp3`) goes through the same script. The enemies' steps are theirs: they
  warn, so they stay sharp.
- **Footstep pitch modulation must stay subtle** (whoosh artifact otherwise).
- **The mix is measured where it plays**: `python godot/tools/mix_listen.py [--only camp,night]`
  boots the game headless, stands and walks in the camp by day, at dusk, at night, in rain, sits
  in the pub, the bistro, the Jednota, the office, the bus, and says how loud each bus is by ear
  and what sounded loudest. Run it after any change of levels.
  Where the places stand by ear (Master, dB(A), 23. 12.): the camp by day -35, the bus -36 with
  the talk 6-10 over its engine, the pub -29, the bistro -38, the office with its radio -33, a
  storm -32, the night -50 with single calls out of it. A hard limiter on Master (`mixer.gd`)
  holds the scares under full scale; it is not there to make things louder.

- **Music, the effects and the voices have their own volumes** (the settings' Audio tab,
  24. 11.): `GameSettings.set_channel_volume("music" | "sfx" | "voices")`, kept in
  settings.cfg; music and the effects go onto the mixer's channels (as UNDO.games' bar does
  on the web), the voices onto the "Voices" bus every voice bus sends to (the mixer leaves it
  on Master: `mixer.OWN_BUSES`, it is not one of the effects).

- **The voice in co-op: V is your own voice, a click while it is held the walkie** (Richard
  24. 11.: „když držim V, kliknutím přepínám jestli mluvim lokálně nebo do vysílačky, když jí
  mám v inventáři“; `scripts/coop/voice.gd`): "local" comes out of an AudioStreamPlayer3D on
  the "VoiceLocal" bus at the talker's figure (the room's figure, else the camp's; neither
  seen: silent), full within 3 m, gone at 32 m; the walkie ("radio") needs a walkie in the
  bag at both ends (one goes into every bag as a game for two starts) and sounds out of yours,
  crushed, the squelch with it; the choice stays for the next go; the click is the voice's
  and does nothing else. Test `python godot/tools/voice_coop.py` (the packets only: the
  hidden desktop has no microphone).

- **A 3D sound at the player's ear**: 0.3 m off with `unit_size` 3 it gets +20 dB and every
  one hits `max_db` (+3) alike; set its `unit_size` to the distance it is at
  (`_near_you` in the Silent Man and the Girl) and the gain written is what plays.

- **A business station's sounds reach the others in the room** (17. 12.): `station3d.sfx()` while
  you work a station is sent and played from the station on the others' machines (`coop_hear`),
  a running loop by `_room_loop()`; both `unit_size` 2, so at two metres as loud as the worker's
  own (docs/coop.md, the stations).

- **What you hear fifty times a day is nearly silent** (Richard 23. 12. of the PDA). The PDA: one
  muffled hum in the coat (`sfx/pda/buzz.mp3`, 330 Hz low-pass, -8 dB, at most every 20 s), the
  stylus -12, the calendar's beep -14, nothing on taking it out. The bag: a short brush of cloth
  (-4 opening, -13 closing). Prompts `tools/audiogen/prompts_pda.tsv`.

- **Paper sounds:** `rooms/task_litter.mp3` is a bag of empty bottles, for clearing a room. A sheet is `desk/paper_pick`, `desk/paper_slide`, a key `desk/keys`, `desk/key_hang`.

## Rozhodnutí 24. 11. 2026: amplióny s rádiem

Richard, 24. 11. 2026: „Napadlo mě že by ampliony mohly kromě hlášení taky vysílat to co běží na
recepci v rádiu? nějak do backgroundu, s hustym efektem starýho rozhlasu. přidávalo by to happiness
(bacha na balanc a mechaniky hry co již existují!) a taky by to mohlo dělat dobrou neplechu během noci“

Kolo 1:
- *Amplióny na sloupech: kromě hlášení megafonem potichu hrají rádio z recepce. Jak s tím má hra
  pracovat?* „Rádio recepce + noční klid“: co hraje rádio v recepci, jde i do ampliónů; hosté v dosahu
  mají pomalu víc zábavy; po 22:00 hraní ruší spáče (hůř se vyspí a hodnotí), tak ho večer ztišíš nebo
  vypneš; v noci amplióny občas samy přeladí na cizí stanici, šum nebo hlasy, jako rádio v recepci při
  děsu.

Kolo 2:
- *Kde stojí sloupy s amplióny?* „Stavíš je v Builderu“: „Rozhlasový sloup“ v Builderu za peníze a
  proud, dosah asi 35 m; kde stojí, tam hraje rádio a lépe je slyšet megafon; rozmístění je tvoje
  rozhodnutí (hudba u ohniště ano, u stanů spáčů opatrně).

Kolo 3:
- *Amplióny v noci: jak silná má být „neplecha“?* „Jen atmosféra“: v noci jen strašidelné zvuky
  z ampliónů, na hosty nemají vliv.

Hotovo 24. 11.: stavba „Rozhlas“ (`pa_pole`, `data/buildings/pa_pole.tres`: 280 Kč×10, proud 2) je
v Builderu mezi zábavou; při stavění ukazuje zelený kruh dosahu 35 m (`builder/map3d.gd`). Ve světě
je to obrázek sloupu od Groka (`assets/textury/world/pa_pole.png`, 7,5 m, `building_models._pa_pole`,
skupina `pa_poles`). `scripts/audio/pa_horns.gd` (main ho tiká) pouští do tří nejbližších sloupů
přesně to, co hraje rádio v recepci (`building_interior.pa_feed`: stejná skladba na stejném místě,
noční nálady sady), na sběrnici „PA“ (úzké pásmo, overdrive, odraz od lesa, dál do RadioMusic,
takže to řídí hlasitost hudby). V noci 23:00–4:00 dvakrát až čtyřikrát amplióny samy přeladí
(šum a pak hlas, kolébavka, hrací strojek…, 7–13 s); kdy, losuje datum noci, takže v co-opu
na obou počítačích stejně. Hosté: pravidla v `core/systems/pa_rules.gd`; vzhůru v dosahu sloupu,
když rádio hraje, mají +0,08 zábavy za minutu, ale jen do 60 (oheň dá 45 za návštěvu a může
do 100); od 22 do 6 hodin hrající sloup u ubytování lehce spícího hosta (důchodce, Ticháč,
rodina, slečna) ruší jako 0,7 hlučné party, ráno si postěžuje. Vypnuté rádio v recepci = ticho
i spánek. Megafon: hosté u každého sloupu se otočí (`voice._alert_guests`) a druhý hráč slyší
hlas i z ampliónů: od 25. 11. ze tří nejbližších, jako rádio (`voice._make_rx` „pa_players“,
`pa_horns.nearest_horns`; dřív jen z jednoho). Test `tools/pa_check.tscn`, snímky
`shot_driver --scenario=pa_pole` (den, dálka, noc, vynucené přeladění).

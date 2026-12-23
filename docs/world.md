# The camp world, the land and the villages

Guests, weather, trees, the map, Lesna and Liblice, the lake.

*Moved out of AGENTS.md on 23. 11. 2026 (one file an area: add what you learn here, not to AGENTS.md).*

## Traps

- **A world made again: the old one gives up its names first** (23. 12.). `queue_free` leaves
  the old nodes in the tree to the end of the frame, so the new "CornField" beside them came
  out as "@Node3D@…" and every `find_child("CornField")` came back empty: after loading a camp
  or joining one nobody was ever lost in the corn. `world_generator._let_go(root)` renames
  the old children before freeing them; use it wherever a root is filled again.
- **"%s is at reception." when they are at the counter** (Richard 24. 11.: „posuň to až když
  budou fakt na recepci“): `EventBus.guest_at_desk(id)` from `guest_agents` as the party's
  figure goes in through the reception's door (the first two of the queue; the rest wait at
  the door and go in as it moves), main's pager line then; `guest_at_gate` (the barrier) is
  the gate's, Builder 98's ticker's and the arrivals'. Scenario `at_desk_notice`.

- **Sky and weather** share a fresh sample of the clock light at 20 Hz. The six reference
  profiles in `weather_visuals` stay unchanged. Weather fades over 70 s, lightning can update
  between samples, and local fog is added once after the blend. The sun and the lamps stay
  warm against cooler shade. The dawn lifts the ground before the disc clears the horizon.
- **The horizon belt** has eight sectors with their own bounds so trees behind the camera
  can drop out of the picture. Keep the RNG sequence and register each sector with
  `FAR_TREES` for collisions. In `geo_world`, the nearest load or unload threshold determines
  when to rescan. A teleport, a new index or clearing land must invalidate the old queue.
- **Spider webs** join posts up to 4.2 m apart. Keep the cells at least that wide
  and pairs in original order for ties. The silk fades to zero by 11.6 m from the eye.
  Its draw bound includes every moving point, even when the frame tears loose. The
  spider, tear sounds and touch simulation keep their own ranges.
- **Grass and navigation** read the current instance’s GridModel. Ground cover compares the
  open grass cells per 8×8 patch after an edit and every two seconds for silent loads.
  Guest paths rebuild the navigation grid when a new plan needs it. Parties already walking
  keep their own sampled paths.

- **Guests asleep are `sleep`, not `active`**: anything that asks "who is in the camp" at
  night must take both (the director saw an empty camp every night because of it).

- **Machinery moves in steps, twelve a second; rooms move smoothly** (playtest 18. 10.:
  the stepped room cameras were "choppy"). The fire, the torch hand, the gate go through
  `Step12` (the step bob is smooth since 21. 10.: the camera never steps) (scripts/ui/step12.gd); camera moves in rooms, the door
  transition, the A/D push and the walk through a doorway run at the full frame rate.
  Anything that starts in the frame a room is built (or a still is read back from the
  GPU) must wait for a steady frame (`CAM_MOVE.hold`), or its first part goes in one
  jump. A new kind of room must call `interior_manager._door_transition(true)` before it
 opens and, when it has closed, `_step_out_of(its structure)` (no dissolve on the way
 out, playtest 18. 10.); a close that goes straight on into something else (the repair
 under a service room) sets `_no_step_out` around it. Since 4. 11. a room you walk into
 gives door_through its `door_spec` (scripts/ui/door_through.gd) and walks out through
 `interior_manager.leave_on_foot(self, structure, close)`; `_step_out_of(was, _through_eye())`.

- **Seated guest sprites** (`*_sit`, `*_drink`, `*_eat`): the node goes on the floor just in
  front of the seat, the seat line is 0.45 m up the sprite; for a bar stool put the node at
  stool top - 0.45, in front of the stool, or its seat cuts the legs.

- Guest directions use the same seat and target as the warden. The seat key
  is guest id × 10 + member. Spectators without a seat look at the attraction's
  world position. In the queue at the corn stand guests look at its counter.
  Only mirror the single view of a kick or a bat. The atlas already mirrors
  each directional frame including its foot offset. Run `seats_check` after
  editing the seats, the court, or the guest's angle to the camera.

- **The warden in an attraction** (`scripts/attractions/warden_play.gd`): the attraction
  places a stand-in through its own `pose_member(0, key, ...)` with a warden key (-11 the
  host's warden, -12 the other's: keys below 0 are never guests, nor counted in
  `guests_here`); each attraction answers `warden_offer/join/leave/slot/force/focus/press`
  (+ `warden_pose/hint/exit/done/hold/extra` where it has them). The other machine's
  warden is put in with `warden_force` (their place there) and drawn from
  `mate_place()` (remote_player.gd, state "att"). The ball games are the host's in
  co-op: `_launch` sends each flight (`Coop.send_play` "shot"), the other machine only
  follows (`coop_take_shot`) and sends its swings ("press").

- **Things outside the camp are clicked through InteriorManager**: give the body a
  `building_type` starting `trip_` or `town_` and `town_trip.gd` answers `hint_for` and
  `interact` (the hint can depend on the thing's state: `get_hint_for_structure`). Things
  you click but walk through go on collision layer 12 only (`1 << 11`, mask 0): the
  interaction ray hits every layer, the player's body only layer 1.

- **The villages are in the same world, at their real places** (`scripts/geo/`, built on
  the first trip or when you walk out; Liblice's stop 2.9 km north-east by road, Pristoupim
  2 km east): the sun, sky, fog and weather are the camp's. `town_trip.away()` (more than
  420 m from the camp) makes main keep the night off (`_away_in_town`: no enemy actions,
  director place "away"). The bus ride is in that world too: the ride's SubViewport shares
  the main World3D (`own_world_3d = false`) and the main viewport is set to
  `UPDATE_DISABLED` while it is open; its cabin is on render layer 2 with its own fill
  light; the sun lights only layer 1.

- **Trees on the map**: spruce, birch and linden (`world_generator._tree_mesh`: `linden_trunk`, `linden_crown`, `linden_cards`, `LINDEN_BLOBS`); the broadleaves, alleys, single trees and fruit trees are lindens at their scales (`geo_world._trees`); birch and linden get leaf cards round their lumps within 420 m (`_multimesh`), or they read as balls.

- **Line 380** checks the start and end of all today's and yesterday's runs once
  in `bus_line.on_road`. It still samples the exact position of each active bus on
  every call. Rebuild the intervals with the plans when the day or the road changes,
  or when a request, a hold or the host's updates change the timetable.
  `tools/bus_line_check.gd` compares the list against individual runs at the edges.

- **The two overnight works buses** sample their sections of road 12 once per bus
  in `town_trip._run_works`. The road is fixed. Keep position and speed on the clock,
  including the camp run across midnight. `tools/bus_line_check.gd` covers both ends.

- **Rebuilding the map data**: `python -I tools/geo/design_world.py` (no map data, the
  user's points only). Check `route_len` and the stops' `s` it prints after a change, and
  the times in `bus_timetable.gd` (7 minutes camp to Liblice, four runs a day; the clock
  slows during the ride to fit, the bus's speeds are `town_trip.RIDE_SPEED`). A wood or an
  orchard must stay off the roads (its trees are not kept off them in the game): the script
  says which one is too near.

- **Trees are cone or blob plus cards**: `world_generator._tree_mesh` `spruce_cards`, `birch_cards`, `linden_cards` go with their crowns everywhere a tree is drawn (the crowns are only a dark core now: a crown without its cards is a dark lump). A new planting takes all three parts. Cards carry their own normals (out from the crown; `own_normal` in `tree_wind.gdshader`, the engine turns a back face's round) and their pictures have mipmaps (`filter_nearest_mipmap`: nearest, from a smaller picture far off, no glitter; only pictures imported with mipmaps change, set it in the `.import`).

- **A chunk of the land has 4 ms**: nothing per tree in GDScript as it is made. `ambient/far_trees.gd` keeps the lists as they came and picks out what is round the player as they walk (per tree, tens of ms a chunk took the game to 9 fps).

- **The village is made as the game opens**, a share of each frame (`town_lesna.begin`, `await breath()` between pieces, `town_trip._tick_town`; `RetroMaterials.patient`: its nodes 40 a frame). `_town` is set only when it is whole; what must have it now calls `_ensure_town()`. Past 1.3 km it is hidden and its process off (`set_near`): what it does per frame stops with that, and a teleport into it goes through `_ensure_town()`. Anything added to its build that takes over 10 ms wants a `breath()`.

- **A shop's room behind the glass exists twice** (`town_lesna._shell`, open and shut): the hour only shows the other, named as the view looks for it (`SalesRoom`, `Taproom`, `Shop`). What lives in one of them is made once: reset it when it comes back (`pub_street.set_hour`).

- **A building's footprint turns with it** (playtest 25. 10.: "the caravan turns only 180
  degrees"): an oblong one (2x1, 3x5) stands across on an odd quarter turn. The tiles it
  takes, its middle and its `grid_footprint` meta are `GridModel.turned(def.footprint, rot)`;
  its model is built along its own footprint and the structure turned. A placed one's
  footprint is the cell's `fp` (`grid.footprint_of(origin, def.footprint)`) or the meta,
  never `def.footprint` alone; `building_manager.place_building_at(origin, type, rot)`.

- **A jump of the clock skips the hours' mail**: `EmailManager._on_time_tick` rolls each hour
  it saw and catches up three at most; `debug_jump_to` and `set_time_hours` skip the rest (no
  bookings, no spam in those hours). Developer mode's +1 hour and Night / morning (`scripts/dev/dev_actions.gd` step_hours)
  step the clock an hour at a time, so a day passed that way books like a day played
  (playtest 14. 11.: N from day 5 to day 9 brought no booking and read as broken co-op).

- **`building_manager._apply_corrosion_recursive` writes `albedo_color` on every StandardMaterial3D under a building.** A material with no meta `base_albedo_color` now notes its own first; before it went solid white, alpha and all: the reception's clear glass was a white pane from the first wear on.

- **The stove's orange in the office stays orange** (the user 7. 11.: "I liked it"; it was the sun's sprite he meant). **An eye in a room sees 600 m, the camp's 1000:** the sun and the moon hang 0.8 of the far plane off the eye; with the camp's view off (`one_world_room.camp_view`) they hang `ROOM_SKY_DISTANCE` off, else the disc went out as you looked at it and came back cut at the edge of the picture. A new camera that sees the sky needs its far past them.

- **`camp_lake.in_water` is false on a jetty:** `body_world._on_foot` splashes and plays an oar's stroke on whatever it calls water.

- **The evening's colours** (22. 12., DESIGN.md §10 Decisions 22. 12.): gold, red, violet, blue,
  each hour one strong pair of colours, the sun's against the shade's (`_late_day_profile`,
  `_evening_profile`, `_dusk_profile`, `_night_profile`). What makes it: a sun three times as
  strong as the shade, low (`SUN_LIGHT_MIN_HEIGHT`: its light never comes in flatter than that,
  so the last hour lies over the ground in long bars instead of lighting only the walls), the
  haze burning toward it (`fog_sun_scatter`), the clouds by the sky's clock
  (`cloud_layers.EVENING`). The gold comes with the golden sky, at `GOLDEN_FULL_HOUR`: earlier the
  woods stand brown under a blue sky. A mist bank stands on the picture's thin last rows
  (`ground_life.MIST_ROWS`), sunk deeper the ground cuts it in a hard line.
- **A shut sky is slate, at any hour** (22. 12.): the evening's orange darkened by rain is brown.
  The clouds go to `cloud_layers.SLATE` with the weather's dark and on October's grey days, the
  low sun hardly gets through (`weather_visuals.LOW_SUN_SHUT`), a grey day's haze has no gold
  (`LID_HAZE`). Look at an evening in the rain, in snow and on a grey day after any change of the
  evening's profiles.
- **Snow takes the shade's and the haze's colour whole**: while it snows both go grey in the
  evening (`shade_grey`, `SNOW_SHADE_GREY`), or the white woods stand pink in the rose haze.
- **The camp's lamps catch one after another** (22. 12.), out from the reception, when dusk comes
  by the clock or the power is back (`building_manager.set_lamps_active(on, in_turn)`,
  `_line_up_lamps`): by their place, no dice, so all the wardens see the same. A load or a jump
  finds them lit. Until its turn a lamp is dark for the rules too (`dark_until`), and
  `lamp_struck` gives its tube the sound (`world_sounds.gd`).
- **In a bank of fog** the view goes through `materials/mist_veil.gdshader`, drawn in the world's
  small viewport (its pixels are the game's, the palette goes over it).
- **The panoramas are turned half round in the sky shader**: their west is at u 0.25, Godot's
  `SKY_COORDS` has the east there. Until 22. 12. the sunset glowed in the east.
- **First and last light** follow the same sky clock as the low mist. The east (+X)
  is warm at dawn, the west (−X) at sunset. Only the clear dawn, sunset and blood
  panoramas take the extra colour. At night the torch still matters. The low
  banks drift with the wind, stay behind when you walk on and sleep when dry.
  The veil at eye height remains for fog and the anomaly. Check both directions
  from the same ground with `tools/env_shots.tscn -- --part=shore`.

## Wind through the camp

The grass, the tree crowns and the washing in the village share one wind
clock (`ambient/wind_clock.gd`). Each frame adds just that frame's travel.
The front moves across the land on the prevailing bearing while the actual
lean follows a gust. Shader rates must be multiples of 0.1 so both phases
wrap without a jump. Grass and washing hold a pose for 1/12 s. Check the
seam and the strength change with `weather_check.gd`.

## Finding the way from line 380

`scripts/town/fingerpost.gd` places enamel directions at the junction, Přistoupim
and both approaches to Liblice. The boards use the route tangent in `geo_data.gd`.
Their small lettering viewports render once. `town_trip.landmarks()` supplies the
PDA with the door locations, including a fallback before the village is loaded.

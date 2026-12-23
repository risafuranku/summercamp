# Art, fonts and sound pipelines

Grok, the figures, fonts and audio generation.

*Moved out of AGENTS.md on 23. 11. 2026 (one file an area: add what you learn here, not to AGENTS.md).*

## Pipelines


- **People from eight sides** (DESIGN.md §10b): `tools/artgen/figure_prompts.py` writes
  `prompts_figures.tsv` (who everyone is, piece by piece: FIGURES; the idles; the poses
  from five sides; the family's new people BASES), `tools/artgen/figures.py batch <fig> turn
  walk1..5 run1..5 idle1 pose_<p>` runs Grok sheet after sheet (a variant more when one
  does not cut into the right number of figures), `figures.py all <fig>` stages, checks,
  draws the contact sheet (`out/fig_<fig>/_contact.png`, `_walk.gif`, `_run.gif`) and packs
  the atlas. What was learnt on the pilot (Pepa): one picture per view (a row of four
  frames), never one per frame; the reference is the front sprite x4 on magenta beside the
  picked turnaround (`figures.py ref`); ask for "a walk cycle" and Grok draws one stride
  four times: name each frame by its shape (STRIDE, PASSING standing on one leg with the
  other knee lifted, "this frame is narrower than frame 1", "each frame a clearly
  DIFFERENT pose"); the five views as "turned toward the right edge of the image" (2, 3,
  4) so 6-8 are mirrors; the frames are snapped to the colours of the person's own front
  sprite (nothing can drift) and scaled per sheet (the turnaround by its front figure, a
  walk by its tallest frame x0.985, a run x0.95); the magenta rim is taken off at Grok's
  size before shrinking (it came out as red flecks on the nose). Picks by eye go in
  `tools/artgen/figure_picks.json` (`mirror`, `order`, `k` per sheet). Never run two
  queues with the same ids, and never kill a `gen.sh` without its agent: a second agent
  at once swaps outputs, and a waiting copy of an id deletes the finished picture.
- **A walk out of the standing pictures** (22. 12. 2026): the fourteen who had only `stand` and
  `work` (the hands of the businesses and the staffroom) slid about with their feet together.
  `tools/artgen/walk_cut.py` puts four frames a view together from their own legs and arms
  (nothing drawn), and a stroke with the broom from the side (`sweep`) for the seven of the
  staffroom; it writes into the sets again and again the same (`walk_cut` in the json is the
  atlas's height without it), `--sheet out.png <names>` only shows it. A new set or person:
  the row in `PEOPLE` (where the legs start, `skirt`), then `--import`: with the old texture
  the regions point into nothing and the people come out torn. An animation drawn only from
  the side is turned the nearer way by `doom_figure._side_only`.
- **The sleeves of the work hands** (22. 12. 2026): `tools/artgen/hand_arms.py` cuts
  `assets/textury/hands_lo/arm3_*.png` out of the broom hand's own sleeve (its pixels only,
  nothing drawn), one under each tool's hand, 110 rows long, so the hand can reach across the
  room and the arm still comes from the screen's edge. After a new `hand3_*.png` run it again.
  The hands at the stations (`st_*.png`) get theirs as `armst_*.png` by the same run, each at
  its own arm's slope; `CUT` in it takes off what a picture has drawn on it and the station
  makes itself (the butter under the brush), and `FAUCET` / `off_faucet()` the tap painted
  behind the hand on the lever (`st_tap*`).
- **The water in the corn stand's pot** is a cut of the pot's own picture
  (`tools/artgen/pot_water.py` -> `corn/pot_water.png`), laid half see-through over the cobs.
- **Moving parts out of a station's picture** (23. 12. 2026): `tools/artgen/bistro_parts.py` cuts
  the goulash, the peeler's drum, the cutter's lever (and the bricks behind it) and the sink full
  of water out of the bistro's surfaces; the water itself is `sink_water.water(size, many)`.
  `tools/artgen/book_parts.py` does the small tick box of the account books,
  `tools/artgen/staffroom_parts.py` the bare locker, and `tools/artgen/counter_parts.py` the Jednota's price gun (and the table under it) and the
  bowling buffet's beer tap (its body and its handle).
- **Generated art** — Grok Imagine through the Cursor agent CLI (`cursor-agent`, logged in
  with `cursor-agent login`; `gen.sh` finds it under `%LOCALAPPDATA%\cursor-agent` or takes
  `CURSOR_AGENT`; the bare `agent` command may be the Grok CLI on some PCs):
  `tools/artgen/gen.sh <id>` reads `tools/artgen/prompts.tsv` (id, aspect, reference image
  relative to `godot/` or `-`, prompt), writes `tools/artgen/out/<id>/raw.png` (gitignored).
  **One at a time**: parallel runs swap outputs. ~2-5 min per image; `tools/artgen/queue.sh <id>...`
  runs a list one after another. `tools/artgen/os_art.py` turns the OS/Builder/mail renders
  (ico2_*, oem2_splash, wall2_*, bld_*, tb2_*, spam_*) into game files. The tool supports 1:1,
  4:3, 3:4, 16:9, 9:16 only.
  Then `python tools/artgen/process.py <id> sprite <height> <dest>` (keys out flat magenta,
  box-downsamples, snaps to the game palette) or `texture <size> <dest>`.
  For sprites ask for a flat pure magenta `#FF00FF` background and pass an existing sprite
  as reference so pixel scale and palette match.
- **Building fronts and lettering** (Lesna): ask Grok for a flat orthographic elevation on
  magenta (`lib_*` rows), then `python tools/artgen/town_facades.py [id]`; signs are drawn,
  not generated (Grok cannot spell Czech): `python tools/artgen/lettering.py [name]` (Windows
  fonts for now, swap for OFL faces before a public release).
- **Batches**: `tools/artgen/batch.sh <id>...` (textures, 128 px) and
  `tools/artgen/batch_panels.sh <width> <id>...` (posters, views) generate and process one
  after another; never start a second batch while one runs. `crop_goods.py` crops the
  shop-goods renders (Grok puts the row at the bottom of a dark canvas).
- **The night sky and the moon**: `python tools/artgen/night_sky.py` turns the
  `sky_night_stars` render into `godot/assets/textury/skybox/skystars.png` (the clear
  night's panorama: the render mirrored round the sky, the stars taken out and set back
  as sharp pixels, each of the render's pixels 4 x 4 so the sky shader's linear filter
  keeps them hard) and `spr_moon` into `skybox/moon.png` (24 px).
  `python tools/artgen/light_sprites.py` turns a render of light on black (the lamp's
  cone) into a sprite of four warm shade steps for additive drawing, or of mist into four
  steps of see-through white. `night_sky.py dawn golden sunset bluehour` makes the
  morning's and the evening's panoramas (a glow on one side: east at dawn, west at night).
  `python tools/artgen/sky_fine.py` makes the ones the game takes first (`skyf_dawn`,
  `skyf_golden`, `skyf_sunset`, `skyf_blue`, the late `skyf_grey` and `skyf_greyeve`;
  rows in `prompts_sky.tsv`): two renders per sky, the glow side and the other, side by
  side round the sky (no mirror), seams blended, Grok's fuzzy 4-wide blocks taken out
  (down by area, up smooth, 160 colours): the 4 x 4 blow-up read as coarse blocks.
  `python tools/artgen/cloud_sprites.py` cuts the cloud layers' high streaks and low scud
  (`spr_clouds_high`, `spr_clouds_low` in `prompts_sky.tsv`) into `skybox/cloud_hi_*` and
  `cloud_lo_*` with soft edges (`scripts/ambient/cloud_layers.gd` draws them filtered);
  `cloud_sprites.py cover` makes the cloud deck's cover (`tex_cloud_cover`, `_b` in
  `prompts_deck.tsv`: satellite views straight down, brightness = thickness) into
  `skybox/cloud_cover_a/b.png`, tiling, ranked so `coverage` is the share of sky.
  `python tools/artgen/ground_tex.py <id> <dest> [size] [--own]` makes a ground render
  tile (Grok's "seamless" does not) and snaps it to the palette, or with `--own` to 48
  colours of its own (the palette has few mid greens). Agent B's world rows
  (the lit windows, the reception at night, the sky) are in `tools/artgen/prompts_world.tsv`.
- **Interior props (Blender)**: `tools/blender/build_props.py` (+ `props_more.py`, kit in
  `propkit.py`) builds every low-poly prop from parts and exports
  `godot/assets/models/interior/<name>.glb` **without images** plus `materials.json`
  (material name -> camp texture + tint). Run headless:
  `"C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" --background --factory-startup --python tools/blender/build_props.py [-- name ...]`,
  then `godot --headless --path godot --import`. `preview_props.py -- out.png` renders them all.
  Conventions: metres, origin on the floor at the footprint centre, front towards Blender
  -Y (Godot +Z). Wall-mounted props: mind that the origin is the footprint centre.
  The user's Blender (with the MCP addon on :9876) may have another project open: do not
  touch it, work headless.
- **Interior kit** (`godot/scripts/interior_kit.gd`): `surface(tex, metres)` = a camp
  texture mapped in world space (Build-style, seamless, nearest); `room()`, `slab()`,
  `skirting()`, `picture()` and `prop()` (instances a .glb and puts the shared camp
  materials back by name); `cut_wall(wall, holes)` and `cut_arch(wall, a0, a1, spring, top)`
  (a round-headed opening, the corners over it filled smooth: the chapel's door and arch). New interior work uses it instead of `texture_style` (the old
  colour-matched rips are left only on the cellar machine animation and a few small bits).
- **TextureStyle** warms the explicit paths in `CATEGORY_OVERRIDES` in small batches at boot.
  Keep a working first choice for every category. A missing file or an unassigned category
  can trigger the old colour matcher which reads back the whole pack on first use.
  `texture_check` verifies the actual file choices across rooms with a cold cache.
- **Fonts**: `python tools/gen_pixel_fonts.py` bakes `tools/font_src/*.ttf` into
  `godot/assets/fonts/*.fnt/.png` on their native grid. Import setting `scaling_mode=1`.
  Czech letters a font lacks (Silkscreen's č ř ě ď ť ň ů, all of W95FA's carons, its broken
  ý Ý) are put together there from the base letter and a mark (`compose_czech`).
- **Flags** (the WARDEN page's languages): `python tools/gen_flags.py`.
- **No synthesised SFX** (the user: "to nechcem", 20. 10.: replace them all): every sound is a
  recording (ElevenLabs, `tools/audiogen/`); exact timings are cut from recordings
  (`tools/audiogen/cuts.py`: the phone line's 425 Hz tone to its cadences, ring 1 s / 4 s,
  engaged 0.33 / 0.33, keys 0.13 s). The one exception is the radio's dread, layered in
  code on purpose (`tools/gen_radio_dread.py`, `scripts/radio/radio_dread.gd`).
- **The palette** is our own (22. 12.): sixteen ramps drawn by hand in `tools/gen_palette_lut.py`
  (`RAMPS`, five stops each, shaded in OKLab). The script writes the swatch and the LUT, then
  `python tools/gen_splash_palette.py` (it takes ramps by name) and `--import`. Try a change on
  shots taken with the palette off (`GameSettings.set_retro_palette_enabled(false, false)` through
  the shot driver's `["gd", FILE]`) before a run: the LUT over a raw frame is what the game shows.
  Rooms too: the office wall went green with a ramp tuned on the evening outside; its hue should
  stay within two degrees of the raw picture's.
- **Codex paints pictures from here**: `codex exec -m gpt-5.6-luna -c model_reasoning_effort=low
  -s read-only -i ref.png - < prompt.txt`, the prompt telling it to call `image_gen` and touch no
  files (its sandbox does not start under the Claude app); the pictures land in
  `~/.codex/generated_images/<session>/`. Its "seamless" is a wish too: `ground_tex.tileable`.
  "image_gen is not available" (or it reaches for Canva) means that Codex is signed in to a
  ChatGPT account on the free plan (23. 12.): the session's log says `plan_type`.
- **The wardens' wardrobe** (`tools/artgen/`): the four drawn wardens cut into heads, tops,
  trousers and boots, which the game puts together (`scripts/coop/looks/`, coop.md).
  `warden_parts.py` makes the label maps (`parts/<a-d>/`, checked by hand, put right in
  `parts/fixes.json`), `warden_wardrobe.py` the pieces and the seams (trousers go on under the
  jacket and down to any boot; sat, knelt and lying the legs are the top's own in the
  trousers' shades; a head goes where that top had its own), `warden_pack.py pack` writes
  `assets/textury/npc/looks/` (about 5 minutes, then `--import`), `warden_pack.py match DIR`
  holds the pictures the game made (`looks_check -- --dump=DIR --looks=3-2-1-0`) against the
  tool's: they have to be the same to the pixel, so a change in `compose()` goes into
  `look_composer.gd` too.
  **A new part is a line** in `prompts_wardrobe.tsv` (part, id, whose pictures it is painted
  over, name, what it looks like), its Czech name through `tools/i18n/fill.py`, and
  `python tools/artgen/warden_new.py all <part>_<id>`: it lays the base's frames out on sheets,
  has ImageGen repaint only that part, finds each cut-out again, cuts the new cloth back onto
  the old pixels (the outline, the hands and what they hold stay) and packs. A head is painted
  about 24 times, once for each way it is turned, and those are used in every frame, so a face
  does not change from step to step. Look at `out/wardrobe/<part>_<id>/look.png` (before and
  after, all frames). New parts are added at the end of `parts/wardrobe.json` and never
  reordered: their numbers are in saves.

Licensing: most world textures are rips from Redneck Rampage (`assets/textury/redneck/RRTX*`).
Fine for a private prototype, a blocker for any public release; replace them with generated
textures (§7) before shipping.

## Traps

- **Grok poses of one character drift** (a cap, another shirt, older): name every piece
  of their clothes in the prompt, and look at each render. Background caught between
  legs or under an arm comes out darker magenta: `process.py` keys it; people then go
  through `tools/artgen/defringe.py --figure` (warden_b's red anorak: `--rows`).

- **Grok draws a station's top in perspective** (its front showing, black round it): the
  four corners of the top go in `tools/artgen/podniky_art.py` TEXTURES and the top is
  unwarped to 16:9; then the station's rects are moved onto the picture's things. Pieces
  that touch (a row of cards) are cut in even slices (EVEN_ROWS); things Grok drew beside a
  hand that the station has as its own sprites are cleared (CLEAR); a ring drawn round
  frames the station already has is cut away (INNER_ONLY). Each run of gen.sh may rewrite
  its raw.png a second time (the agent's own retouch): process again when it does.

- **A long thing beside a figure (Pepik's bicycle) needs room on Grok's sheet**: `figure_prompts.ROOMY` asks for it, but asked too hard the bicycle folds up (`fig_town_kid_walk3_2`); `figures.GAPS` cuts a sheet whose figures nearly touch. Look at every contact sheet: `check` passes what is wrong and fails what is fine.

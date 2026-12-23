# The player: body, eye, input, HUD, cursor and hands

What the warden is and how the player drives them.

*Moved out of AGENTS.md on 23. 11. 2026 (one file an area: add what you learn here, not to AGENTS.md).*

## Reception at dusk

On the title screen, follow a line of the guest book with the pointer or the arrow keys
to look at the matching object in the office. Click the printer to start an application
for a new camp, the keys to load a camp, the phone for co-op, the ID to change warden
or the CRT for settings. Click the last entry on the right to continue. Developer mode
and Quit are available only in the book. L still opens the test nights.

The visible book owns the enabled actions. `main_menu.gd` sends both the keys and the
office clicks through `title_book.gd`. A disabled or missing line has no shortcut.
The pointer must rest briefly on a line before the view moves. When pointing into the
room, pick from the title camera in its own viewport and hold the framing. The book,
the pages over it and the arrival screen take precedence. `title_stage.gd` restores the
phone and removes the card, rack and highlight before handing the office back to play.

The boot builds the actual showcase seed. Reset the state before generating its
grid. On the first menu only, reuse that ground. On later returns rebuild it
even if the player's seed matches. Save and new camp both use the same ordered
terrain jobs from `world_generator.gd`, with pauses between jobs on startup
and for new games. While the boot card covers construction, pause only the
outdoor viewport. Restore its original update mode before the office opens,
so leaving the desk can give the player the outdoor view again.

Clear the showcase camp’s patch once before construction in `title_camp.gd`.
The previous per-building clearance removed neighbours that were still waiting for
their deferred setup. `tools/title_check.gd` checks the resulting buildings after
the first boot and, with `--resume`, on the return to the menu.

The eye moves on a critically damped spring and turns less to the right (`TURN_RIGHT`), so
that the game's name on the CRT stays whole beside the book. The name is
`scripts/ui/title/title_crt.gd`: large letters that survive the 240-line picture, and
`set_message_translation(false)`, because CAMP is a word in the Czech catalogue.

### Coming to light

`title_entrance.gd` plays the first two seconds: the dark office, the desk lamp, the
monitor, then the book rising to the counter. The last picture of the boot card stays up as
a still while every page is drawn once under it, so the first opening of a page compiles
nothing. The still then breaks up in the same dither as a door. Any key or click finishes
the whole entrance and does nothing else. `LandWarmup` waits until it is over; reading the
land's files made every third frame of it late. On a return from play only the book moves.

### The counter

`title_desk.gd` holds the pages. Opening one bends the eye down over the counter
(`title_stage.bend`) and brings the page up with it. From one page to another the counter
slides sideways, left or right by the order in `main_menu.ALONG`. Two sets of springs
(`springs.gd`) keep the drawing cheap: `_eye` moves the finished picture, the page's own
redraw it. Look up files and network addresses in the page's `opened()`, never in `paint`
(the phone page took 25 ms a frame that way). While the counter covers the window the
office is not drawn.

A page lists its hot spots once; the pointer and the arrow keys both use that list. Keep
everything inside 480 x 270: a Full HD window shows exactly that much and 1280 x 720 shows
more wood around it. Sounds go through `title_sounds.gd`, which holds each file's trim to a
common loudness. The things in the office (keys, printer slip, handset, ID, CRT) move from
their own resting transforms in `title_counter.gd` and return to them exactly.

`tools/title_check.gd` skips the entrance with a key, goes round every page in both
languages with the arrows, and fails when a hot spot lies outside the counter, when the
arrows cannot reach one, when a spring does not come to rest or when the office keeps
drawing under a page.

## From the counter to play

`scripts/ui/title/arrival.gd` owns a separate, opaque layer. The booking form,
phone and other pages have a higher layer than the book. A loading control inside
the book’s layer leaves a working form in front of it. Keep the same arrival
layer across a window resize. Hide the book and desk without dropping form data.

The sign names the camp. The new camp uses the evening room and advances as the
land and rooms are built. Reading a save uses the misty morning room. Waiting
for a host uses the night room. During those waits the bar sweeps until the
game can count work again. The last steps prepare the views the player will see.

`title_stage.cover` stops the title camera and CRT, then restores both and
the held dusk on a failed call or save. Success closes the title before the
game takes the camera. The loader itself stops processing when hidden.
`tools/title_check.gd` checks both returns and input while covered.

## Traps

- **Leaving is Esc or Space, the pause menu P or F10** (the user, 4. 11.): Esc leaves a
 room, the PC, a close-up or a job a step at a time (`INTERIOR_LOOK.is_exit_event`) and is
 the pause menu only outdoors (main `_unhandled_input`); Space leaves the same way wherever
 it is nobody else's (`INTERIOR_LOOK.is_space`; a close-up asks its `_key` first, so the
 till, the phone, a page and the PC keep it); P and F10 pause anywhere
 (`ui/pause_keys.gd`). The pause menu's CanvasLayer is 150, above every full-screen overlay
 (the check-in desk is 140); a new overlay stays below it. Leaving is also the bottom band
 (the flat hand there, `HandCursor.WALK`; no words since 24. 11., Richard of its "Turn round
 and leave": „to chceme pryč“, nor the PC's "Stand up") or a right click; the pause menu's "Go outside" (`main._on_pause_leave_requested`) ends any
 room or job the way its own exit would. Back to the title screen closes them too, silently
 (`main._leave_everything(true)` in `_enter_main_menu`): a room left open went on taking
 clicks behind the menu. Always-processing modals return early from
  `_input` while the tree is paused. In a co-op camp the tree is not paused: the menu turns
  every other node's input off while it is up (`pause_menu._mute_others`, back as it was on
  closing; the walkie-talkie stays) and `HandCursor.menu_over` is set: something that reads
  the mouse in `_process` (room tasks, the scrubbing, a signature, a station's hand) must
  look at it.

- **The cash on the HUD counts** (22. 12.): `hud_manager._apply_money` sets the drum off, `_update_cash_roll`
  turns it in steps to the new sum in `CASH_ROLL`. What a test or a script reads right after a payment
  is the label on its way: read `_money`, or wait 0.6 s. The face is sized for the longer sum.

- **Mouse clicks never reach `_unhandled_input`** outdoors: the world's
  SubViewportContainer takes them. Read clicks in `_input`. A ray from a camera inside a
  SubViewport needs the window mouse scaled into that viewport (`lake_trip._mouse_in_cam_viewport`).

- **2D integer scale is chosen at runtime** (`main._apply_integer_canvas_scale`): the
  logical size is window / k so the canvas scale is a whole number and the window is
  filled. The engine's own integer mode letterboxes; do not switch to it.

- **Pixel fonts are bitmaps with integer-only scaling**: request `size_vp` = 8 (labels,
 text) or 10 (Jersey) or multiples; other sizes snap down.

- **2D is nearest everywhere**: the project's canvas default filter is Nearest, and
 `GameSettings` sets every SubViewport's `canvas_item_default_texture_filter` to nearest
 as it enters the tree (a SubViewport's own default is linear: centred text landed on
 half pixels and came out smeared, playtest 18. 10.). Nothing in the game wants linear.

- **Cursor art is a hardware cursor**: `HandCursor` swaps the ARROW shape's image; scale
  is by whole numbers of the window height (not the logical 2D size).

- **Interaction rays are cast in the camera's own viewport**: the world is drawn small and
  scaled up, so screen points must be in that viewport's pixels
  (`camera.get_viewport().get_visible_rect()`), not the window's. Until 17. 10. they were in
  window pixels and only the structures fallback ever found anything.

- **What is in your hands has the mouse first** (Richard 23. 12.: „uvnitř interiérů nemohu klikat
  na PDA“; the rooms take their clicks in `_input`, so a click on the glass never reached it). The
  PDA goes last in the screen when it comes up, so its `_input` is asked first: the glass, then the
  snake's keys, then the bag (`inventory.hands_input`); every mouse event ends there. While they
  are up `HandCursor.hands_up(node, true)` stands and `HandCursor.taken(node)` is true: a room's
  ray, hover and look ask it (not `menu_over` alone), so the room behind neither turns nor lights
  up. A new room that reads the mouse in `_process` or casts a ray asks `taken` too. It is kept for
  each game apart (split screen). Test `tools/hands_check.gd`.

- **On foot about the reception** (23. 12.): `scripts/reception/office_ways.gd` is the one plan of
  the office, the back room and the store: the places, which lead to which, and where the eye and
  the other warden's figure go between them. `reception_extras.go(place, then)` walks from
  wherever you are; do not write a walk of its own for a new spot, add the place and its links.
  Test `tools/reception_check.gd` clicks every way there is.

- **Up and down is the mouse's and W's / S's alone** (Richard 23. 12.: A and D at the corn stand
  tipped the view, „to se NIKDE nesmí dít“). `station3d.eye()` no longer lifts the look as the head
  turns; how far you may look down to the feet of the counter is `LOOK_FEET`, on W / S.

- **Hands are claimed** (`scripts/ui/hands.gd`): anything drawn in the player's hand claims
  "right" or "left" while it is up and releases it when it is down (work > bottle >
  lighter > torch/cigarette). The torch changes hands by itself (the right busy: the left,
  mirrored; both busy: in the pocket, `player_controller.hand_busy` puts its light out).
  A new hand overlay must claim, draw at `Hands.px(view height)` on that pixel grid, take
  `light` as its modulate and add `motion`; never rotate a hand sprite.

- **The camp camera's picture can be shifted** (Build's look up and down is a frustum offset,
  `player_controller._apply_projection`): a camera that copies it must copy `projection`,
  `size` and `frustum_offset` (scaled to its own near), and "where the warden looks" is
  `player.look_basis()` (the camera's -Z is up to 12° off).

- **Work goes by gestures** (`scripts/ui/gesture.gd`): a held click or key with no mouse
  movement does nothing. The shot driver sets `GESTURE.auto` (a held press makes strokes by
  itself, ~the old hold's time), so scenarios with `["lmb", true], ["wait", s]` still work; a
  harness that does not extend the shot driver must set it.

- **A close-up hides the hands**: `closeup_view.gd` (and the breaker, scrub, corn stand,
  check-in desk) are in group "closeup"; pockets.gd keeps the hands down while one is
  visible. A new full-screen overlay where your hands are busy joins that group.

- **The eye's motion is the body's, never a wobble** (the user, 25. 10., furious at a sprint
  "shake" of 23-37 Hz sines: "like being shaken, linear up and down, mad fast"): a camera
  movement comes from a cause (a foot landing kicks a spring, a landing, a stop) and settles
  on a spring; nothing faster than the steps, no noise on top. Measure it before handing it
  over (the head's y, pitch and roll sampled while sprinting: reversals a second, the biggest
  second difference): the sprint is 3.6 steps a second, 4 cm, the nod a soft spring kicked
  per foot (player_controller RUN_NOD_*). A stop has one impulse on the physics
  tick. Rendering the same stopped body again, including a zero-time refresh on
  a doorway handoff, must never kick it again. Test with `stride_check.tscn`.

- **A body moved by a tween, not physics** (a door walk, a seat): `player_controller` draws the
  head between physics steps only for physics' own moves; one put somewhere between steps
  (`_moved_outside`, checked at the top of `_physics_process`) is drawn where it is (14. 11.:
  every walk out of a door shook, the head a part of a frame behind after each step).

- **TAB opens the PDA.** Building names come from `scripts/ui/camp_plan.gd` and the room register. Choose a map symbol in `scripts/pda/apps/map_app.gd`. Keep small props in `DOTS`.

- **`player.torch_fade`** dims the beam during the walk through a door so nearby walls don't burn white.
  The beam comes back when the room calls `hold_torch`, even though movement stays locked. Waiting
  for movement alone left a visible hand and a working switch with zero light inside the room.
  The beam, halo and fill include the hidden doorway layer `one_world_room.NO_EYE`. Excluding
  it as the door changed layers left geometry paired with all three lights at shutdown.
  Check `trhnuti_check --part=firstrooms --hour=21.5 --torch`, including the log after exit.

- **The configuration is in tabs** (Richard 24. 11.: „udělat pořádný settings, rozdělený
  audio video etc“): `settings_rows.TABS` (Video: window, resolution, render, palette, field
  of view, head bob, lean; Audio: master, music, effects, voices, microphone; Controls: the
  mouse, crouch, and Keys; Game: work hints, credits, defaults), one list for both screens:
  the pause menu's plate (`retro_menu.OptionsPage`: the tabs a row along the top, a click,
  LEFT/RIGHT on it or Tab/Shift+Tab anywhere; the plate as tall as the longest tab, so it
  does not jump) and the title's printouts (`page_config.gd`, a sheet a tab on the tapes,
  then Keys and Credits). A new setting is a row in `ROW` and a place in a tab. Test:
  `settings_check` (in `tools/checks.py`), the pictures `settings_tabs`.

- **The torch is an old bulb's beam** (Richard 24. 11.: „lepší světelný kužel baterky, takový
  co se více hodí do hry, klidně nažloutlý“; `scripts/torch_beam.gd`): warm yellow, the
  bulb's dark dot and the reflector's rings from a picture (Grok `torch_cookie_a`, the other
  sample showed the reflector itself), the cone 40 degrees with the picture's own falloff,
  and it casts shadows. The night's rules still count `flashlight_angle` (19). The others'
  torches are the yellow alone (a shadow view each). Scenario `torch_cone` (the office's
  front with its lights off: the new beam, then the old one, the same frame).

- **Made input events need device 0.** An action made in code (`InputEventKey.new()` added to
  the InputMap) answers device 0 only; an event parsed with another device does nothing
  (15. 11.: the pad's Esc and F, sent as device 77, opened nothing). The pad's events are
  the keyboard's device marked with meta `"pad"` (`scripts/input/pad.gd`).

## Rozhodnutí 24. 11. 2026: PDA se stylusem

Richard, 24. 11. 2026: „TAB mapa je hrozně clunky, co kdyby jsmě měli nějaké staré windows PDA se
stylusem? předělali by jsme teda i ten pager na kterym ti pípaj upozornění. Měl bys na tom PDA novej
operační systém, a custom appky který by jsme spolu navrhli.“

Kolo 1:
- *PDA se stylusem (Windows CE kolem roku 1998) místo TAB mapy a pípajícího pageru: co na něm hlavně
  dělat?* „Jen mapa a upozornění“: přesná náhrada TAB mapy a pageru, nic víc.

Kolo 2:
- *Jak se PDA vytáhne a ovládá?* „Podržet TAB“: dokud držíš TAB, je PDA v levé ruce před tebou a
  stylus ovládáš myší; chodíš pomaleji, kemp běží dál. Upozornění: PDA zavrní v kapse a v rohu
  obrazovky blikne malá ikonka. Pager zmizí.

Kolo 3:
- *Jak má vypadat displej a systém PDA?* „Šedozelené LCD“: monochromní zelenkavý LCD jako Palm nebo
  Psion z roku 1998, vlastní systém „Okna CE“ v duchu Oken 98 (spodní lišta, pixelové ikony z Groka),
  šedá plastová krabička se stylusem v ruce v rukavici; v noci podsvícení slabě zeleně svítí.
- *Jaké aplikace kromě plánku kempu a upozornění?* „Úkoly, Hodiny a počasí, Hra na PDA“: úkoly
  z dnešní TAB obrazovky (Verin seznam v příběhu, co čeká v kempu); čas, předpověď a odpočet do
  zamčení PC ve 20:00; jedna malá hra na krácení času, třeba had.

Hotovo 24. 11., přestavěno 22. 12. (Richard: „je to hrozně clunky a nepřehledný, zvedlý pda
hrozně velký“): PDA (`scripts/pda/`). Drží se s batohem (TAB držet = nahoře, ťuknout = zůstane,
`inventory._set_forced` nastaví `pda.force_open`), v levé ruce, batoh se s ním otevírá vpravo.

- **Velikost:** krátké PDA v levém dolním rohu, střed displeje na 24 % šířky, zápěstí za
  stavovou lištou. Lištu nikdy nezakryje (`pda._root` končí nad ní), střed obrazu zůstane volný.
  Aspoň 3× (v okně 720p jede HUD 2× a displej by byl moc úzký).
- **Displej** má vlastní pixely: 126 × 162 po dvou při 720p, 112 × 144 po třech při 1080p. Písmo
  je tak na obou stejně velké. Rozvržení aplikací musí sedět v obou.
- **Lišta dole:** okno (domů) a klávesa každé aplikace, z kterékoli do kterékoli jedno ťuknutí.
  Otevřená je tmavá, u Úkolů a Zpráv je počet nepřečtených. Aplikace si nic takového nekreslí.
- **Zvednutí** (`pda_os.raised`): nepřečtená práce otevře Úkoly, jinak nepřečtená zpráva Zprávy,
  jinak zůstane, co bylo otevřené naposled.
- **Úkoly a Zprávy** mají stejný řádek (`apps/list_app.gd`): značka (`glyphs.gd`), co to je, jedno
  číslo vpravo (metry, minuty, čas), pod tím tiše zbytek. Nové má značku na tmavém čtverci, dokud
  z aplikace neodejdeš, sledovaný řádek je tmavý celý. Víc řádků = stránky, nikdy posuvník.
- **Hodiny** jdou podle `main._time_of_day_hours`, stejně jako stavová lišta.
- **Obrázky:** ruka `hands/pda.png`, ikony `pda/icons.png`, logo a značky 11 × 11
  `pda/glyphs.png` z `tools/artgen/pda_art.py` (vypíše i `SCREEN` a `DEVICE_TOP` pro `pda.gd`; po
  přegenerování spustit `--import`, jinak hra ukazuje starý obrázek). Značka je bílá, barvu dá displej.
- **Světlo** (Richard 22. 12.: „v noci bude vidět jen svítící displej a lehce osvícena ruka od
  něj, nebo podle toho jestli je hráč pod lampou“): ruka i přístroj berou světlo místa jako
  ostatní věci v ruce (`hands.gd`), k tomu záři displeje (`glow` v `hand_ps1.gdshader`, `pda._light_up`).
  Podsvícení svítí 20–6 h a kdykoli je kolem tma. Bez něj displej tmavne s místem.
- S PDA nahoře chodíš na 60 % (`player_controller.pda_speed_mult`). Zvuky ElevenLabs (`tools/audiogen/prompts_pda.tsv`). Snímky `shot_driver --scenario=pda`.
- Past: `wrap()` v GDScriptu je vestavěná funkce pro čísla. Zalomení textu volej `self.wrap()`,
  zvenku `os.wrap()`.

## Hlášení a navigace od 16. 12. 2026

V kapse PDA zavrní a vlevo dole nad lištou ukáže barevný obrázek toho, oč jde (`pocket_mark.gd`),
s počtem nepřečtených. Pár vteřin bliká, pak klidně svítí, dokud se nepodíváš. Zavrní jen to, co po
tobě něco chce, jednou, tlumeně v kabátu a nejvýš jednou za 20 s (`BUZZ_GAP_MS`); zpráva na vědomí
je bez zvuku a vytažení PDA taky (Richard 23. 12.: „zvuk vibrace PDA je otravný“, „zvuk vytáhnutí PDA
je otravný“).

Úkoly (`tasks_app`) jsou živá nástěnka ve třech skupinách: K vyřízení, Na cestě (hosté, pošta,
závoz) a Už se řeší. Co má od začátku na starosti zaměstnanec, je na nástěnce a nezvoní. Zazvoní
jednou, až to zbude na tebe. Zprávy (`inbox_app`) jen oznamují a uchovají posledních 40. Změna
odpočtu nebo počtu čekajících znovu nezvoní.
Příjezd hosta na recepci je nová událost. Každá skupina má vlastní odkaz
`guest:ID`, který zanikne po ubytování nebo odjezdu. Zápis do deníku a aktivní
úkol včetně odkazu na poruchu `fix:` sdílejí přečtení. Počítají se jednou.
Přečtení úkol nevyřeší. Z mapy se do Úkolů i Zpráv vrátíš na řádek, ze kterého
jsi přišel, i po dalších zprávách nebo změně zbývajícího času.

Zpráva o čekajících míří na živou frontu. Potvrzení zásob pro jednu provozovnu,
poslední objednávky a denní uzávěrka míří k jejím dveřím. Bez podniku nebo po
změně jeho druhu už zpráva nenabízí cestu. Zamítnutá objednávka a společný
závoz pro více míst vedou do kanceláře. Částka se na displeji zalomí společně s měnou.

Kliknutí na hlášení s místem otevře plánek a označí cíl. Při výběru se automaticky
přiblíží, pokud se do výřezu vejde celá cesta. Klepnutí na název cíle pod plánkem
vrátí tento výřez i po posunutí. Šipky procházejí práci s místem. Vlastní cíl lze položit
i kliknutím do plánku. Kolečko nebo + a − mění měřítko, přiblíženou mapu posuneš
tažením. Výřez se překresluje při pohybu stylusu a u okraje reaguje hned
i na pohyb zpět. Zmizí-li pod stylusem hlášení, klepnutí se zruší.
Vpravo od mapy jsou tři klávesy: kemp, linka 380 se zastávkami, plán Liblic.
Venkovní kompas ukazuje další směr, údaj v metrech měří přímou vzdálenost k cíli.
Bez zvoleného cíle se na něm může ukázat místo z Věřina seznamu. Nová práce
se ohlásí přes PDA, směr nezmění. Po zrušení značky se seznam zase uplatní.
Sever je −Z. Cesta v kempu využívá průchozí políčka personálu bez ukládání tras
hráče do jeho mezipaměti. Mimo kemp se orientuje podle silnice a brány.

Po příjezdu do Liblic otevře PDA plán ulic, přiblížený na dveře podniků, zastávku
a tebe. Klávesa autobusu nebo kolečko přepne na celou linku. Klepnutím na název nebo vchod vybereš cíl. Tečkovaná trasa
vede po bližším chodníku, kompas ukazuje k odbočení. Kiosek na návsi slouží
k samoobslužnému tankování, práci u stojanu nabízí Benzina u odbočky na kemp.
Dole je otevírací doba vybraného podniku. U zastávky najdeš čas nejbližšího
veřejného spoje do kempu včetně zdržení řidiče. Služební spoje se tu neukazují.

Každý správce má vlastní přečtená hlášení a jeden vlastní cíl pro rozehranou hru.
Cíl svázaný s událostí se aktualizuje spolu s ní a po vyřešení zmizí i v případě,
že práci dokončí kolega. Ručně zvolené místo zůstane do změny nebo zrušení.
Návrat do menu vyčistí deník i navigaci. Uložené pozice mají stejný formát jako dřív.

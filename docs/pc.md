# The office PC: Okna 98 and Builder

The camp computer, its programs and Builder 98.

*Moved out of AGENTS.md on 23. 11. 2026 (one file an area: add what you learn here, not to AGENTS.md).*

## Traps

- `os_shell.setup()` can run several times on one panel. Refresh the manager
  and host references every time, but keep one `os_extras.gd` child. Every copy
  ticks and draws its own screen saver. Three more were left behind per load.
  Rebinding wakes the existing saver and preserves its display settings.
  `os98_check` repeats setup before boot.

- **The camp computer is a panel, not a desktop** (playtest 19. 10.): one program on the
  screen at a time, all kept running; tabs by keys 1-9 (read by `physical_keycode`, a
  Czech keyboard types +ěšč on that row). A program's own keys must not use the digits,
  S (stands you up), A or D (they turn you between the monitors): Builder pans with the arrows, its tools are B/P/L,
  its catalogues F1-F5, O the overlay. A method called `hidden()` clashes with
  CanvasItem's signal: the panel calls `page_hidden()` / `shown()`.

- **Builder's palette** (22. 12.): everything but the map stands down the right side
  (`scripts/builder/palette.gd`): the cash (`odometer.gd`), the camp in miniature
  (`minimap.gd`), the view's tools, the hand's tools, the tabs and the catalogue, what the
  pointer is on. Nothing opens over the map but the cards of what you click. The palette only
  shows and says what was clicked (`tool_picked`, `action`); `builder_module.gd` knows the
  prices and locks (`cost`, `locked`, `offered`, `is_new`, `item_icon`) and does the work.
  What is for sale is `catalogue.gd`'s, borrowed by CampMail, Pexeso and the web too. A tab
  of up to four has wide cards, a fuller one two to a row; more than eight (Decor with a
  sponsor's billboard) has pages, turned on its heading. The menu never scrolls.
- **Small pictures on the PC** go through `scripts/os98/small_picture.gd` (cut, scaled once,
  hard edges); it reads the picture back from the graphics card, so a page of new ones is
  made ahead (`palette._warm_one`, one a frame).
- **The minimap draws nothing itself**: the map (`crt_map_panel.draw_minimap`) or the 3D view
  (`map3d.draw_minimap`) draws it into the palette's frame, `minimap_go(point, frame)` takes a
  click, `minimap_state()` says when it must be drawn again.
- **Round the camp on the map is forest** (`scripts/builder/forest_belt.gd`): meshes made with
  the ground (`_build_ground`), one unit a tile, so a pan or a zoom costs nothing; the row of
  trees next to the front edges stays off it, or the camp's last buildings would stand behind.
- **The OS's own words are a real 1998 system's**: it never addresses the player, jokes
  about the story or knows Vera ("do not tell Vera" was rejected). The lore goes in the
  data: file dates and contents, the games' high-score names, the mails, the web, the
  programs' publishers' texts.

- **Message boxes are modal**: a catcher under them rings and flashes the dialog on a click
  elsewhere; while one is up the tab keys do nothing (`has_dialog()`).

- **Demolish takes any box up to 64x64** and charges per tile it clears (trees, corn, a
  building's footprint), not per tile of the box; the Builder's tag reads the same numbers
  from `builder_authority.summarize_demolish(rect)`. Build rejections print as
  `SHOT DRIVER build rejected`.

- **Paths go down on release**: the Builder's path tool drags an L-shaped line (Shift keeps
  it straight) and sends the whole line when the button is let go (`_end_path_drag`);
  the confirmations of that batch (`_path_batch`) give one sound and one price, a co-op
  client's arriving later.

- **The OS boot takes ~7 s** (warm-up, BIOS, maker's screen, Okna; a key or click hurries
  each): harness waits must be longer than that, and a test that skips itself when an app
  does not open must fail.

- **The monitor glass bends the picture**: `CRT_CURVE` in `building_interior.gd` must match
  `curve` in `crt_glass.gdshader` and `crt_sharp.gdshader`; `_map_mouse_to_crt` runs the
  same barrel, so clicks land where the OS draws.

- **Builder's building pictures come from the models**: change a model in
  `building_models.gd`/`building_manager.gd` and its four pictures must be drawn again
  (`tools/iso_render.tscn`, then `iso_views.py cut`/`raw`); never mirror one to make
  another side (a mirrored front put the pub's door where the camp has a wall). Bit 19 of
  the render layers is the glass layer (every window in the camp): the render uses bit 18.
  The render turns the retro shader's vertex snap off (`iso_render._unsnap`): at 150 lines
  on its 768 px a thin part (a flagpole's pole, the gnome's coat, a lamp's post) folded to
  nothing from one corner, and Grok repainted the hole.

- **The god cursor hides what it has still to bring down** (`visible` off, the body's
  collision layer 0, a shadow on the ground) until it lands: code that reads a building's
  visibility must expect it; `finish_all()` brings all of it down at once.

- **Builder runs behind the other programs**: its map is `is_visible_in_tree()` while the
  PC shows something else, or nothing (the startup view): "the warden is building now" is
  that and `building_interior.is_crt_view_active()` (`god_cursor._staged`).

- **Two monitors, one picture** (21. 10.): with the second monitor the CRT viewport is two
  screens wide (1280 x 480); the shell stays a 640 x 480 Control at the left (no
  FULL_RECT: it would stretch) with `clip_contents` off, the second screen's pages sit at
  x 640, and each tube's glass shows its half through the shaders' `uv_rect`. Mouse
  positions on the second monitor come in at x 640+ (`_map_mouse_to_crt` adds
  `_look_origin()`); anything that measured the PC by `_crt_viewport.size` must use
  `CRT_RESOLUTION`. Both programs on screen are visible and running: a program that reads
  keys in `_input` must also ask `OS_KEYS.here(self)` (only the screen looked at takes
  keys), message boxes open on the screen looked at (`_make_dialog` adds `screen_origin`).

- **What is still to come from the god cursor is on BUILDER_EYE** (`god_cursor._veil`, meta `god_waiting` till it lands). A node added to the tree again (a leaf going onto its hinge) was noted twice and came back on the Builder's eye: a cabin with no door, the first one built, the one a room stood in at once. A room does not stand in a waiting building (`_find_cabins`, `_find_vans`): the van noted its shell's layers there and put them back, the van gone whenever the room left it. Whoever keeps a building's layers to put back asks for `god_waiting` first. `tools/theatre_check`.

## Rozhodnutí 24. 11. 2026: šťáva u PC i mimo něj

Richard, 24. 11. 2026: „Přijde mi že samotnej management u počítače je prostě suchej, odcházení od
kompu na dělání věcí nemá ještě uplně šťávu“. Na otázku *Kam nejvíc šlápnout?* (PC zadává práci venku
/ živější obrazovky PC / obojí): „Obojí stejně“.

Kolo 2 (24. 11. večer, otázka → odpověď doslova; vybíral víc možností):
- *Co má práce u počítače v recepci viditelně spustit venku v kempu? (Teď objednávka, stavba i nábor
  proběhnou hned a beze stopy.)* „Výsledek vidět venku“ (objednávka přijede dodávkou a vykládá se před
  podnikem, stavba z Builderu se pár hodin staví s dělníky a lešením, nový zaměstnanec přijede
  autobusem a dojde do práce), „Úkoly z tiskárny“ (jehličková tiskárna v recepci vytiskne lístek
  s prací: oprava, úklid, rozvoz; lístek se objeví v Úkolech v PDA a za splnění venku je odměna),
  „Hlášení do ampliónů“ (co změníš na PC: nové jídlo, otevřeno do 23:00, akce, se samo ohlásí
  z ampliónů a hosté se podle toho seběhnou).
- *Co nejvíc oživí samotné sezení u počítače v recepci?* „Kemp naživo v programech“ (CampStat
  a Boss 98 ukazují hosty jako tečky na plánku, fronty u podniků a tržby, jak přibývají; v okně běží
  webkamera kempu), „Stroj jako stroj“ (je slyšet disk, ventilátor, tiskárna a modem; občas se něco
  sekne a musíš počítač restartovat).

Kolo 3 (24. 11. večer):
- *Stavby z Builderu: jak dlouho má stavba trvat, než jde používat? (Teď stojí hned, jak klikneš.)*
  „Pár hodin podle velikosti“: stan a lavička hned, chatka a podniky 2 až 4 herní hodiny; mezitím
  lešení, dělníci a bouchání, hosté dovnitř nemůžou.
- *Tiskárna v recepci: co má tisknout a co je za splnění lístku venku?* „Jen připomínky“: tiskne, co
  v kempu čeká, bez odměny; lístek je jen v PDA a na papíře.
- *Hlášení do ampliónů: jak má hlášení znít, když na PC přidáš jídlo, otevřeš do 23:00 nebo vyhlásíš
  akci?* „Jen znělka“: gong a nesrozumitelné brumlání, co se hlásí, je napsané v PDA.
- *Stroj jako stroj: jak často se má PC v recepci seknout a co restart stojí?* „Jen zvuky, nesekat“:
  disk, ventilátor, tiskárna a modem jsou slyšet, ale PC nikdy nezamrzne.

Hotovo 24. 11. (hlášení do ampliónů): koupený řádek menu a otevření do 23:00 (z knihy i z Boss 98,
jedno místo: `actions.biz_add_menu`, `biz_set_late` vysílají `EventBus.biz_news`, v co-opu na obou
strojích) jdou z ampliónů jako gong a nesrozumitelný hlas (`assets/sfx/pa/`, ElevenLabs,
`tools/audiogen/prompts_pda.tsv`), rádio se pod tím ztlumí, do PDA přijde „Rozhlas: …“ a hosté
v dosahu sloupu, kteří zrovna plánují, co dál, jdou s pravděpodobností 35 % do toho podniku (jednou
na hlášení, 90 minut; `pa_rules.PULL_*`, `guest_life._pulled_visit`). Bez sloupu v kempu se nehlásí
nic. Test `pa_check`, ve hře `--scenario=pa_pole` (hospoda otevře do 23:00).

Hotovo 24. 11. (stroj jako stroj): `scripts/os98/pc_noises.gd` (dítě `os_shell`): když je PC zapnuté,
hučí větrák a točí se disk (bezešvá smyčka `assets/sfx/os98/pc_hum.ogg` z ElevenLabs přes
`tools/audiogen/ambience_loop.py`, loop v .import), disk sám občas cvakne (18-55 s) a cvakne při
otevření programu (`seek.mp3`); hlasitost jako ostatní zvuky PC (`sound_db`: u stolu plně, přes
místnost tišeji, venku nic). Nikdy se nesekne. Oprava cestou: odchod z kanceláře vsedě (pauza „Go
outside“) nechával PC „otevřené“ a jeho zvuky (i pípání pošty) hrály v kempu naplno;
`building_interior.close_interior` teď zavře panel. Ve hře `--scenario=pc_noises`.

Hotovo 24. 11. (tiskárna): `scripts/reception/office_printer.gd` (v rohu s PC, `building_interior`
ji staví na stůl mezi skříň PC a rádio; s druhým monitorem se odstěhuje na zem vedle stolu,
`place()`). Obrázek od Groka (`camp/office_printer.png`, řádek `spr_printer`). Každé 2 s se dívá na
`camp_plan.reminders` (noční práce, dnešní události, poruchy; hosté čekající u pultu ne, jejich počet
se mění po minutách) a co přibylo, vytiskne, když je PC zapnuté: zvuk tisku (ElevenLabs
`os98/printer.mp3`, hlasitost jako PC), lístek s časem a textem vyjede z tiskárny po krocích 12×/s,
předchozí leží vedle, drží se tři. První pohled po načtení jen zjistí, co už čeká (netiskne celý
seznam). Jen připomínka, nic se za ni nedostává. Ve hře `--scenario=printer`.

GuestRack, CampStat, Builder a mapa v PDA čtou obsazení jednou za celé překreslení.
`GuestManager.get_room_state` synchronizuje celý kemp i pro jeden klíč. V seznamu proto
volej `room_details` nad záznamy po synchronizaci. V GuestRack ji už provedlo
`get_guestrack_overview_data`. Tabulka pokojů a mapa používají stejné podrobnosti.
Při výběru pokoje z jiné záložky seznam obnoví signál `tab_changed`. Při výběru
na otevřené záložce ho obnoví přímo `focus`. Ověřují `os98_check` a `arrival_check`.
Pro snímky GuestRacku a pošty spusť `booking_check.tscn -- --shots=<složka> --lang=cs`.
Příjezdy (22. 12.): nad seznamem je čára dne (`arrivals_day.gd`), každá skupina stojí u své
hodiny, čekající u závory na čáře „teď“ červeně. „V kempu“ a „Na cestě“ počítají lidi, na cestě
jsou i ti u závory. Barevná slova v řádku seznamu zapisuj přes `_ink`, na vybraném řádku zbělají.
Seznam, který se plní znovu a vrací výběr (`TreeItem.select`), pošle `item_selected` jako při
kliknutí: v poště to smazalo čerstvé razítko (`mail_app._on_selected`).
Test počká na doběhnutí animace okna a u dopisu, chybové stránky a nočního
záznamu kontroluje text ve zvoleném jazyce.

Hotovo 25. 11. (kemp naživo): GuestRack, záložka Pokoje: plánek kreslí každou partu jako tečku
(zelená spokojení, oranžová tak napůl, červená nešťastní) tam, kde zrovna je, u pultu se tečky
skládají do fronty; čte se 2× za sekundu, jen když je plánek vidět (`camp_plan._read_guests`), tečka
má 4 px a víc (3 px se v mřížce ztrácely). Boss 98, Přehled: tržby podniku, které od minulého
překreslení vzrostly, svítí 2,5 s zeleně, sloupec Čeká je fronta. CampStat, DNES: kamera kempu
vpravo nahoře vedle pokladny (128×96, čas snímku vpálený dole, nový snímek po 8 s); pod tabulkou
byla useknutá u spodní hrany okna. Kamera (`camp_webcam.gd`, i stránka cerne-jezero.cz/kamera) se
otáčí na střed toho, co je postavené (stany, chatky, podniky; ne cesty, stromy, sloupy), nejvýš 75°
od čela recepce: v novém kempu ukazovala jen les za recepcí. Ve hře `--scenario=live_pc`.

Hotovo 25. 11. (stavba trvá podle velikosti, kolo 3): co objednáš v Builderu 98
(`EventBus.RequestOrder`), stojí nejdřív jako staveniště, svůj typ `"site"` (žádný host, pokoj ani
podnik ho nepočítá, nikdo dovnitř), co z něj bude, je v `GameState.sites` ("x:y" → typ, otočení,
půdorys, hodin celkem a zbývá). Hodiny (`core/systems/construction_rules.gd`): záchody a sprchy 1,
chatka, místnost pro personál, sklad a stánek s kukuřicí 2, hospoda a bistro 3, Jednota a kuželna 4;
stan, karavan, lavička, lampy, cesty, atrakce a výzdoba stojí hned. Dělníci pracují jen přes den
od 7 do 19 (moje rozhodnutí, ne Richardovo: objednáno večer, staví se ráno; v noci na staveništi
nikdo není). Zaplaceno při objednávce; zbouraný rozestavěný dům vrátí, co by vrátila hotová budova.
V kempu (`scripts/camp/construction_site.gd`): betonová deska, zdi z prken rostou s odvedenou
prací, dřevěné lešení, hromada prken a dva dělníci (Grok, `site_worker_a` a `_b`, schválené
25. 11.; `tools/artgen/site_art.py`): jeden klečí a zatlouká (úder každých 0,75 s, slyšet
`assets/sfx/site/hammer_a/b.mp3`), druhý nosí prkna na rameni mezi hromadou a bokem lešení. Hotovo: lešení dolů (`done.mp3`)
a stojí budova. Odpracované hodiny počítá `scripts/camp/construction_works.gd` na hodinách hry
(skok hodin přes 48 h, třeba načtení, nic nepočítá), dokončení dělá hostitel nebo hra pro jednoho
(`actions.finish_site`). Builder 98: staveniště na plánku ve fázích základy, zdi, střecha podle
postupu, najetí myší řekne co a kolik práce zbývá; dokončená budova se jen postaví (bez nové
krátké animace). GuestRack: šrafované, zkratka toho, co z něj bude. RequestBuild (nástroje, testy,
oprava zbořené chatky) dál staví hned. Test `site_check`, ve hře `--scenario=site`, pro dva
`python godot/tools/site_coop.py`.

## AutoRestock

In Boss 98 the order sheet and each site's Goods page sell one camp extension.
The host charges once and records the investment in the books. Old saves and
hiring leave orders manual. A site can pause the extension on its Goods page.
Every half hour active sites share one order for enabled recipes, counting
packs already on the way and boxes at the gate. The van fee and reserve still
apply. Employees can carry deliveries and serve customers without a licence.

The order filters count goods per site. The status strip counts individual
consignments. Moving a crate from the van to the gate changes the view
without freeing its place in the stockroom. On send, both the book and the
computer check the draft with `business_rules.fit_order`. If the stock
changed and the draft no longer fits, show the revised draft without
spending. The next send accepts it. Run `supply_check` with a renderer
and `-- --out=DIR --lang=cs` to exercise the actual 640x480 buttons.

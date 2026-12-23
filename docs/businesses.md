# Businesses and their stations

The pub, the bistro, the Jednota, the corn stand and their work.

*Moved out of AGENTS.md on 23. 11. 2026 (one file an area: add what you learn here, not to AGENTS.md).*

## Účtenky u pultu

Značka na velké objednávce i na malém lístku pochází ze stejného hosta.
Číslo je skupina, písmeno její člen. Samostatné pití k jídlu má vlastní řadu
písmen. Výpočet v `ticket_rail.mark` nezávisí na pořadí ve frontě, stanici ani
na tom, který správce objednávku vidí. Účet za celou skupinu nese jen číslo.
V hospodě zůstane lístek hostovi přes další kola. Na čárky má místo pod
nápojem, nad trpělivostí. Rozdělanou zakázku posouvá níž i automatický výběr.

Do deseti lístků je vidět celá fronta. Nad deset je poslední spona pro
listování po devíti. Červené číslo stránky znamená čekající placení nebo
docházející trpělivost na jiné stránce. Po výběru se otevře list s hostem.
Na výčepu musí být celá páka pod lístky. Stojí-li myš při příchodu u
kraje, kamera počká s otáčením na pohyb. Lze rovnou použít klávesy.

Obrázky se přepisují jen po změně. Lišta přepočítá frontu 12× za sekundu,
pohyb a najetí myši sledují každý snímek. `podniky_shots --part=pour` kontroluje
zásah konkrétního lístku, změnu výběru a návrat k první objednávce.
`rail_check` vykreslí jen hospodu. Ověří dvanáct objednávek, listování,
skutečný zásah páky a čárku u dvanáctého hosta po vydání jednoho piva.

## Společná doprava a směny (16. 12.)

Čas práce podniku určuje `business_rules.shift_hours`. Nový člověk nastoupí
až další den. Do té doby denní směna v podniku otevřeném do 23 h zůstává
i večer. Staré příznaky absence se nečtou. `staff_rules.roster` spojuje obsluhu
a služebnu. Rozpis slouží i pro mzdy, Šéf98, ukazatel dne a obě strany v kooperaci.

Služební autobus přijede v 6.42. Kdo začíná později, čeká před služebnou
nebo u brány. `hands_commute` dopočítá cestu z času i po načtení hry. Při
odchodu ze služebny se ukládá skutečný čas a místo konce práce. Všichni čekají
na jediný večerní spoj. Odjíždí ve 20.55 nebo ve 23.55 podle poslední směny
a přesčasu na recepci.

U kempu není zastávka z mapy obcí. První bod je přímo u předních dveří
Karosy podle `road_south.bus_stop_pose` a rozměrů z `bus_model`. Za bránou se
chodí po kraji silnice, před nástupem se čeká ve dvojicích u přístřešku.
Pro služební spoj počítá `bus_line.plan` odjezd z Liblic zpětně od příjezdu
k bráně podle jízdní doby včetně zatáček. Lidé vystupují po otevření dveří
a nastoupí před jejich zavřením. Dobíhající hráč může pozdržet běžný spoj.
Služební jede podle rozpisu. Stávající lampa zůstane při ranním výstupu
rozsvícená. Při nástupu a výstupu nebliká.
Při změnách ověřit `staff_check` a `provoz_check --part=boss`, který v postaveném
kempu hlídá dveře, rozestupy i časy před a po odjezdu. Skutečné pohledy
ze zastávky pořídí `provoz_check --part=bus`.

## Obsluha a předání směně (16. 12.)

- Na lístku je počet hotových položek a zaškrtnuté suroviny. Spodní proužek
  ukazuje jeden krok. Tab přednostně přejde na doporučenou volnou stanici
  v téže místnosti. Čísla a Q/E dál fungují přímo. Zelená pod záložkou značí
  zaměstnance. Mezerník nebo Enter vydá hotovou objednávku.
- U výčepu stačí držet páku, poměr piva a pěny vychází z lístku. Svislým
  pohybem přebírá hráč páku ručně. Po naplnění je krátká rezerva pro puštění.
  Účtenka ukáže čekání, přesnost, hodnocení, částku a dýško.
- Na grilu má každá porce vlastní časovač. `bistro_rules.grill_next` vybírá
  nejdřív nejohroženější zachranitelnou porci pro nápovědu i obsluhu. Směna
  nechá hráči obsazené místo. Když odejde, může kolega rovnou otočit nebo
  sundat jeho klobásu bez druhého odběru ze skladu.
- Výdej kontroluje přesnou skladbu. Klik na talíř vrátí poslední přísadu
  i s kvalitou. Chléb se odečte až při zazvonění. Stav rozdělaného talíře
  pro druhého hráče se přenáší zvlášť od stavu kuchyně.
- Máslo na kukuřici lze rozetřít tahem nebo dvěma kliknutími. Pokladna při
  podržení vrací drobné nejvýš do přesné částky. Boty v kuželně lze vybrat
  v libovolném pořadí podle požadovaných velikostí.
- Zásoby objednává správce nebo zakoupený AutoRestock (viz `pc.md`).
  Zaměstnanci donesou dodávku od závory i při ručním objednávání.

Testy `podniky_check`, `pub_check`, `stand_check`, `jednota_check` a
`podniky_coop`. V kooperaci se pro test polévky musí najít návštěva se
skutečným lístkem na polévku. Základní klobásu nelze skrýt pomocí `menu_off`.
Snímky výčepu pořídí `podniky_shots --part=pour`.

## Lahůdky v Jednotě (17. 12.)

- Klik nožem ukrojí jeden plátek na váhu. Podržení krájí dál a zastaví se
  v zeleném pásmu (±5 %, `jednota_rules.DELI_GREEN`). Krájí se z načatého kila
  (`site.cut`), nové kilo ubere ze skladu jedno balení. Plátek z váhy jde
  zpátky do kila (`jednota.put_back_slices`), stejně jako rozdělaný balíček
  při odchodu od pultu.
- Ukazatel zásob sčítá zavřená kila a načatý kus (`jednota.deli_available`).
  Celá kila ukazuje v kg, zbytek přesně v g. Červeně je označená surovina,
  která došla nebo už nevystačí na některou objednávku. Pro daný lístek se
  počítají i jeho plátky na váze. Společnou mez pro zabalení i přijetí
  objednávky určuje `jednota_rules.enough_for_parcel`.
- Obsluha i výchozí výběr hráče přeskočí nedostupné zboží a vezmou nejstarší
  splnitelnou objednávku. Původní lístek zůstane na liště s červenou gramáží.
  Ručně ho lze vybrat a zkontrolovat. Dokud zboží nestačí, nůž nezačne řezat.
  `jednota_check` ověřuje hranici 134 a 135 gramů u požadovaných patnácti deka.
- Váha, lístek i pokladna počítají celé gramy (`deli_difference`,
  `deli_price`). Balit jde až od −10 %, kratší balíček zákazník vrátí
  rozbalený. ROZBALIT vrátí papír bez nového krájení. Rozdělaný balíček patří
  jednomu lístku, jiný lístek ho nepřebere.
- Kdo čeká na balíček, stojí u váhy (`jednota_layout.DELI_QUEUE`) a k pokladně
  jde až s balíčkem v košíku (`jednota.waits_for_parcel`), takže mu pokladní
  nemůže naúčtovat půlku nákupu. Čeká i s prázdným košíkem, když je v regálu
  vyprodáno. Po vypršení objednávky jde k pokladně jen se zbytkem nákupu.
  Pokud už nemá co platit, odejde a zklamání se započítá jen jednou.
- Balíček nese celý záznam `deli`. Vyzvednutí zboží z regálu (`picked`)
  a předání z váhy mohou od dvou správců přijít v opačném pořadí.
  `jednota._finish_basket` na obou stranách zařadí balíček právě jednou.
  Čekání u pokladny začíná pozdějším z obou časů.
- Co-op: plátky na váze, údaj váhy a balíček vidí ostatní v obchodě
  (`deli_station._coop_vars`, „sview“). Krájí a váží jen ten u pultu.
  Stejně se přenáší krabice na stole ve skladu (`store_station._work`, kdo
  přijde po něm, pokračuje se stejnou krabicí), krabice v ruce u regálu
  (`shelves_station._held_good` a obrázek jako nesená věc) a cigarety
  vyndané na pult u pokladny (`till_station._fetched`). Zbytek pokladny je
  sdílený stav obchodu.
- Testy `deli_check` (skutečný obchod, klik, podržení, vrácení, dva lístky),
  `jednota_check` (prázdný regál, vypršení objednávky, obě pořadí zpráv)
  a `jednota_coop` (hostitel vidí krabici druhého ve skladu a v ruce, druhý
  správce vidí krájení i balení a oba stejnou porci v nákupu po předání).
  Na PC s málem paměti lze dvojici spustit s `--headless`.

## Traps

- The Jednota tills count in game units. `digits` and `printed` in
  `jednota_station.gd` convert only for display. A held drawer slot
  repeats once the drag has stayed still for 0.43 s. Release must not
  add a second piece or ring the next basket. Compare `cashier_check`
  at 720p Czech and 1080p English with the camera over the real counter.
  On 4.7.1, the cold run with the deli loaded after the till kept scene
  resources at shutdown. Build the deli first and keep the layout order
  for the tabs.
- The pub's wall switch belongs to the building. `actions.biz_set_pub_light`
  writes `lights_off` in that site's books only when off. Existing saves default
  to on. Read it again on entry because all pubs share a service interior.
  A power cut leaves the switch alone. The room seen through the windows
  follows the shift, power and switch. The sign still follows last orders.
  Tests in `business_check` and `local_split_check --pub` cover both views.

- **At a station Space serves when pressed and leaves when held** (Richard 24. 11.:
  „podržením space odejdu z obsluhování… ale ne na stisknutí protože tím vydávám
  objednávku“): `station_hud.key_action` gives "serve" for the press and starts
  `_space_t`; held `HOLD_BACK_SEC` (0.6 s) the frame emits `back` (BACK fills along its foot
  meanwhile), and the place takes it as its Esc (the pub's rooms and the bowling alley close
  the station, the corn stand closes the stand). Enter only serves.

- **The look at a station stays where you put it, and goes with you to the next one**
  (Richard 24. 11.: „něco mi pak tahá pohled dolu. nech pohled volný!“, „při přechodu mezi
  stanicemi mi zachovej můj úhel“): the corn stand's peek (W up while held, back down to the
  work after) is gone, every station has the rooms' look (W and S tilt and it stays). A room
  steps up to a station through `STATION3D.step_to(host, cam, st, was)`: the station opens
  with the one it leaves' `look_angles()` and the camera goes to its `eye()` (the pose turned
  by that look), so nothing snaps when the look takes over. Into the corn stand from the camp
  the stand's camera walks from your own eyes (the camp camera, its fov) round the nearer end
  of the counter to the station (`stand_view._way_in`, WALK_PATH and its steps, `WALK_MPS`);
  it started from a set point out front and went through the counter in a third of a second.
  Test: `res://tools/stand_look.tscn` (the way in a picture every 0.3 s, W let go, Q/E, Space
  tapped and held).

- **One room a kind of place** (12. 11.): `interior_manager` keeps a `service_interior` for
  every kind (`service_interior.KINDS`: rest, pub, vecerka, staff, toilet, wash, generator,
  sewer; `profile_for(building type)`), each built once behind the loading bar, one a step
  (`room_jobs`, `_service_room(kind)`), registered as "service:<kind>" so the time, the
  weather and the power reach them all; `_service_interior` is the one in use, chosen at
  the door (`_use_service_room(type)`, before the walk up). One room for every kind was
  built anew at each switch between them (100-350 ms at the door; the walk in up to half a
  second). A tool that opens a business room directly selects it first
  (`_interior_manager._use_service_room('pub')`). A business's stations are made before its first
  door: a closed room looks every 2 s for the first business of its kind on the plan and
  makes the stations it lacks, one a frame (`_tick_prepare`, `_business_of_my_kind`,
  `_make_station`); the door finds them ("make up ..., round 1" 3-34 ms).

- **Business rooms** (`service_interior.gd`): the pub, the bistro and the Jednota change
  rooms only by their doors (`scripts/food/business_doors.gd`; `_build_business_doors`
  puts them in walls the layouts keep free: move a prop off a wall and check the door
  still fits). While a door walk runs it owns the camera (`_doors.walking()`). The work
  marks (`scripts/food/work_marks.gd`) read `business_runtime.waiting_at` and the site's
  books; a new counter game needs its job in `coop_job`, `COOP_JOB_SPOTS` and SPOTS.

- **How things move at a station** (22. 12. 2026, one for every place, `business/station3d.gd`):
  - *in the hand*: never `position = held_at(...)` for a thing you carry, but
    `hold(sprite, lift, weight)` every frame (`station_grip.gd`): it comes up from where it lay,
    goes after the pointer on a spring, leans back from its way and throws a shadow on the
    counter. A second picture of the same thing (the beer in the mug) goes on it by
    `GRIP.along(second, first, offset)`. A tool that is the hand's (the sponge, the foam knife)
    stays on `held_at`.
  - *set down*: `hop(sprite, bits)` as the state says it lies somewhere new; `put()` brings it
    there from the hand that let it go and gives as it lands. What lies on another sprite
    takes that one's `position`, not `put` (the food on a plate, `floor_station.gd`).
  - *what flies*: `burst(kind, px, lift, dir, share)` (`station_bits.gd` KINDS: splash, silk,
    leaf, salt, butter, beer, foam, suds, crumb, flour...); the other wardens get it as sync "sbit".
  - *steam and smoke*: `station_steam.gd` (`make`, `target`, `smoke`, `gust()`), wisps in the
    room's pixels; the small puff sprites read as grey balls.
  - *an empty place under the pointer* is lit round its edge (`_frame_mat`), never filled: the
    fill hid the cobs in the crate.
  - *the thing in the hand* is never lit as the next step (`show_hint` goes out while something
    is held): it hid what the bottle or the mug holds.
- **The pub's stations** (23. 12. 2026, `scripts/pub/`): the mug under the tap, its beer and its
  foam are three sprites moved as one; a full one served slides down the bar to its guest
  (`SLIDE_SEC`), so the harness waits for it. The knife is held with its handle to the right
  (`KNIFE_TURN`), clear of the head it cuts. The sink's water is one picture
  (`pub/sink_water.png`, `tools/artgen/sink_water.py`) over the rim's top: under 0.016 it is
  inside the rim and is not seen.
- **The Jednota, the bowling alley, the pub's games** (23. 12. 2026):
  - *the hand on a moving part*: `hand_anchor()` (this station's space) while the part is held or
    under the pointer: the crank and the lever in the cellar, the buffet's tap, the LUCKY 7's
    knob, the end of the salami. With the pointer the hand lets go of a lever halfway down.
  - *the arm in the way of what you watch* (the scale by the cutting board): `hand_left()`, the
    picture turned over and the arm up from the left.
  - *the price gun, a held box*: a thing the station draws all the while goes with the tool
    "fist"; in the hand it is drawn over the table (`no_depth_test`).
  - *a heavy thing* goes by `arc(a, b, k, height)` (slow off, slow down) and `gives(t)` as it
    lands; `hop_from(sprite, from, bits)` when it comes from somewhere else than the hand (the
    pack of cards, the open box).
  - *boxes keep their places* on the trolley and the packing table (`jednota_station.keep_order`):
    taking one does not shuffle the rest.
  - *the look*: the head does not start to turn while the pointer is over something to work
    with (`station3d._tick_look`): the pit fills the picture from side to side.
  - *the cards*: you sit at the second table's right-hand chair, who you play across from you
    (`service_life.CARDS_SEAT`; `call_to_cards(id)` brings them over); whoever has your chair
    stands by (`clear_of`, for a station another warden works too: `worked`). A guest's seat is
    picked by who they are and which visit, so it is the same on every machine.
- **The bistro's stations** (23. 12. 2026, the helpers are station3d's now):
  - *things that lie in a row* (the rack, the clean plates, the peeled potatoes, the tray):
    `rest_at(sprite, px, lift)` once in `_build`, then `show_row(id, row, n)`; the new ones land.
  - *a thing turned over*: `turning(thing, side)` (0..1) into `roll(sprite, k, height)`; the
    picture changes at the half, when its edge is to you.
  - *a moving part of the station's own picture* (the goulash, the drum, the cutter's lever, the
    water): cut out of it by `tools/artgen/bistro_parts.py`, laid over by `backdrop()`, which
    also keeps it out of the pointer's glow. The surface's own top is at about 0.01: lay a
    backdrop at 0.012 or higher, or it is not seen.
  - *a spoonful*: hand tool "ladle_full" and the carry with `"in_tool": true` (you see the
    ladle, the other wardens see the food).
- **The PDA's mark at a station** stands over the station's own bar: `pda.gd _bar_height()` asks
  the frame in the group `station_frame` for `bar_px()`, or it covers the BACK button.
- **The husking**: the cob lies stem left, tip right (`husk_station.across`), so the leaf bent
  from the stem to the fist (four pieces of its picture, `_show_peel`) stays clear of a hand
  that comes in from the right.

- **A station's hand** (`scripts/business/station_hands.gd`): made by station3d while a
  station is open, under the frame (layer 95; the stand's view is 94, its books 98). The
  station's member is `_hands_ui` (the stove has its own `_hand`, a sprite). Where a tool
  works is its picture's topmost end (`_tip_of`), or `ACT_TIPS` where the act picture works
  elsewhere (the brush on its side, the shaker turned over, the fist under what it holds).
  The hand goes every frame and only its pictures change twelve times a second. A station
  whose hand is on a thing that moves by itself (the tap's lever, the bottle, the keg's
  wheel, the foam knife) says where that is in `hand_anchor()` (its own space,
  `Vector3.INF` for the pointer).
  Its sleeve is `hands_lo/armst_<tool>.png` (docs/art.md). At the corn stand the bulb lights it
  (`corn_stand_life`, `Hands.glow`). Shot drivers move the pointer with
  `station.debug_mouse_to(design px)` (a warped mouse does not always reach the window
  in a test run: `station3d.debug_mouse`, read through `mouse_of`).

- **A pub bill lives fifteen game minutes** (`pub_rules.BILL_WAIT`; the clock runs about a
  minute a real second), then it is left on the bar or walked out on. A harness that jumps
  the clock to get one must wait for it (`["until", "<taproom>.bills(key).size() > 0"]`)
  and read it at once, on both machines (`tools/podniky_coop.gd`).

- **`pub_rules.tickets_for / more_rounds / bill_for` take `shut`** (last orders): the rail, the bills and the holds must agree on who is still coming for a round.

- **Render layer 1 << 14 is the corn stand's two back posts** (`stand_layout.BACK_LAYER`): every eye sees them but the stations', a hand from them.

## Rozhodnutí 24. 11. 2026: podniky postupně

Richard, 24. 11. 2026: „Pojď využít to že máme groka, a totálně prostě ještě obohatit hru… management u počítače je prostě suchej… bojim se že hospoda či bistro pořád nebudou vůbec dobře implementovaný a promyšlený… v bistru je toho prostě strašně moc… přijdu a pálí se guláš a ani nevim proč, u nandavání mi chyběj věci a nevim k čemu… Co tam dát nejdřív jedno basic jídlo a pak to přidávat postupně? za peníze upgrady? to samý hospoda a kuželkárna případně? tam ani nevim jeslti občerstvení funguje“

Kolo 1 (otázka → odpověď doslova):
- *Bistro: dnes má od začátku 9 stanic a hosté objednávají všechno. Jak má nové bistro začít?*
  „Jedno jídlo, menu za peníze“: nové bistro umí jedno jednoduché jídlo na 2–3 stanicích; další
  jídla kupuješ do menu (v knize bistra nebo v programu na PC); každé přinese svoje stanice a hosté
  objednávají jen to, co je v menu.
- *Hospoda a kuželna: mají jít stejnou cestou?* „Ano, od základu“: hospoda začne jen čepovaným pivem
  (sud a výčep); rum, kofola, myčka a hry se dokupují. Kuželna začne drahami a bufet je upgrade,
  který spolehlivě funguje.

Kolo 2:
- *Bistro od jednoho jídla: které má být to první?* „Klobása z grilu“: gril a výdej, 2 stanice,
  klobása s hořčicí a chlebem; menu se pak dokupuje od nejjednoduššího: polévka a lahve na bufetu,
  guláš s knedlíkem, nakonec hranolky a smažák se sklepem.
- *Kde se kupují další jídla do menu bistra, pití a hry v hospodě a bufet v kuželně?* „Kniha na pultu
  i PC“: v knize podniku na pultu přibude záložka Menu s věcmi ke koupi; stejný seznam v programu
  podniku na PC v recepci (Boss 98); koupíš tam, kde zrovna jsi.

Hotovo 24. 11.: řádek `business_rules.MENU` má čtvrtý údaj, cenu (0 = podnik ho má od začátku).
Nový podnik má v knize `menu_bought: []`, takže bistro umí jen klobásu, hospoda jen čepované pivo
a kuželna jen dráhy. Koupě jde přes `actions.biz_buy_menu` (peníze, kniha, v co-opu `menu_buy`
přes `_biz_tell`), smažák až po hranolkách (`MENU_NEEDS`). Hosté objednávají jen to, co je
`menu_on` (koupené a zaškrtnuté). Stanice podniku má v layoutu `"menu"` (jídla, která dělá) nebo
`"gear"` (vybavení) a `business_rules.station_open` rozhoduje, jestli má záložku a jde k ní
přistoupit: v bistru gril (klobása), polévka (polévka a lahve), hrnec (guláš), sporák a brambory
(hranolky, smažák), obalování (smažák); v kuželně bufet; v hospodě LUCKY 7, šipky a karty jako
vybavení (`PUB_GAMES`, hosté hrají jen to, co hospoda má). Na výdeji v bistru je tatarka jen
s hranolkami nebo smažákem a cibule jen s gulášem. Kupuje se v knize na pultu (záložka MENU:
nekoupený řádek má cenu, klik ho koupí) i v Boss 98 (podnik → Menu: cena a Koupit). Kniha
uložená před 24. 11. (bez `menu_bought`) má všechno, co prodávala, koupené a stará hospoda má
svoje hry (`actions._biz_upgrade`). Testy: `business_check` (koupě, pořadí, peníze, stará kniha),
`pub_check`, `podniky_check`; obrazem `provoz_check --part=boss` a `bowling_shots` (bufet zavřený,
po koupi objednávka od dráhy, natočit, podat).

## Rozhodnutí 25. 11. 2026: co-op u stanic a věci na pultu stánku

- Richardova poznámka: „nevidím jak COOP hráči připravují kukuřici, nevidím ho vedle sebe, jak se jím tam hýbe pod rukama (vše co vidí jeden hráč musí vidět i ostatní)“.
- Otázka: stanice si rozdělanou práci drží lokálně, ve všech podnicích. Odpověď: **„Všechny podniky“** (jeden společný mechanismus pro stanice všech podniků, rozdělaná práce i věc v ruce se posílá ostatním).
- Poznámka: „všechny předměty na pultu s kukuřicí převést z 2D textury na 3D sprites co tam stojí, podobně jako když se kukuřice vaří“. Otázka na obrázky, odpověď: **„Grok, nejdřív vzorek“** (každá věc zvlášť šikmo shora, vzorek ke schválení, pult s čistou deskou).

## Rozhodnutí 25. 11. 2026: dodávka zboží a nástup zaměstnance

Z rozhodnutí 24. 11. (docs/pc.md, kolo 2: „objednávka přijede dodávkou a vykládá se před podnikem…
nový zaměstnanec přijede autobusem a dojde do práce“) se Richard 25. 11. vybíral z otázek
(otázka → odpověď doslova):
- *Dodávka zboží: kdo krabice odnese dovnitř a kdy je zboží na regálu?* „Pomocník podniku, jinak ty“:
  dodávka zastaví u podniku a vyloží krabice před dveře; odnese je zaměstnanec podniku, bez něj je
  odneseš ty (klikneš na krabici); na regálu je zboží až po odnesení.
- *Nový zaměstnanec najatý v Boss 98: jak má nastoupit?* „Ranním autobusem“: najmeš ho dnes, přijede
  zítra ranním autobusem k zastávce u brány, dojde do práce a od té chvíle pracuje.
- *Vzorky* (dělník na staveništi, máslenka na pultu stánku): „Obojí OK“, dodělat ve stejném stylu.

Kolo 2 (25. 11. večer, architektura: dodávka do kempu nevjede, kemp nemá silnice):
- *Jak postavit dodávku?* „Krabice u závory“: dodávka zastaví za závorou jako dnes, řidič složí
  krabice na paletu u brány, podepisování na recepci odpadne; pomocník podniku nebo hráč je
  odnese do podniku, na regálu jsou po odnesení.
- *Co dělat jako první?* „Dodávky a nástup autobusem“.

Hotovo 25. 11. (věci na pultu stánku): pult má holou desku (`corn/st_counter_bare.png`, Grok) a
věci jsou sprity od Groka (`corn/prop_*.png`, `tools/artgen/corn_props_art.py`, řádky
`prompts_corn_props.tsv`): hrnec a prkénko leží na desce (6 mm nad ní, při 2 mm je deska
zakryla), protože se do nich kladou klasy; máslenka, slánka, ubrousky a kasička stojí a jsou
nakloněné k oku jako ležící klas (`corn_station.standing`), takže se při rozhlížení hýbou jako
věci. Klikací místa (`BUTTER`, `SALT`, `NAPKINS`, `CASH`) zůstala, kde byla. Ubrousek v ruce je
obrázek hromádky ubrousků. Snímky `tools/stand_look.tscn`.

Hotovo 25. 11. (krabice od dodávky, kolo 2): dodávka stojí za závorou jako dřív, řidič dojde
k paletě kousek za závorou vedle cesty (`business/delivery_pallet.gd`, `spot`), 6 herních minut
skládá krabice (`delivery_driver.UNLOAD_MIN`) a pak je událost hotová (`day_events.sign_delivery`
→ `actions.biz_unload`): každá objednávka je krabice pro svůj podnik v `biz["boxes"]` ({id, key,
goods, by, at, t0}), na regálu zatím nic. Podpis na recepci (složka na stole, close-up
`delivery_closeup.gd`, řidič u pultu) je pryč, dodávka už nikdy „neodjede bez podpisu“. Krabice
nosí: pomocník podniku ve službě (hostitel mu přidělí volnou krabici na paletě, jednu na podnik
naráz, `biz_box_carry("s<slug>", t0)`; `hands_commute.gd` kreslí jeho cestu k paletě a zpět s
krabicí v náručí na každém stroji z `t0`, mezitím není u pultu; po návratu `biz_box_in`), jinak
hráč: E na krabici ji vezme do náruče (`ambient/carry.gd`, ruce `carry_box`, pomalejší chůze),
u jejího podniku E odnese dovnitř (zboží na regálu), jinde ji E položí (leží tam), u palety ji
vrátí na paletu. Zvuky krabice ElevenLabs (`assets/sfx/world/box_lift/down.mp3`). V co-opu jsou
krabice ve stavu podniků hostitele (puls), co udělá druhý, jde hostiteli (`_biz_tell`
"box_carry", "box_down", "box_in"); cizí krabici v náručí vzít nejde. Sandbox bez denních
událostí dál dostane zboží rovnou na regály (`biz_receive`). Testy `box_check`,
`python godot/tools/box_coop.py`, obrazem `tools/van_check.tscn`.
Plaketa vpravo „Krabice“ (`trouble_board._box_rows`, ikona `trouble_crate`): kolik krabic nikdo
nemá v náručí, s tváří pomocníka, který je zrovna nese. Krabice u závory se počítají jako „na
objednávce“ (`business_runtime.on_order`), takže plaketa docházejícího zboží nesvítí, dokud zboží
leží u závory.

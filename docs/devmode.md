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

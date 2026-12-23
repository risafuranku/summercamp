# DESIGN.md — Cursed Camp Manager Simulator

*Status snapshot: 2026-10-16*

How the game is meant to feel and the rules that produce it. For what exists today see
[PRODUCT.md](PRODUCT.md); for wiring see [ARCHITECTURE.md](ARCHITECTURE.md).

---

## 1. The idea

Aunt Vera's old camp is yours now: the family camp at the reservoir, shut since last summer
(after your uncle went), and Agrostroj Hlubocany wants the land for a feed mill. The
district inspects on 19 October; if the camp is not open and paying by then, the land is
sold. So you have a month, the autumn of 1998 (19 September to 19 October: the golden end of summer, the leaves, the fog and rain of October, bare trees and the first snow on the last nights). Vera is not coming back to run it; she writes from her sister's in Pelhrimov, tips and warnings, and the
curse is only ever hinted at (the count at night, the shoe, the uncle). By day it is a pleasant, slightly fiddly tycoon you play
on the reception PC. At 20:00 the PC locks and the consequences of your day walk around
outside in the dark, and you have to go out there with a flashlight.

Every management choice has a horror price, and the player can see the exchange rate
before paying it. That is the load-bearing idea; any new system feeds it or stays out of
its way.

```
accept booking -> +income -> +guests of an archetype
                                   |   (unhappy guests count double)
                                   v
                     night odds for that archetype's enemy
                                   |
              one guest of that kind turns into it for the night
```

## 2. Tone: the found CD

- **Serious product of 1996.** Build-engine look (low-res 3D, 256-colour shade-ramp
  palette, Duke3D/Redneck Rampage status bar), a Win95 terminal, dry administrative
  writing. It should feel competent and real, never parody.
- **Something is wrong with it.** Small, quiet, deniable details that make you wonder who
  made this and why: one guest too many on the Builder map, standing still at the edge,
  facing the office; staff procedures that end "Incidents are not to be reported"; the
  HUD face that widens its eyes; a red haze that "is not weather". Rules for them:
  - rare, short, never explained, never a jumpscare;
  - never indistinguishable from a bug: they are *specific* (a person, a sentence, a
    look), not glitches in numbers the player relies on;
  - they belong to the world (diegetic) rather than to a UI flourish.
- **Atmosphere is the product.** Dusk sky, crickets, the radio from the reception audible
  across the field, rain on the roof. A standing-still player should feel the place is
  alive and slightly watching.
- **The details we have** (each used once, or rarely): the extra guest on the Builder map;
  the insects falling silent before you see anything; the HUD face glancing at what is
  behind you (and, on some still nights, at nothing); the radio drifting onto a station that
  plays a music-box phrase and then one pip per guest, plus one; the 03:00 night log
  stamped with tomorrow's date, reporting the operator asleep at the desk; a sleeping
  stay with no booking at the bottom of GuestRack; Vera's mails knowing where your socks
  are. Checked by `tools/uncanny_check.tscn`.
- **The radio is a readable tell, not a detail.** It reads the NIGHT RISK lamps, the hour,
  what is out tonight and how close it is (`scripts/radio/radio_dread.gd`), so it gets
  worse exactly when the night does: by day a skip or a sag at most; then static under the
  songs, another station bleeding through, the dial drifting onto the OK 76 buzz with a
  bird or a knock on the frequency; at its worst, between songs, the transmitter reads its
  code words in Czech (tonight's word names what is coming, then the guests, plus one).
  With something close it drops to a dead carrier. Its broadcasts are Czech by design,
  like the songs: the station is a place, not UI. Checked by `tools/radio_dread_check.gd`
  and `tools/radio_game_check.tscn`.

## 3. The first hour

A new camp starts at the desk in the reception, the computer already booting. Two mails:
Nela's, and Vera's "The camp is yours now" (the land, Agrostroj, the nineteenth, where to
start). It carries the links to Builder 98 and GuestRack (a click installs them, as
the button on their tab does); CampStat is on the panel already. Little mail after that: the checklist
(`scripts/quest_manager.gd`) sends only "The book" and "Tonight", and the story pool is
the camp and its people, not system notices.

Outside, the old cabin by the office (`main._place_ruined_cabin`) is the first job and the
lesson in how a room works: boarded up, weeds up the walls, roof sheets in the grass, its
condition at the bottom (broken: hold R to patch it up, as any building), and inside every
mess there is (`mess_rules` derelict pool) and the bed to make. It takes no bookings until
it is patched up (`GuestManager.get_bed_metrics`), so the first requests come when the camp
is open. Then the programs, new lodging, the toilet block, Mirek's booking and the desk.
A title card (THE CAMP, DAY 1) marks the first step outside. From then on the day is split
between the screen and the place.

The first night is quiet: nothing has been in the camp long enough to bring anything, and
there are no night jobs (`main.QUIET_NIGHTS`). Vera's 20:06 mail says so and sends you to
the room behind the office.

## 3c. The office and the back room

The reception is a place, not only a desk (`scripts/reception/`). Everything usable glints
under the cursor (pixel glints, `materials/hover_glint.gdshader`) and the cursor is your
gloved hand (`scripts/ui/hand_cursor.gd`): a carved arrow, the pointing finger over things,
the flat palm at doors, the fist while you hold a job.

The building stands with its door and the office window to the gate lane (the user,
4. 11.): in from the barrier you come straight up to its door, and the arrivals queue
along the lane beside it. The office has a second, smaller window in its right wall by
the stove, where the key board hung (the keys, the certificate over them and the
diplomas under them moved a step toward the counter): it looks out of the building's end
into the camp, has its own floral curtain, and from the camp it shows the lit office like
the front one.

- **The phone** on the counter opens a DOS-style close-up (`scripts/closeup/`): lift the
  handset, dial, hear it ring. Who answers is `phone_book.gd`: the numbers are the ones on
  the noticeboard (Vera's notes, held up to read in their own close-up). The electrician
  Novotny comes when you ring him and only then: his van on the gate road, his torch, the
  generator, the fee (double after nine).
  Other numbers are the world: the district, Jednota, the pub, the police who say lock
  the door, the talking clock, Vera's answering machine (it changes after three bad
  nights), and the lake keeper's crossed-out number, which after 23:00 is picked up once.
- **The second monitor** (the user 21. 10.): bought from a small page the curious find and
  the hasty do not (a grey line at the foot of the bazaar's page, or a search), brought by
  the post a few hours later, signed for by hand (the signature is drawn, not clicked) and
  the parcel taken with one click. Its point is play, not a number: Builder's map left on
  one screen all day while the mail, the reviews or a job run on the other. One program
  per screen, a program never on both (picking it on the other swaps them); the keys are
  the screen's you look at; A and D turn you, one press each (D held was tiring). The
  dealer's line about monitors "seeing things" at night is all the uncanny there is to it.
- **The back room** through the door in the office's left wall: your bed, the little
  set (the programme, the test card and its tone after midnight), the VFD alarm clock.
  Sleep is only at night and only while nothing is out there (`camp_office.sleep_refusal`):
  you lie down, watch the set, your eyes close, the night passes in quarter hours (so
  the jobs, the dawn and the bills happen in order) and the alarm wakes you at 06:30.

## 3b. Daily rhythm

One in-game day = about 19 real minutes (1 real second = 1.25 game minutes,
`BalanceConfig.GAME_MINUTES_PER_SECOND`; 1.0 was too slow, 1.5 a touch quick). The night is ~8.

| Time | Phase | The player |
| --- | --- | --- |
| 06:30 | Day | Builder unlocked; bookings, building, upkeep, talking to guests |
| 18:00 | Evening | last building window; guests drift back |
| 19:30 | | lamps come on; the torch's cell starts to drain (the torch is yours to switch, day or night) |
| 20:00 | Night | Builder locks; bills are issued; the night roll happens |
| ~22:40-02:20 | | archetype trouble windows; enemies active |
| 06:30 | | enemies leave; battery recharged; reviews, consequences |

## 4. Guests and the booking puzzle

Six archetypes, with different needs (`core/systems/guest_needs_system.gd`):

| Archetype | Pays/day | Wants | Brings at night |
| --- | --- | --- | --- |
| Quiet Guy | 70 | hygiene, safety, the bonfire, food | **Silent Man** |
| Drunk | 120 | the pub, the shop, fun; needs toilets often | **The Tourist** |
| Cheap Chick | 190 | showers, the lake slide, comfort | **The Girl** |
| Tramps | 55 | the bonfire, the pub, fun; barely wash, sleep anywhere | **The Whistler** |
| Family | 150 | everything at once: food, toilets, the field, the slide, safety | **The Boy** (§5a.2) |
| Mushroom Pickers | 90 | sleep, food, the shop; quiet; up at four | **The Granny** (§5a.4) |

- **The booking form** (24. 11., drawn anew 22. 12.: `scripts/os98/apps/booking_card.gd`,
  filled by `mail_app._booking`): the party as figures (one a guest up to four, else one and
  "x7"; the family's picture is the whole of it), who and what kind, the hour they will really
  come (`guest_manager.expected_arrival`; the 380's picture when they come on it); a leaf of
  the calendar for every night; their beds green out of the free ones, the missing ones red;
  what the kind likes most (`GuestNeedsSystem` likes 1.3 and over, at most four) as the
  Builder's pictures with a tick or a cross (a tooltip names it); NIGHT RISK in the status
  bar's own lamps, a plus on what this party adds (`night_roll.lamps_with`), and how many
  parties of the kind there would be; the price. Accept (Enter) and Refuse stamp it with the
  desk's stamp, and 0.85 s later the next unanswered booking opens by itself. CampMail opens
  on the first one. In the list a booking is its kind, beds and nights, with a tick once
  answered.
- **The hour in the letter is the hour they come** (22. 12.): a letter asks for 120-170 minutes
  after the hour it was written in; answered with less than an hour to go, an hour or two from
  then; never at night. Until then the letters said any hour and nobody kept to it.
- **Names** (22. 12., `scripts/guest_names.gd`): Czech as they are written, in both languages,
  a woman with a woman's surname. The identity card says the name the booking was signed with,
  without the marks, and so do the mail addresses.
- **The tempting big party** (24. 11., `email_manager.TEMPTING`): from day 2, 12 % of the
  drunks', cheap chicks' and tramps' letters (when the beds are there): a stag do of 7-8, a
  hen party of 7-8, a whole tramp settlement of 8-10 for half as much again a head, with its
  own letter. Seven of a kind is the medium pressure: the money comes with a hard night. The
  card's price is gold; the letter says nothing of the risk.
- Per-archetype pressure curve: one guest of a kind is safe; tiny at 2, small from 3, medium
  from 7, large from 11, guaranteed at 15 (repeats). Unhappy guests count double. (It
  was 3 safe until the 2026-10-09 playtest: two full cabins and nothing ever happened.)
- The puzzle: a wide mixed camp spreads the odds but needs more kinds of facilities;
  taking the first booking that arrives fills the camp with whoever wrote first. Lazy
  booking makes a hard night; deliberate booking (mix + the right facilities, so nobody
  is unhappy) makes a quiet one.
- The inbox follows the camp: every free bed is a chance that someone finds it. Bookings
  arrive 07:00-20:00; a tent or two hear from two or three parties on day 1, thirty empty
  beds from about ten and are mostly full by the second evening; more as the week goes on,
  the stars pulling it up or down; a few letters wait unanswered at most (more with more
  free beds), and a full camp gets one now and then to turn down. (Until 2. 11. it was
  about three on day 1 whatever stood: "I build lots of tents and cabins, the camp is
  empty and nobody comes.") Spam now and then. At night at most
  one false alarm (a relay test, a wrong number), and the belt pager beeps for every
  new mail while you are out: you go to the office not knowing which kind it is.
- Guests mostly keep to themselves: a third are out in the open by day; the rest rest
  in their lodging, stand at the lake or walk out of the camp by the gate road, the
  forest edges or the lake path for hours. Twenty guests, and where is everybody?
- **Arrival.** Accepting a booking does not put anyone in the camp. The party is on the
  road for an hour or two (ARRIVALS in the HUD counts down), then stands outside the
  barrier at the gatehouse; it lifts and they walk up the gate lane to the reception's
  door beside it and queue along the lane. The player checks them in at the desk, by hand, the way Papers Please did
  it: their card and booking into the register, the right key out of the drawer under the counter (only for a
  room that is made up), the stamp, the papers back. Until then they wait, grumble after
  ~45 minutes and drive off after ~2.5 hours with a one-star review; stamped REFUSED they
  go at once and say so. Time at the desk sours the mood they arrive with. Late at
  night someone unbooked may stand at the counter; his card is wrong. Write him in and
  the nights get worse.
- **Rooms.** A new tent or cabin is *unprepared*; when its last guests leave it is
  *dirty*. Either way you go in and do it by hand: look at the mess (it glows under the
  cursor), hold the mouse, hear the work, see it change. The bed is always there; the
  rest is a new mess every time (`core/systems/mess_rules.gd`): a seed and a level, so
  the bottles are somewhere else each time and how bad it is depends on who stayed.
  A new room has only the builders' sawdust and wrappers; a quiet pensioner leaves a
  couple of things; three lads after three nights leave cans, sick and cigarette ends
  all over the room and the bathroom (toilet, sink, floor). Families leave toys and
  food, tramps ash and tent pegs, pickers rotten mushrooms.
  The checklist in the corner says what is left. An upgrade brings new furniture: the
  empty room needs making up again. Rules: `core/systems/room_rules.gd`.
- So five booked parties at the gate and five unmade cabins is a real rush: that is the
  warden's job, and it is the day's main loop next to the Builder.
- Facilities can be closed by circumstance: no power (unpaid bill), broken sewer, rain
  (outdoor attractions), a breakdown. Closed facilities make unhappy guests.

## 5. Night: the enemies

*Reworked 2026-10-18 with the user: simpler rules, every enemy worked out to the end;
18+, the most nerve-racking thing we can make.*

**A guest turns.** Each night one guest of a kind may turn into that kind's thing (the
forecast as before: the more of one kind, the unhappier, the likelier). It is that guest,
by name, from their own bed (`main._pick_turned_guest`), and the first time you see it
far off it still wears their clothes. Get through the night and they come out of their
room in the morning, remembering nothing; let it get you and they are gone by morning,
their bed not slept in, their things in the lost and found (`main._claim_turned_guests`,
`GuestManager.vanish_guest`). Several kinds can turn on the same night: their counters
contradict each other, which is the price of a camp booked without thought. (The
Antlered Man, who came for two kinds at once, is gone.)

**One grammar for all of them**, so players learn it, each with its own counter:
omen (far, unmistakably this one) -> approach (the tell grows, sound layers, the insects
stop) -> test (it tries its trick; you answer with the counter) -> strike (you did not:
the close-up of what the guest has become, the hit, the screen) -> gone (a trace left
behind; the next loop comes sooner and harder). The guest mutates through the night in
stages (whole art per stage, Loab-like nightmare, never cheap gore), farther ones first.

**The screen goes wrong** when something is near (`scripts/night/nightmare_fx.gd`, shared
by all): grain, the colour bleeding apart and draining to rust as it comes closer; on a
strike the frame stops, a face for a few frames, tears and split channels, red, a ring in
the ears with the world muffled under it.

All of them: forecast before encountered (night risk, then its sound on first sign);
avoidable by attention (each has a tell and a counter); bodies are lit by the scene, so
in the dark they exist only where the flashlight or a lamp touches them, and their
**eyes** (below) are what you see of them in the dark.

**No text at night** (Richard, 20. 10.: it kills the vibe). No line on the screen says
what is out there or what just happened: no "somebody is whistling", no "he was right
behind you". The sounds, the eyes, the sixth sense and the HUD face say it. (The brains
still call `_announce`/`_feed`; main keeps the line for the log, `last_enemy_line`.) In
co-op a warden who is hit cries out, a real call far off from where they are, not a line.

**Every enemy has its own eyes** (`scripts/enemies/enemy_eyes.gd`, STYLES): two small
glowing points in the world, in whole game pixels, the shape near and a point far off
(never under two game pixels, two always apart), only while it is in the dark and in
your line of sight; a torch on them makes them flare. They are in the world, so they show
through a cabin's window and the other wardens see them. You know what it is before you
know where it is:

| Enemy | Eyes |
| --- | --- |
| Silent Man | his glasses: two round lenses glinting a dull yellow, nothing behind them, a little too far apart, never blinking; now and then a light runs over the glass, one lens then the other. They sit on his glasses in every piece of art (tilted with his head) and flare white in your torch before he comes apart |
| The Photographer | no eyes (his own chest lamp lights his face; 21. 10.: no ring over it): the red lamp of his camera, a point where the camera is in each pose, blinking; your torch on it, the lens throws it back white |
| The Girl | her eyeshine: two pale points, each blinking on its own, one a little higher, only where the torch points but does not reach (to 45 m); nearer, bigger and wider apart (her face stretching). The terror pass (20. 10.): when your torch dies near her she takes her step in that dark and you see her eyes there, nearer; under a lamp she goes round the edge of its light towards your back; the drone and the heart as she comes; while you hold her, for two frames now and then her head is upside down on her neck; far off, her laugh slowed into something low. **Her strike** (4.5 s, nothing you can do): she lunges out of the dark, claws at the lens; her hands close round your head and pull you to the drooling grin; her head snaps all the way over; her face splits down the middle, the inside and rows of teeth between the halves; the rings of teeth come over you (the bite, red, blood running down the lens); black, your heart stops, only the ring and her chewing; you come to on the ground, the picture on its side, and she stands out there with her head upside down and red eyes, laughing slowed down; a blink and her upside-down face is in yours. The cursed pass (20. 10.): her eye an inch from yours before the lunge; after the bite she drags you along the ground by the head, in jerks; under a lamp, after a while, a ring of her eyes opens all round the edge of the light, one pair after another, giggles over each other, a flash of dozens of her standing in the trees, then all of them go out but one, behind you; far off, found again, she stands upside down (hanging from nothing) or far too tall; close and unseen, her teeth chattering; found nearer, two frames of the face she pretends with (a smile ear to ear); for forty seconds after she has had you, her face for a frame now and then, even with her gone. **Indoors** she cannot hurt you and wants you out: her humming through the wall; heels going round outside; a giggle and three slow knocks; her at the window you look at, pressed to the glass, her eyes lit, two frames of the smile; her teeth chattering behind the wall; then a guest's night instead (a Cheap Chick first). Out again, she begins far off |
| The Antlered Man | deer eyeshine in the skull's sockets, pale green, high, far apart; both go out together now and then |
| The Granny | two points low in her bent face while she picks, nothing; when she straightens up, high and still, looking at you |
| The Boy | none: a child hiding. His voice at your ear is how you find him; his face is what you get for looking |
| The Whistler | not on his body while the music plays (it is thrown, from somewhere else): two pale slits where he really stands, a little while after the music stops |

| Enemy | From | Tell | Counter | Punishes |
| --- | --- | --- | --- | --- |
| Silent Man | Quiet Guy | footsteps on the gravel behind you, closer each time, stopping when you stop; a whisper at your ear | turn round and put light on him; under a lamp he will not come nearer; at the whisper, turn round at once | standing still in the dark |
| The Photographer | Drunk | always there: he hums wherever he is, a weak lamp on his chest strap and the camera's red standby blink; he walks from spot to spot in plain view (steps, the film wound on as he stops), raises the camera, the focus beeps speed up, the flash whines (~2-3 s); a shot every 7-10 s | turn your back or get behind something before the flash; indoors draw the curtains (every building's windows look out for real, scripts/ui/window_portal.gd) | looking at him when it fires, or an open window you can see when he fires through it: a lot of health (16-26), a white blast, ringing ears, his face burnt in (lenses grown into the sockets, or peeling like a wet print); the picture is real: it slides in at the corner and develops, you from his lens (every third, him right behind you in it); two hits and his neck is snapped, the head hanging off it sideways, the mouth stuffed with photographs, and he still aims; four and it has let go (the collar an empty stump, the head upside down at his belly, screaming); never still (frames cut from each pose: he breathes, his camera hands tremble, the broken neck sways and jerks with a snap, the head at his belly swings); broken, his tune gargles or comes muffled through paper, his breath rattles, the photographs rustle in his mouth, blood drips at his feet, he drags a foot, his flash sputters before it fires, he chuckles wet and spits a photo out; whole or not, out of your sight a shutter goes far off in the dark; three and he runs at you from behind, laughing, and fires at your ear; the last picture stops the frame, his lens-face comes at you in steps and your own face develops in the middle of the screen |
| The Girl | Cheap Chick | far off, eyeshine: where your torch points but does not reach, two small pale points where her eyes are, each blinking on its own; a woman humming; heels scurry on the gravel while you are not looking, and a sting when you find her again nearer; close, the torch dies in your hand for a moment by itself (her face is there for a frame, once a loop all of it) | she moves only while you do not see her, and in the dark you see her only in light (the torch on her, a lamp near her, or very close): keep her lit and in view, back to a lamp (she never steps into its light; stay under it ~18 s and she gives the loop up); never walk towards her (the torch dies more often, and in each dark she is a step nearer) | looking away, letting the light leave her; the torch drains five times over while it holds her; look away ~3.5 s and she may be right behind you when you turn (face to face, the jump: back off). Always the guest's own colours, only deformed (no flush on her cheeks): the guest -> a fixed smile, white points for eyes -> a scowl over a grin of small teeth, drool -> everything a third too long -> her back to you, face turned round -> her arms hanging to the ground; near, an arm reaching too far. Strike: you cannot look away; her drooling face, then stretched long, then the jaw dropped too far; the shriek in static; black and a ring. Leaves a red heel |
| The Whistler | Tramps | his guitar and his whistle out in the dark, a song at a time, nearer; the music stops dead in the middle of a bar | while he whistles, stand still; in the quiet, go, indoors best | making a noise while he listens: he comes at a run to where you were (§5a.3) |
| The Boy | Family | his father in your way in the dark asking after him; a child gone missing where the night's work is | each place's game, by its rules (§5a.2) | breaking the game's rule (in the corn: looking back at him) |
| The Granny | Mushroom Pickers | 02:30-06:00: her basket creaking, humming, her boots in the grass, her spores in the air; lamps going dark one by one; a ring of mushrooms coming up round the lodging she means to have; hidden, the eating, from the lodging and on the radio | keep moving (she always comes) and freeze when her back cracks and she straightens up; a lamp holds her a few seconds; kick her rings open; stay out there as the bait | letting her reach you, moving while she looks; hiding: your guests (§5a.4) |

### The nights follow on

The user, 7. 11.: "the first night the radio went straight to the hell waltz, a mad peak", "after it the nights were dull", then, of a ladder by the night's number: "it must not be scripted: it must unfold by the state of the guests, and still the nights must follow on". `core/systems/night_swell.gd` counts no nights. `swell` 0-1 is the fear the camp has worked up to, kept from night to night (`GameState.night_swell`). Each bad night it moves toward what the guests are like tonight (`reading`: how many, how unhappy, how many kinds, whom the night took), by 0.2 at most up and 0.1 at most down: a full camp cannot go from nothing to the worst at a stroke, a camp that has just emptied does not fall silent at one. The roll still says what the camp brings; the swell says how much of it the night may have: kinds at once, how hard, Silent Men, the radio's worst, the hells' splinters (from 0.45), the Antlered Man (from 0.7), the lamps. A small content camp settles low and stays gentle, a full miserable one climbs to the worst and stays there, one that is put right comes back down. What came last night comes first, and carries on while its guests are here; with nothing rolled and nothing the night before, the fear may still bring something (twice the swell, as a chance). The director starts each night further on by the swell.

### 5a. Outdoor hunters, indoor tormentors (the rule for every enemy)

An enemy is one of two kinds, so the night never stacks two deadly things in one place:

- **outdoor hunters** (the Silent Man, the Photographer, the Girl, the Whistler, the
  Granny) can hurt you only outside. Indoors they cannot reach you, and they know where you
  are: they work at getting you out (sounds at the walls, the door, the window) and, if
  you hide long enough, they take it out on the camp instead (a guest's night goes wrong:
  mood, the review, the camp's name). Hiding is safe and it costs.
- **indoor tormentors** (to come: the thing in the pipes is one already, in its own place)
  are dangerous only inside a building, and they are what makes a cabin no refuge.

The night's jobs (the breaker, the sewer, a lamp) and the pager pull you out regardless.
The director budgets the night so that at most one hunter presses on a warden at a time.
In co-op an enemy hunts one warden; what it does to make itself felt reaches only that
one; the other warden's light counts as light (watching each other's backs is the
counter for two). A joining machine runs no brains: the host sends where each enemy it may
feel is (`coop_night.get_presence`), and its insects fall silent and its HUD face looks
round as on the host's.

### 5a.1 The Silent Man in full (`scripts/enemies/silent_man_brain.gd`)

Often the first night's only enemy: the first meeting has to be the best scare of the
game, every time, and never scripted to a place.

- **Lurk**: you in light, he hums round a corner in the dark 7-13 m off, leaning out now
  and then. The light is safe and you still feel watched (a little of the sixth sense).
- **The stare** (half his lurks once you have met him): not round a corner but out in
  the open dark 9-15 m off, facing you, his glasses on you, motionless. Look away and
  back: he is a step nearer, his head a little further over, never into the light.
- **The glasses go out**: step out of the light and the humming stops and the two
  yellow lenses go dark, both at once: the only time they ever "blink". They stay dark
  till he has taken his first step. That is how you know he is coming.
- **The glint**: your torch beam far past where it lights anything (to ~45 m) catches
  his lenses; they swell and flash back at you, white (a low sting the first time each
  round). He is not lit, so he does not go: he is just standing there.
- **His head goes over**: the nearer he is, the more his glasses tilt; within a few
  metres it now and then cocks hard, near sideways. In the dark the eyes are all you see.
- **The first meeting** (once per camp, `director.ever["silent_man_met"]`): the first
  step out of the light, the humming stops and he is there in front of you at the edge
  of the light, caught mid-stride; look at him and he goes, look away and he is gone when
  you look back. The first time he reaches your neck you get longer to react, and he does
  not bite: he turns you round to him, face to face, the skin over his mouth tearing, and
  comes apart. No text says the rule: the turn itself teaches it.
- **The sixth sense** (`nightmare_fx.set_presence`): a pressure builds while you are out
  in the dark and he comes on, faster the closer he is; it drains in the light. You feel
  it as a drone in the ears that climbs (two low tones beating, a pressure whine), your
  heart (slow, then fast), the picture's edges closing in, banded, pulsing with the heart,
  the colour going to rust, the torch catching and stuttering in your hand. The insects
  fall silent and the HUD face looks round, as for every enemy. **The ears** (21. 10.,
  the user: "the whistling and hissing in a tight spot is good, work it out more"; the
  sixth sense, or your own wounds under about half health): the whine wanders in pitch
  and beats against a second tone, one ear louder, a sour third at the worst; the blood
  whooshes in your ears a moment after each heartbeat; a hiss under it; your own breath,
  faster, and a dry swallow; at the worst the ears give out for a moment (all sound
  gone) and pop back. The Photographer's ring after a flash beats and trembles too, the
  blast's crackle and hiss under it, one ear first.
- **At your neck**: the whisper, his breath, cloth, the frame stops for a beat, his hands
  come over your shoulder from the side he is on, and he holds you (half speed). Turn
  round (a light on him) or get away; else the catch (ear, above, turned round), and when
  it would be the last, his kill (strangled, the neck turned, the mouth).
  Worse (21. 10.): another catch, the cross (the sealed mouth splits in four on a
  throat of teeth, ring after ring, and comes over you); two more kills, inside (a second
  face pushes out through where his mouth should be, then his mouth opens round it and
  you) and the eyes (his thumbs over your eyes from behind, the picture dark from the
  edges in, red). Now and then only his neck comes round the corner, far too long; indoors
  he crosses the ceiling over you and stops right above. The burnt-in faces rotate.
- **Indoors** (an outdoor hunter; the user 21. 10.: "only scare you audio-visually now and
  then, watch you from afar through the window"): he does not try to get you out. Every
  half a minute or so a moment of him: mostly he is out there in the dark beyond a window
  of the room (curtain open), 15-24 m off on the line from your eye through the glass,
  still, only his glasses in the black; look away and when you look back he is nearer
  (twice at most), and after you have looked at him a while, or half a minute, he is not
  there; a drawn curtain takes him away. Between, seldom, a sound: one slow step on the
  gravel, his humming far off, a breath at the wall; late in his night (the night's, not
  the stay's: going in and out does not start him over) now and then his face over the
  ceiling, or he comes to the glass and taps (standing: a cabin's windows are set high,
  his glasses come to the middle of one; his face lit by the room's light falling out).
  The windows' `view` (the window's camera, your eye out in the camp: `photo_windows()`,
  in co-op sent with the warden's windows) places him. His sounds from out there come
  through the walls, muffled (`WORLD_SOUNDS.wall_bus`); the tap on the glass and the
  sting do not.

### 5a.3 The Whistler (Tramps; `scripts/enemies/whistler_brain.gd`)

The tramp turned (the user, 21. 10.: "staring into the soul, huba jak megafon"): his hat,
his flannel, the guitar on his back, a grey face with black eyes and the mouth gone into
a black horn like a megaphone's bell (Grok `whistler_t1`, `_sit`, `_face`). He hears and
does not see, and a night with him is musical chairs:

- **He whistles, you stand** (the user 7. 11.: "when you hear his whistling you must not
  move, and ideally hide somewhere indoors"): the campfire song on his guitar, whistled
  through the horn (`assets/sfx/npc/whistler/play_*`), out in the dark, and while it sounds he
  is listening: any move past a shuffle, on anything, and he has heard you. The first notes
  come up out of nothing (two seconds, a little over one on a heavy night): that is your
  time to stop. He comes nearer through the song, and from 16 m you can make him out.
- **The falter** (Richard 8. 11.: "absolutní polish ve stylu holky, tichomě"): a shuffle
  while he listens, slower than a step, and his song falters: the music gone in the middle of
  a note, his slits open where he stands, nothing. Stand, and he plays on; a shuffle more, or
  a step, and he has heard you. Once a song. How you move counts as your steps sound: crouched
  a step is still a step, on your belly an inch is a shuffle (`STANCE_NOISE`).
- **His strings** (Richard 8. 11.: "babce, fotografovi, pískačovi, rodince dej audiovizuály na
  úrovni pískače/holky"; each of the four has its own mark on the picture, `nightmare_fx.
  set_mark`, drawn in `materials/nightmare_screen.gdshader`, placed as the Girl's jamming is):
  six guitar strings stretched over the picture from where he is to you, a game pixel thick,
  in standing waves: up with his first notes, trembling with the song, dead still in the
  falter (a twang first), jangling at a run, gone with the song stopped dead. Follow them
  and you know where he is. In the ear their thin steel ring on his side, higher the nearer.
- **The hush**: while he listens the camp holds its breath with you (`nightmare_fx.set_hush`):
  the outdoors go down (an Amplify on OutdoorAmbience), your heart and blood come up in your
  ears (the sense's heart, no drone, no breath: you are holding it), your own steps are louder
  (`player_controller.step_boost_db`). The first notes bring it up: your time to stop.
- **The quiet**: a hand flat on the strings, the music stops dead, and if you stood through it,
  a moment of nothing at all, your heart too, then your breath out and the camp back
  (`hush_release`); his eyes a moment, two pale slits where he stands. Now you can move: 24
  seconds on a light night, 13 on a heavy one. Go. Indoors he cannot reach you, and when you
  come out he has gone off for a while.
- **He comes**: at a run to where he heard you, the guitar jangling; there he whistles again,
  the first notes short. A lamp's light: he stops at its edge and goes.
- **The strike, in steps** (as the Girl's, ~4 s): the string round your throat from behind
  (his hands and the string across the bottom of your view, Grok `whistler_garrote`), your
  head pulled back to the sky, choking; the string tightening, the edges going; his horn comes
  round to your ear from the side he is on (`whistler_face`) and his tune is whistled into it;
  the cut, red, down in the grass, black, and you come to on the ground with his song going
  off into the dark. When it would be the last, the string only tightens as it goes dark. The
  first in a camp (`director.ever["whistler_met"]`) lets you go: the tune in your ear, the
  string loose, him gone a while.
- **He leans in**: stood through three songs in the open, he walks right up to you and
  whistles into your ear. Stand it out and he goes for a minute; move and he has you.
- Heavy, a guest's voice calls for help out of the dark in the middle of a song, to make you
  move ("Správce! Pomoc! Tady!", "Pojď k ohni. Je tu teplo.").
- **The fire nobody lit** (medium on): a campfire out by the trees, him on a log by it
  playing in its light. Its light is not safe: go near and the fire dies and he is
  behind you.
- **Indoors**: now and then his song through the walls with him out there by a window of
  your room whose curtain is open, a shape in the dark (seen through it); when the song stops
  his slits are there a moment. Walk about the room while he plays and the song stops dead, and
  a moment later he is at the glass, his horn to it, whistling in, his slits there. Hidden 80 s
  in his night and he plays to a Tramp's tent instead (a guest's night, its review).
- **From eight sides** (`npc/sets/whistler_s1`, figure `whistler_s1` in
  `tools/artgen/figure_prompts.py` WHISTLER, from `npc/whistler_t1.png`): standing (listening,
  turned to you), the creep while he plays, the run at where he heard you; by his fire his own
  sitting picture.
- **Co-op**: his song stopped dead is stopped on the other machines too (meta `coop_cut`: not
  played out), looped there as here; at a joining warden's window his song is played and
  stopped dead on their machine (`play_2d` with a key, `stop_2d`); the falter, the hush, the
  strike are the hunted warden's.

### 5a.4 The Granny (Mushroom Pickers; `scripts/enemies/basket_brain.gd`)

Reworked with the user on 2. 11. (Q&A; brief `C:\grimroot\_sc\prompts\babka_rework.md`):
"ví kde jsi a furt tě loví venku, a když zalezeš dovnitř jde postupně lovit tvoje hosty a
žrát je. musíš se teda obětovat jakoby a kitovat jí, aby ráno nebyl kemp prázdnej". The
old picker of the day turned in the small hours (02:30-06:00): the mushrooms have grown
through her (caps and gills where her eyes were and in her mouth, skin like bark, white
mould); bent like a hook while she hunts, far too tall when she straightens. Every guest
she eats makes her worse (three stages: taller, a fuller basket, more blood, quicker).
She never says a word.

- **Out there, like Nemesis**: she always knows where the warden she hunts is and comes
  straight for them round the buildings (the hands' ways, `staff_runtime.way`), a little
  under your walk at first (3.3 m/s against your 3.9; 4.15 fed): keep moving; a sprint
  buys a lead.
- **The stop** (all that is left of Grandmother's footsteps): now and then she stops
  dead, her back cracks and she straightens up and looks; half a second after the crack
  she sees. Move in her sight and she comes at a run; freeze and she stands over you a
  while, looking, then turns away a few steps and comes on again.
- **The catch, in steps** (8. 11., as the Girl's): the knife at your ankles and your eyes go
  to your feet; down on your back, the sky; her face comes down over you by steps (the face of
  how fed she is), her spores in your face, something drips on you, she sniffs and breathes on
  you; she takes your ankle and drags you three pulls through the grass, you looking up at her
  standing at your feet; she lets go and goes off to eat. Two or three catches kill: the
  last one she does not go, she eats (her worst face
  down over you, the munching, the bone, the blood, dark). The first catch in a camp
  (`director.ever["granny_met"]`) only has her look and her sniff.
- **Froze right**: when she has stood over you looking and turns away, her back cracks as
  she bends down again, a long sniff past you, and your breath goes out of you; her threads
  shrink back.
- **Her threads** (her mark on the picture, 8. 11.): pale mould creeping in from the frame's
  edges, first on her side, still, growing as she comes; up and looking they hold and the
  colour goes sick.
- **Lamps**: she never steps into a lamp's light. The lamp you stand under, or one in her
  way, she puts out: at the edge of its light she straightens and reaches her far too
  long arm up to the bulb (~5 s, less fed); the bulb goes into her basket and the lamp is
  dark for the night. The camp darkens lamp by lamp.
- **Hidden** (a building, the lake, a minigame) and after a few seconds she goes for the
  guests, lodging by lodging: first the one her ring of mushrooms is coming up round
  (kick a ring open and she has to plant it again, round the lodging, bent), else the
  nearest. A tent she slits in seconds; a caravan's or a cabin's door she prises at much
  longer (better lodgings protect). They wake, the light comes on inside, she gets in,
  the light goes out: a cry cut off, the munching, one party after another. Never seen:
  heard from out there, through the walls of your room, and on the office radio as it
  happens (`radio_dread.relay`). A whole hide through her hours costs about half the camp.
  You cannot go into a lodging with guests in it; one she has emptied you can.
- **Step out** and she leaves the ones she was on (cut, alive) and comes for you.
- **The morning**: where she ate the lodging is hers to clean (`GuestManager.
  make_room_carnage`, mess_rules `carnage`: the blood, what is left of them, mushrooms
  growing out of it, the soaked bedding); those who lived through it leave with one
  star, in their own words (the tent, the cabin or the caravan she came into); a
  relative writes a day or two later (a father or a mother of a picker, the Quiet Guy's
  mother...); the morning lines say who is gone.
- **The way she came in stays open** (Richard 3. 11.: "fakt dirou videt ven", "vyražené
  okno"): a tent's back canvas torn wide open, floor to near the ridge, the camp seen
  through the hole as it is from there (the room's shared view of the camp,
  `materials/tent_tear.gdshader`, `tent_interior._tick_tear`), its flaps stirring in
  the wind; a cabin's back window (a caravan's middle one on the side away from the
  door) smashed, bloody shards left in the frame, the glass on the floor
  (`interior_prep.smashed_window`). The outside comes in through either, less muffled
  (`audio_manager.set_room_leak`), and the camp sees it from outside
  (`building_manager._refresh_tent_tear`, `_refresh_cabin_smash`) until it is sewn up
  or glazed (its task).
- **Spores**: near her the picture goes sour and hazy and the world muffled
  (`nightmare_fx.set_spores`, mirrored to the hunted warden in co-op).
- **Co-op**: she hunts a warden who is outside; all inside, she eats. Another hunter out
  the same night: both at once, she does not wait her turn.
- **Art** (Grok; Richard picked from samples on 3. 11.: hunting `bk_hunt_4`, straightened
  `bk_up_7` drawn from it, the arm `babka_arm_3`, the face B and with the tongue for the
  last stage): `npc/babka_bent`, `npc/babka_up`, `npc/babka_face_s0`, `_s2`, `npc/babka_arm`;
  eight views like the guests (`npc/sets/babka_s0`, figure `babka_s0` in
  `tools/artgen/figure_prompts.py` BABKA: walk = the hunt, run = the lunge, up = straightened;
  the set's scale is her bent height, `up` is drawn taller itself); the carnage
  (`mess/carnage_*`). Sounds `assets/sfx/npc/babka/` (`tools/audiogen/prompts_babka.tsv`; the
  loops as seamless OGG, `tools/audiogen/ambience_loop.py --trim --lufs=-23`). Her rules:
  `tools/enemy_check.tscn`; shots `tools/babka_shots.tscn` (`--part=tear|smash|look|windows|
  hitch`, `--sim=careful|careless|hidden` plays her night with a bot and counts).

### 5a.5 The Photographer (Drunks; `scripts/enemies/tourist_brain.gd`, `polaroid.gd`)

An annoying bastard you always know about (the user 20. 10.), and "like the Girl, almost
over the line" (21. 10.). Rule: never look at him when the flash goes; indoors, draw the
curtains.

- **Always there**: he hums wherever he is (a seamless loop for each of what he is: whole,
  gargled through the broken neck, muffled at his belly; one player each, so the other
  wardens hear it too), a weak lamp on his chest strap, the camera's red standby blink.
  He walks from spot to spot round you in plain view, a step of his boots every metre (one
  foot dragged once broken); round you on an arc, and where a building or a tree stands on
  it, along the camp's ways (`staff_runtime.way`). He never stands on a roof or up a tree
  (spots: `enemy_base._point_from_player` refuses covered ones; steps: `_floor_at`).
- **The shot**: he stands, raises the camera, the focus beeps speed up, the flash whines,
  the flash. In your view with a clear line: the white, your ears ring, his burnt-in face,
  a lot of health, and the picture of you develops at the corner of your eye (every third,
  him in it, right behind you). Out of view: the place lights up and he walks on, closer.
- **Turned away in time** (8. 11., the Girl's clunk in his own kind): his flash going off
  behind you with nothing between throws your shadow far out ahead of you on the ground, your
  own warden's outline, black, from your feet away from him, for the flash's third of a second
  (`scripts/enemies/flash_shadow.gd`, a decal; on the hunted warden's machine). You did it
  right, and you see from where he fired.
- **Framed**: while he frames you and the shot would have you, your heart and the edges
  closing come up with the beeps (the sixth sense's layer, `set_presence`); turned away or
  behind something, nothing. Through your window too.
- **His film** (his mark on the picture, 8. 11.): light leaking in from his side, ragged, in
  hard shades, pulsing with the beeps, more as the focus closes; and while the shot would have
  you, the four corners of his viewfinder closing on you, red, with its dot.
- **Hidden from him**: five of his shots at your drawn curtains or at your tent in a night, and
  he takes his pictures of a guest instead (a guest's night: "a photograph on the step").
- **As it goes**: two pictures and his neck has broken (the head hangs off it); four and
  it has let go (the head at his belly, screaming photographs). Three and he runs at your
  back. The last picture: the frame stops, his lens-face comes at you, your own face
  develops.
- **Indoors**: he comes to a window of your room (curtain open), taps, breathes on the
  glass, frames and fires through it; a drawn curtain lights up from behind and he goes to
  another window, after a while (2-4 s). No windows (a tent): the flash lights the canvas.
  His sounds out there come through the walls, muffled (`WORLD_SOUNDS.wall_bus`); the tap on
  the glass, the flash in the room and what is in your head do not. Out of the building
  again, he starts over round you: no picture half taken through the glass goes off as you
  step out, and stepping out of a door by his window is not walking into him.
- **Away** (the boat, the town) and at dawn: nothing of him is left, no lamp, no hum; a
  last picture still coming at dawn does not hurt.
- **Co-op**: what he does to the warden he hunts is theirs alone (the white, the ringing,
  his face, their pictures, his windows: theirs); walking round and framing, all see him.
- Art `npc/tourist_*.png`, `npc/ph_*.png`, frames `npc/ph_anim/`; sounds `sfx/npc/ph_*`
  at -23 LUFS (the loops OGG from `ambience_loop.py`, the steps cut from `ph_steps.mp3` and
  `ph_step_drag.mp3`). Tests: `tools/enemy_check.tscn`, `tools/photographer_shots.tscn`,
  `tools/photographer_worse_shots.tscn`, `tools/foto_shots.tscn` (`--part=walk`: how high
  he ever stood, how many walks went along the ways), `tools/coop_photo.py`.

### 5a.6 The Girl (Cheap Chicks; `scripts/enemies/girl_brain.gd`)

Total terror (the user 20. 10.). Rule: she moves only while you do not see her; the torch
is the price, and she never steps into a lamp's light. The table row above has her loop.

- **The guest first**: far off, the first round, the Cheap Chick herself in her own
  clothes, much too still; she keeps that look till you have once had a good look at her
  (1 s seen), not only till her first unseen step. Nearer, stage after stage, never back
  within a round (`M`: the smile, the scowl over the teeth, everything too long, her back
  to you with her face turned round, her arms to the ground; near, an arm reaching).
- **Sound**: her humming carries (the omen, to 45 m) and the static rises as she nears
  (seamless OGG loops, so the other warden hears them too); nothing of either is left
  where she last stood once she is gone. The cues that teach her (her heels, the scurry,
  the giggles, the far laugh) are heard; the stings and the shriek at your ear never louder
  than the granny's loudest. Inside, hers from out there come through the walls muffled.
- **Inside**: lures every 14-24 s, counted over the whole night; at the window you look
  at (any room with windows, yours or the other warden's), its curtain open, she is
  pressed to the glass, and she goes only when you look away.
- **Tuning her in** (the user 4. 11.: "vim že sem v píči, vim odkud, a když se podivám tak
  takový unc, oukej teď dobrý ale mám problém"; own effects, not copied ones). She is static:
  out of your sight she jams you from where she is (`nightmare_fx.set_jam`, from 16 m, full
  at 3 m, not under a lamp). On the picture dashes of a lost signal and a dark come in from
  her side, the rows there lean her way: on the frame's edge, down the side and along the
  bottom the further round behind you she is; in the frame where she stands in the dark.
  In the ears a hiss and a whistle on her side, the whistle tuned by where you look (low
  with her behind you, climbing as you turn to her), so you find her by ear as on a
  radio's dial. Each step of hers a burst from where she went. **The clunk**: the moment
  your light has her again after she moved (`_found`, at most every 2.5 s) the set
  catches its picture (`nightmare_fx.lock`): the jamming cut dead, a blink of the world
  gone with her in it in hard white (`materials/lock_figure.gdshader`), the clunk in your
  chest (`npc/girl_lock.wav`, `tools/audiogen/mix_lock.py`), the frame rolling a few steps
  and holding, then a clean picture and nothing of her in your ears for 0.7 s. It took
  the place of the sting and the face for two frames at finding her.
- **Co-op**: the other warden's torch on her holds her as the hunted warden's does: no
  step, no step in their dead torch, not suddenly behind them (4. 11.: the check's ray
  started inside the other warden's body and stopped on it, so it never counted; the ray
  now goes through them, `enemy_base._ray_blocked(..., also)`); what is the hunted
  warden's (the stings, the ring's end, the shriek) is theirs alone; her cold on their
  torch lasts while she holds it, on their machine too.
- She stands where one can stand (never on a roof or up a tree: `enemy_base._stand`); a
  red heel is left where she went, the last three of them stay.
- Art `npc/girl*` (`tools/artgen/prompts.tsv` rows `girl*`; decision samples in
  `prompts_holka.tsv`). All her `girl4_*` stages and the reach (4. 11.) are drawn after
  the guest herself (`host3`), as the first stage was: drawn after a drawing of her they
  came out smooth (the user: "moc dokonalý ai slop"), after her the face keeps the first
  stage's grit. No red cheeks. The tall stage's render is narrowed to three quarters. Sounds `sfx/npc/girl_*` at -23 LUFS
  (loops `girl_hum.ogg`, `girl_static.ogg`), and the Silent Man's tear, bite, snap and
  rustle. Tests: `tools/enemy_check.tscn`, `tools/holka_shots.tscn` (`--part=stages`
  every stage on pictures, the reach, her eyes far off, the strike in steps;
  `--part=hitch` her firsts timed, with the pipelines compiled in a long frame),
  the shot driver's `testgirl`, co-op `tools/coop_scare.py` and `tools/coop_girl.py`.
- **No hitch at her firsts**: the night's layer (`nightmare_fx`: the close-ups' material
  and the screen's own effect), the hurt on the screen (`hurt_fx`, its sounds) and the
  blood (`blood_fx`) are made and drawn once, unseen, when the night begins
  (`main._prewarm_hurt`), not at the first scare or hit. Cold
  (the first play on a machine), her strike, bite and the blood landing each cost a
  76-132 ms frame compiling them; now none.

### 5a.2 The Boy (Family; `scripts/enemies/boy_brain.gd`)

The user, 21. 10.: "když táta spawnul enemáka, kluk je v trubkách nebo v kukuřičným poli
nebo v budově s pojistkama ... u nočních rutinních úkolů ti bude kurvit život". It is not
a thing among the tents any more (that was the Extra Child, kept only for a camp with
none of his places): the family's boy is not in their tent tonight, he is where the
night's routine work is, and each of those places is a children's game with rules you
learn:

- **The corn: hide and seek** (done; `corn_hunt.gd` boy mode). The night's corn job is
  him (`night_jobs.add_boy_job`). He hides at the end of a corridor, his back to you,
  and does not call: every few seconds he whispers at your ear how close you are, by the
  way through the maze: cold, warmer (nearer than the last time), burning (a few steps
  off); a giggle out of the stalks where he is. Found, you take his hand ("found me"),
  and he says not to look at him; from the first time you look away, look back at him
  while you lead him (on your screen, near) and his head comes round: his face, the
  shriek, the hit, and he is back in the corn hiding, to be found again. Out through the
  gate he is back in the tent by morning. The scarecrow is in there as always.
- **The board: "Cukr, káva, limonáda, čaj, rum ... BUM!"** (done; `breaker_panel.gd`):
  he is in the switch room behind you, his face to the wall, saying the words; while he
  says them you may work the board; at BUM he turns round (his face in the ammeter's
  glass) and nothing of yours may move, the mouse or a click, till he turns back.
  Caught: his face over the board, the hit, every switch down and the main off, "Hejbeš
  se! Znova." Medium he says them unevenly, heavy he skips to BUM, looks longer and pulls
  a switch down behind your back between rounds. The board on: found.
- **The pipes: tag** (done; `pipes/pipe_boy.gd`): off the ladder, "Na honěnou! Honím
  já!", and he comes down after you along the way you crawl. Every pipe you crawl puts
  him a length back; lying still (a junction, the map) he comes on, his hands slapping
  the water, his breath, "Nezastavuj"; at your ankle "Mám tě!", his face, the hit, and he
  is back a few lengths. A hole is home (domeček): while you work at one he waits. Hold
  S to look back and see how near he is, crawling at you. The sewer mended: found.
- **Pressure** (the night's difficulty): light (1-2) he plays fair; medium (3) he lies
  now and then (warmer when you go away) and asks you to turn round; heavy (4-5) more,
  and his face hits harder. In the pipes: light the boy, medium the raccoon, heavy both
  (`sewer_pipe_minigame.boy_tier`, `pipe_director.absent`).
- **Hot and cold** (8. 11., `nightmare_fx.set_heat`): in the corn the picture goes the way he
  says: cold and blue, warmer, burning orange with the air shimmering. It lies when he lies.
  At the board your heart and the edges close while he looks; in the pipes as he gains on you.
- **His face, in steps** (8. 11., the same in the corn, at the board and in the pipes,
  `scripts/night/boy_face.gd`): his head comes round to you (the face narrow and widening in
  four steps, a head turning), then it comes at you twitching with the shriek, the hit, and it
  goes dark.
- **His father is the omen**: once the boy is out there, now and then the father stands
  in your way in the dark 8-11 m off, his hand out holding a hand that is not there, and
  asks after him in Czech, one line more each time ("Neviděl jste mýho kluka?" ... the
  last asked twice). He stands as the Silent Man does (8. 11.): look away and back and he is
  a step nearer, twice; the third time he is not there, and asks it once more at your ear.
  Walk at him and he is not there.
- **Not found by dawn**: the family is gone in the morning (`claimed`). No text says
  any of it: the voices do (`tools/audiogen/night_voices.tsv`; the boy is a young voice
  pitched up).

Every hit can be explained afterwards: each enemy says where it is and when it is about
to strike, by sound first, and the counter always works (tools/enemy_check.tscn plays
both the careless and the careful player against the Silent Man and the Photographer).

Together they contradict each other (watch the Girl, never watch the Tourist, never stand
still for the Silent Man), which is what makes a lazily booked camp lethal.

Every enemy reports a *presence* (its visible body, or where its last sound came from).
Within ~26 m the crickets, frogs and the owl fall silent, fast, and come back slowly;
within ~18 m the HUD face widens its eyes and glances left or right toward it when it is
outside your view. It is a tell for the attentive, never an arrow.

Lamp posts (built by day) are the night's safe ground; the flashlight has ~5 minutes of
light per charge for a ~7 minute night and stutters when low; stamina allows ~6 s of
sprint.

## 5b. Night work

The night is not for waiting. A director (`scripts/night_jobs.gd`) plans 2-4 jobs per
night between 21:00 and 04:30 and pages you for each (HUD: TONIGHT, plus the waypoint):

- **Breaker**: the main at the generator trips; every lamp is out and powered
  facilities shut. At the distribution board one circuit has a fault that throws the
  main again whenever it is up. The way to find it is written on Vera's note inside
  the door: all down, main up, then one at a time; the one that throws it stays down.
  If that was a lamp circuit, half the camp's lamps stay dark for the rest of the night.
  Left until dawn, an electrician resets it for $60.
- **Lamp**: one lamp post goes dark (hold R at it).
- **Sewer**: the sewer blocks; toilets and showers close (crawl the pipes).
- **Toilets**: the block blocks (go in and unblock it).
- **Someone is in the corn**: only with wanderers in camp (drunks, families, tramps,
  mushroom pickers). Past the wicket gate in the west fence the corn is cut into a maze,
  new every game (`scripts/cornfield.gd`). The lost guest stands at the end of some
  corridor and calls out every few seconds; press E and they follow you, walk them out
  through the gate (+15 mood). The scarecrow is in there: it never moves while you can
  see it, and steps one tile closer whenever you cannot, faster the longer you take
  (`scripts/night/corn_scarecrow.gd`). Hold the flashlight on it a moment: its head comes
  up, once, and it is somewhere far off the next time you look away. If it reaches you,
  its sacking face comes in over your shoulder on the side it came from and only looks,
  with not a sound from anywhere; then its mouth is sewn, and the straw hits. The guest
  screams and runs off through the corn to the end of another corridor (22. 12.; before,
  they were simply somewhere else). Left until dawn, they walk out alone and won't say what they saw (-18).
  The way in is readable: what they dropped (cans, a sock, a bottle) lies along the path
  from the gate to them, and their lighter clicks on and off, a small warm glow over the
  stalks. They stand with their back to the way in and turn round when you come near;
  following you they walk, their steps in the husks behind you, and talk ("Is it still
  behind us?"). The crickets go quiet when the scarecrow is near; when it moves, leaves
  and husks come down where it went through; close to you and unseen, its head has come
  round your way. No line on the screen says any of it. Mist lies in the corridors at
  night, thickest before dawn. On the TAB plan the gate and the field are drawn, and the
  job is circled there.

So the night is "keep the camp running" and "something is out there" at the same time:
the lamps you fix are the safe ground the enemies respect.

## 5c. The day: life and small trouble

By day the camp must sound and feel lived in, and the warden has more to do than the
Builder (`scripts/day_events.gd`).

- **Life.** While guests are about, the facilities make their noise: kids at the slide,
  a football match, a guitar at the fire (tramps, or anyone after 19:00), the pub through
  its door, children between the tents when a family is in. Far off: an axe, a village
  dog, a moped on the road. Rain silences everything but the pub.
- **Trouble.** Two events on day 1, up to five with a full camp, between 08:30 and 18:30.
  Each pages, shows in the TODAY list with a waypoint, and has a deadline:

| Event | When | Fix | Left alone |
| --- | --- | --- | --- |
| Rubbish dumped | always | hold E by it | every guest's mood -6 |
| Raccoons in the bins | bistro / shop / pub | E: shoo | -$40, mood -4 |
| Jednota delivery | bistro / shop / pub | E at the van by the gate | no bread, mood -5 |
| A boy is missing | a family in camp | find him at the camp's edge, or (45%) at the end of a corridor in the corn maze, E | the family -20: "he came back by himself, humming" |
| Noise complaint | tramps or lads next to pickers / quiet ones / families | talk to the loud party | the quiet ones -15 |
| A branch across the path | paths; likelier in wind | hold E: saw it | mood -4 |

Sorted ones give a little back (the lost boy's parents tip). Night ends the day's chances.

## 5e. Omens

No scheduled events: the night camp produces its own small wrong things out of the
simulation (`scripts/omens.gd`, checked by `tools/omens_check.gd`). Every in-game minute
you are outdoors between 21:30 and 04:30 there is a chance of an omen, proportional to
the **pressure** of the camp:

    pressure = 0.3 + 0.08 x guests + 0.35 x unhappy guests + 0.5 x kinds of thing that
               have come so far + 0.3 x nights something came
               + 0.4 if something hunts tonight + 0.6 if the camp is dark (breaker, cut)

Which omen is a weighted draw from what fits where you stand and who is in the camp; an
omen you have had is a third as likely next time:

| Omen | Can happen when | Weight |
| --- | --- | --- |
| a torch walks along the fence nearest you, outside it | a fence 22-40 m off, in sight | 1, +0.8 in the dark |
| one person too many, 25-30 m off, facing the office | guests in camp | 0.5 + 0.1/guest + 0.2/unhappy |
| the barrier lifts and drops with nobody at it | you are within 45 m of the gate | 0.8 |
| the office phone rings four times | you are 25 m+ from the office | 0.7 |
| a person and a torch at the fence by the office; the insects stop | 2+ kinds have come, or pressure 3+ | 0.3 x pressure |

At most one a night, then at least 15 hours of quiet. Rules as in §2: one specific thing,
seen across open ground (line of sight, never next to you), gone when you walk up to it
or when its time is up. Measured over 400 simulated weeks: an empty camp sees ~0.4 a week,
an ordinary one ~1.6, an overfull troubled one ~3.7, never in the same order twice.

What comes at night also comes back harder: every third night something came raises the
enemies' minimum difficulty (1 -> 2 -> 3), from the ledger, not the calendar.

## 5g. The night's director

The hunters (§5) come from the night roll; everything around them is played by a director
(`scripts/night/night_director.gd`, its hands `director_effects.gd`, checked by
`tools/director_check.gd`). It does not make the night busier, it makes it *about you*.

- **Tension** 0-1 builds over minutes from the hour, the camp's pressure (§5e), what hunts,
  the dark, being out alone, and cues you ignored; investigating calms it a little.
- **States**: DORMANT, OBSERVATION (it only watches), UNEASE, SUSPICION, ESCALATION,
  MANIFESTATION by tension; CONFRONTATION while a hunter is within 14 m (it keeps quiet and
  lets the hunter's own tells speak); RECOVERY for half a minute after anything big.
- **Budget**: points that come back with time; each event costs its weight (2-8), big ones
  are rare and never back to back; at least 18-46 s between two events, 8 s after you
  arrive somewhere; most decisions come to nothing. A seven-minute night: about 8-10 things.
- **Character**: the camp's guests set it (quiet ones and pickers OBSERVER, drinkers and the
  girls MIMIC, families and tramps DISTURBER; strangers let in add OBSERVER, a dark camp
  DISTURBER, tonight's hunters HUNTER). An archetype much weaker than the strongest does
  nothing: a camp of drinkers hears knocks, calls and steps, not figures in the window.
- **You**: hide in the office most of the night and the office is where it comes (the
  tension rises for it too); keep watching the window and it happens elsewhere; ignore
  things and the night tightens. A near-empty camp with you inside all night still gets a
  few small things, never a big one.
- **Who counts**: every guest checked in, awake or asleep (at night they all sleep).
- **Runs** (the user 25. 10.: "the radio acted up, Silent Guy's face flashed and the fuses
  went: more chances of such runs"): after a small event, sometimes (6 % at UNEASE up to
  32 % at MANIFESTATION) one or two more follow within 0.7-2.6 s each, drawn from what fits
  where you are (`RUNS`: in the office the radio, a face for two frames, the tube
  stuttering, a knock, the insects; outdoors a lamp, the face, a twig, a call, a door);
  the breaker may end a run (30 %), once a night and not when it went tonight or last
  night (`night_jobs.trip_breaker_now`). The face is whose the camp brings: the Silent
  Man's for the quiet ones, the Girl's for the drinkers, the Photographer's for the
  families. Never behind a big one; after a run the night breathes. Random, never a
  script: which, when and whether is the director's draw.

| Event | Where you are | Archetype | What remains |
| --- | --- | --- | --- |
| tapping on the window, then a person outside it facing it | office | observer | prints where they stood |
| knocking (or two knocks and one), the handle tried | office, back room | mimic, hunter | wet prints on the step |
| the phone at 23-04: breathing | office, back room | mimic | |
| something along the back room's wall | back room | hunter, disturber | |
| the radio loses the station | office | mimic, disturber | |
| the room changed while you were out (curtain, light, radio, lamp) | coming in | disturber | yours to put back |
| a lamp dies over you, stutters back | outdoors in light | disturber | |
| steps behind you that stop when you stop | outdoors | observer, mimic, hunter | |
| a call from the woods | outdoors | mimic | |
| a person crosses the camp in the dark | outdoors | observer | prints |
| an omen (§5e) when it wants one | outdoors | observer, disturber | |
| a light in the woods where no lamp is, breathing; out when you are halfway there | outdoors | observer | |
| movement in a guest's cabin while they sleep (one a guest reported by day) | near it, outdoors | mimic, hunter, observer | |
| the cup on the PC desk is on the window sill (put back at dawn) | coming in | disturber | |
| a branch snaps in the dark near you | outdoors | observer, hunter, mimic | |
| the insects stop all at once, for a few seconds | anywhere | all | |
| a cabin door bangs 18-60 m off; nobody comes out | outdoors | disturber, mimic | |
| steps in the back room, which is empty | office | mimic, hunter | |
| one of your sleeping guests at the edge of the trees, still, facing you; gone at 13 m (a night in three, after midnight) | outdoors | mimic, observer | the log names them; by day: "Slept right through. Why do you ask?" |

Never in close-ups, jobs, the lake, a guest's room; never a door blocked or a hurt.
The morning after, CampStat's NIGHT page has **last night's log** with times and, before
the night, **the camp tonight**: one line of what its character means for you. The insects
go quiet as the state rises and come back after.

## 5h. Night work at the computer

The PC is free at night (the Builder locks): pocket money for whoever stays at it, and
while you type you are not watching the camp.

- **DataPunch 98** (the District Office, from the Courier's web page): copy old register
  cards 1961-1989 into four fields; $4 a card without mistakes, half with one or two, none
  with more; 24 cards a night. Some cards should not be in the box.
- **The guest book**: every review arrives as an entry to answer (thank, apologise, set them
  straight). The answer moves the camp's reputation (-0.25..0.25), which moves the chance
  of booking letters; it fades a tenth every morning.
- **Bazar Hlubocany** (`bazar-hlubocany.cz`, from the portal): a third of the parties that
  check out leave something behind (families more): a Walkman, a camera, a fishing rod. It
  goes to the office's lost and found and onto the camp's own ads; put it up and it sells
  from the next morning, at its worth ($4-45). Other people's ads carry the district (a
  camera whose last film nobody developed, antlers by the camp fence, a red boot on the
  reservoir shore). From the sixth day the box may hold a child's red shoe, small and wet,
  that nobody left: it sells for a dollar to a buyer with no name, and is back the morning
  after.

**Across the day.** From day 3 a guest may say someone else was in their cabin in the night
(a day event: knock at their door and look round with them; nobody, the boards under the
bed wet). Look or not, the director remembers that cabin: at night, near it, it makes sounds.

## 5d. The end of the month: the inspection

Vera's last mail (day 30, 20:10): "The man from the district comes at eight. I will come
out on the first bus and stand next to you... I will count them myself." On day 31
(Monday 19 October) the pager says so, and at 08:00 the game stops on THE BOOKS, "THE
INSPECTION" (`scripts/week_ledger.gd`, `scripts/ui/week_report_screen.gd`):

- **The ledger.** Takings against the starting till; guests hosted, average stars, parties
  who gave up at the barrier or stormed off; the thirty nights, how many something came on
  and what it was; how often you were hurt; night jobs left for the morning.
- **The verdict.** A plain grade of money, reviews and nights: *good* (the district
  withdraws the sale, "the winter is yours"), *fair* ("the sale is off, for now"), *poor*
  (they will recommend the sale, Agrostroj's pegs are in, "your bus is at ten").
  Money put into the camp is not money lost (what stands now against what stood on day 1,
  at what it costs to build, counts with the till); a camp nobody ever stayed in is *poor*,
  whatever is in the till.
- **The count at breakfast.** If nothing ever came, the number in the book and at
  breakfast agree ("I counted twice, because it is never right"). If anything came there
  is one more at breakfast than in the book, "like when your uncle ran it". The verdict
  answers *how well*, the count answers *what you let in*.
- **Then:** *Stay on* closes the month and the camp runs on with no end (Vera takes the noon
  bus back to town: "You know the way."), or back to the main menu. A **poor** month has no
  *Stay on*: the district sells, your bus is at ten, and that is the end of the run (the one
  way on is the bus: its door, its engine going off into the black, the title). Co-op: the
  other wardens read the same page; staying on is the host's to say.

## 5f. Work you can see

Every held job shows your hand doing it (`scripts/ui/work_hand.gd`): a Build-engine
"weapon" sprite of a gloved hand with the right tool (brush, hand broom, mop, rag, bin
bag, plunger, wrench, bare hand), rising from under the status bar and working the thing
under the cursor or crosshair: circles for scrubbing, strokes for sweeping and mopping,
picking up, patting the bed flat, plunging, turning the wrench, with suds, dust, drops
or sparks flying. **A mess goes where your tool goes** (22. 12. 2026): it loses its pixels
under the brush, the broom pushes along what it does not take, bits of it fly off in its own
colours, the mop leaves the floor wet for a while; what you pick up rises into your hand,
the bed is made in stages (the pillow, the blanket half over it, made). Let go halfway and
it stays half done, for you and for every other warden, who see and hear the same strokes.
Out in the camp too: a branch loses its crown under the saw, a heap of rubbish thing by
thing. All of it moves in steps,
8-12 frames a second, never smooth: the guests' walk, the bonfire's flames and sparks,
the desk fan, the wicket gate, the ripples where a fish jumps. That stutter is the look.

## 5i. The camp on Atlas

The PC's fifth tab, Atlas (key 5, after Mail), is the camp's entry in Atlas, a Czech web
directory of 1998 (`scripts/reviews/goggle.gd` the logic, `os98/apps/atlas_app.gd` the
page; the code keeps the name from when it was Goggle, a search engine's places page,
till the user's 30. 10.: "a Czech directory of the 90s, call it Atlas, red and black").
Atlas is black and red: a black masthead with the red globe and ATLAS (the tab's icon,
`tools/artgen/atlas_art.py`), "the Czech web directory" and the search; a red bar of
where you are (Catalogue > Travel > Camps > Camp Cerne Jezero, each step a link) with
Advertise on black at its end; white pages with red underlined links, as such a
directory had them. Four pages:

- **The camp's page** (it opens there). Every guest's review goes up in public; the stars
  are the plain average of what is up, to one decimal, the bars of five to one in red.
  A new camp's page is empty: no review before the first guest's (playtest 14. 11.: a
  clean slate, not even a strange one). Newest, lowest or highest first, three to a page
  (<< Previous 1 2 3 Next >>), or the photos.
- **The catalogue**, Atlas's front page: a full banner (468 x 60) over twelve sections
  with three of their own and how many pages each has (Cars and motorbikes, Travel,
  Business and money...). Travel leads on to Camps; the others are being rebuilt (the
  page says so). Under them Add a page, Advertise on Atlas, About Atlas, the copyright and
  the day's visits.
- **Camps** (Hlubocany district): the camp among five others of the district by their
  stars (Chatova osada Raj 4.3, Autokemp Lesna 3.8...), each with what it has and its
  address; a new camp at 2.3 is last.
- **Advertise on Atlas** (the user 30. 10.: "on Atlas buy ads, banners: some percent
  more mails for a while, as in RollerCoaster Tycoon"; other advertising later, he has
  bigger plans for it). Three kinds, for 1, 3 or 7 days from the hour they are paid
  (`goggle.ADS`): a priority listing ($30 a day, +15 % booking letters: the camp first
  under Camps, in red with a TIP), a banner in Travel ($80, +30 %: over the camps), the
  front page's banner ($180, +50 %: over the catalogue). While one runs the booking
  letters come that much more often (`EmailManager._roll_customer_mail_count`; thirty
  free beds on day 2: 16 a day, 24 with the front page's, 30 with all three); one of a
  kind at a time, the kinds add up. The page sketches where each shows, the price for
  the days chosen, Order... (asked first, paid in advance) or how long it still runs;
  the camp's banner beside them (a GIF of two frames: the lake's photo, the name in
  yellow or FREE BEDS!, CLICK HERE! blinking; on the pages a click on it opens the
  camp's). Where nobody has bought the front page, Atlas sells it: YOUR CAMP HERE?. When
  a campaign is over, as RollerCoaster Tycoon's news said one had finished: the status
  line, and Atlas's mail with how many saw it, how many clicked (1-3 %, as a banner of
  1998) and the booking letters that came while it ran. In co-op the other warden's
  order runs on the host's page (a second of the same kind at once is paid back).

- **The guests are the progression, not the rating** (Richard, 2026-10-20: the start
  must play; the rating stays on the page and may matter again later, for now it opens
  nothing). Builder 98's blueprints open by the most guests the camp has had at once
  (`goggle.peak_guests`, main counts them every two seconds): tents, cabins, the
  basics and the **corn stand** from the start (the basic service: a cob and a drink,
  cheap, when nothing else is open); at 10 guests the pub, caravans, the hammock, the
  gnome and the pitch; at 20 the restaurant, the playground, ping-pong, the flagpole and
  level-2 rooms; at 30 the Jednota and the slide; at 40 level-3 rooms. A tier once
  reached stays open. Locked cards are grey with a padlock and the guests they wait for
  ("for Stavitel partner camps"); the room upgrades say 40 GUESTS.
- People look before they book: each star above or below three moves the booking
  chance by 0.07.
- SpotlessName Ltd take a review down by the next morning, for $45 and $30 more for each
  one after. Now and then Atlas notices (10 %, 5 % more per removal): the review stays,
  the money is gone, and the page carries "Unusual review activity" and loses 0.3 stars
  for three days.
- The owner can answer: an apology to a one- or two-star review has a 40 % chance of an
  edit by the morning (a star more), blaming the weather never does. Answering the same
  review in CampMail's guest book answers it on Atlas too.
- The tab's badge counts new reviews, red when one of them is bad.
- Photos (after the sorts): last summer's guests' snaps of the camp, a cheap compact's
  prints with the orange date in the corner (`tools/artgen/goggle_photos.py`, made from
  the game's own frames), big on a click. In one of them somebody stands at the edge of
  the trees behind the tents; nothing on the page says so. Under them "People also
  searched for": Agrostroj Hlubocany's feed mill (planned; its site opens in the
  browser), U Jezera, Jednota Lesna.

## 5j. Builder 98, a game in the game

The user: "the Builder should feel like a game of its own: an imitation of the 90s
tycoon games, and fun." Builder 98 is Stavitel software's shareware site planner, and it
plays like RollerCoaster Tycoon or Transport Tycoon on a cheap 1998 PC
(`builder_module.gd` the program, `crt_map_panel.gd` the map). A star rating of its own
was left out: the camp's rating is on Atlas (§5i); the blueprints open by guests (§5i).

- **A build is a building site.** For a moment the plot is a scaffold with a worker
  kneeling at a plank, hammering (two frames, a blow every 0.36 s), and on bigger plots a
  second one on his own beat; dust at the blows, the hammer's sound; then the building
  stands up with a thump and a bounce. Small things go up in a second, a cabin in about
  three, the biggest in four. The sim has the building at once: the site is only the
  map's picture, so nothing else waits for it. A room upgrade is a site too. In co-op the
  host's builds are sites on the other machine as well.
- **A demolition leaves rubble.** A heap of planks, bricks and tin where it stood, a wisp
  of smoke, the collapse's sound, gone after four seconds. The refund and the bulldozer's
  fee pop up side by side.
- **The hidden 3D view** (the user, 21. 10.: "a lightly hidden but in-sight button: the 2D
  isometric sprites switch to a normal bird's-eye view, a strategy in 3D; the Builder keeps
  all it does"). The status bar's corner grip is a little cube of grip dots, no tooltip;
  a click and the map becomes the camp's own world from a strategy camera
  (`scripts/builder/map3d.gd`). The way in starts from the 2D map's own angle and scale
  (30 degrees down, the quarter it was turned, a long lens) and opens into the camera
  like a dolly zoom, so the sprites become the models they were drawn from; the way out
  lands on the nearest quarter and the 2D map picks up there. Every tool works the same
  (the map panel keeps them; only point and cell go through the camera): the building in
  hand is a blueprint hologram of its real model in the Build engine's two
  translucencies, rising from the ground, plates on the ground for its footprint, the
  tiles round the pointer, a path or a row being dragged, the bulldozer's box, the card's
  building, the overlays; what you build rises where it lands; the tags, pops, thoughts
  and lodging names in the PC's pixels. Right drag pans (the ground stays under the
  pointer), middle drag turns and tilts, the wheel zooms to the pointer, T a quarter;
  a compass (click: north up) where the 2D map has the building's turn, a north-up
  minimap. Half the PC's pixels through the Build palette, the ground's fog thinned,
  below the clouds. The PC remembers which view was left.
  What is built is there at once; outside the god cursor (§5k) drops it in all the same
  (its copies on a layer this eye leaves out, the building on one only this eye draws).
- **Free over the whole map** (the user, 21. 10.: "let me drive the camera wherever I
  want, to the map's edges, to the Liblice masts: we can look the map over like that"):
  the 3D view roams the whole land round the camp and up to a kilometre and a half out;
  the land, the village with Vondra's farm and the request stop are built round what it looks at, the fog and the
  far darkness thin the higher it goes.
- **The camera with legs** (the user, 21. 10.: "for longer Builder sittings: WASD moves
  the camera, the left hand on the keyboard, and I am not getting up"): a toggle in the
  toolbar (a camcorder on two legs, it walks while the map moves). On, WASD pans the map
  in 2D and 3D (Shift faster) and S no longer stands you up; it holds only while Builder
  is the screen you look at (E to the second monitor or the window: S stands you up
  there; back on Builder, WASD is the map's again); standing up puts it away. At the
  desk E turns the head and back (A and D did); the building turns on Q / R.
- **Paths are one surface** (the user, 21. 10.: "build paths 2x4 and it is one big path,
  in the Builder and in the camp"): a path tile is composed from its eight neighbours
  (`scripts/path_tiles.gd`), the gravel across every side and into every corner the
  path fills, rounded where it ends, a worn rim, the grass see-through to the camp's
  ground; the camp and the 2D map draw the same tiles.
- **Money you can see.** Coins fly from the building that earned them to the cash: from a
  room when its guests pay, from a business when its takings rise. The cash in the
  toolbar is an odometer: the sum rolls to the camp's money, its wheels turning over one
  into the next, green coming in, red going out.
- **The tool on the pointer.** Over the map, the bulldozer, the path, the lamp or a
  blueprint (any building) sits beside the arrow; the arrow's tip is still where the
  click goes.
- **Rows by dragging.** Benches, lamps, flower beds, picnic tables, gnomes and flagpoles
  are dragged out in a straight row, a ghost on every tile and the price on a tag
  ("6 x $25 = $150"), built on letting go, as many as the till pays for; undo takes the
  row back. A click without a drag builds one, as before.
- **Music.** A cheerful General MIDI loop (ElevenLabs, cut to sixteen bars with
  `tools/audiogen/loop_cut.py`) plays while the Builder is open, from the PC's speaker
  (quieter away from it). From 18:00 to the lock at 20:00 it goes a little flat and slow,
  more so on the eve of a bad night (NIGHT RISK high); the speaker button in the toolbar
  turns it off (remembered by the PC).
- **The map has the camp's weather and hour** (read from the camp, never worked out on
  the map): rain in slanting streaks with the wind's slant and splashes, the map a shade
  darker under it (a step more in a storm); fog as a thin dithered veil with banks
  drifting with the wind; snow as flakes over the snowy ground; the storm's flash with
  the camp's; smoke leaning with the wind (flat in a gale); autumn leaves blowing in a
  wind. The evening in palette steps before the night: gold toward five, red at a
  quarter past six, the blue hour; a pink dawn.
- **What the guests think.** A bubble over a guest a few seconds in every nine: their
  worst need (hungry, the toilet, tired, dirty, frightened), cold after a cold night, a
  smile when all is well. A click on a guest opens their card: name and party, room,
  mood, six needs in bars, what they last thought (theirs, from their stay; now and then,
  more often when they are frightened, one that is not quite right: "The lake looked at
  me."), Follow to keep them in the middle of the map.
- **The map lies, rarely, never in a log.** Late in the day, once in a long while, a tent
  nobody built stands beside the others for one frame (no number over it). One tile of
  each camp (from its seed, open forest away from the middle) says in the status line
  that something is buried there. The site report now and then counts one guest more
  than there are, after six.
- **Graphs** (the toolbar's chart, or G): Transport Tycoon's window in the 98 look, one
  page at a time: Cash, Guests (people staying), Mood, Atlas, Takings (a line per kind
  of business, each name in the legend turning it off and on), the last two weeks with
  today's point live. Main records each day that ended at dawn
  (`scripts/builder/day_graph.gd`, saved as "graph").
- **The Courier's extra editions.** The district paper the web has a page of (the
  Hlubocany Courier) brings out an extra in the Builder when the camp does something
  worth printing: the first caravan, the slide, a pub, its own Jednota, the Mega gnome,
  each Goggle tier, being caught tidying up its reviews, ten, twenty, forty, eighty guests
  at once. A newspaper window: the masthead, the date, the headline, a halftone of the
  thing, the story; a fanfare; a click puts it away. Each runs once; a camp already
  going when this came in has its old news counted as printed. A tier's paper shows the
  best building it opened.
- **New blueprints** (playtest 25. 10.: "an animation of unlocking new things in the
  Builder and a few previews of the best, so the player knows they made it"): when a tier
  opens, Builder 98's own window, NEW BLUEPRINTS and the guests at once that opened them,
  the three dearest of what opened coming up out of the dark one after another with the
  card's sound, their names and prices, "and N more in the catalogue", the diploma's
  chord, OK (`scripts/builder/blueprint_news.gd`). Then on their cards in the catalogue
  the padlock springs and drops off, the grey goes, in steps; NEW stays on them as a
  sticker on the picture till each is first picked (the PC's store "blueprints": {seen,
  fresh}, with the camp's save and in co-op).
- **The district's diplomas**, each once: Most Improved Camp (four stars or more on
  Atlas, a star over the district's middle), the Guests' Favourite (ten or more in good spirits), the Tidiest
  Camp (ten buildings or more in good repair). The district's own paper (Grok, no words)
  with the award typed on it.
- **Shareware.** Stavitel software's nag after ten builds and every twelve after
  ("You have built 10 things with an unregistered copy..."), and once when it starts.
  Help > Register...: $99 of the camp's money, the key by mail the next morning
  (Stavitel software), typed in; registered: no nag, About says so, and the Mega gnome
  (a garden gnome four and a half times over on a 2x2, $1998) is in Decor. All of it on
  the PC (os_shell's store "builder98", `scripts/builder/shareware.gd`).
- **Cheats**, typed on the map, written down nowhere: BOHEMIA ($5,000, and the next
  morning a letter from the district asking where it came from), KAREL (the uncle's old
  camp over the map a few seconds, pale), MOLE (the buried tile marked), VERA (Vera has
  a word). Their letters are tool keys too; once a cheat is typed the tools are put back
  as they were.
- **About** has the credits and, under them, a little bulldozer flattening tents in a
  strip of grass; it drives itself until the arrow keys take it.
- The Jednota is buildable again (the camp's own; locked at Goggle 4.0).
- **The buildings stand as the camp has them** (playtest 20. 10.: the mirrored front and
  back pictures put the pub's door where the 3D pub has a wall). Every building's four
  pictures are drawn from its own 3D model, from the four corners the map turns to, at the
  map's angle and one scale for all (`tools/iso_render.tscn`), repainted by Grok in the
  tycoon look and fitted back over the render, so the door, the porch, the chimney are
  where they are in the camp and a gnome is a gnome's size next to a pub.
- **The map turns** a quarter at a time, as RCT's park did (T, Shift+T back, the toolbar's
  turning tile): the ground, the paths, the trees, the guests and the order things stand
  in turn with it; the spot in the middle stays there. The PC remembers which way.
- **Its people.** The guests are drawn as the camp has them: walking, or posed by what they
  are at (sat at the fire, eating, a kick on the pitch); their faces over them now and then
  (a smile, hearts, a song, anger, panic for the toilet, fright), a Zzz over the lodgings
  somebody sleeps in. Their walk towards you and away and each kind's own doings come in
  frames (the quiet man watching the lake or smoking, the drunk staggering or sick, the
  woman in heels with her cigarette and her shopping, the tramp strumming on a log or
  carrying firewood, the father hanging washing while the boy kicks a ball, the old picker
  after a mushroom): `peeps/<kind>_<0-7>.png`, the camp's pose until they are there.
  They walk behind the buildings and trees in front of them (RCT's: what stands nearer is
  drawn again over them), not over the roofs. Their card says what they are about ("by the
  fire", "in the pub", "asleep"), how many nights they booked and what they have paid.
- **The small life of the map** (Grok frames, stepped; none of it without the pictures):
  the camp's dog trotting from lodging to lodging, sniffing, sitting, barking; ducks
  paddling and dipping on the lake and the sun glinting on the water; moths round the lit
  lamps after dusk; a mouse darting out by the pub, the bistro, the Jednota or the corn
  stand; ants at the picnic tables when close enough to see; now and then a few birds
  crossing the whole map with a flutter. The trees sway in a wind (three frames a second,
  each a beat after its neighbour: a gust going over the map).
- **A building site in its stages**: the foundation (formwork and fresh concrete), the walls
  going up in a scaffold, the roof on its trusses under a tarpaulin, a third of the time
  each, each with its sound (the concrete, the planks, the tiles); the worker hammering as
  before. **A demolition** brings the little yellow bulldozer (Transport Tycoon's): it
  drives in over what went, shoves, backs off in a puff of smoke, dust bursting where it
  pushed. The tools on the pointer move (the blade, the spade, the lamp blinking, the
  blueprint unrolling).
- **Every click has its sound** (Builder's own, not the PC's): a toolbar button, a
  catalogue card sliding out, a window opening and closing, a tool picked up, a refusal, the
  map turning, the message line's tick.
- **The message line** along the foot of the map, RCT's: what happens in the camp as it
  happens, each with its little picture (a guest's new thought, who is at the gate, who
  moved in, who drove off, a room to clean, toilets gone filthy, a breakdown and its fix,
  a review, the Courier and the diplomas), sliding in, creeping along when long; a click
  takes the map there or follows the guest. What matters more (a breakdown, guests driving
  off, a diploma) pops up a moment as a small window in the map's corner.
- **The building's card is alive**: its picture turns slowly through its four sides, and
  besides the room, the guests in it, the wear and the power it says how clean a toilet or
  shower block is and what a business took and served today.
- **The map's sound** under the pointer: the lake lapping, the woods, the playground, a
  pub's door, the camp; quiet loops fading into each other as the pointer goes over the map.
- **Lit windows at dusk**: the lodgings lived in light their windows on the map as the camp
  lights them (`window_lights.gd`): a lamp behind the curtains, the telly's blue, a candle
  with the power off, a tent glowing through its cloth; the windows are the model's own
  (the render's window pass), so they sit on the picture's windows.
- **Music**: the loop's seam measured (no click, the beat lands on the loop's start, a dip
  of a few hundredths of a second where it was cross-faded); still to be heard by an ear.

## 5k. The god cursor

The user: when the Builder builds, a giant computer cursor appears high over the camp you
stand in and puts the paths and buildings down into it: surreal, the camp a simulation
somebody assembles with a mouse. **Only theatre**: the Builder builds at once as before,
the camp's sim has the building at once (guests, books, everything), and nothing waits for
the show, hinders or hurts (`scripts/god/god_cursor.gd`).

- **What it is**: the Builder's own pointer as a solid (the user, 21. 10.: "level with the
  ground like a flat aeroplane, a little isometric tilt, as you see it from above on the
  PC; not 2D, with height, not pixel-jagged: designed so it fits"): the OS's arrow as
  clean straight edges pressed out to a bevelled slab some eighty metres long (a white
  face, light bevels, a charcoal rim, a slate-blue underside: the PC's outline as the camp
  sees it), lying nearly flat, its picture's up the way Builder's map looks (its 3D view's
  camera or the 2D map's quarter), its tip 22 degrees down at the work just under the
  cloud deck and its tail up into the clouds and the haze. The tool rides on a bevelled
  badge under its tail as on the PC (the blueprint unrolling, the spade digging, the lamp
  blinking, the bulldozer's blade). Solid while it is there, it fades only coming and
  going; wisps of mist drift by it; it glides
  slowly to the work and rises back into the sky after (the user, 21. 10.: "musí bejt
  fakt godly v nebesích ... fakt 3D vymodelovanej mohutnej cursor ... fobie z velkejch
  věcí"; it was thirty metres of flat pixels just over the trees).
  A deep hum like thunder and organ pipes from far off; the slowed, giant Okna click and
  ding; heavy landings with an echo from the woods (ElevenLabs, `assets/sfx/god/`).
- **Paths like dominoes**: the pointer clicks, the line's tiles come down one after
  another from high up, a thud and dust each (louder every third).
- **Buildings in their parts**: the foundations, the walls, the roof (its own meshes, split
  by height), each falling in steps of a twelfth of a second, landing with a boom and a ring
  of dust; small things in one piece.
- **Bulldozing** is short: the pointer dives with the bulldozer, clicks, and what was there
  (copies of its meshes: the camp has already taken it away) is pressed flat in four steps
  and sinks into the ground in a burst of dust and a crunch.
- **The queue**: what the Builder ordered waits as a shadow on the ground (the building
  hidden, not a wall to walk into) and comes down in turn, quicker the longer the queue.
  It builds as the PC orders, one to one (the user, 21. 10.): alone at the PC you mostly
  miss it, a glimpse through the office window (a portal into the camp). Builder's 3D view
  shows the camp as the PC has it meanwhile (its eye leaves the theatre out). In co-op each
  machine plays its own theatre of the builds it hears of: the other warden outside sees
  the host's Builder come down (who builds is told by what happens where).
- **Under it**: the shadow grows as it falls; guests round it jump out of the way and look
  up; a warden standing under it is pushed off and the view shakes. Nobody is hurt.
- Leaving the camp (the menu, a load) brings everything still waiting down at once, unseen.

## 6. Upkeep

Every building has a condition (0-100%) that drops daily by its `maintenance_decay`.
**Above 50% nothing breaks.** Below it, each in-game hour it may break down (up to 10% per
hour at 0%). Worn buildings look worn (darker, corroded); poor ones carry an amber hazard
sign, broken ones a blinking red one. Walk up and **hold R**: servicing is cheap and quick,
repairing a breakdown costs a quarter of the building. **Toilet and shower blocks are
cleaned by hand inside** like the rooms: the worse the condition, the more there is to
do (puddles, mould, hair in the drains, writing on the stall doors); a breakdown is one
more job (unblock the toilet, screw the shower head back on). The last job done pays
the supplies (or the spare part) and puts the block back to 100%. The maintenance crew (Camp Status >
Upkeep) fixes everything at 1.5x, daylight only. Rules: `core/systems/maintenance_rules.gd`.

## 7. Economy

- Starting money 1250 (`BalanceConfig.STARTING_MONEY`); demolish refunds 50%, fee 4 per tile.
- **Only the guests pay** (24. 11. 2026): each guest a day by archetype (§4, `email_manager`
  `daily_pay`, ±18 % a party), paid by the minute while they stay; the businesses earn what
  they sell. A building standing earns nothing: until 24. 11. every tent, cabin and
  attraction paid a flat sum a day even empty (a tent of 80 paid itself back in three days
  without a guest), about a third of all income. Attractions bring money only through the
  guests: their mood, the reviews, the bookings. The most profitable guests bring the most
  dangerous enemy.
- Electricity: billed at 20:00 for the previous day (5.5 per kWh, 3 kWh per power unit,
  30/day base; 2.2 and 12 until 24. 11.), due 3 days later. An overdue bill cuts the grid:
  lamps off, power-hungry facilities closed, and a 6-minute UPS countdown to game over.
  Paying restores the grid. Tents draw nothing, cabins 2-4 units: a camp of cabins pays
  for its comfort.
- **Unhappy guests pay less** (Richard 24. 11.): the price by mood
  (`GuestNeedsSystem.pay_share`): full from Okay (45) up, then down in a line to 30 % at 15
  and under (Grumpy 35-45 about 80-100 %, Unhappy 45-80 %). economy_sim, 14 days: the lazy
  camp 2 260 in the till instead of 4 743, the careful one (no food in the sim) 6 490
  instead of 10 570.
- Wages: a hand's base wage a day by place (`business_rules.KINDS`): pub 45, bistro 52,
  Jednota 60, corn stand 22, bowling 48, staffroom 42 (half as much again since 24. 11.).
- **The curve** (Richard 24. 11.: "a tight start, then calm"): the first week every crown
  counts; a well-run camp is built up by the second week and earns, and can grow.
  Measured by `godot/tools/economy_sim.tscn` (a month on the real rules, a diligent warden
  without the nights; `--play=careful` or `--play=lazy`): docs/testing.md.

### Decisions 24. 11. 2026 (balance Q&A with Richard)

- *Every built cabin, tent and attraction earns money each day even empty. What with it?*
  „Platí jen hosté“: lodging earns only for the guests sleeping in it; attractions earn
  nothing directly, they raise the mood, the stars and so the bookings.
- *How tight is the money in the sandbox?* „Těsný start, pak klid“: the first week every
  crown counts (a bad booking or an unpaid bill hurts); a well-run camp earns towards the
  end of the month and can grow.
- *What should cost money?* „Jen zdražit, co je“: dearer electricity and wages, nothing new
  (no new running costs; the breakdowns stay off).
- *The bookings in CampMail?* „Karta nabídky v mailu“: a booking mail shows a card: who
  comes (the guests' kinds and how many), what they want (icons of the facilities; what
  the camp lacks turns red) and the price of a night per guest; now and then a tempting
  big party for a lot of money that brings a hard night. (Done 24. 11., §4.)
- *A lazy camp earns like a careful one: unhappy guests pay in full. Pay less or leave
  sooner?* „platit míň“.

## 7b. The businesses' rooms (point and click)

**The stations' tabs and keys go in the order of the work** (the user, 21. 10.: "1 husk,
2 serve and butter, 3 drinks: it should make sense everywhere"): the corn stand husk,
counter, drinks; the pub keg, tap, bottles, wash; the bistro potatoes, breading, stove,
pot, grill, soup, pass, floor, sink; the Jednota storeroom, shelves, till, deli. **And
the head turns at a station as in a room** ("not a locked camera: from the corn stand
round the camp"): the pointer held a moment at the screen's side, or the arrows, turns
it up to 170 degrees either way; the work stays still under the pointer (no sway), and
not while something is held.

Decided with the user on 2026-10-18 ("interiors aim at the feel of point-and-click
games"). The pub, the bistro and the Jednota are rooms you look round in and click:
everything usable glints under the gloved finger, and the doors are things too (the flat
palm): click one and you walk to it, it swings open on the dark behind it and you come
in through the next room's door, which swings shut behind you. No side tabs, no pushing
the head through the end of the turn.

- **Where the work is.** Over each place a small Grok picture bobs while there is work
  waiting there: the tap and the bottles while somebody waits at the bar, the washer
  when the clean mugs run out, the pass while somebody waits for a plate (seen from the
  dining room over the kitchen door), the stove when nothing is fried ahead, the till.
  Outside, the HUD's guests cell says how many wait to be served and the waypoint
  points to the business.
- **The bistro's logistics.** The dining room (na place) is the guests' tables, the till
  and the books; the kitchen behind it and the cellar under it are the work. See "The
  bistro" below.
- **The pub's cellar.** A door by the bar end goes down to the kegs: the keg on the line
  on its pallet (the keg's station, below), the full ones along the rack (a keg is 50
  pints of the books' beer), crates of rum and kofola; click the rack for the books.
- **The corn stand** is one more of them: E behind its counter (either warden), its two
  stations on the counter with the camp beyond it (below, "The corn stand"), the books on
  the frame (BOOKS, or the cash box), Klasek 98 on the office PC runs it like the others.
- **For two.** The other warden is in the room with you at the job they have open,
  behind the bar pulling a beer, at the bottles, the washer, the pass, the stove, the
  till, over the books; the place they are at is theirs (no mark over it for you), and
  what they serve lands on the tables on both machines.

### The bistro (2026-10-19)

*Asked for by the user on 2026-10-19: "the interior full of details, fun to explore like a
point-and-click adventure, for four in co-op, good indicators like Traveller's Rest; the
stations a game of their own like Papa's; the square close-ups were strange and
unclear; think up the cellar." Then: "the minigames less like AI pixel art, more like
imperfect human Build-engine textures."*

- **Nobody waits on tables.** You cook; what you make goes out by itself. A guest who
  sits down reads the menu a moment and their ticket clips onto the rail (a ding); over
  their head a bubble with the dish and a bar for how long they have waited (green,
  amber, red: three minutes of game time and they get up hungry). The plate rung out at
  the pass comes through the hatch and lands on their table; the money floats up.
  Everybody at a table orders: a family of four is four tickets.
- **The chain, cellar to table** (`core/systems/bistro_rules.gd`). Potatoes are peeled
  and cut into raw chips in the cellar; cheese is sliced and breaded there (flour, egg,
  crumbs, in that order: out of order it is badly breaded, burns sooner and goes out
  poorer). Upstairs the stove fries the slices (each side to golden, turned by hand) and
  the chips (the basket down, up when golden); the pot keeps the goulash, topped up from
  the catering tins, back to the boil before it is ladled, stirred now and then or it
  catches and the bottom goes in the bin; the steamer gives a loaf of dumplings, cut with
  the cotton thread a slice at a click. The pass builds the plate to the ticket, Papa's
  way: the ticket hangs big beside it and ticks off what is on the plate; the bell
  judges it (the right dish, the right counts: six dumplings is not four, onion or not,
  tartar or not; how long they waited) into the money, a tip and one to three stars.
  The plates come back dirty when they have eaten: the sink, scrub, the rack. No clean
  plates, no plating.
- **The stations are in the room, in 3D** (decided with the user on 2026-10-20: "the
  stations in the 3D room, no flat screens"; `scripts/business/station3d.gd`, shared by all
  four businesses). A station is its counter in the Build room: the counter's top is its
  Build texture (the pan, the fryer, the bowls painted on it), the things on it are Duke 3D
  sprites at the room's pixel (91 px to a metre): the slices lying in the pan, the basket
  on its hook, the plate you build, the stacks of plates standing by. Everybody in the
  room sees them, whoever is at the station. Click the station and the camera goes over
  its counter (smoothly since 21. 10., "Papa's frame" below); there you point, press, hold and drag in the
  room itself: a slice off the tray into a free place in the pan (the place lights up
  under it), the spoon round the pot, the plate into the water. A click does the same
  thing for whoever does not drag. Over the counter hangs the order rail (Papa's,
  `ticket_rail.gd`): the tickets as little papers on a steel rail across the top of the
  view, in the room's pixel, swinging on as they come; the one picked hangs lower and is
  big in the corner, ticking off what is on the plate at the pass. Each thing that cooks
  has its column standing over it (a pixel meter: the side in the oil, the basket, the
  pot's heat and its bottom), and the stove's and the pot's columns are mirrored small in
  the frame at the other stations of the room. Under the room the frame
  (`station_hud.gd`): the sentence of what a click would do (like an old adventure
  game's verb line), BACK (S, the right button), the room's other stations (Tab, 1-4).
  No text explains anything (since 21. 10. the next step is lit too, "Papa's frame"): the glint, the lit target, the ticket, the columns and the
  sounds do.
- **Things go on without you.** The pan and the fryer cook and burn, the pot catches,
  whether anyone is at them: the room says so (Traveller's Rest marks over each station:
  the frying bars and "!", the pot's portions and STIR, the tickets at the pass, the
  dirty plates, LOW over the cellar's corners and over the cellar door; smoke when
  something burns).
- **Look at things.** Everything worth a look in the three rooms answers a click with a
  line under the room (the deer's eyes, the clock that is four minutes slow and today
  fast, the coat on the stand nobody came in with); the pointer names what it is over.
  Mostly dry; a few are wrong in the quiet way of the rest of the game.
- **The cellar** is the prep room: the potato peeler and the chip cutter, the breading
  table, the shelves of stock (the books), and behind a chain-link partition the
  machine nobody ordered, PROTOTYP 540: unplugged, dead by day; at night (and from eight
  while the bistro is open late) its lamp is lit with the plug out, the gauge stands off
  nought, the crank turns a quarter by itself.
- **PROTOTYP 540** (decided 2026-10-20, agent C, on the user's brief: the goulash's meat
  for nothing, at night, if it is fed; what it is fed is the bistro's dark side and is
  never said). Some nights a jute sack lies against the wall beside it, tied, heavy, that
  nobody brought down: always the night after the camp woke without somebody (a guest
  gone at dawn, whom the night took: `main._claim_turned_guests`), else about one night
  in five. Hold the button on it and it goes up into the hopper; the lid drops, the lamp
  burns steady, the machine shakes in its bolts and grinds till morning, and in the
  morning its tray is heaped with meat for twenty goulashes, in the cellar's stock as a
  lot of that day that nobody paid for. A sack nobody lifts is gone in the morning. The
  game never says what is in the sack, never shows it, never puts the sack and the one
  who was gone side by side: no name, no shape, no line in the feed or a review; the only
  word for it is the verb, "Lift it into the hopper". The hands never go near it. Rare,
  quiet, serious (`bistro_rules.proto_*`, `kitchen.gd _proto`, `machine_station.gd`,
  `actions.biz_gift`; `tools/proto_check.tscn`, `tools/proto_shots.tscn`).
- **For four.** Each station is one warden's while they are at it: the others see them
  there in the room at the job (the cook's pose, the washer's), see their name over it
  instead of its mark, and get "Jana is at the stove" if they click it; the bar's tab
  for it shows their name. The kitchen is shared: a slice put in the pan, a tray filled,
  a plate out of the hatch is an op every machine applies at once
  (`scripts/bistro/kitchen.gd`, `Coop.send_kitchen`), so the stove burns the same on all
  four; the tickets are worked out from the guests on each machine alike. Splitting the
  work is the game: one in the cellar, one at the stove, one at the pass, one washing up.
- **The hands** work the kitchen by job (below, "The hands"): one at the cellar fills
  the trays, one at the stove turns and racks the slices and minds the basket and the pot,
  one at the pass plates whatever ticket it has everything ready for, one at the sink
  washes up. What nobody does is yours; a warden at a hand's station has it, and the hand
  goes where the kitchen most wants them (below, the stand: "The hands work beside you").

### The pub (2026-10-20)

*Agent C, phase 2 of the businesses (the user, 20. 10.: "the bistro and the pub: 3D
minigames that work like Papa's Pizzeria, with sprites and textures like the Build
engine; clear the first time without a tutorial").*

- **The bar is the work.** Three stations along the bar top on the barman's side, the
  camera behind them in the narrow way between the bar and the bottle shelf, as the
  bistro's over its counters (Tab, 1-3 between them), and the keg in the cellar:
  - *The tap* (the middle): the chrome tower seen from the side, its faucet over the
    drip tray, the black handle on top (Grok sprites). A clean mug off the board at its
    left goes under the spout (a click); take the handle and draw it towards you (down
    the screen): beer with a little head; push it away: foam only; let go and it springs
    back. The head settles back to beer while you wait; over the rim it runs onto the
    tray. The knife by it takes the top off the head. The mug over the bar goes to the
    beer mat picked on the rail, else to whoever's order it matches best: hladinka (beer
    to the line, a collar of foam to the rim), snyt (half and half), mliko (all foam, a
    finger of beer); the wrong pour comes back. The column by the mug is how full it is.
  - *The bottles* (the left end): the rum, the zelena, the slivovice and the kofola in a
    row; take one (a click) and it comes up beside its glass (a shot glass, the tall one
    for the kofola); hold: it tips over the rim and pours, the glass fills to the line
    (the column, its green window). Then the glass over the bar.
  - *The sink* (the right end): the empties come back from the tables onto the bar in
    front of it when they are drunk; one into the water, hold and rub up and down, the
    dirt comes off stroke by stroke; clean, onto the board by the tap. No clean mugs on
    the board, no beer.
  - *The keg* (the cellar, by its pallet): the keg on the line with what is left in it
    chalked on it; the head (coupler) on its hose: a click takes it off, held on a full
    keg it screws down. A spent keg (the chalk cross) or a flat one is rolled off the
    pallet and a full one rolled on from the rack (a keg is the books' 50 pints). The
    gas: hold the valve and drag up for more, down for less; in the green it pours right,
    low it comes slow and flat, high all foam, and it creeps down as the tap runs. A keg
    on the line keeps till it is spent. (It went flat till 7. 11.: no head,
    poor beer, and the guests say so; what is left in it goes down the drain, the books'
    waste.
- **The orders** are beer mats on the rail over the bar: the guest's name in pencil,
  what they want (its picture and its word), a stroke a drink they have had, the wait
  under it; the picked one big in the corner. One at a time each, the next when the last
  is drunk (half an hour of game time); after an hour and a half of waiting they stop
  ordering. The money, the tip and the stars Papa's way (the shared systems below).
- **The hands at the pub**: the tap's pours the oldest beer ordered (a fair pour, never
  a perfect one), the bar's the shots and the kofolas, the washer's washes the mugs, the
  cellar's changes a spent keg and sets the gas right; each slips now and then (a
  short pour, a mug dropped). They stand at their places behind the bar and by the
  pallet; one whose station a warden takes stands aside.
- **The gear**: the second tap (the beer comes faster; a hand draws two at once), the
  glass washer (at the end of the way behind the bar: the empties come out clean by
  themselves), the quick
  coupler (the head clicks on in a moment, a keg changed in no time).
- **For four**: as the bistro: each station one warden's while they are at it, seen
  there, named, refused to the others; what is poured, washed and changed is an op every
  machine applies at once (`scripts/pub/taproom.gd`, `Coop.send_taproom`).

### The corn stand (2026-10-20)

*Agent C, phase 3 of the businesses. The playtest's split stays (18. 10.: "the corn stand
is the bottom of the screen, the top is the live view into the camp"); the user, 20. 10.:
the stations in 3D, like the bistro's and the pub's.*

- **Behind the counter, out in the camp.** E at the stand and you are behind it: a camera
  of its own in the camp's world stands behind the counter and looks out over it, so the
  counter is the bottom of the picture and the camp the top of it (whoever comes up to the
  stand, the paths, the weather), through the Build palette like every view. Your warden
  stands behind the counter meanwhile (the others see you there). The frame under it as
  at the bistro: BACK (S, the right button), the two stations (Tab, 1-2), BOOKS.
  From 2. 11. (S25, the playtest of 30. 10.: "the husking is tiny, right at the bottom
  and not turned to the camera; mostly you look at the corn and see a little of the
  guests at the top, the mouse up to look at them, down and back") the work is most of
  the picture: the eye over the cook's edge looks down at the surface, from just over the
  frame's bar up to the guests at the top, the cob being husked a quarter bigger in the
  middle and turned to you; the pointer held at the top of the picture lifts the eyes to
  the guests, anywhere lower they come back down to the work (a peek, no tip down).
- **Two stations on the counter**, worked where they are (the stand's own Build
  pictures laid on its counter top; everybody going by sees the cobs in the pot):
  - *The husking* (the left): the crate of cobs in their husks; a click puts one on the
    table (off the books' cobs); hold the button on it and pull away: a leaf comes off and
    flies into the bucket (four leaves; two with the husking table); then the silk at its
    tip, a click a tuft (three); clean, a click puts it in the bowl.
  - *The counter* (the right): the pot of boiling water, the board, the butter and its
    brush, the salt, the napkins, the cash box. A click on the pot puts a husked cob from
    the bowl in (three places; six with the bigger pot); it boils pale, then bright yellow
    (done, nine seconds), then from twenty-one seconds grey and soft. A cob out onto the
    board (a click, however done it is), brushed with butter where the brush passes (hold
    and rub along it; the butter warmer does it in one stroke), a shake of salt a click,
    a napkin round it, then over the counter to the slip picked on the rail (else the
    oldest). Hard, soft, unbuttered or the salt far off and they hand it back. BIN throws
    away what is on the board.
  - **By hand** (the user 9. 11.: "somebody who does not know the controls has no idea what
    to do or where to click... he kept wanting to drag and drop everything"): the same work
    goes by what a hand wants to do, and a click still does every step. A cob dragged from
    the crate to the table, its leaves pulled, the silk rubbed off, the clean cob into the
    bowl, the bowl lifted over the pot and let go, the tongs to the board, the brush along
    it, the salt taken up and shaken, a napkin laid on and the wrapped cob carried over to
    the guest. The cash box no longer opens the books, only the BOOKS button does. The other
    places the same (station3d: a spot's "carry", or a station's own): the tap's mug off the
    board and over the bar, the knife across the head, a bottle to the glass, the kegs rolled
    on and off the pallet; a plate and all that goes on it at the bistro's pass, the sausages,
    the bowls, the bottles; the goods to the bag at the Jednota's till, the coins to the mat,
    a carton to the table; the shoes to the counter, the snacks to the tray at the bowling
    alley. Holding (the taps, the stirring, the brush) stays holding. Where the hint glove
    points it shows the carrying.
- **The orders** are paper slips on the rail: the name, a cob, the salt they want (a mark a
  shake, NO S for none), the wait; the picked one big in the corner, ticking off BUTTER,
  the salt (green when it is right, red when too much) and NAPKIN. One cob each, all at
  once; after an hour of waiting they go. Papa's score from the wait, the build (butter,
  salt) and the cooking into the tip, the stars and the mood.
- **The hands at the stand**: the husk's takes cobs from the crate and husks them into the
  bowl (one dropped now and then), the counter's puts them in the pot as wanted, takes a
  done one out, butters it and salts it to the order (the salt off now and then) and hands
  it over; a soft one they throw away. Handing over is seen (playtest 25. 10.): the hand
  leans in over the counter and the cob (or the cup) goes over to the first in the line in
  steps, twelve a second (`crew_figures.hand_over`, on `cornstand.handed`, every machine).
- **The hands work beside you** (the stand, playtest 25. 10.: "let me work together with
  him like another player: he takes stations, I can go anywhere and come first, he is
  always where he is needed and where I am not"): each hand at their own job's station
  unless a warden is at it; then at the free station that most wants doing (the bowl
  running low, cobs ordered at the counter, drinks), never two at one; nothing wanted,
  aside. Their name is on that station's tab; going there you come first and they move
  (`scripts/business/crew_places.gd`, worked out the same way on every machine). The pub,
  the bistro and the Jednota the same (26. 10.), each saying how much a station wants
  doing (`station_need`: beers and bills at the bar, dirty mugs, a keg to change; plates
  on the hatch, tickets at the pass, sausages and slices wanted that are not on the fire,
  the trays low; the queue, deli orders, boxes for empty places). The bistro's pass puts
  the plates on the hatch while anybody minds the floor, a warden too.
- **The hands come and go** (all the businesses', playtest 25. 10.): after the night they
  come up from the stop on the road outside the barrier and walk to their place (a door:
  in and gone; the stand: they wait behind the counter till seven), and when their shift
  is over they walk out through the gate to the road (`scripts/business/hands_commute.gd`,
  drawn from the clock and the books on every machine, the staffroom hands' way). Their
  own bus (26. 10.): the works run, SLUZEBNI on its board, at the camp stop at 6:42 after
  the night and after the closings at 20:45 and 23:45 (`bus_timetable.STAFF_ARRIVE`; not
  on the poles, takes nobody else: "Staff only. Yours is the 380."); a late hand comes off
  the 380's last run and takes their time to be in a few minutes before the shift. One
  still on the way when the place opens is not at work yet (`business_runtime.arriving`):
  nobody at their station till they get there.
- **For four**: one warden a station (the other gets the husking: "Jana is at the
  counter"); the pot, the bowl and what was served are ops every machine applies
  (`scripts/corn/cornstand.gd`, `Coop.send_place`).

### The Jednota (2026-10-20)

*Agent C, phase 4 of the businesses. Decided with the user on 2026-10-20: store, shelf and
till work only; very dear; the guests love it; it needs several hands; its blueprint opens
at 30 guests (was Goggle 4.0); a building of three by three with a Build model and a Builder picture of
its own.*

- **The building.** Three tiles by three, $1800 and the licence (Pult 98) $100; the
  Builder's blueprint opens at 30 guests in the camp (Stavitel partner camps). A long single-storey
  1970s village samoobsluha under a flat concrete roof (`building_models._jednota`, Grok
  faces): the band of shop windows with green racks behind the glass, the glass door
  under a small canopy, the red board with the sheet-metal letters JEDNOTA (Lesna's), the
  crates of empties, the ice-cream freezer and the bench out front, the delivery door
  and the staff door with its bell at the back. The Builder's map has it from the front
  and from behind.
- **Two rooms.** The shop: tiles, oil paint, two tubes; the long green rack at the back
  with the cage trolley beside it, the till's counter on the right by the door and the
  queue along it, the bread rack, the fridge, the shelf of tins and the ice-cream chest
  on the left, the baskets by the door, the books on a shelf behind the till, the
  storeroom's door in the back wall. The storeroom: concrete under a bare bulb, the
  packing table with the shelf of cartons behind it and the trolley beside it, the empty
  pallet, last year's cartons (the stock: click for the books), the locker, the empties.
- **The guests** come in and look round at the racks for a few minutes, then take what
  they came for off the rack into a basket, each kind its own (the drinkers beer and
  salami, the families milk, rolls and ice cream, the pickers bread and veg; one to five
  things); what is not on the rack they go without, and say so in their review if half of
  it was sold out. With their basket they queue along the till in the order they came,
  kept in the shop while they wait; after an hour of it they put it all back and go.
  The camp's own Jednota is loved: a little more on their mood every time.
- **The till** (the counter top, from behind it): their basket's goods are clicked
  through one by one (a beep, the display adds it up, into their bag; the cabbage over
  the scale); then they put their money on the mat, the right money now and then, mostly
  the smallest note it fits under (5, 10, 20, 50); a click takes it into the drawer and
  the display shows the change. The change is counted out of the drawer's four places
  (1, 2, 5, 10) onto the mat, a piece back with a click, CLEAR all of it; GIVE (Enter)
  hands it over. Short and they say so and wait; too much and they keep it (the money
  lost, the score lower). Their receipt in the corner: each thing with its price, rung
  up in ink, the total, what they paid, the change. Papa's score from how long they
  stood and how right the change was.
- **The shelves** (standing at the rack): every good has its place (sweets and soap at
  the top; pickles, beer and veg; bread, rolls and salami; milk and ice cream at the
  bottom), a little picture of it on the shelf's edge, six a place (eight with more
  shelves). The boxes made up in the storeroom wait on the trolley: press on one, carry
  it to its place, let go, and its goods go up one by one as far as there is room;
  anywhere else it goes back on the trolley. What the books have less of is gone from the end of its
  place; a click throws it out.
- **The storeroom** (at the packing table): the cartons off the van on the shelf behind
  it (what the books have that is not on the rack, the trolley or in a basket; what the
  rack will run out of first on the lower board): a click brings one onto the table, a
  drag across its tape cuts it open (with the pallet truck they come open), held down
  the price gun prices what is in it, and onto the trolley it goes, six to a box. BOOKS
  on the frame for the order.
- **The hands**: the till's serves the first in the queue (a coin over now and then) and
  leaves the till to a warden who steps up to it; the second till's (gear) the second in
  the queue at its own counter by the door; the shelves' puts a box onto the emptiest
  place it has one for (one dropped now and then: broken); the storeroom's throws out
  what went off and makes up a box for what will run out first (twice as quick with the
  pallet truck).
- **Dear, and it pays with hands and a busy camp.** The shelf prices are the dearest
  (bread 5, salami 8, milk, beer, pickles, ice cream and veg 4, soap 5, sweets 3, rolls 2),
  the goods cheap off the van; with three hands at forty a day, a camp that sends
  twenty-five baskets a day, served well, pays the building and the licence back in about
  eight days (`jednota_rules.day_model`, `tools/jednota_check.tscn`); eight baskets a day
  lose money.
- **For four**: a warden a station, the others refused it ("Jana is at the till"); the
  rack, the trolley, the queue, what is rung up and the change on the mat are ops every
  machine applies (`scripts/jednota/jednota.gd`, `Coop.send_place("vecerka", ...)`).

### The businesses' shared systems (2026-10-20)

*Decided with the user on 2026-10-20 (Q&A): Papa's ratings; goods that go off; one order
for every place from the office PC once licensed; better gear as the only progression;
hands taken on one by one, each with a job and a shift; places open late into the night.
Built once for all four places (the bistro first); `core/systems/business_rules.gd`,
`actions.biz_*`, `scripts/business/`.*

- **How an order went down (Papa's).** Each order is scored 0-100 from its wait, its build
  against the ticket and its cooking (the slice's two sides across the golden window, best
  in its middle; the chips likewise; the goulash hot off the boil and not catching), and
  the score is the tip (none under 65, a third of the price from 80, half from 95), the
  stars (1-3) and the guest's mood. The guest remembers the best and the worst meal of
  the stay, and their review says so: "The fried cheese was perfect.", "The goulash was
  burnt at the bottom.", "Waited forever for my food at the bistro." (the review reaches
  Goggle as before). Food left on the shelf goes cold (a tenth of its quality every half
  minute, down to half) unless the heat lamp is bought.
- **The shift's end.** At 20:00 (or 23:00 when open late) the till prints its Z report: a
  long thermal receipt with the orders, the average score, the tips, the best and the
  worst order and whose they were, who went away unserved, what was thrown out, the
  takings and the wages tonight, one to three stars for the shift. It comes out of the
  till if you are in the place; else the books keep it (BOOKS, Z REPORT). The books also
  keep the place's running average.
- **Nothing goes off** (the user 7. 11.: "we do not want that in the game"). Each delivery is still a lot dated the day it came, the oldest used first (the books' waste is what is dropped, not what is old).
- **Ordering.** In the place, on the books' ORDER page, as before (the van in the
  morning). With a licence (softsklad.cz) the office PC's SoftSklad window runs every
  licensed place at once: a tab per place, and one order across all of them that one van
  brings for one fee.
- **Gear, the only progression.** The menu is whole from the first day; what money buys
  is better gear for a place, Papa's way: the bistro's second fryer basket (two baskets'
  worth at once), the heavy pan (a fourth place, slower to burn), the dishwasher (the
  dirty plates in, clean out a while later), the big pot (twenty portions, catches
  slower), the heat lamp (fried food keeps hot), the ticket clock (the guests wait a
  quarter longer); the pub's second tap, glass washer and quick coupler; the
  corn stand's bigger pot, butter warmer and husking table; the Jednota's second till,
  pallet truck, chiller cabinet and more shelves. Bought in the books (GEAR) or on the PC;
  each is seen in the room once it is in (the lamps over the pass lit, the clock on the
  wall, the dishwasher on the sink's counter, the fourth slice in the pan).
- **The hands.** Taken on one by one from the three who ask at a place each day (the
  same three on every machine; nobody already working in the camp). Each is a person with
  an ID photo and the sprites of the photo (Grok), their speed (seconds a piece of work:
  9, 6, 4), their honesty (never said: a dishonest one asks a little less, their papers
  are thin, and now and then the books come up short, money or goods), their temper
  (warm, flat, sour) and the wage that follows from them. Each has a job (the place's
  front job first: the bistro's pass, the pub's tap, the stand's counter, the Jednota's
  till; then the others) and a shift (day, or late at half as much again). They are seen
  at their job in the room, at work; one whose station a warden takes stands back. They
  are slower and worse than a good warden: a slice left to burn, a plate dropped, six
  dumplings for four, a badly breaded slice. Every employee arrives with the first shift,
  works their full scheduled hours and goes home with the last shift. Wages fall due
  at the close of the day. Two days unpaid and they leave.
- **The two nobody quite remembers** (asking now and then among the others, every few
  days): *Jaromir*, "has worked here before" though the camp was shut all last year:
  quick, warm, honest, cheap; when the place is shut at night he is at his place in the
  dark, and in the morning the plates are washed and what went off is gone, though nobody
  had a key. *Marta*, references left blank: as good and as cheap, never away, never
  announced in the feed, already at her place when anybody comes in, and her ID photo is
  a little different every other day (the eyes a touch further apart, the mouth a little
  longer). Let go, they do not argue. Neither is ever explained.
- **Open late** (the books' BOOKS page, or the PC): the place shuts at 23:00 instead of
  20:00. The night comes into it: some guests go out to it in the evening (the drinkers
  most), the prices are a quarter higher, the late shift's hands cost half as much again,
  and inside it the night's director plays it by its tension: the tubes buzz and
  flicker, static creeps under the room, something scrapes or knocks in the cellar, the
  breaker drops the lights for a few seconds (once a shift at most), and once a shift at
  most there is one more at a table than came in, facing away, dark, two small pale
  points for eyes, gone at the next flicker or when you look at it a moment. The
  forecast says so: from the afternoon the NIGHT RISK footer alternates with "PUB LATE",
  and the feed says the place is open late tonight. The scares are rare and fast; nothing
  in a place hurts.

### The businesses' polish (2026-10-20, "podniky")

*The user's brief of 2026-10-20 ("bring the four places to the top: looks, mechanics,
hands, sound, readability, economy, co-op"). The camp is about time: one warden manages the
upkeep, the rooms and one place, not all of it at once; a place takes one warden's whole
attention, or hands. Two wardens: one cooks, one cleans, or each holds a place.*

- **The ladder.** Corn stand < pub < bistro < Jednota, in what they cost to build and to
  license ($140/$60, $420/$120, $640/$140, $1800/$220), what a hand asks a day (15, 30,
  35, 40), what a visit spends and what it fills of the guests' needs
  (`data/buildings/*.tres` guest_services): the stand a quick bite and a small drink
  (hunger 45, thirst 25), the pub a light drink and fun (thirst 60, fun 50), the bistro a
  big meal and a big drink (hunger 95, thirst 55), the Jednota the most at once (hunger,
  thirst, fun, wash) and a bag to take home (below). The Builder's card says what a place
  fills ("food, drink, fun").
- **Thirst** is a need of its own (`guest_needs_system.NEED_THIRST`): it falls by day
  (twelve hours to empty, faster for the drunks), a night costs a little of it, their own
  water at the lodging brings it back to about half and no further: a proper drink is the
  places'. A guest short of it walks to one; over their head the blue plate with a cup
  (`need_thirst.png`), in GuestRack's list a NEEDS column with the worst need's plate and
  the words of all they are short of.
- **The Jednota's bag.** A basket rung up at the Jednota goes home with them
  (`guest_needs_system.STASH_FROM`, `use_stash`): food, drink, a magazine, the soap, which
  top their needs up a little a minute whenever they run low, for days, till the bag is
  empty. The top of the ladder pays for the whole stay.
- **The evening rush** (`RUSH_FROM` 17:45 to 20:00): supper time, everybody goes for food,
  a drink and some fun much sooner than by day (`RUSH_SEEK`), so every place has a queue.
  One warden at one place holds it; at all of them, no.
- **Two pointers in the rooms.** The gloved finger and the glint only over what does
  something (a station, a door, the books, a switch); over what is only worth a look the
  eye (`HandCursor.LOOK`, `cursor_look.png`): a click says a line under the room and
  nothing more. What is neither is not clickable.
- **Your hands at every station** (`scripts/business/station_hands.gd`): the right hand in
  the work glove comes up from the bottom of the view with the station's tool, Duke 3D
  style: whole pictures at twelve a second on the hands' pixel grid, lit like the other
  hands, the press phased (wind-up, the act held, the follow-through); the tongs over the
  pot and the grill, the butter brush, the salt, the tap's handle, the bottle, a mug at the
  brushes, the pencil marking a mat, the coins from the wallet and the till, the dart, the
  ladle, the opener, the knife, the wrapping paper; the bare glove for the rest. Off the
  work it sinks; it never turns. Each station says its tool (`hand_tool()`).
- **Papa's slip after every serve** (`station_hud.serve_card`): the wait, the order and
  the cooking as bars, one to three stars as they land, the money and the tip, a word for
  it (POOR, GOOD, PERFECT!), a sound by how it went; SENT BACK with their words when it
  comes back. The money floats up off the counter as before.
- **The Z report's mark.** The receipt has the goods used and the net, all the places'
  takings today beside this one's, the average stars; by it the manager's note in pencil:
  the shift's mark A to E (`business_rules.day_grade`: the orders' scores, how many of
  those who came were served, whether it paid) and the one thing to mend first (another
  pair of hands for the rush, mind the worst dish, order less more often, the wages ate
  the takings). SoftSklad's Books show the last mark and the goods used.
- **The hands by their ways.** Speed is how good and how quick their work is (a quick one
  pours better than a slow one), honesty is the till, and the temper is the guests' mood
  (`TEMPER_MOOD`: a warm hand cheers who they serve, a sour one sours them). A quick, warm,
  honest hand asks the most and can be better than a warden in a hurry. The stand's hands
  stand at their places behind its counter (`crew_figures` in `corn_stand_life.gd`).
  SoftSklad's Staff page says what the one picked is like.
- **The corn stand** gets its drinks: the little table at its end (a third station), iced
  tea run from the orange barrel's tap into a cup, raspberry lemonade poured into a bag and
  tied round a straw, filled to the line (`corn_rules.DRINKS`, `FILL_OK`); a drink slip of
  its own on the rail beside the cob's. The pot's water rolls (three Grok frames). The
  queue stands in a line out into the camp, slanting off so every one of them is seen
  from behind the counter, stepping up as those in front are served.
- **The pub's tab.** Nothing is paid as it is poured: a mark in pencil on the guest's mat
  (a stroke a beer, a cross a shot, a ring a kofola: `pub_rules.TAB`, the board's prices
  4, 3, 2). When they have had their last, or their time is nearly up, the mat comes back
  on the rail as BILL: at the tap's right their mat and the note they put down (often too
  big), and (until 21. 10.: since then one click settles it, "Papa's frame") your black waiter's wallet with its four places; count the marks, take the
  note, the change onto the mat, hand it over. A guest pleased with the evening says
  "make it" a round sum (their tip). Short and they wait; too much and they keep it. Nobody
  comes in a quarter of an hour: the happy ones leave the money on the bar, the cross ones
  nothing. The hands at the tap and the bar settle bills too.
- **The pub's fun** (`core/systems/pub_fun.gd`): the LUCKY 7 in the corner (pull the lever
  down, three reels stop one after another; it is the camp's machine, so a warden plays for
  the fun of it, but three sevens and the pub cheers); darts at the board on the left wall
  (hold to aim, the hand sways the longer you hold, three darts against the last guest's
  turn); oko bere with the Czech pack at the second table, two dollars a game against
  whoever is in. The guests have their go too (`taproom._guests_play`): what they feed the
  LUCKY 7 is the pub's takings, their darts stay in the board; they like the pub better.
- **The bistro's grill and bufet.** On the kitchen island the grill (a station): sausages
  out of the box onto the grate, turned with the tongs, brown on both sides onto the rack,
  black into the bin; at the pass a klobasa plate is a sausage, a spoon of mustard and a
  slice of bread. In the dining room the bufet counter (a station; since 21. 10. the soup is on the kitchen island and the bottles are the floor's, "Papa's frame"): the soup of the day
  ladled into a bowl (two ladles; a third slops) and over the counter, quick and cheap;
  the big drinks in glass bottles, kofola and malinovka, a ticket of their own for some
  guests, opened with the opener (hold on the cap and lift: the cap flies off and lies
  where it lands). Hands for the grill and the bufet.
- **The Jednota's whole range and its deli counter.** The rack's top shelf has playing
  cards and magazines, the rum stands by the beer, the cigarettes are behind the till (they
  ask; you take a pack off the wall before it can be rung up). At the till counter's far
  end the deli counter: salami, cheese, bread cut to the weight they ask (in deka): slices
  off the piece onto the scale (each a little thicker or thinner), the scale's window says
  the grams, wrap it in paper, hand the parcel over; short and they want more, over and
  they take it but it counts against you. The parcel goes into their basket and is paid at
  the till by its weight. A deli hand.
- **For two.** Every new thing is an op of its place (`cornstand.act`, `taproom.act`,
  `kitchen.act`, `jednota.act`): a drink served, a bill settled, the slot's spin, the
  darts in the board, a sausage on the grill, the soup pot, a deli order, a cut kilo; the
  money is wherever it was taken (the till follows the host's). Checked on two copies by
  `tools/podniky_coop.py`.

### Papa's frame (2026-10-21, decided with the user)

*The user after playing: "at first sight terribly complicated, I don't know where to click;
the animations choppy; unclear how to serve; somebody orders ten minutes before closing and
doesn't wait; I can't see their patience or how I did; I can't tell chips from fried
cheese; the bistro all over the place; the books somewhere else in every place. I want it
like Papa's games, the same in every place." The same depth, but clear the first time,
quick, juicy and worked the same in all four places. Where this and older lines above
disagree, this wins (the older lines say so).*

- **One frame** (`scripts/business/station_hud.gd`) in all four places: the tickets across
  the top (each the guest's face as their patience goes, `guest_face.gd`, what they want as
  its picture and word, the patience bar green to red); the picked one big in the corner as
  a checklist (ticked when done, red when wrong; the Jednota's is its receipt); under it
  SERVE (Space, Enter), lit when something is ready to hand over; the bar: BACK (S), the
  place's stations as tabs in the order of its chain (picture, key 1-9, name; a steady
  amber light where something waits, blinking red where something burns), the shift's mark
  so far (A-E, the average stars, the run), the clock to last orders, BOOKS (B) always in
  the same place.
- **You come in at work**: the station you were at last in the place; the first time the
  first of its chain (the stand's counter, the pub's tap, the bistro's floor, the till),
  never the cellar or the sink. A tab to another room's station takes you there.
- **After a serve nothing stops the game**: the stars, the score and the tip fly up over
  the guest (or their ticket), the guest says a line, the slip slides in at the side for a
  moment; three good ones in a row and more is a run (x3) with a little on top of the tip
  (`business_rules.combo_bonus`), the one new money in the brief besides the prepared goods.
- **The next step lit** (each station's `next_hint`): what to do now breathes warm in its
  own shape in the room (the hover's glint shader, softer: `station3d.show_hint`; a spot of
  the surface as a patch of it), a tab or SERVE glows; no frame drawn round anything (the
  corner brackets read as a web page's, playtest 25. 10.). Standing still a while a
  see-through glove shows the gesture (click, drag, hold, rub). No text tutorial. Options
  "Work hints" switches it off (the warden's, `profiles.gd`).
- **Every bar is the HUD's** (playtest 25. 10.: "nicer progress bars, to go with the main
  HUD"): the tickets' patience, the timers' plate (bevelled as the frame's buttons, a
  column a thing with its done window lit dim green), the slip's WAIT / MADE / COOKING and
  the meters standing in the rooms (the tap's pour, the keg, the grill) are LED segments
  as STAMINA and LIGHT are (`RETRO_UI.draw_segments`, `station3d.set_meter`).
- **Smooth**: the camera's glide to a station, the tickets sliding on the rail, things set
  down hop, plates, cobs and bottles fly to the guest in an arc. Only the gloved hand stays
  Duke 3D, frame by frame (the old "camera in steps, twelve a second" is gone).
- **Patience everywhere**: on the ticket, on the face, over the guest in the room
  (`guest_mood.gd`: dots, the watch, a red scribble; a line and a grumble as it gets worse;
  at the stand their feet stamp). Who waits on their feet (the stand's queue, the
  Jednota's) fidgets in their impatient picture as it runs low: a hand on the hip, a look
  at the watch (`<sprite>_wait.png`, `guest_mood.show_wait`).
- **Last orders** half an hour before a place shuts (19:30, 22:30 open late): the bell, the
  word across the view, the feed; after it nobody new goes there (`guest_life.order_hours`)
  and nothing new is ordered; who ordered waits to the end of their patience, past the
  closing hour; the Z report comes when the last of them is served or gone.
- **The books the same everywhere**: MENU, STOCK, ORDER, STAFF, GEAR, Z REPORT. MENU is
  switches only (`business_rules.MENU`, `actions.biz_set_menu`): what is off is not
  ordered (the pub's guests have a beer instead, the bistro's the next dish they like, the
  Jednota's baskets leave it out); each place's own thing never goes off; a station whose
  dishes are all off has no tab (the stand's drinks, the pub's bottles, the grill, the soup,
  the deli).
- **Food and goods readable**: at the stations they keep their pictures' own pixel (the
  91 px a metre rule does not hold for them, `station3d.fine`), the plate's food is a
  quarter bigger, and the tickets carry a bigger picture with its word. The pictures are
  drawn with bold outlines and colours of their own: chips are not fried cheese, beer is
  not kofola, a raw cob is not a boiled or a mushy one.
- **Each place's own sound**: the pub and the dining room murmur from their guests, the
  bistro's kitchen works, the Jednota's tubes buzz and a till beeps while somebody queues.
- **The corn stand** is the frame's model; its camera stands higher so the guests at the
  counter are in the picture over the work.
- **The pub**: the bill in one click (BILL on the rail or its mat on the bar: the marks'
  money and the round sum, no change counted: change is the Jednota's); the games stay in
  the room off the tabs; the keg that will not pour is red on the cellar's tab wherever you
  are.
- **The bistro rebuilt**: the cellar is optional (cut chips and breaded cheese can be
  ordered ready, half as dear again, and go onto the trays by themselves; or a hand); the
  kitchen cooks and plates, the soup of the day moved onto its island beside the grill;
  the floor (the dining room's counter) opens the bottles and takes the plates the pass
  put on the hatch out to the tables (SERVE): the wait is counted till the plate reaches
  them. A hand for every room: the cellar's, the kitchen's jobs, the floor's (new role);
  without a floor hand the pass's hand carries the plates out.
- **The Jednota**: the till is the core (SERVE is GIVE); the shelves and the storeroom are
  for the hands and the other wardens, but their tabs light when the rack has empty places
  and the trolley nothing for them; the queue's patience over their heads.
- **By day plain play, by night the uncanny** as before (open late, PROTOTYP 540, Jaromir
  and Marta are untouched). The hands stay worse than a good warden.

### The books and the money (2026-11-08)

Richard: „polishnout UX managementu podniků, UI knih, správa zamstnanců zboží objednávek, nějaký staty profitu a nákladů a tak.. pokračuj prostě v polishmentu management stránky hry"

- **The book on the counter** is as big as the screen allows. The line of pencil under it now goes over the foot of the picture (`closeup_view.strip_over`), so the page is scaled to the whole height: ×3 at 1366×768 where it was ×2. The staffroom's book the same. Five tabs: Goods, Menu, Staff, Gear, Accounts.
- **Goods and orders are one page**: what is on the shelf, how many days that lasts at what the place goes through (or what is on the van), the packs written in with − and +, what a pack costs, the total and the cash. FILL writes in enough for a few days (`business_rules.fill_order`: `COVER_DAYS` of `use_per_day`, never more than the shelf holds, nothing off the menu). SEND ORDER and the van's fee stand on the same page. Automatic ordering belongs to Boss 98. The line of pencil says a row in full when you are over it.
- **A hand's card**: the ID photo, the wage, at work or away, how fast, the posts as ticks (one at a time), day or late shift, let go, and back to who is asking.
- **Accounts**: Today and Yesterday: takings, goods (what was used, at what it cost), wages, the van, short, PROFIT; what sold, went away, the average. The last seven days' profit as a chart, the seven days added up and the place's whole run, the last shift's mark, the hours, OPEN LATE, Z REPORT.
- **What a place costs** is written where it happens: `today.used` good by good, `today.van`, `today.short_money`; the day's close writes the wages and adds the day to `site.total`. `business_rules.day_money`, `sum_money`, `last_days`. The hands' own orders go by the same use (`restock` with the site).
- **The camp's own book**: `biz.camp {today, history}` through `actions.note_camp`: lodging, facilities, staffroom wages, electricity, repairs, advertising, and what was invested. `business_rules.camp_day(biz, back)` puts it together with the places: income, costs, profit, each place by what it left.
- **CampStat, Money**: the cash and the profit of today, yesterday and the week on the LCD; a table of the lodging, the facilities, each place by what it left, the staffroom's wages, electricity, repairs and the profit, three columns; the week as a chart (came in, cost, the cash at each day's end). Investment is written apart, so that a new bistro does not read as a bad day. Fits without a scrollbar.
- **SoftSklad**: Stock has what goes in a day and the days left; Order has Fill up, every licensed place at once, one van; Books the same sums as the book on the counter and the week's takings against its costs.
- **Personal 98**: a place's hand has their posts and the late shift there too, not only the staffroom's.

### Boss 98 (2026-11-08)

Richard: „Nějak kompletně překopat program na 7mičce. chybí tam kuželky, je to nepřehledné přes ty horní taby... udělej ho celý uplně odznova, prostě managerský program"

One program in the place of SoftSklad's five (`scripts/os98/apps/boss_app.gd`, Šéf 98 in Czech), on tab 7. The idea is the boss's desk: a green leather frame with gold lettering (Grok, `tools/artgen/boss_art.py`), down the left a key for each page and each place, like a desk intercom with its lamps. There is no row of tabs along the top. Where you are is the one brass plate that is down.

- **The desk**: Overview, The order, People, Accounts, and under them every place in the camp (the bowling alley too) and the staffroom. A place's key has a lamp (green running, amber wants a look, red on fire, grey shut) and what it has made today. The same red count is on the taskbar.
- **Overview**: the day's takings, costs and profit and the week's on the LCD; the places in rows (open or shut, hands at work, who waits, takings, profit, seven days, what runs out first; a row opens the place); Wants you (a click goes to what mends it); the week as a chart.
- **The order**: the goods of every place on one sheet, what runs out first at the top, the sheet turning in pages and not re-sorting under the mouse. Fill up writes in every place for a few days; one van, Send.
- **People**: everybody in one list, the card beside it (where they work, a click moves them; their post or the staffroom's jobs, the late shift, let go); who is asking today with what they would cost at each place.
- **Accounts**: every place side by side for today, yesterday, seven days or all told, a bar for who makes it and who loses it, the staffroom's wages, the sum; the last days' profit up and down from the line.
- **A place**: its band with its picture, the hours; its goods with the order on them (or its menu, or its gear); its day against yesterday, the last shift's mark and the one thing to mend, the hands on it. The order written anywhere is the same order.
- **The staffroom**: what the hands did today, the lockers and the armchair.
- **One licence** ($180, `biz.licences` "boss"), bought in the program or on softsklad.cz. A licence or an install of the five old programs counts, so an old save has it.

### The warehouse

Playtest 14. 11.: "every place has its own stock you order to, the corn stand only ever one
box; a warehouse of racks, each rack picks which place it stocks, and filled you see the
goods there" and then: "SKLAD an indoor building like the staffroom, the inside like the
whole game, the vibe of the reception's store room or the staffroom's boiler room".

- A shed of grey boards (Washrooms & staff, 2 x 2), a plank door in a frame, SKLAD painted
  over it. You walk in like into the toilets or the generator shed: a plank-walled store
  room under one bare bulb, four steel racks (three along the back, one by the left wall)
  and the junk of years by the right one: crates, boxes, a chair, a bucket, the coats.
- A click on a rack gives it to the next of the camp's places (then none); its chalked
  board says which. Each rack holds three more packs of every good of its place, kept
  full by the orders; what is over the place's own shelf stands on its racks as boxes
  with the good's name on them.

## 7c. The staffroom and the camp's own staff

The user, 21. 10.: "a fifth tab in SoftSklad where you hire staff who clean; a staffroom
building with the PC as an old chunky laptop, a mattress to sleep on in the boiler room,
a sofa, a fridge, a coffee machine, a TV... no cleaning gang: picking a hand like in the
businesses; they rest in the staffroom, or take your bed if they have none; one locker in
the second room, more bought in the books with a picture; one locker one hand; no
staffroom, no hiring; they go to the cleaning events, the raccoons, the deliveries, all
the things that bother you by day; they prepare the lodgings, clean them, make the beds;
what each of them does is set in the books or in SoftSklad with toggles; they go home at
night", and: "curtains, for the enemies, the Photographer; it must work in co-op, I must
see the others sitting at the laptop".

- **The building**: a Utilities build in Builder 98, two by two, one for the camp ($360,
  `data/buildings/staffroom.tres`, `builder_authority.ONE_ONLY`). A 1970s Czech village
  prefab hut: dash plaster, a tar-paper flat roof, the boiler room as a lower annex with
  its brick chimney, a plywood door with an enamel PERSONAL plate, the coal hatch.
  **One plan for the inside and the outside** (`scripts/staff/staffroom_plan.gd`): the
  building in the camp (`building_models._staffroom`) is built with its rooms in it behind
  real glass, so from the camp you see in: the lamps (somebody in, dusk, power), the
  curtains as they were left inside, the hands lying on the mattresses or on the sofa, the
  laptop's glow, another warden at the laptop or the books.
  The user, the same evening: "the hands go home for the night; the mattress to sleep on
  is the player's" — the boiler room's mattress is the warden's bed (from the evening a
  click lies you down, the night passes as in the office's back room: `lodge_bed.gd`'s
  "staff" bed), the hands rest sitting in the lounge, and everybody goes home at eight. The room you walk into is the
  same boxes in the service interior's own world, its windows real views of the camp
  (`window_portal.gd`), each with a curtain to draw (the Photographer's flash, the Silent
  Man's watching: `service_interior.photo_windows`).
- **The rooms** (`scripts/staff/staffroom.gd`, point and click, one smooth walk through the
  open doorway): the lounge (the sofa under the window, the formica table with the laptop
  and the books, the counter with the coffee machine, the fridge, the TV on its cabinet
  with three programmes and off, the safety poster, the calendar, the coats); the boiler
  room (the coal boiler and its glow, the coal, your mattress, the lockers with their
  hand's name, coat and boots inside, a free one bare); the armchairs bought for the lounge.
  The lockers and the fridge have doors on hinges, the fridge its bulb; the TV on is heard
  and seen through the window. They stand alike for every warden
  (`scripts/staff/staffroom_things.gd`, `biz.staff.room`; 22. 12.).
- **The laptop** (`scripts/staff/laptop_view.gd`): you sit down at it and the close-up
  comes up (Grok, the laptop on the table, a mug, the ashtray); on its screen the office
  PC itself, the same machine (its os_shell, programs, mail, Builder), drawn sharp at the
  window's resolution onto the screen's four measured corners, the mouse and keys mapped
  back. S or a click below stands you up. One warden at the PC at a time, here or at the
  office; the others in the room see them on its chair from behind and their screen on
  the laptop.
- **The hands** (`core/systems/staff_rules.gd`, `GameState.biz.staff` through
  `actions.staff_*`): the same people as the businesses' (their photos, speed, honesty,
  temper and wage), those who ask at the kind "staff"; one to a locker (one to start,
  up to five, each dearer); a seat each in the lounge (the sofa's two, armchairs bought
  up to three). Their day
  (`scripts/staff/staff_runtime.gd`, run by the camp's machine, drawn on every machine from
  `biz.staff.act`): in from the road at seven (a quarter of an hour apart), coffee on the
  sofa, then out to the nearest thing they are set to: a bin bag, raccoons in the bins (the
  broom), the wholesaler's van at the gate (signed for), a branch (sawn up), a lodging
  (its tasks one after another, the bed made last); back, sitting in the lounge between
  jobs; with nowhere to sit, in a made-up lodging nobody is in ("Hanka has nowhere to sit:
  she lies down in C2"), which is unmade when they get up. Home at eight, all of them.
  The day events they take show their name on the TODAY list; you may still do it first.
  Marta is seen only now and then. They walk, sweep, saw and mend in their own pictures from
  every side (`scripts/staff/camp_hand.gd`, 22. 12.), one sound of the work at a time; into a
  lodging or the toilets they go by the door, and are heard through its wall till they come
  out.
- **The books** (`scripts/staff/staff_ledger.gd`, on the table; the book itself, its tabs,
  pencil and stamp `scripts/closeup/book_closeup.gd`, the businesses' book is the same one):
  STAFF (who, where now; the one picked: photo, wage, let go, a pencilled box for each job),
  HIRE (the lockers one under the other, whose or free, one more bought there; today's
  applicants, their photo and papers), LOCKERS (the catalogue cut-outs of a
  locker and an armchair, the next one's price, buy), TODAY (what was done, the wages).
  **Personal 98** (`os98/apps/staff_app.gd`): SoftSklad's fifth program, licensed at
  softsklad.cz, the same from the PC or the laptop with 98 check boxes. Wages are paid with
  the businesses' at the day's close; two days unpaid and they leave.
- **Firewood** (playtest 14. 11.: "the guests put the logs on the fire themselves, the player
  sees to it there is always enough split... automate it within what is there, a job for
  the staffroom's hands; without staff, splitting once a day should do"): the bonfire's
  woodpile no longer fills by itself; in the evening the guests at the fire put a piece on
  when it burns low and light a cold one with one; nothing split, the fire stays out and
  they get little of it (and say so). A full pile (eight split halves) lasts an evening:
  the warden splits at the block, or a hand with Firewood (Dříví) ticked in the books
  splits a pile run down by three back to full. Low, the pile has its plate on the right
  (FIREWOOD, what is left). The pieces on the pile, on the fire and flying in are the
  block's own split halves.
- **The camp running without you** (Richard 8. 11.: from being there alone, keys at the
  desk, toilets, tents and the corn, through cabins, hands at the stand, the bistro, the
  pub and the staffroom to "when I have plenty of staff the whole camp should run by
  itself and I only help out when needed"; `tools/provoz_check` builds it all and leaves
  it alone). Each piece of the camp passes from you to a hand:
  **The reception** (job Reception, one hand): behind the counter at its end all day
  (`desk_room.HAND_SPOT`, seen through the panes too; a step back while you are at the desk
  yourself; the guest does not ring at them), takes in whoever waits with a lodging made
  up (the others wait, not the whole line behind them), writes them in the book on the
  desk (`checkin_desk.add_by_hand`), pays the electricity, and with the job Bookings
  answers a booking letter every 25 minutes, oldest first (one no bed could be found for
  in four hours is declined). Bookings off, the letters wait for you: who comes is what
  comes for them at night. **The lodgings** the hands see to include the ones booked by a
  party still on the road (they walked past those), and a lodging somebody stands at the
  desk for or is on the road to goes before anything. **Repairs** (job): a lamp out or burning
  low, a toilet, a shower or the pump out of order, the main at the generator in the
  morning (the fault in its circuit stays), at what it costs you; not the sewer.
  **Guests** (job): the lost boy and the noise are yours till the half of their time, then a
  hand goes. **Goods** (`business_rules.orders_itself/restock`, `business_runtime._watch_goods`,
  every half hour of the clock). Order supplies yourself until you buy AutoRestock
  in Boss 98. It covers the whole camp, except paused sites. One order and one van,
  keeping a cash reserve. Up to three jobs in a row before going back for a sit-down; past eight
  with somebody still at the desk the one there and the one at their lodging carry on (an
  hour and a quarter at most). Hands do it without a sound at your ear
  (`actions.quiet_service`).
- **Being told** (the same day: "I must be told about everything, by notifications, or the
  more complex things by visiting the businesses or on the PC; think of something clever
  and simple"). One rule: **a plate on the right is what wants you.** What a hand has shows
  their face, dimmed, after the free ones; what a hand will get to dimmed with no face
  ("~": `staff_rules.covered`; Richard's P30); what is only to know about has its person's face
  at full strength (Away, Owed, Resigned). New: booking letters nobody answers (with how
  many), the electricity coming due, a lamp gone out by itself. A lodging somebody is coming
  for goes to the top with their time under its word. No pager and no mark on the
  screen for what a hand has or will get to. **The PC**: CampStat's first page is the camp by
  its departments (`scripts/staff/camp_overview.gd`): who runs each (a name, or You), how it
  stands, the button that sees to it, a light (green somebody else's, amber yours, red wants
  somebody now): a full crew is a green column; and yesterday's takings. Its Log page has what
  has gone on, newest first (the feed's lines as they came, the hands' work): they
  are gone from the screen in seconds. The morning's first line is yesterday in numbers.
  **A place you walk into** says on the feed what it sold today and what is running out; the
  rest is in its books.
- **The post on screen**: the second monitor's order (reception/post_delivery.gd) is a
  plate at the right edge with the arrivals (`arrival_strip.gd`): the yellow post van
  while it comes (the bar filling), the parcel while the postman waits at the desk (his
  patience running down, red and blinking at the end).

## 8. The pipe crawl (sewer repair)

*The chamber and two in the pipes, 2026-10-18 with the user ("let them find out it is not
a good idea").* Down the sewer's hatch is a pumping chamber, dense and wrong: wet stained
concrete, a gutter running out of a pipe mouth low in the back wall (its grille hanging
open, claw marks, hair, hand prints going in, a child's shoe), a wall of valves and
gauges, a bare bulb that will not stay on, and an amber 1980s terminal that draws the
network under it and blinks where the pressure is lost (and on the worse nights a MOTION
line wandering from pipe to pipe). Click the pipe mouth and you crawl in, broken or not
(nothing broken: nothing to mend, the raccoon as ever). Two can go down together: the
same pipes, each sees the other lying in them (from behind, the soles of their boots;
from the front, their torch in your eyes; from the side across a junction), and their
body fills the pipe: you cannot get past, head to head one of you backs up, feet first
(tap S); close up the walls close in. Each has their own raccoon.

*Reworked 2026-10-18 with the user: the raccoon. Staging `scripts/pipes/pipe_director.gd`,
its catches `scripts/pipes/pipe_catch.gd`, the crawl `scripts/sewer_pipe_minigame.gd`.*

**The hole is the raccoon.** A sewer only breaks because it chewed through the pipes,
so whenever you climb down, it is there. The night sewer job is the family's (the user,
25. 10.: "the whole sewer incident was to be one of the father and the boy's attacks"): it
comes only on a night the boy has gone to the pipes (§5a.2, `night_jobs.add_boy_job`;
`sewer_chance` is 0), and the raccoon is in with him on a hard night. How far it goes is that
pressure (omens.pressure) as a level, and as many holes to clamp:
1 (one hole): chittering far off, claws over the crown, its eyes at the end of the beam,
trails of its guts along the floors; it never comes near; its little wet hand prints on
the ladder after. 2 (two holes): a snare of its guts across a pipe you will want (seen
from the junction: go round, or crawl in and tear free while it comes for the noise and
bites); it stands upright at the end of the beam, peers round the next corner, crosses a
junction dragging its belly, copies your crawl from behind, hisses like a hole from a
dead end. 3 (three holes, two snares): the hunt: blind, to your last noise a junction at
a time; from next door it chitters, and after that it takes you. Torchlight down a
straight pipe makes it rear up, its belly opens in three frames, its guts let go
everywhere and it is gone for a while.

**The catches** (the worst thing in the game, each a few seconds in steps): a rope of its
guts with little fingers at the end wraps your hand and drags you down the pipe to its
belly opened like a mouth; dragged back by the ankle, your hands clawing, then it climbs
down onto your face; the torch dies, one wet click, the torch comes back and its face is
right there, the jaw opening too far; a wall of guts up the pipe, your hands sinking; it
takes your free hand down out of sight, the torch drops, in its light it eats your glove,
looks up. Then the dark, and you come to at the foot of the ladder, hurt, the clamp lost.

**The crawl**: pipes 80 cm across (the old brick ones tighter and slower), crawled in
three pulls a pipe (the free hand reaches, slaps down, the body drags after it; the head
knocks the crown now and then); you cannot turn round, lying in a pipe: at a junction
A/D (or the pointer to that side) turns your head into a side pipe and the hand takes the
edge, W or a click takes you in; the first junctions the head goes to each way on by
itself. Almost no light but the torch; everything rings with a metal echo (the PipeEcho
bus), the rusted steel pipes ring under your knees; your own breath and heart rise as it
comes; slime, moss, drips falling, hair, a dead rat, a child's bear.

The original design:

Inspired by pipe-crawler games: you crawl the sewer with only a hand-drawn paper map of
the pipes. The map does **not** show where you are. You can only turn at junctions and
never turn around 180°; you navigate by coordinates printed at junctions, by counting your
turns, and by rare landmarks (cracks, scratches, junk). The broken section is marked on the
map. Hold E at the leak to clamp it, then find the ladder again. From day 3 (or at night)
something lives down there: it moves a junction at a time toward you, your light held on it
down a straight pipe holds it back, and you hear it first. One red high-heeled shoe lies in
one of the pipes. Code: `scripts/sewer_pipe_minigame.gd`, check: `tools/pipes_check.tscn`.

## 8b. The generator shed and the board

The shed is entered like any interior (`scripts/shed/generator_shed.gd`): the set room is
full of junk in front of the steel door (shove it aside, once), the switch room behind is
locked (the key hangs on the office noticeboard) and holds the distribution board. Its
close-up is a Grok painting of the real board with the lever, the breakers, their lamps
and the ammeter painted onto it (`scripts/breaker_panel.gd`). Some nights a coat hangs in
the corner; after you have been at the board, it does not.

## 8c. The lake trip

The keeper's rowing boat (`scripts/lake/lake_trip.gd`, the boat itself
`scripts/lake/boat_rig.gd`). The far shore is his boathouse: looked at like an interior
(the camp across the water, its lamps at night), his logbook in the doorway, his jetty to
fish from (carp and pike to the kitchen, now and then a red shoe). Sometimes at night
something long passes under the boat. Nothing there is required.

Polished on 21. 10. (the user: "totálně polishnout lodičku, single i coop"):

- **Into the boat.** E by it: your eyes go down from the jetty onto the aft thwart in one
  smooth move, the boat dips and rolls under your weight, the oars come up out of the
  boat into the rowlocks. You sit facing the bow (the game always rowed forwards, for
  play: pushing the grips drives the boat on). Before you have pushed off, E gets you out
  again; near either jetty the boat comes alongside by itself (eased in, turned to lie
  along it, the rope) and you climb out onto it. Off the keeper's jetty you have to be out
  on the water before it takes you alongside again (it took you straight back, so the
  far shore could not be left by boat at all).
- **Rowing.** W pushes both oars through a stroke, held stroke after stroke in a rhythm
  (1.2 s): the boat surges on the drive and glides between; S backs water; A and D push
  one oar and back the other and the boat turns on the spot, with W one oar rests and it
  turns as it goes. The water holds it (along the hull, much more sideways, its turn),
  the wind drifts it when you sit idle, the shore and the jetties knock it back. The
  mouse looks round from the seat as it does on your feet (115° each way, up and down);
  the hands on the oars drop out of view when you look away or down into the boat. The
  HUD says the keys at first and when you sit idle, and the way out by the camp jetty.
- **The boat everybody sees** (`boat_rig.gd`). Its hull rides the swell (more in the
  wind, a lot in a storm), heels into a turn, lifts its bow on a stroke, knocked about by
  steps and lurches. The oars (`rowboat_oar`, Blender) lie in along the thwarts while
  nobody rows and are pulled stroke by stroke in the rowlocks: in at the catch squared,
  through the water, out feathered flat. A splash where a blade goes in, the swirl it
  leaves behind in the water, drips off it on the way back, rings off the stern while the
  boat makes way. After dark its storm lantern hangs lit from the stem post (the glass
  glows, the boat in its light; your hands catch it). Its sounds where it is: the stroke,
  the water rushing along the hull, the drips, the creak, the step in and out, the rope
  (ElevenLabs, `tools/audiogen/prompts_lake.tsv`).
- **The hands on the oars** are two pictures (the left and the right glove of
  `hands/oars.png`), each through its own stroke, twelve frames a second like every hand,
  lit like every hand (Hands.material), the oar running on out of the picture as it
  swings.
- **The far shore** stands clear: the land round the camp (geo_world.gd) kept
  the village's houses in the water and through the boathouse; the lake and twelve metres
  round it are the game's own now.

## 9. Weather

A designed state machine in game minutes (`core/systems/weather_system.gd`): clear about
half the time, fog favoured at dawn, storms in the late afternoon and evening, ~7 changes
per day, 40 s visual crossfades. The anomaly (red haze) only at night, rarer and more
likely the stranger the camp (hrotfaktor), at most once a day. Rain closes outdoor
attractions.

## 9b. The camp world: weather, light, sound, body

The camp is where the game is lived, so it has to read as a real place at every hour and
in every weather (agent B's polish, from 20. 10.; the list is in TODO.md, WORLD POLISH).

- **The night is lived in.** A cabin, caravan or tent with its guests in is lit after
  dark: a cabin's red curtains glow from a lamp behind them, or in one cabin in three the
  blue of a telly flickers through them; a caravan's curtains glow orange, a tent glows
  through its canvas, and their light lies on the grass in front. Each lodging puts its
  light out at its own time between 21:00 and 23:30; now and then one lights again round
  three in the morning, and before dawn some are up early. With the power off the cabins
  have candles. The same windows light on every machine in co-op.
- **The sky.** A clear night has its stars, the milky way and a full moon; under cloud
  (rain, fog, snow, the storm) the night is overcast and the moon hidden. The reception's
  lit windows show the office and the back room behind them.
- **Your breath** shows in the cold, a puff drawn see-through as Build drew its smoke,
  only as bright as the light it is in: at night you see it in your torch.
- **The evening** keeps its clock: gold from four (a low golden sun, cool shade, long
  shadows), red at a quarter past six with the sun gone (red where its last light falls,
  lilac in the shade, the haze rose), the blue hour round seven with the lamps coming on,
  dark from eight.
- **The morning.** Before the sun a clear sky turns rose and peach low in the east, the
  last stars going out over it; mist lies over the meadow and the lake at first light and
  lifts by half past eight. The meadow is a late-summer meadow, green and straw, until
  the autumn dries it.
- **The sky's colours** are the game's surreal look, painted fine like the old Build
  skies (no big blocks): a blood-red west at sundown with a hot pink afterglow over the
  violet shadow of the earth in the east, a rose, coral and violet dawn, a purple blue
  hour with a last red line under it. **Winter coming**: from half the campaign more and
  more days without weather of their own go under a leaden grey lid instead of the blue
  (from four fifths all of them); their evening is a dull red slit under the cloud, their
  night overcast, no dawn glow.
- **Clouds over the world**, not only painted in the sky, and with body, not flat
  cards: high thin streaks lying flat far up; in the middle a deck of cloud with a dark
  belly, sides and a lit top, seen in perspective to the horizon, moving against the
  scud as you walk, its sun side lit (rose at dawn, red-orange at sunset); low dark scud
  racing in the wind under rain, each a cluster of puffs.
  The weather sets how many of each are out (they come and go one by one as it turns),
  how dark their bellies are and how fast they go; they drift with the wind, take the
  hour's light (dark against the red after sunset), the lightning lights them, and cloud
  passes over the moon. In fog they are hardly there. The sun, the moon and the clouds go
  with whoever is looking, on the bus too: they never sink into the ground behind you.
- **The lamps** are the light itself at night: the bulb bright, its cone of light a warm
  shaft that shows faintly in clear air and fully in mist and rain.

## 9d. Through doors (2026-11-04, the user's playtest)

"The cabin's door has black behind it when it opens; I want a smooth way through into the
room, as at the reception. AT EVERY BUILDING." Every building with a room (cabins, caravans,
tents, the toilets, the showers, the substation, the pub, the bistro, the Jednota, the
staffroom, the bowling alley) is walked into and out of on foot, no dissolve:

- **In.** Up to the door, the hand on the handle, the leaf swings out on the room itself: the
  doorway shows the room from your own eye carried through the door, so it grows as you come
  and has the room's lamp, its mess, its guests. In the doorway it fills the view and the
  room takes the walk on from that very spot to where you stand in it.
- **Out.** Esc: the room's eye turns to its door (off the wall first: the curtains and the
  coats hang there), the leaf opens on the camp seen through it, and on the step outside the
  camp takes the walk on. From a kitchen, a cellar, a station, the boiler room: Esc goes back
  to the room with the door first (the bowling's hall), then out.
- **Painted doors made real.** The pub's, the bistro's, the Jednota's and the bowling's doors
  were part of the front's picture: each is a leaf now, its face cut from the same picture,
  the pub's an old double door. The substation's two steel leaves open together.
- **Tents.** You go in on your knees. Unzipped from inside, a tent is unzipped from outside:
  the flap rolled up either side, the tent's inside seen through it from up to 26 m (the
  other warden kneeling in it, in co-op), and it stays so for everybody till somebody zips
  it up again; a guest who checks in zips it.

## 9c. The body in the world (2026-10-21, decided with the user)

The user: "it still feels a bit like I'm a spectator, a car, a tank... the trees and the
world are static, we need to finish all of it." Bodily but quick (Firewatch, Dishonored),
the Build look kept but wider, the camera always smooth and only the sprites and hands in
steps. The list and the numbers before and after: TODO.md "POHYB, KAMERA, INTERAKCE".

- **Quick feet.** Full speed in under a tenth of a second (ground 46 m/s², stop 34 m/s²): let
  go of W and you stand a hand's breadth on (0.19 m walking, 0.36 m from a sprint); a turn
  back is 0.17 s, no skid. In the air you keep what you jumped with: a little push (3 m/s²),
  hardly any brakes.
- **The head on the ground.** The bob goes by the ground covered (a step every 0.74 m, 1.02 m
  running), lowest as the foot comes down, with that foot's sound; side to side over the foot
  that bears it. A landing, a stop from a walk and going down on your knees are one spring
  (smooth, a little give). The lean: into a sidestep and a little into a quick turn, by the
  turn's speed (it was set per mouse event). Nothing of the camera steps: the old 12-a-second
  bob is gone, and the head is drawn between the last two physics steps (frames are capped at
  50, physics runs at 60: a double step every fifth frame shook every walk).
- **Build, wider.** FOV 72° (Options 60-90; rooms are 68-70), up to 4° wider in a run. A look
  up or down is first Build's shift of the picture (a moved frustum: the verticals stay
  upright), eased in up to 12°, then the eye turns: down to 80° (your boots, under the
  table), up until the picture's top edge is 2° under the zenith (55° at 72°, with room for the run's wider view). **Where the
  shift breaks**: beyond ~15° the shifted frustum stretches the top or bottom of the picture
  (Build's own look at full tilt) and the sky's zenith pinch comes in sooner; at the zenith
  the sky panorama and the cloud deck pinch to a star (seen looking 68° up), so the eye stops
  short of it. The hands, the HUD, the fog and the palette post are 2D or screen-space and do
  not mind. Anything that copies the camp camera must copy its projection
  (`building_interior._update_inview`); "where the warden looks" is `player.look_basis()`, not
  the camera's -Z.
- **The mouse** moves the eye in the same frame (no smoothing, no steps; until then 0.72 of it
  in 1.4° steps); X and Y each their own speed.
- **Options "View and body"** (the warden's, `profiles.gd` "body"): FOV (72), mouse X and Y
  (100 %), head bob and lean (100 %; 0 against sickness), crouch held or toggled (held).
- **Crouch and crawl.** Ctrl: crouched (held or toggled), twice quickly: on your belly (a place
  you stay in until Ctrl or Space; a long hold would clash with holding it to stay crouched).
  The eye goes down smoothly (0.5 m, 0.87 m), you go at 1.9 and 0.85 m/s, your steps 7 and
  12 dB softer, lying down you fit under 0.6 m. Space or a sprint gets you up if there is
  room. The other wardens see you crouched or lying (the poses crouch, prone).
- **Your body.** Looking down your jeans and green wellies come up into the view where your
  feet are (Grok, the hands' pixel and light, a third brighter: they are in the open), one
  foot forward then the other with your steps, caked after mud, darker wet; on your belly
  your gloved hands planted ahead in turn (the pipes' hands); a blob shadow under you.
- **The world answers.** Grass, flowers, ferns, nettles and blueberries part round every
  warden's feet and come back (shader globals `body_0..3`); ferns rustle; one tree in six
  swishes a low branch across your eyes as you push past; by day leaves come down under the
  birches and a cone off a spruce, birds and crows fly up out of a tree you walk up to, ducks
  sit on the camp shore and make off when you run at them, a squirrel on a trunk runs up out of
  sight as you come, butterflies over the meadow on warm days; a puddle and the lake's shallows splash (you can wade
  a stride in now), wet boots leave dark prints on boards and paths, muddy ones brown; a guest
  you walk into hops aside, looks at you and has a word. Not in the rain, not at night.
- **Carry and throw.** E takes a small thing under the crosshair (bottles, cans, cones, the
  bucket; stones and logs once their pictures lie by the fire) into your right hand (Grok's
  gloved hand holding it), E sets it down where you look,
  the left button throws it: an arc, a bounce off walls, its sound landing louder the harder,
  a plop into the lake. Work things go in both arms (the torch in your pocket), slower: the
  rubbish you bag is a sack you carry to the dumpsters, and only then is it done (a camp with
  no dumpsters: done when bagged, as before). At night a thrown thing's landing calls
  `heard(pos, loudness)` on the group "night_ears": no enemy listens yet (the hook is there).
  Co-op: picked up, set down, thrown on every machine; the others see the small thing at your
  hand and the sack as the "bag" pose.
- **Work by a gesture.** No hold bar where a gesture works: to and fro (sweeping, mopping,
  wiping, sawing), round (scrubbing, a spanner), a jerk down (a hammer), drawn towards you
  (plunging, pulling), down and up (picking up, bagging, a bed). The hand goes where the mouse
  takes it, each stroke moves the job on (the mess shrinks under it, bits fly, the sound
  plays while you work); stand still and after 2.4 s a see-through hand with a dotted trail
  shows the motion. Outdoors the mouse is the hand's while you hold R or E (the eye stays).
  The toilet's scrub close-up and the pipes keep their own minigames.
- **Doors.** E on a door: the hand takes the handle, the leaf swings with its weight, you
  step up into the doorway and the room takes up from its door (no frozen frame, no dither:
  the dissolve is left only where you did not walk in through a door: the office's PC start,
  a room opened by a tool). Not yet: the room seen through the open door (a portal: the rooms
  are worlds of their own built only when opened; TODO).

## 10. Presentation rules

- Everything 2D is pixel art on an integer scale: baked bitmap fonts (Silkscreen, Tiny5,
  Jersey 10), bevelled plates, no rounded corners, no smooth gradients (darkening is a
  flat shade with ordered-dither edges, as the Build engine did with shade tables).
- Interiors are places you stand in, not walk through: the head turns within limits
  (cursor at the screen edge, or the arrow keys), the cursor stays free for clicking things,
  and every room is closed on all sides because you can look at all of them
  (`scripts/interior_look.gd`).
- The terminal is a separate, period-correct Win95 aesthetic (it is a program inside the
  world), the HUD and menus are the game's own Build-engine chrome.
- New art: generated with Grok Imagine (AGENTS.md §7), then keyed, downsampled and snapped
  to the game palette, so it matches the existing sprites pixel for pixel. Nothing seen
  in the world is drawn by code: the stars and the moon are generated too.
- See-through things (breath, steam, smoke) are drawn as Build drew them: the whole
  sprite at one of a few fixed levels of see-through, never a screen door of dots.
- Every sound effect is a recording (ElevenLabs); tones and cadences that must be exact
  are cut from recordings by script. Only the radio's dread is layered in code, and the
  camp's own music is played by code: its songs (one waltz, made from one motif: a cheap
  home keyboard's waltz preset and a harmonium, D Hungarian minor) come in now and then
  while you are out and about, out of slow into their tempo like a carousel getting
  going, and wind down the same way (`scripts/audio/music_director.gd`).

### Decisions 22. 12. 2026: the look and the feel pushed to the limit (Q&A with Richard)

Richard: „Pojď z toho udělat AAA vypadajcí a feelujcí hru heavy stylized indie.“ (DRIVAH was named by mistake: „drivah byl omyl, jedeš jen cursed camp“.) Question -> answer:

- How far may the look move from the game of 1996 (240 lines, 256 colours, sprites)? -> **„Build engine dotažený na doraz“**: the pixels, the palette and the sprites stay. On top comes direction: strong colours by the hour, long shadows, the lamps' and the torch's shafts in steps, fog in layers, the silhouettes of the woods, a denser world. One frame has to be enough to know the game.
- The palette and most of the world's textures come from Redneck Rampage. -> **„Vlastní paleta i textury“**: our own colours (autumn 1998, the lamps' amber, the night's cold blue, the red dusk), the textures replaced step by step with our own; two samples for Richard first, then the batch.
- Where is the new feel to be felt most? -> **all four**: movement, camera and hands; work and rewards; the night and the fear; the computer and the tycoon.
- What first? -> **„Jeden večer v kempu“**: from the golden afternoon through the red dusk into the night with the torch, outdoors round the reception, the cabins and the fire. When Richard likes it, the same look goes over the rest of the game.

### Decisions 23. 12. 2026 (Richard's list from playing)

- **A building stands the moment it is ordered.** („odstraň delay stavění věcí, dřív to bylo instant, zachováme to tak“)
- **A and D turn you or take you sideways; they never tip the view.** („A a D mi v interiéru kukuřičného stánku zvedá kameru nahoru a dolu. to se NIKDE nesmí dít“) Up and down is the mouse's and W's / S's alone, in every room, at every station.
- **Work you did is not reported to you.** The others are told (docs/coop.md).
- **The PDA is quiet.** One muffled buzz in the coat for what wants something of you, at most every 20 s; nothing on taking it out.
- **What is in your hands has the mouse first**, in every room and outdoors (docs/player.md).
- **The HUD carries only what the PDA does not.**
- **From any place in the reception to any other** in one click.
- **What stands on a counter is a thing with depth**, as the tea barrel is, not a flat picture.

## 10b. People as in Doom (2026-10-21)

The user: "the sprite changes with where you look from, like in Doom... a few walking
frames, really like Doom... the people must look the same all the time, no artefacts."

- **Eight sides, five drawn.** A person faces a way (their yaw); where you stand round
  them picks one of eight views, 45° each: 1 front, 2 three-quarter front, 3 side,
  4 three-quarter back, 5 back, and 6-8 are 4-2 mirrored. A view holds 7° past its edge
  before it changes, so walking along an edge, or a guest on A*'s zigzag, does not flick.
  The billboard still turns to you (FIXED_Y); only the picture changes, in the camp's
  twelve-a-second steps (`scripts/figures/doom_figure.gd`).
- **The sprite from the front is the law.** It is never redrawn; the other views, the
  walk, the run and the poses are drawn to it (Grok with it as the reference, then
  snapped to its own colours, scaled to its height, the feet on its line). A person
  without a set yet stays the old sprite from the front, so they go over one at a time.
- **Walking is frames, not bobbing.** Four frames (stride, passing, stride, passing) a
  view, counted by the ground covered, not by the clock: a frame every 0.34 m walking
  (two steps of 0.68 m a cycle), 0.62 m running. So the feet do not slide at any speed:
  a guest strolling at ~0.8 m/s changes frame a little over twice a second, the other
  warden at a walk (3.9 m/s) eleven times, sprinting (5.2 m/s, run from 4.6) eight.
  The flip and the sway of the old walk are gone; a centimetre's lift on the passing
  frames stays (the bob).
- **Facing.** The other warden faces where they look (the yaw they send already; nothing
  new goes over the network); in a room, the job they are at. A guest faces along the
  way they walk (1.4 m ahead, turning at most ~25° a step), standing: the door they queue
  at, the attraction they stand round, or their party; at the fire or the table, the
  fire or the table. A hand in a business faces their station.
- **Standing about.** After 5-14 s still, a guest does their idle once (the drunk sways
  and swigs, the girl smokes, the tramp lights up, the picker looks for mushrooms, the
  wardens glance at a watch), then stands again.
- **The family is its people.** Father, the boy by him, mother, a second child: each a
  figure of their own walking with the party; a child as tall as their sprite against a
  grown-up's.
- **The jacket's colour** is a mask made with the atlas (the jacket's hue in its rows,
  folds closed in), the same on every frame and side; no hand-tuned bands per pose.
- **Left out:** the night's enemies and their looks, the people in the villages and the
  bus, your own hands.

## 11. Open questions

1. ~~Win condition~~: answered in §5d (the books on day 8). A poor month ends the run
   outright (Richard 7. 11.).
2. How much may the terminal lie? (Section 2 rules apply: specific, never numeric.)
3. The raccoon thing: tie it to waste (dumpsters overflowing) as a fifth threat?

## 12. Wardens together (co-op, up to four)

Decided with the user on 2026-10-17 for two, widened to four on 2026-10-19 ("chceme cílit
na 4 hráče"). Up to four players run one camp together, a story camp or a sandbox (the
Q&A of 15. 11. for the demo: "the story in co-op too"). In a story camp Vera's mails and
her checklist are the host's: the mails come to every machine, the checklist is checked
and paid on the host and shown on every machine (`quest_manager.coop_state` /
`coop_follow` in the pulse), a step ticked is announced to all. Built and tested in
stages, each mechanic gone through for two (TODO.md, CO-OP).

**Two at one machine (split screen, 15. 11.: „na jednom zařízení s dvěma ovladači“).** It is
the co-op, not a mode of its own: „uvnitř jednoho godotu poběží jeden host hráč a druhý
klient hráč“, both pictures in the one window, each pad its own warden's (TODO.md
SPLITSCREEN). A separate split-screen path beside the single and the co-op ones was built
and taken out the same day.

- **One camp, one keeper of it.** The host's machine runs the camp exactly as a single
  player's does; the other machine is a window onto it and sends what its warden does.
  It gets the whole camp when it joins (the save snapshot; the world's seed and the
  saved trees make it the same camp to the tree), then the clock, weather, power and the
  till. Nothing there runs the camp by itself (`Coop.sim_here()`).
- **The PC.** One sits at it and clicks; the other, standing in the reception, sees the
  screen normally over their shoulder (the screen as it is on the other machine, a few
  times a second, on the office's own PC). Either may sit at it, one at a time.
- **Sleep.** The day is skipped only when both are asleep. Lying down alone you lie
  awake watching the little set till the other lies down too; then the night passes
  for both, and either getting up stops it. Both sleep in the room behind the office.
- **The pause menu** stops nothing: the camp goes on for the other warden.
- **Nights for two.** Sometimes asymmetric: one sees what the other does not ("didn't you
  see that?"). Behind it a hidden sanity per player: no meter, never named anywhere,
  it just works. Each enemy hunts one warden at a time, the one out and alone in the dark
  sooner; the lower someone's sanity, the sooner the night picks them, the more of it
  is only theirs, and the likelier they glimpse the other warden somewhere they are not.
  Knocked down in co-op, you lie where you fell, face in the grass, and the night leaves
  you be: the other warden can come and haul you up (E), or, nobody coming, you come to
  on the office step a while later. The camp goes on for the other either way.
- **The other warden** is a figure like the guests (Grok sprites) with their torch and
  their steps. The look belongs to the player's warden (the WARDENS page: chosen when the
  warden is made, changed later with Edit warden): one of four figures, two men and two
  women, and the colour of their jacket; the other warden is called by that warden's
  name, not the figure's; each warden is drawn
  standing, rowing, sweeping, down on a knee scrubbing, lying on their belly, at the PC and sitting.
- **Rooms for two.** Each warden sees a room from where they stand in it; the other is
  in it too: across the room, or at the job they are doing (with the broom, on a knee).
- **The attractions for two.** Either warden can sit by the fire, swing, go down the
  slide, play nohejbal or ping-pong, as the guests do, and each sees the other there
  (strumming, roasting, on the ladder, in the kick). A ball between them is one ball: the
  host's, each one's kick at it their own.
- **One bus.** The bus does not leave while either warden is on it buying a ticket or
  finding a seat, and once one sits it waits a little for the other if they are on it or
  coming down the road ("Your mate coming or what?"). They ride it together, each seeing
  the other in their seat, and get off side by side. Guests out for the day ride it too,
  sitting among the strangers.
  In a tent the other lies on their belly, chin in hand, boots up in the air.
  A job either does is done in the host's camp and shows in both rooms.
- **One boat.** Whoever takes it rows it on both lakes; the other sees them in it and
  cannot take it till it is back at the jetty. Its oars stroke there as the rower's do
  (the warden state's "rp": each oar's phase, carried on by the clock), its hull rocks
  on each machine's own swell, and the rower sits on its thwart there. The other climbs
  into the bow (E by the boat while it is at the camp jetty) and rides facing the rower
  (they sat in the rower's face, 0.6 m off); ashore on the keeper's jetty each stands on
  a spot of their own, and back into the bow when the rower takes the boat home.

### Decisions 25. 11. 2026: the endless sandbox, first steps

Richard, asked what of the endless sandbox comes first (TODO „Nekonečný sandbox“), picked three
(of four; the weekly mixes of night enemies wait):
- „Nastavení nového kempu“: before the start you pick the map's size, the money you start with
  and how bad the nights are.
- „Cíle, skóre a statistiky“: optional goals (fifty guests at once and the like) and a screen
  with the score and graphs over the camp's whole life.
- „Náhodné nabídky a události“: tours, a sponsor and offers in CampMail, drawn all through the
  game.
- The map's size (the camp is a fixed 28x28 inside Matěj's land): „Pozemek se kupuje“: the
  setup picks the plot (small, middle, whole); the camp starts fenced round the smaller plot
  and buys more in Builder, up to 28x28; the land round it stays as it is.

Round 2 (25. 11., question -> answer word for word):
- *Buying land: how?* „Po pásech od plotu“: in Builder you click a side of the fence and buy a
  strip 4 tiles wide along it; the fence moves out, the trees on the new strip stay.
- *Its price?* „Rostoucí“: the first strip cheap (about a cabin), each next half again dearer.
- *How bad the nights are, in the setup?* „Tři stupně“: quiet, usual, bad (fewer or more enemies
  a night, weaker or stronger blows, the swell growing slower or faster); nights off stay as a
  fourth choice.
- *Goals, score and statistics?* „Vybereš si je při založení“: tick 1-3 goals from a list when
  making the camp (fifty guests at once, $100 000, fourteen nights without a lost guest...),
  CampStat shows them with their progress, a goal met has a short celebration, the score
  counts all along.

Done 25. 11. (the nights' steps): the new camp's form has a row NIGHTS stepped by a click:
off, quiet, usual, bad (`page_form.NIGHT_WORD`; rules "threats" off, or on with "nights" 0-2,
`main.night_severity()`). `core/systems/night_swell.gd` SEVERITY_*: the guests' reading taken as
0.6 / 1.0 / 1.3 of itself (+0.1 bad), the swell rising 0.12 / 0.2 / 0.3 a night at most, a quiet
camp's capped at 0.5 (never the Antlered Man at 0.7), the blows 0.6 / 1.0 / 1.4 of themselves
(`main.damage_player`). A story camp is "usual". Tested in `night_swell_check`, the form in
`--scenario=new_camp_form`.

Done 25. 11. (the land; round 3: „Hranice z kolíků“, the outer fence stays where it is: moving it
would have meant the world's generation, the guests' and the hands' ways and the night redone):
`core/systems/plot_rules.gd` (pure). The form's row LAND: small 12x12, middle 20x18, the whole camp
(from the south fence, the gate lane in the middle; `main._start_new_camp` -> `actions.set_plot`).
`GameState.plot` {"rect": [x0, y0, x1, y1], "bought"} ({} the whole camp; saved, in the world a
joining machine gets). Builder 98's tool LAND (K, Grok icon `tb2_plot`, shown only while there is
land to buy): the land off the plot is in shade on the map, the strip under the pointer lit and
its price on the status line; a click is `EventBus.RequestPlot(side)` -> builder_authority ->
`actions.buy_plot_strip` (strips of 4 along west, east or north, the first 260, each next x1.5);
in co-op the other's goes to the host (request "plot"), the host's fact "plot" sets it on every
machine. Nothing is built or bulldozed off the plot ("outside_plot"). In the camp the plot's edge
is stakes with the barrier's red-and-white tape (`scripts/camp/plot_stakes.gd`), not on the
camp's own fence. Tests `plot_check`, `python godot/tools/plot_coop.py`, `--scenario=plot`.

Done 25. 11. (the goals and the score): `core/systems/goal_rules.gd` (pure): six goals (fifty
guests at once, $10,000 in the till, fourteen nights without a lost guest, twenty lodgings, four
businesses, four stars from the last ten guests), one to three ticked on the new camp's form
(rows below the rules; the first ticked by default, the last does not come off),
`GameState.goals` {chosen, done: {id: day}, peak, safe, safe_best} (saved; in co-op the host's,
in the pulse). `scripts/camp/goal_watch.gd` (main makes it): every 2 s on the host or alone the
camp's numbers, each morning the night that went (a lost guest starts the count again), a goal
met: `actions.goal_done`, the banner GOAL MET in green and the Builder's diploma fanfare, on the
other machines too (fact "goal"); the first look 5 s after the game starts (the day's banner
first). CampStat's ninth page GOALS (a pennant): the score (a met goal 1000, the camp's bests),
the chosen goals with their bars (met: the day), the camp's numbers. Tests `goal_check`,
`python godot/tools/goals_coop.py`, `--scenario=goals`.

Round 4 (25. 11., the random offers and events, question -> answer word for word):
- *A TOUR?* „Velká parta za lepší cenu“: an offer in CampMail, a tour of 8-15 people wants beds
  for 2-4 nights at half again the price; accepted as a booking when the beds are free; they come
  by bus together.
- *A SPONSOR?* „peníze za ceduli nebo bilboard který zabírá místo v kempu, ručně to umístíš
  v builderu“: money for a sign or a billboard that takes room in the camp, placed by hand in
  Builder 98.
- *How often?* „Jednou týdně“.

Round 5 (1. 12., the sponsor, question -> answer word for word):
- *When and how does the sponsor pay?* „Týdně, dokud stojí (Doporučeno)“: the offer accepted in
  CampMail, the billboard is in Builder 98 for nothing; built, the sponsor pays every Monday while
  it stands; pulled down, the payments end.
- *How much?* „Podle velikosti kempu (Doporučeno)“, corrected the same day: „sponzor zaplati podle
  vysledneho zhlednuti billboardu, aby se nepodvadelo ze ho das pryc do lesa“: the sponsor pays
  for the week's views, the guests who really saw it (a billboard put away in the woods earns next
  to nothing). With the mood it spoils round it that makes the choice: where the guests pass it
  pays, and costs them their peace.
- *Does it touch the guests?* „Ruší náladu kolem“: the guests near it lose a little mood (it
  spoils the view): money for a piece of the peace.
- *Where may it stand?* „Kdekoli na pozemku (Doporučeno)“: anywhere on the camp's own land like any
  building (2x1 tiles).

The sponsor (made 1. 12.): `core/systems/sponsor_rules.gd` (five sponsors and their Grok posters:
Slunko lemonade, Lesna brewery, Hlubocany petrol, Jistota insurance, Hlubocany dairy; the books
in `state.offers["sponsors"]`: deals, views, who saw it today). The week's offer of kind
"sponsor" (`offer_rules.KINDS`, turning with the tour) is the next sponsor without a deal:
`email_manager.offer_sponsor` writes its letter with the line that accepts it (`offer_links`,
CampMail makes it a link "offer:sponsor|id"; `accept_offer` makes the deal, puts the yes in Sent
Items; a client's goes to the host as the mail request "offer"). With a deal waiting the billboard
is first in Builder 98's Decor for $0 (`builder_module._offered`), 2x1, anywhere on the land.
Built (`data/buildings/billboard.tres`, `building_models._billboard`: planks on two posts with
braces, the poster on its front from the structure's "poster" meta, set by
`building_manager._billboard_poster` from `sponsor_rules.of_board`), `scripts/camp/sponsor_ledger.gd`
on the host every 5 game minutes gives the board its deal (a board pulled down ends its deal),
counts the parties up and about whose way passes within 5 tiles (once a day a party, every head),
takes a little mood off a party staying within 3 tiles ("That billboard spoils the whole view.",
`guest_manager.spoil_mood`), and every Monday pays $2 a view into the till with the sponsor's
letter of the count. The books go to the others in the pulse ("offers").

The leases and the collections on the web (Richard 1. 12.: „pronájem/inkaso ... přes nějakou
stránku v internetovém prohlížeči na počítači“): `reklama-hlubocany.cz`, the advertising agency
that rents the camp's billboard space out (`web_pages.gd`, on the portal's region list and named in
the sponsors' letters). Its `{{billboards}}` (`browser_app._billboards`): each lease (the sponsor,
where its board stands by the nearest building or that it waits for Builder 98, since when, this
week's views, what it has earned) and the collections (Mondays' payments from `paid`, the newest
first, the total). A Monday is paid once only (`sponsor_rules.payday`: `paid_day`, a load on a
Monday pays nothing again). The sponsors' money is its own row in CampStat's Money ("Sponsors",
the camp's day record "sponsor"). The magnifier and the labels show a billboard's sponsor, views
and earnings.

At night (Richard 1. 12.: „v noci ať má husté slabé nažloutlé osvětlení, lítaj tam mouchy"): two
lamps on iron arms over the board's top edge lean back at the poster (`building_manager._billboard_lights`):
the lamp post's own head (`_lamp_head`, taken out of `place_lamp_post_at`), weaker and yellower,
a thick cone in front of the poster and much dust in it; on and off with the camp's lamps,
flickering as theirs. Twelve insects a lamp flutter round them, wider over the poster
(`sky_life`: the lamp's "moths" and "moth_spread"), and near one now and then one knocks at the
bulb (`sfx/splash/moth_tap.mp3`).

The offer of the week (made 25. 11.): `core/systems/offer_rules.gd` picks the day (the week's
2nd to 6th, from the camp's seed) and the kind (in turn); `scripts/camp/week_offers.gd` sends
it on the host from ten, in office hours, once a week (the books: `state.offers`), only in a
sandbox with its events on. The tour: CK Pohoda Tour's letter (`email_manager.TOURS`: the
Jitrenka pensioners, the Zasmuky parish families, the Hrib mushroom society, the Kovolis works
union, each their kind's night), as many as the free beds take up to fifteen, 2-4 nights, half
as much again a head (gold on the card like the tempting party); waits an hour at a time while
fewer than eight beds are free. Booked, they come on the first 380 an hour or more off
(9:42, 13:12 or 18:37) and walk up from the stop (`guest_manager.bus_run`). A party is drawn
as four figures at most, a tour too.

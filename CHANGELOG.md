# Changes

What changed for players, newest first. The section for a version becomes the changelog of
its file on CurseForge (`tools\release.py --upload`).

## 1.2.50

- A better guess of the catches to your next point of Fishing. Points turn out not to be luck: each
  catch fills part of a bar, and what is left over counts towards the next point. Once Keepnet has
  counted 12 of your points in a row it works from that. On 70 real points it was right 57 times, where
  the old guess was right 40 times, and it was never more than one catch off.

## 1.2.48

- Skill gains in the loot list are in the blue the game's chat uses for them.

## 1.2.47

- Skill gains are in the loot list under the live panel: a cast that raises your Fishing skill has
  a line for it under what it brought up, "+1 Fishing skill (189)".

## 1.2.46

- **Fixed: your own clothes could stay off after fishing.** When the game refused the swap (you died in
  the fight that ended the fishing, or the server was slow), Keepnet forgot what you had on. Now it
  remembers until your own piece is really back on, and tries again.
- A trunk closed half-emptied because your bags were full, and opened again, is counted once.
- Fish left in the loot window come off the session that caught them, also when a new one has started.
- Deleting a session deletes exactly the one you were asked about, also around `/kn demo`.
- A damaged saved file no longer stops Keepnet: what can't be read starts afresh, your sessions stay.

## 1.2.45

- **Fixed: the session counted things that never reached your bags.** When your bags are full and
  part of a catch stays in the loot window, that part now comes back off the count.
- The Look tab is called Appearance again, the name Keepbag's options use for the same thing.

## 1.2.42

- **New: chat while the game's chat is hidden** (a new Chat tab). When Keepnet hides the
  interface while you fish, the channels you tick still show: whispers, Battle.net whispers
  and guild by default; officer, party, raid, instance and say/yell as well if you want them.
  Your own whispers back show too.
- Pick where: **above the live panel**, fixed to it, or **in a window of its own** that you
  drag with the left button and size with the right. Long messages wrap; nothing is cut off.
  "Messages shown" sets how many (1 to 10).
- **Answer without bringing the chat back:** click a message and a small box opens. Enter
  sends it the way the message came (to the person, or into the guild, party or raid); Escape
  closes. It can be switched off. **The game's reply keys** (Reply, and Re-whisper) open the
  same box while the chat is hidden: Reply for the newest whisper to you, Re-whisper for the
  one you sent last. You can also drag the window, or the strip with the live panel, by its
  messages.
- "Show a placeholder to place it" shows three made-up messages, so you can put it where you
  want before anyone writes.
- Each message fades away 30 seconds after it came, and they all stay 5 seconds after the
  chat comes back before they go. A whisper that has faded can still be answered with the
  reply key: it shows again while you write. In
  dungeons and boss fights the game hides message text from addons: such a message only says
  that it came.
- **Fixed: the bobber mark at height 0 sat below the bobber.** 0 is now half a mark higher,
  right on the bobber, and the heights above it move up with it (still 0 to 2).
- **New: big text in the middle of the screen when you're fed** ("Fed! Press the fishing
  key"), with the sound, for 3 seconds. It shows with the interface hidden too. The Tackle tab's
  "Sound and big text when the wait is over" switches both.
- **Changed: the window's tabs are sorted by what you do.** Nothing was taken away; settings
  moved to where you would look for them:
  - **Tackle** (was Gear & food): gear, fishing skill, food, other buff items, and now the
    lure too: which one to use sits right above buying it from vendors.
  - **Sound** (was Alerts): rare catches and their sounds, your own sound files, and now the
    fishing sound and its two volumes (from Settings).
  - **Screen** (new): what is on screen while you fish: hiding the game's interface and the
    live panel's choices (both from Appearance), and the bobber mark (from Settings), whose
    Height now has a row of its own with a line saying what the number means.
  - **Look** (was Appearance): only how Keepnet looks, plus the minimap button.
  - **Settings**: the keys, gold prices, sessions and new versions.

## 1.2.41

- **Fixed: hiding the interface left things on screen when you keep something** (bags or
  chat ticked to stay). The minimap's marks (quest, gathering and other addons' pins) stayed
  floating where the map was, and so could any piece of another addon made to show through
  see-through windows. Now the minimap is hidden outright, and such pieces are found and
  hidden too, until the interface comes back. "Only the parts I tick" hides the minimap the
  same way.
  (A first version of this, in a development copy only, could leave the interface invisible
  with nothing bringing it back; hiding now always comes undone.)

- **Fixed: the fishing key sometimes didn't eat when your food had run out.** Any other buff
  that mentions Fishing counted as "fed" for the key, while the live panel said the next press
  would eat. Now only a fishing meal counts: your food's own buff, or a Well Fed from another
  fishing food. The panel and the key now use the same check, so they can't disagree again.
- Keepnet's log (kept in its saved data) now says why the key ate or didn't: fed, none in the bags, or left
  alone after a failed use.
- **New: the bobber mark's height** (Settings tab, Bobber mark, "Height"). The mark hangs from
  the top of the bobber's nameplate, and that top moves with the game's nameplate size, so on
  some setups it floated far above the bobber. It now starts right on the bobber (0) and
  counts up in marks: 1 lifts it by its own height, up to 2. Drag the slider or type a number
  in the box beside it; the change shows at once.
- **Changed: after eating, the fishing key waits a full 11 seconds** from the start of the
  meal, even once the buff shows at 10. The next press then puts the lure on (if the pole
  needs one), and the press after that casts. The live panel counts the seconds down.
- **New: a sound and a panel line when the meal's wait is over** ("Fed: press the fishing
  key"), so you know when to press. The game only lets one press do one thing, so the lure and
  the cast can't follow by themselves. Switch it off on the Gear & food tab.

## 1.2.40

- **Fixed: the live panel could not be moved or sized while the interface was hidden with
  something kept on screen** (the new choice of 1.2.39: "Everything except the live panel"
  with chat, bags or anything else ticked to stay). It only worked again once the interface
  was back. The panel can now be dragged, sized and clicked the whole time.
- The lists on the panel (lure, food, gear) open while the interface is hidden that way too.

## 1.2.39

- **Hide everything, but keep what you choose.** With "Everything except the live panel"
  chosen on the Appearance tab, the ticks under it now say what should STAY on screen while
  you fish: your chat, your open bag windows, the minimap, the quest tracker and so on.
  "Pick something to keep..." adds anything the ticks don't cover, such as another addon's
  window. With nothing ticked it works as before.
- Until now those ticks did nothing in that mode although they could be clicked; they only
  counted with "Only the parts I tick", where they say what should GO. The note above the
  ticks now says which of the two they mean, and they can't be clicked while hiding is off.
- "Open bag windows" is a new tick, for both ways of hiding.
- Good to know: when something is kept, the rest of the interface is made see-through rather
  than switched off, so an invisible button can still be clicked by accident, and a rare
  piece of another addon may stay on screen. Pick nothing to keep and neither happens.

## 1.2.38

- **Size any window with the mouse.** Hold the right mouse button on a window's own background
  (its title, its edge, any bare part of it) and drag: to the right or down makes it bigger, to
  the left or up smaller. The left button still moves it. This works on Keepnet's window, on
  the "Report a problem" window and on the live panel (not while the panel is locked). The
  sliders on the Appearance tab are still there and show the same size. Not in combat.
- The addon's icon is sharper. It is drawn from a much larger picture and saved with smaller
  copies of itself, the way the game's own icons are, so the minimap button and the addon list
  each get a smooth picture. The net has a dark line round its hoop, sides and handle.

## 1.2.37

- Keepnet now also loads in the Classic games: Classic Era, The Burning Crusade Classic
  (Anniversary), Wrath of the Lich King (Titan Reforged) and Mists of Pandaria Classic. One
  download for all of them. **It has not been tried in those games yet**: it was written and
  checked against their interface files only. Forever is unchanged.
- In the Classic games, lures, fishing gear, food and buffs are read from the item's tooltip
  the way those games allow, and the Fishing skill comes from the skills list. If the heading
  of that list ("Secondary Skills") is folded shut, the skill can't be read until it is opened.
- The skill each zone asks for, and the trainers and vendors, are those of the old world.
  Outland and Northrend zones show no number yet. In Mists of Pandaria Classic, where the old
  zones were remade, Keepnet shows none of these rather than wrong ones.

## 1.2.36

- The loot list under the line timer: a cast that brings up several kinds of thing now has
  a line for each kind. They used to share one line, and three kinds did not fit on it.
  The cast still counts as one place in the list, so its lines are equally visible and the
  list still holds the last three casts. Up to four kinds get a line each; with more, the
  first three do and a last line says how many it leaves out.
- The log says in plain words what each cast brought up.

## 1.2.35

- Appearance: Cancel in the colour picker puts back the accent you had (it used to leave the
  accent on "your own"). The same for the bobber mark's colours.
- Appearance: choosing a look that needs a reload and answering "Later" asks once. The other
  controls go on working on the look you still see.
- A drop-down's list closes when its window does.
- Windows 95 look: faint lines take the right shade after other colours are chosen.
- The saved file is smaller: what a test version (1.2.32) recorded is thrown away.

## 1.2.34

- A thin line under the live panel's title, three quarters of its width, between the zone
  and clock and the figures below.

## 1.2.33

- Silent mode is gone again. An addon can't see a fish bite on this client (tested in the
  game: nothing changes that Keepnet could watch), so silent mode could only tell you what you
  caught, never when to click. If you had it on, your sound simply works as before. The
  splash volume slider and the guess of catches to your next point stay.

## 1.2.31

- Silent mode (Settings > Sound, or the live panel's sound button): no sound at all while the
  pole is on, none of Keepnet's alert sounds, and each catch written in the middle of the
  screen, even with the interface hidden. An addon can't see the fish bite, so watch the
  bobber; the message comes with the catch. Your own sound settings come back when the pole
  comes off.
- A splash volume slider beside the master volume: the game's sound effects volume while
  fishing, which is where the splash is. Keepnet's alerts don't follow it. The game can't set
  one sound on its own, so spells and creatures nearby follow it too.
- The live panel's sound button goes Splash only, Game audio, Silent.
- The live panel guesses the catches to your next point of Fishing ("Next: ~4-6", at the right
  of the skill gains line). The published numbers disagree, so it shows the range between them
  until Keepnet has counted five of your own points near your skill; then it uses yours. Its
  tooltip says which.

## 1.2.30

- Fixed: after fishing, your music and ambience (and dialog) could come back switched on but
  with the volume at 0, and from then on Keepnet took that 0 for your own setting. Putting
  your sound back now sets the switches before the volumes, looks again a moment later and
  sets anything the game dropped once more. A logout while fishing is checked again at the
  next login.
- If your music, ambience or dialog is switched on at volume 0 when you log in, chat says
  so once. Type `/kn sound` to put it back to the game's default volume, or move the slider
  in Options > Sound.
- The log (Report a problem) now says when Keepnet changes your sound and what it puts back,
  which setting you changed, and the sound settings at login. It keeps 3000 lines, and no
  longer fills up with lines that said nothing, so a report covers far more time.

## 1.2.29

- The gear key now hides the interface too, when hiding is set to happen by itself: press it
  to put your pole on and the interface goes at once, not only at the first cast. (The first
  press of the fishing key often just puts a lure on, which left the interface up.) The tick
  box on the Appearance tab reads "Hide when I cast or use the gear key, back when I move".

## 1.2.28

- In the list of your last three catches, a cast is always one line: two of the same fish
  read "x2", and when one cast brings up different things they share the line.

## 1.2.27

- The strip under the live panel (the line timer) now keeps a short list of your last three
  catches instead of showing the last one for ten seconds. Each cast gets a line of its own,
  the newest on top; an empty hook is listed too. A new catch fades in at the top, the others
  step down, and the oldest drops off.
- Older catches are fainter: the newest is fully visible, the one before it 75%, the one
  before that 50%. All three can be set on the Appearance tab ("Last 3 catches"); a place set
  all the way down is left out, so the list can be two long, one long, or off.
- The list is cleared when you put the pole away.

## 1.2.26

- The skill bar now counts your fishing pole. The bonus after your skill is everything you
  wear that raises Fishing (the pole included), plus food, plus the lure on the pole; before,
  it was the one number the game reports, which leaves the pole out.
- The Gear & food tab shows where the bonus comes from: "+110  gear 25, food 10, lure 75".
- The zone colours (can I fish here?) use the same sum.

## 1.2.25

- A lure you chose yourself that needs more fishing skill than you have is no longer passed
  over without a word: chat says once what it needs and what you have, and the live panel
  shows "needs 100" beside it.
- "If it runs out or needs more skill, use my best lure" (Settings) now also covers a chosen
  lure that is too strong for you: the best lure you can use goes on instead.
- In the lure buying (Gear & food tab), lures you can't use yet are shown in red. They can
  still be bought, for later.

## 1.2.24

- The lures you can have bought (Gear & food tab) show the fishing skill each needs, in
  brackets after the name: "Nightcrawlers (50)", "Shiny Bauble (any)", and the Aquadynamic
  Fish Attractor (100).

## 1.2.23

- The "Trainers & vendors" button on the Zones tab now reads "Sessions" while the trainers and
  vendors are showing, so it says how to get back.

## 1.2.22

- Problem reports go to one place, GitHub issues, and a long log is cut to its newest lines so
  that it fits in one issue.

## 1.2.21

- "Collect logs" on the Settings tab is now "Report a problem".

## 1.2.20

- The log window explains how to send a log, step by step: Select all, Ctrl+C, then paste it
  into a new issue on GitHub.

## 1.2.18

- The log window has a "Select all" button, and says "Copied." when you press Ctrl+C.

## 1.2.17

- The log from "Collect logs" is ready to send: it starts with the Keepnet and game versions,
  your character names are taken out of it, and the window says where it goes (a new issue at
  github.com/farthing/Keepnet/issues).

## 1.2.16

- Two size sliders on the Appearance tab: one for Keepnet's window and one for the live
  panel, each 70 % to 150 %.
- The trainers and vendors list shows the fishing trainers and the fishing vendors only. Tick
  "General vendors too" to add the general trade vendors who also sell a pole or a lure.

## 1.2.15

- "Collect logs" sits beside the "New versions" heading on the Settings tab, clear of the text
  under it.

## 1.2.14

- The colour blind set chosen on the Settings tab now colours Keepnet's text as well as the
  bobber mark: everything that was green, yellow or red (the skill a zone asks for, "running",
  "fed", "none left", warnings and the like) takes the set's three colours.

## 1.2.13

- The line under the "Trainers & vendors" button is green, so it is easier to see.

## 1.2.12

- The size slider on the Appearance tab is now "Scale" and sizes Keepnet's window as well as
  the live panel (70 % to 150 %). The window takes the new size when you let go of the slider.

## 1.2.11

- While the trainers and vendors are listed, a line under the button says what a click on one
  does: a targeting macro, and a waypoint when you are in their zone.

## 1.2.10

- A log of what Keepnet does: every step it takes, every line it prints and every purchase it
  weighs up (your gold, the gold you keep, the price, how many it could pay for). "Collect
  logs" at the bottom of the Settings tab shows it as text to copy. It stays in your game
  unless you copy it out.

- Click a trainer or vendor on the Zones tab: Keepnet makes a macro, "KeepnetTarget", that
  targets them (rewritten at every click; find it under /macro), and when you are in their
  zone it marks the spot on your map.

## 1.2.9

- Fishing trainers and tackle vendors, zone by zone: a new "Trainers & vendors" button on the
  Zones tab lists who teaches Fishing and who sells poles and lures, with where they stand.
  Click a zone for that zone's, or none for all of them. Only the ones your faction can use
  are shown: your own and the neutral ones.

## 1.2.8

- What a cast brought up stays on the strip under the live panel for 10 seconds instead of 8.

## 1.2.7

- A little more room on the Settings tab between the bobber mark's pulse option and "New
  versions".

## 1.2.6

- The game's own small cog icon no longer shows under the bobber mark: Keepnet fades it
  while the mark is up and gives it back after. The mark sits a little lower, closer to the
  bobber.

## 1.2.5

- Keepnet's line in the game's addon list says what it does: "Fish smarter: see which zones
  your skill can fish, search every catch by character, spot your bobber at a glance, and
  pick your own sounds."

## 1.2.4

- The bobber mark is more see-through: 65 % solid, so the water and the bobber show through it.

## 1.2.3

- The bobber mark is a little see-through (10 %), so the water shows through it.

## 1.2.2

- The bobber mark pulses as the line runs out: from 20 seconds it swells gently and its
  middle brightens, more and more until the end, so the end of the line shows by more than
  colour. It pulses one and a half times a second. Switch it off on the Settings tab ("Pulse
  as the line runs out").

## 1.2.1

- The bobber mark's arrow is green.
- A **Bobber mark** section on the Settings tab: switch it on or off, its size, and your own
  colour for the circle and for the arrow (click a swatch to pick, right click for the
  default).
- **Colour blind colours** for the whole mark, the circle, the arrow and the middle's three
  timer colours: Protanopia, Deuteranopia, Tritanopia and Monochrome, or "As the game's colour
  blind mode", which follows the game's own Colorblind Filter. The three colours in use are
  shown next to the choice.
- The live panel's options (lock, catches, gear in use, the line's strip, reset) moved from
  the Settings tab to the Appearance tab to make room.

## 1.2.0

- The bobber mark's middle is just its colour again (no icon on it), so the fade from green
  to yellow to red is easy to read at a glance.

## 1.1.9

- The bobber mark has Keepnet's net and fish in the middle, and the middle's colour tells
  you how long the line has been out: green for the first 10 seconds, fading to yellow by
  20 seconds and to red by 29.9.

## 1.1.8

- The bobber mark now also shows while Keepnet hides the game's whole interface. The game
  hides nameplates along with the interface, and the mark hangs from the bobber's, so with
  the mark on Keepnet brings the nameplates back on their own. That means your other
  nameplates (if you have any turned on) show too while the interface is hidden; switch the
  mark off to have them hidden as before.

## 1.1.7

- `/kn bobber` says, step by step, why the bobber mark is or isn't showing: the
  setting, the line, the game's soft target settings, what the game has as the soft
  target, its nameplate, and the mark.

## 1.1.6

- A mark over your bobber while the line is out: a ring in your accent colour with a dark
  middle and an arrow pointing down at the bobber, bobbing gently, so the bobber is easy to
  find on the water. It shows once the game has picked your bobber as the thing you would
  interact with, which is within about 30 yards. For that, Keepnet turns on the game's soft
  target settings for game objects while the line is out (even without a fishing key) and
  puts your own settings back when the line comes in, at combat and at logout. Switch it off
  or change its size on the Appearance tab ("Bobber mark"). It also stays when Keepnet hides
  the game's interface.

## 1.1.5

- Keepnet has a button on the minimap. A left click opens or closes the window, a right
  click shows or hides the live panel, and you can drag it round the minimap. If a minimap
  addon or a button collector tidies your other addons' buttons away, it takes Keepnet's
  with them. Hide it on the Settings tab ("Show Keepnet's button on the minimap") or with
  `/kn minimap`. Like every setting, each character has its own.
- Keepnet has an icon of its own, the net with the fish, in place of one of the game's: on
  the minimap button, in the addon list, and in the addon menu on the minimap, where
  pointing at Keepnet now says what a click does.

## 1.1.4

- The gear key really works in combat now. In 1.1.3 the game refused the change of weapon
  there, and Keepnet said "Back in your hands" all the same and then forgot what you had
  held. The key now changes your weapon the one way the game allows in combat, and only
  says it is back once it is.

## 1.1.3

- The gear key works in combat. Attacked while fishing, one press puts your weapon back in
  your hands at once; your clothing follows when combat ends, since the game doesn't let
  clothing change in combat.

## 1.1.2

- The money that buying lures never spends is set in gold and silver now: "Never spend my
  last ... gold ... silver".

## 1.1.1

- The "Maintain" tick box of 1.1.0 is gone again, and with it buying a flat number at every
  vendor visit. The number is always what to keep in your bags: a vendor visit buys what is
  missing, and nothing when you have enough.

## 1.1.0

- Buying lures reads more plainly on the Gear & food tab. You choose one lure from a list
  (it was five tick boxes), and the number says what it does: "Keep ... in my bags at all
  times". With fewer than that in your bags, a vendor visit buys what is missing. The gold
  line reads "Never spend my last ... gold".
- A "Maintain" tick box beside the number. Ticked, as it starts, the number is what to keep
  in your bags. Unticked, that many are bought at every vendor visit, whatever you have.
- The Aquadynamic Fish Attractor's tick box is written in the accent colour, so it stands
  apart as the separate switch it is.

## 1.0.9

- Buying lures is guarded against buying too many: what Keepnet has just bought counts as in
  your bags at once, so a vendor's window that opens twice in a row buys nothing twice; and
  of the Aquadynamic Fish Attractor it never buys more than 20 in one visit, whatever the
  vendor says it has. The number of each lure was already limited to 200.

## 1.0.8

- The gold limit for buying lures is now gold that is never spent: "Always keep ... gold",
  beside the number on the Gear & food tab. With that much gold or less Keepnet buys
  nothing, and with more it buys only what the money above it pays for, so buying lures
  never takes you under it.

## 1.0.7

- Buying lures has a limit you can set, beside the number on the Gear & food tab. While you
  have that much gold or less, Keepnet buys nothing at all, not the lures and not the
  Attractors, and says so in chat. It is 0 unless you change it.

## 1.0.6

- Keepnet can buy your lures. On the Gear & food tab, "Lures from vendors": turn on "Buy
  lures when a vendor has them", tick which of the five basic lures you want (Shiny Bauble,
  Nightcrawlers, Aquadynamic Fish Lens, Bright Baubles, Flesh Eating Worm) and set a number.
  When you open a vendor that sells a ticked lure, Keepnet buys enough to have that many in
  your bags (20 unless you change it), and says in chat what it bought and what it cost.
- A choice of its own: "Buy every Aquadynamic Fish Attractor a vendor has". Vendors only ever
  have a few of those, and with this ticked Keepnet takes all of them every time.
- Both are off until you turn them on, and nothing but these lures is ever bought. If your
  money doesn't reach, it buys what it can and tells you.

## 1.0.5

- The gear key and the fishing key can be combinations: hold any of Alt, Ctrl and Shift and
  press a key, or a side button of the mouse (Ctrl and F, Alt, Ctrl, Shift and G ...). The
  button shows the combination as you hold it, and takes it when the last key goes down.
  Recording Ctrl and a key did not work before.
- Ctrl and F as the gear key with F as the fishing key are two different keys.

## 1.0.4

- A gear key: a key of its own, apart from the fishing key, that changes you into fishing
  gear and back. One press puts your fishing pole on (the one you fished with last, or the
  one that raises Fishing most), and your fishing clothing with it as before. The next press
  puts back what you held in both hands, and your own clothing.
- Set it on the Settings tab, beside the fishing key: click the button, then press the key,
  with Alt, Ctrl or Shift held if you like. A right click on the button sets no key again.
  While it is set, that key does only this.
- Gear can't be changed in combat: the key tells you to press again afterwards. A pole you
  put on by hand is left to you to take off, since Keepnet doesn't know what you held
  before it.

## 1.0.3

- With the game's interface hidden you could not see how long the line had left, or what it
  brought up. Now a small strip hangs under the live panel while a line is out: a bar that
  runs down, with the seconds the line has left, and under it what the cast brought up,
  for a few seconds (or "Nothing on the line").
- It shows while Keepnet has the interface hidden, when the game's own cast bar and loot
  window can't be seen. Settings, "Live panel", "Line timer and catch" changes that to
  always or never.

## 1.0.2

- New colours, Matrix, for the Keepnet, Keepnet rounded and Glass looks: black, with green
  borders and everything written in the green of the falling code. White text is the full
  green, dim text a darker green and headings the palest, almost white. Red stays red, so a
  warning still reads as one. Pick it in the "Colours" list on the Appearance tab.

## 1.0.1

Looks. Keepnet can be dressed several ways now, each in colours of its own, and it has a
font of its own.

- The Appearance tab has two lists where it had one list of themes: "Look", and "Colours"
  for the colours that look comes in. A colour theme you had chosen carries over as the
  Keepnet look in those colours.
- New look, Keepnet rounded: the Keepnet look with round corners, in the same six colours.
- New look, Glass: round panes you can see the game through, with a rim of light and a soft
  shadow. Five colours: Smoked, Deep water, Midnight, Moss, Amber. The glass is 65% dense to
  begin with; in this look the two "Backgrounds" sliders set how dense it is, for the live
  panel and for the window, and what you set there is kept apart from the other looks.
- New look, for fun, Windows 95: grey bevelled windows with a title bar, tabs, tick boxes
  and dark text, in the nineteen colour schemes of that system under their own names
  (Windows Standard, Rainy Day, Desert, Rose, High Contrast Black and the rest). It is
  drawn by Keepnet; nothing of Windows is in it.
- A font for Keepnet's own looks (Keepnet, Keepnet rounded and Glass): Overpass, which is
  the default from now on. The new "Font" list on the Appearance tab also has the game's
  own font, as it was until now, and every font that another addon you have installed
  shares (interface suites and font packs do). Overpass is used for the western languages
  and Russian; the other languages keep the game's font.
- A look that is drawn another way asks to reload the interface. Colours and fonts change
  at once.
- The ElvUI look is gone. Without that suite it was the Forever look, and that is what it
  becomes if you had it chosen.

## 1.0.0

Two things. Every character is its own: until now an account's characters shared one running
session, one history and one set of settings, and on this client two characters with the
same first name were taken for the same character. And Keepnet can now tell you when a
newer version is out.

- Every character has its own sessions. The live panel, the Session tab, History, the
  history search and the Zones tab show the character you are playing, and a session you
  left running on one character carries on when you are back on it in time.
- Searchable sessions for each character. History and its "Find a fish or item" search work
  on one character's sessions at a time. History and Zones have a list of your characters
  (top left in History, top right in Zones): pick another character to see and search its
  sessions, or "All characters" for everyone's. It only changes those lists. The live panel
  always follows the character you are playing.
- Everything you set is kept per character. That is every setting: the fishing key, the
  lure, the food and the other items, fishing gear on or off and the gear chosen per slot,
  the fishing sound and its volume, the alerts and their sounds, everything on the
  Appearance tab (theme, accent, opacity, size, borders), hiding the interface and its
  parts, where prices come from, the session gap and the rest. The live panel's place and
  size are kept per character too.
- A character Keepnet sees for the first time is told so once in chat. It starts with a copy
  of the settings, and the panel's place and size, of the character you played last. From
  then on, what you change on one character stays with that character.
- After the update, the settings the account shared until now become those of the first
  character you log in. Sessions from earlier versions go to the character they were fished
  on the first time that character logs in; where two of your characters share a first
  name, a session stays with the one whose level fits it.
- Still shared by the account: what Keepnet has learned about which buff an item gives.
- Keepnet tells you when a newer version is out: "Keepnet 1.0.1 is out (you have 1.0.0).
  Update it with the CurseForge app." You get it as one chat line after logging in, as a
  line on the live panel the first time the pole goes on, and under "New versions" on the
  Settings tab.
- An addon cannot look anything up on the internet, so it hears this from other players.
  Copies of Keepnet tell each other their version in hidden messages: on a chat channel of
  Keepnet's own (KeepersNet), which reaches every Keepnet player on the realm, and to your
  guild and your party or raid. Nothing shows in chat: the channel is on no chat window and
  none of its lines are printed. It does take one of your channel places.
- A newer version is only believed once two different players have announced it, so one
  odd message cannot raise the notice. What was heard is remembered for a week.
- It only works between copies that have it. Versions before 1.0.0 neither tell nor listen,
  so the first notice you can get is for the version after this one.
- To turn it off: Settings, "New versions", untick "Tell me when a newer Keepnet is out".
  Keepnet then leaves the channel, tells nobody its version and listens to nobody.

## 0.9.9

- The catch list on the live panel scrolls. With more catches than fit, the mouse wheel moves
  through all of them (a small mark at the right shows where you are), where the last row used
  to add the rest up as "3 more".
- The live panel can be sized: drag its bottom right corner. Sideways sets its width; up and
  down sets how many catches show before the list scrolls (3 to 30). The panel still only
  takes the room of the catches there are. The size is remembered. A locked panel has no
  corner to drag.
- "Reset position" in Settings is now "Reset panel": it and `/kn reset` also put the panel's
  size back.

## 0.9.8

- The Lure, Food and Gear lines of the live panel have a colon after their names too
  ("Lure: Bright Baubles x5").

## 0.9.7

- The skill bar shows your total Fishing skill in green brackets after the bonus: "Fishing
  283 / 300  +105 (388)" is 283 trained plus 105 from lure, gear and food.

## 0.9.6

- The numbers on the live panel have a colon after their names: "Casts: 74", "Catches: 69",
  "Empty: 5", "Value: 1g 11s", "Per hour: 3g 13s", "Skill gains this session: 3".

## 0.9.5

- The line under the skill bar now reads "Skill gains this session", then the number.

## 0.9.4

- The live panel has a new line under the skill bar: how many points of Fishing skill you
  gained in the running session.
- The "Auto on" / "Auto off" button beside the lure is now a small "A": lit while the
  fishing key applies lures, plain while it doesn't. The lure line has more room for it.

## 0.9.3

- The live panel shows how many of your lure are left in your bags, next to its name
  ("Bright Baubles x5").
- The live panel shows which version of Keepnet you are running, in small print beside
  the value.

## 0.9.2

- The sample sessions of `/kn demo` now include opened catches (clams and a chest), so you
  can see how those show on the Session tab.

## 0.9.1

- Fixed: the lists that open from the lure, food and gear lines of the live panel were
  see-through and their entries could not be read. They now have a solid background, and
  open upwards when the panel is near the bottom of the screen.

## 0.9.0

- The zone list is in a more useful order: the zones you have fished first, A to Z, then
  the ones you haven't by the Fishing skill they ask for, lowest first.

## 0.8.9

- On the Zones tab, click a session to open it with all of its details: its numbers and
  everything caught in it. A "Back to Zones" button takes you back to the list.
- A session opened from History has the same button back to History, and a finished
  session now shows when it ended.

## 0.8.8

- What comes out of a catch you open now counts: trunks, chests, clams, bloated fish and
  anything else you fished and then open. The items and coins are added to the gold of the
  session that caught it, even if you open it days later.
- The Session tab lists those items and coins as "from an opened catch", and an opened trunk
  no longer shows as an item without a price.

## 0.8.7

- The Zones tab is now a list of zones with the Fishing skill each one asks for and your
  number of sessions there. Every zone with a known skill is listed from the start; the
  ones you have fished come first.
- Click a zone to see its last 20 sessions with their time, casts, catches, gold and gold
  per hour.

## 0.8.6

- The live panel has a cog that opens the settings.
- Click the lure, food or gear line on the live panel to change it there: a list opens with
  every lure or food you have, and for gear each slot with the pieces you could wear.
- Fishing gear can be chosen per slot: the best you have, a piece you pick, or leave the slot
  alone. Before, it was always the best.

## 0.8.5

First public release.

- One key casts and reels in, puts on a lure, eats fishing food and wears fishing gear.
- A live panel with your Fishing skill, casts and catches, what the catch is worth, gold per
  hour, and everything caught this session.
- Sessions with history, by zone, and a search that shows where you caught a fish most.
- Alerts for 121 rare fishing catches, with a sound for each kind.
- Prices from Auctionator, TradeSkillMaster, Auctioneer, aux or Oribos Exchange.
- Hide the game's interface while fishing.
- Theming is a work in progress.

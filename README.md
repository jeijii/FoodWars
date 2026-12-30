# Food Wars

Run a dodgy food cart, sabotage the others. Times are tough: food sells for a cent or two, and the first to make $1.00 wins. One to four players, bots fill the empty seats.

## Run

Open the folder in Godot 4.8 and press F5. On Windows, `play.cmd` does it for you. From a terminal:

    godot --headless --path . --import    (once, and again after pulling changes)
    godot --path .

Your cart starts empty, so look for trash worth digging in first: only some of it is, and it runs out. The pot at the bottom right, and the food on the cart itself, show what is left.
Ruined food looks normal: if your customers start exploding, look at your food, hold R and restock.

The more you serve, the higher your level. Levels will unlock abilities later; for now they only count.

Each part of the street gets tired of your food and pays less, so push the cart (G) somewhere hungrier. Tab shows the map and what each place pays.
Trash is always in the same 21 spots, but which of them have food changes. Dumpsters in the alleys hold the most.

The town is open from 9:00 to 21:00. After that the customers go home, and the night is for stocking up and visiting your rivals.
The clock at the top shows the time and how long until it opens or closes. Nights go by faster than days.

You have four slots: 1 is your own tool, and 2, 3 and 4 hold crates and weapons. Q drops whatever is in your hand. Dying drops everything.

It starts quiet and gets busier for ten minutes. Later on there are guns too, hidden in the alleys. Nobody tells you when.

## What is switched off

Abilities, disasters, the inspector, the bomber and power-ups are off while the basics are being worked out. They still work: set
`abilities`, `disasters`, `inspector`, `bomber` or `powerups` to `true` at the top of `scripts/rules.gd`. Everyone who plays together needs the same settings.

## Making a finished game to share

Double-click `tools/build/build.command` (Mac) or `tools/build/build.cmd` (Windows). Either one makes both versions:

* `builds/FoodWars-mac.zip`, for Apple and Intel Macs
* `builds/FoodWars-windows.zip`. Unzip all of it: the game needs the files next to `FoodWars.exe`

Godot needs its export templates for this, once per version: Editor > Manage Export Templates > Download and Install (1.35 GB).
Whoever plays does not need Godot, but does need Steam running to play with others. What goes in is set in `export_presets.cfg`.

The game is not signed with a paid certificate, so both systems warn about it the first time:

* Mac: try to open it, then System Settings > Privacy & Security > Open Anyway
* Windows: More info > Run anyway

## Abilities (switched off for now)

Everyone has three, unlocked at levels 2, 3 and 5. The lobby explains them, and so does H during a match. The ultimate fills up by itself in two and a half minutes,
and faster by serving and hitting people. They work on customers too, and hurting them costs you nothing.
You lose money when rivals get at your cart: 1.5¢ when they hit, throw, splash or blow it up (at most once every 10 seconds), and 2¢ to 4¢
for every customer who explodes from food they ruined.
Customers put up with two plain punches in a row, so a stray click while serving does no harm. The third one hurts.

| | Attack (right click) | Movement or block (C) | Ultimate (V) |
| --- | --- | --- | --- |
| **Frank**, hot dogs | Glizzy slap: a big swing that sends people and carts flying | Hulk smash: jump to where you look and land hard | Glizzy Airlines: a giant flying hot dog lands where you look. Hurts Frank too |
| **Lee**, noodles | Noodle hook: reels people in (tied up, if from behind), or pulls Lee to a wall, roof or the ground | Noodle spin: blocks everything and sends it back | Boil over: steam that leaves rivals a thin gap to look through. Lee sees everything |
| **Raj**, naan | Curry spray: a puddle that slows and burns | Bean based diet: hold to fly on gas, which knocks out whoever stays in it | Projectile vomit: a straight line through everyone |
| **Fizz**, drinks | Shaken can: shake as long as you like. Longer is further, with less and less to gain | Water dash: hurts who you go through. Free again if one of them dies | Relieve: a jet that hurts and washes people away |

Always on: Frank is pushed only half as far, Lee cooks bodies, Raj raises customers who exploded, and Fizz cannot burn anything.

Fresh food sells for nearly double, and there is only one way to get it: jack the food truck. Walk up to it and hold E to throw
the driver out, drive it (WASD) to your cart, get out (E) and unload it crate by crate (hold E). Anyone can take it from you,
and it gets towed away after 100 seconds.

## Ragdolls and gore

Everybody who dies becomes a ragdoll and flies the way they were hit. Big hits take limbs off, bullets take off what they hit, and explosions
leave only bits. Bodies can still be hit, shot and blown up. When you die, you watch your own body until you are back.

How much of it there is, and for how long, is at the "The dead" part of `scripts/rules.gd`:

| | | |
| --- | --- | --- |
| `RAGDOLLS_MAX` | 8 | tumbling at the same time. Any more just fall over |
| `RAGDOLL_SECONDS` | 5 | how long one may tumble before it has to lie still |
| `BODIES_MAX` | 14 | lying around. The oldest makes room |
| `BODY_SECONDS` | 25 | how long a body stays. Also how long Lee has to collect it |

`DROPS_MAX` and `GIBLETS_EACH` in `scripts/mess.gd` do the same for blood in the air and giblets on the ground.
`godot --path . res://tests/speed.tscn -- gore` shows what a change costs.

## Changing the words

Every word the game shows is in `text.cfg`: names, ability descriptions, buttons, messages, the help page. Open it in any text editor,
change what comes after an `=`, save, and start the game again. Parts in `{braces}` are filled in by the game.
A missing or broken line does not stop anything; the game shows the name of the line instead and says so in the log.
Messages about a match are written by the host, so everyone reads the host's wording there.
Signs in the town and on the carts are pictures: change those with the skin editor.

## Skinning the game

The skin editor is a separate tool for whoever is making the game. It is not part of the game itself.
Double-click `tools/skin_editor/skin_editor.command` (Mac) or `tools/skin_editor/skin_editor.cmd` (Windows).

1. Pick a group at the top left, then a part, such as "Truck: metal" or "House: window, green". Every asset in the game is listed.
   The groups that start with **Everywhere** change a texture on everything that uses it at once.
2. Drop an image file on the window, press **Load picture**, or copy an image in your browser and press **Paste picture**.
3. Drag it into place and scroll to resize. The 3D view shows it on the asset; drag there to look around.
   Customers are one picture each: "Customer, man 03", for example.
4. On the right you can lower the resolution, reduce the colours, remove a background colour, fix the joins of repeating pictures, and add grime.
   Untick **Let the game tint it** to see your picture in its own colours.
5. Press **Save**. Work is also saved when you pick something else or close the window. **Remove skin** brings the original back.
6. **Save and start the game** shows it in play.

Skins are PNG files in `skins/`, and are part of the game: commit them, and everyone who pulls the project sees them.
You can also put a PNG there by hand: `metal.png` for every metal thing, `truck.metal.png` for the truck only.
Anything without a skin keeps its built-in texture. If you ever export the game, leave out `tools/*` and `tests/*`.

## Making models from photos

`tools/model_maker` lets Claude make models in the style of the customers (low-poly, painted with real photos) and put them in the
place of the bins, benches, food, weapons and so on. It is an MCP server. Start Claude Code in this folder, say yes when it asks
about `food-wars-models` (it reads `.mcp.json`; `/mcp` shows whether it is running), and ask for what you want:

> Make a trash bin from ~/Desktop/bin.jpg and use it in the game

- **One to a few photos:** Claude looks at them, builds the shape, cuts the pictures out of the photos, checks the result from all sides
  and adjusts it. One straight from the front, one from the side and one from above is best. No strong shadows.
- **20 to 100 photos all the way round one thing (Mac only):** ask Claude to scan the folder. Walk round it at two or three heights, with
  lots of overlap. This uses the scanner built into macOS and takes a minute or more. Plain, shiny and see-through things do not scan well.
- **Blender, if you like:** it is not needed, but every model is also saved as `models/<name>/model.glb` to open there, and Claude can
  bring a `.glb` or `.obj` back in.

Every model has a folder in `models/`. The ones in use are copied to `assets/models/` and `assets/textures/model_*.webp`; commit those too.
Say "bring back the original bin" to undo one. Everyone who pulls the project sees the new models.
It needs Python 3.9 and Godot. On Windows, change `python3` to `python` in `.mcp.json` if that is what yours is called.

## Play together on Steam

Everyone needs Steam running and signed in, and the same version of this folder.

1. One player clicks **Host on Steam** and reads out the 5-letter join code shown in the lobby.
2. Everyone else types the code and clicks **Join**, or picks the game from **Find open games**.
3. In the lobby, click the cards to read what each character does. One player per character. Press **Ready**, and the host starts.

No port forwarding or VPN: Steam relays the traffic. Anyone who arrives after the start picks a free character and takes over a bot's cart.
After a match the host can press R to play again, or L to bring everyone back to the lobby.

The game uses Valve's public test app (480, so Steam shows "Spacewar"). Lobbies carry a key of our own
(`GAME_KEY` in `scripts/online.gd`), so only Food Wars finds them. Lobbies are public to anyone with this game.
Steam invites only reach friends who already have the game open, and the overlay may not appear when running from Godot; the code always works.
Raise `VERSION` in the same file whenever network messages change.

## Controls

These are the keys to begin with. SETTINGS, on the title screen, in the lobby and in the Esc menu, changes them, and also the mouse, the picture
and the sound. It is kept on your own computer, in `user://settings.cfg`.

| Key | Does |
| --- | --- |
| WASD, Shift, Space | Move, sprint, jump, or drive the truck. Mash Space when tied up |
| Left click | Use whatever part of your cart you aim at; anywhere else, hit or shoot |
| Ctrl, or C | Duck |
| Right click | Your attack (off for now) |
| C, or a side button on the mouse | Your movement or block (off for now). Raj: hold it |
| V | Your ultimate, when the bar is full (off for now) |
| 1 2 3 4, mouse wheel | Your tool, and three pockets for crates and weapons |
| E | Serve, load, pick up. Hold to dig in bins, throw the truck driver out, or unload the truck. While driving: get out |
| F (hold) | At a parked truck: drive it |
| E or F (hold) | At a rival's cart: pee or poo in the food. F takes longer, but costs them double |
| G | Push the cart, or park it |
| R (hold) | Looking at your food: throw the batch away, or swap it for the crate you are holding |
| Tab | Map of the street, with what each place pays |
| Q, M, H, Esc | Drop what is in your hand, music, help, menu |

## Code

`rules.gd` has every number worth tuning, and `text.cfg` every word. `main.gd` is the host's simulation and the networking. `props.gd`, `food.gd`, `hands.gd`, `person.gd`
and `town.gd` build all the models in code through `geo.gd`. `tools/` paints the textures (`python tools/make_textures.py`, needs numpy and pillow)
and makes the sounds (`python tools/make_sounds.py`, needs numpy, ffmpeg and the sound pack in `online_resources/`).

The sounds are mixed from the Essentials Series by NOX SOUND, which is CC0. Every sound has several takes: `gun_1.wav`, `gun_2.wav` and so on. Add
another number to add a take. `python tools/make_sounds.py gun` makes only that one again. Names with `m1`, `m2`, `f1` and `f2` are the four voices.

The customers are downloaded models. They are CC0 (public domain). `tools/make_people.gd` turns the ones listed in it into `assets/people` and
`assets/textures/body_*.webp`, which is all the game needs. The downloads themselves stay in `online_resources/`, which git and Godot ignore.

## Tests

    godot --headless --path . res://tests/net_test.tscn -- host      (and `-- client` in a second terminal)
    godot --headless --path . res://tests/lobby_test.tscn -- host .  (and `-- guest .` and `-- late .` in two more)
    godot --headless --path . res://tests/soak.tscn -- 1 900         four bots play a whole match
    tests/quiet/run.sh res://tests/street_test.tscn -- <folder>      any test on a Mac, behind your windows: takes neither focus nor mouse
    tests/quiet/run.sh res://tests/settings_test.tscn -- <folder>    settings: keys, mouse, picture, sound, and keeping them
    godot --headless --path . res://tests/sound_test.tscn            sounds, takes and voices
    godot --path . res://tests/input_test.tscn -- <folder>           mouse and keyboard, menu to money
    godot --path . res://tests/steam_test.tscn                       opens a real Steam lobby
    godot --path . res://tests/stock_test.tscn -- <folder>           empty start and stock levels, with pictures
    godot --path . res://tests/sabotage_test.tscn -- <folder>        both ways to ruin food, with pictures
    godot --path . res://tests/skins_test.tscn -- <folder>           the skin editor (keeps its files in that folder)
    godot --path . res://tests/truck_test.tscn -- <folder>           jacking, driving and unloading the food truck
    godot --path . res://tests/street_test.tscn -- <folder>          levels, trash, hidden guns, traffic, ducking, cooking keys
    godot --path . res://tests/chaos_test.tscn -- <folder>           pockets, opening hours and disasters
    godot --path . res://tests/abilities_test.tscn -- <folder>       every ability and `text.cfg` (add 0 to 3 for one character)
    godot --path . res://tests/gore_test.tscn -- <folder>            ragdolls, lost limbs and how long bodies stay
    python3 tests/models_test.py                                     the model maker
    godot --path . res://tests/speed.tscn                            frame times
    godot --path . res://tests/playtest.tscn -- <folder> <0-3>       pictures of each character's game

GodotSteam (MIT) is in `addons/godotsteam`.

# Food Wars

Run a dodgy food cart, sabotage the others, first to $1000. One to four players, bots fill the empty seats.

## Run

Open the folder in Godot 4.8 and press F5. On Windows, `play.cmd` does it for you. From a terminal:

    godot --headless --path . --import    (once, and again after pulling changes)
    godot --path .

## Play together on Steam

Everyone needs Steam running and signed in, and the same version of this folder.

1. One player clicks **Host on Steam** and reads out the 5-letter join code (Esc shows it again).
2. Everyone else types the code and clicks **Join**, or picks the game from **Find open games**.

No port forwarding or VPN: Steam relays the traffic. A joining player takes over a bot's cart.

The game uses Valve's public test app (480, so Steam shows "Spacewar"). Lobbies carry a key of our own
(`GAME_KEY` in `scripts/online.gd`), so only Food Wars finds them. Lobbies are public to anyone with this game.
Steam invites only reach friends who already have the game open, and the overlay may not appear when running from Godot; the code always works.
Raise `VERSION` in the same file whenever network messages change.

## Controls

| Key | Does |
| --- | --- |
| WASD, Shift, Space | Move, sprint, jump. Mash Space when tied up |
| Left click | Use whatever part of your cart you aim at; anywhere else, hit or shoot |
| Right click | Your character's power |
| E | Serve, load, pick up. Hold to dig in bins or sabotage a cart |
| G | Push the cart, or park it |
| X (hold) | Throw out all your stock |
| Q, M, H, Esc | Drop, music, help, menu |

## Code

`rules.gd` has every number worth tuning. `main.gd` is the host's simulation and the networking. `props.gd`, `person.gd`
and `town.gd` build all the models in code through `geo.gd`. `tools/` paints the textures and synthesises the sounds
(`python tools/make_textures.py`, needs numpy and pillow).

## Tests

    godot --headless --path . res://tests/net_test.tscn -- host      (and `-- client` in a second terminal)
    godot --headless --path . res://tests/soak.tscn -- 1 900         four bots play a whole match
    godot --path . res://tests/input_test.tscn -- <folder>           mouse and keyboard, menu to money
    godot --path . res://tests/steam_test.tscn                       opens a real Steam lobby
    godot --path . res://tests/speed.tscn                            frame times
    godot --path . res://tests/playtest.tscn -- <folder> <0-3>       pictures of each character's game

GodotSteam (MIT) is in `addons/godotsteam`.

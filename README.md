# FoodWars (first playable)

Hot dog carts, 2–4 players, first to $1000. Gray-box art, no fighting or sabotage yet.

## Run

Open the folder in Godot 4.8 and press F5, or run `godot --path .`.

One player clicks **Host**. Friends type the host's IP and click **Join**.
Over the internet, everyone installs Tailscale and joins the same network; use the host's 100.x address.
Allow Godot through Windows Firewall if asked.

## Controls

WASD move, mouse look, Space jump, Esc frees the mouse.
F restock at a scraps bin. 1–3 put a sausage on the grill, press again to take it off.
E put it in a bun and serve the customer at your cart. G push or drop the cart. R play again (host).

Take sausages off at 6–9 seconds for $15. Earlier or later pays $8, and at 14 seconds they burn.

## Network test

Run these in two terminals:

    godot --headless --path . res://tests/net_test.tscn -- host
    godot --headless --path . res://tests/net_test.tscn -- client

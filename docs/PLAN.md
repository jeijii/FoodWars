\# Idea



The objective is to run a food stall, and the first to reach a certain dollar amount (e.g. 1000 bucks) wins.

* There are different characters and each character has its own type of food stall with its own specialty and unique abilities
* Different maps of different themes
* Players can place their food stall anywhere they want. they have the ability to move it.
* Players have to serve food to AI customers to make money. players slowly upgrade their ability to make more money by finding higher quality ingredients, cook faster, better menus, etc. They do that by acquiring powerups
* powerups are randomly spawned in the map making it a point of contention for players. they would have to leave their stall and fight for the powerups.
* Players have to source for food to sell. those are contention as well. there are enough low quality food sources (trash bins), and less higher quality food sources (e.g. steal from a truck). so they have to fight for resources again. They are scattered around the map. with higher quality food sources to capture being random and rarer.
* Customers (AI) are dynamic and are random around the map, make them favor hotspots to create another resource contention. hotspots can move around. players who choose areas with less traffic might be less risky but earn less money, or fight for hotter spots. 
* They have to make the food to serve, so its like a small minigame on their stalls as well.
* Players have the ability to sabotage other stalls, e.g. poop in someones soup, blow up their food supply, etc. They also have the ability to defend themselves. So it becomes strategic when to sabotage, when to fight for resources.
* Players abilities can be used on players as well as customers cuz why not.
* Limited supply. when supplies run out players have to replace supply. or when supplies are sabotaged.
* Players have the ability to over or undercook their food for less money.
* Dead players have a ramping respawning timer, spawn back at own stall.
* Day night cycles, some maps have more customers at night compared to day. off time can be used to fight or sabotage, a short breather
* The carts are invulnerable. attacks just makes it fly around and lose food supply.



\## Characters



\### Taco Guy (Tito, replaces the drinks guy)

* Minigame: click to put a tortilla on the griddle, wait until it is warm, then hold to carve meat onto it from the spit and let go in the green. The tortilla keeps cooking while he carves
* Ability: Salsa shaker - Shake a bottle of hot sauce and spray on enemy. the longer you shake the further they fly away.
* Ways to get sabotaged: pee or poo on his tacos to poison customers, causing them to vomit -> die and lose money. No cue at all: the only sign is customers exploding. Player has to remove its current supply and source for new supply to fix this
* Uses a push cart
* Special passive: raised on hot sauce, curry puddles do nothing to him



\### Chinese noodle guy (name tentative)

* Minigame: serve simple noodles, dip noodle in boiling water, when done pour to bowl and add simple ingredients. Ingredients are initially scraps from the wastebin
* Ability: noodle as a rope to slap people around, mini knockback and cancels current animation.  if behind someone, can use noodles to tie player, bounding them. they have to spam space to unbind themselves
* Ways to get sabotaged: piss in the water used for boiling noodles. no cue, the only sign is customers exploding. players have to replace boiling water and source for new supply
* uses a push cart
* Special Passive: can collect bodies to make food for a special boost in sales





\### Naan/Curry Guy (name tentative)

* Minigame: make naan over a hot griddle thing, serve with a side of curry. Ingredients initially scraps from the bin
* Ability: Poison trail, hold ability to release a trail of deadly gas, scaring customers away. players if stood too long in trail are incapacitated for a short while. limited ammo, will need to wait to recharge if used too much
* Ways to get sabotaged: someone shits in your curry. poisoning customers. causing them to vomit. 
* uses a push cart 
* Special passive: Raise dead - poisoned and killed customers can be resurrected by smearing curry on their face. they will attack a random player.



\### Hot Dog stall guy

* Minigame: grill hotdog, put in bun. Ingredients initially scraps from the bin
* Ways to get sabotaged: someone can replace hotdogs with poop sausages. 
* Ability:  a large floppy sausage as a sword
* uses a push cart
* Special passive: at 12:00 noon or midnight, summon a plane that crashes



\### Random events

* Occasionally, a food supply truck spawns, wandering around. attacking and stealing its supplies gives higher quality food (food now actually looks like the food they are supposed to sell) for a short amount of time, boosting sales.
* Occasionally, food inspector spawns. might ban you from serving food (timeout) if caught with bad quality food. (which is all the time unless stolen from supply truck). Kill inspector or bribe them to go after other players
* Occasionally, suicide bomber might show up for food. If they like your food, they will offer to blow up your competitor for them. The other players wont know if they are here to blow up or buy food.



\### Random drops

* Weapons might occasionally spawn around the map (only one magazine). They can include landmines, pistols. rocket launchers.



\## Styling:

mid-2000s shooter look, like Postal 2: full resolution, smooth detailed textures, sunny and grubby. (was PS1 / GoldSrc, dropped)  



\## Requirements

* First person shooter game
* Multiplayer (how? without steam (for now) )
* open source engine (Gadot)
* create our own 3d models
* bots of various difficulty (to test alone)


## Back to basics (2026-12-30)

After the first playtest over Steam: too chaotic, too much fighting, not enough cooking. So this is a simpler version, and things come back one at a time. Where this differs from the decisions below, this counts.

* Off for now, each with a switch at the top of `scripts/rules.gd`: disasters, inspector, bomber, power-ups. Still in: food truck, pee and poo
* Levels: serving earns points (10 a plate, 4 more for every cent it sold for, 3 more for the right order, 2 more if perfect). Sabotage and fighting earn none. Levels 2 to 4 at 110, 300 and 560 points, meant to be done at about half the money it takes to win. Points come with money as well, or good food wins before the last level. They start over every match and are kept when you die
* Each of the three level-ups is a choice of three augments, each of which can be rerolled once. What was shown at one level does not come back at the next. They replace the abilities below; `AUGMENTS.md` has the list, `scripts/game/augments.gd` the table, `scripts/rules.gd` the numbers
  * Tiers are rolled once per match and are the same for everyone. Bronze, silver, gold: 60/30/10% at the first level-up, 35/45/20% at the second, 15/45/40% at the third
  * The ones you use go on right click, C or V: each has a favourite, and takes another if that is in use. There is no ultimate meter any more, everything has a cooldown
  * Choosing does not stop the match. A level-up makes a sound, and a pulsing line over the augments at the bottom left stays until something is chosen. Nothing about it goes in the middle of the screen, that was in the way of playing. B shows the cards and frees the mouse, and you can keep walking
  * Party Popper: the key takes the bomb in hand and a see-through one shows where it would stand. Click places it (3.2 m), R throws it, the key puts it away, holding the key blows you up with it. Once it lies there, the key takes out the remote and a click sets it off
  * Every choice has at least one augment for sabotage, unless somebody has swapped so much that there is no new one left
  * Bots choose at random, but are never offered what they cannot use: repo man, party popper, plain clothes, dumpster fire and rat
  * Rat: half as fast again as a person. At a rival's cart, hold E to climb in (1.5 s, as bad as pee) or bite to eat 3 servings of the stock. A hit turns it back without hurting; only a car kills it
  * Dumpster Fire: works on any trash, empty or not. An empty one with a bomb in it is the next to fill up
* Sabotage only costs the victim: food (1¢ or 2¢ a customer) and carts (1¢, also for stealing one). Whoever did it gets no money and no points, because hiding the cart and hitting people was a way to win without cooking. Only the culprit is told, so ruined food still gives nothing away
* The richest player, from 10¢ on, has a target on them that everybody sees (head, cart, score, map). Sabotage costs them double. It moves on when somebody else is 2¢ ahead
* At 80% of the goal, everybody is told who is about to win. Again only after they dropped below 70%
* Fines are half of what they were when they went to a rival. Now that the money just disappears, they ate up to 80% of what bots earned, and nobody would have got to $1.00
* Bots only sabotage somebody who has more money than they do, and go for the target, more so when it is about to win
* It starts quiet and is at its busiest after 10 minutes: 12 to 32 customers, two in three of whom ever want food, who get less patient (48 to 28 s), 2 to 6 cars, bots that pick more fights
* Map: one block of Stomach Street, New York. Two-way street, parked cars to hide behind, wide pavements, shops, brownstones with stoops, three alleys and two yards. Six places that pay differently
* Customers come up from two subway stations or round the corners, and leave the same way
* Rubbish: 21 fixed spots (dumpsters in the alleys, bags on the kerb, baskets at the crossings, boxes outside shops), and only players + 1 of them have anything in them. A dumpster is good for 3 crates, bags for 2, the rest for 1. You can see what is left. 16 s after one runs out, another one fills up somewhere else, away from the players. The map shows the spots, not which are full. Empty bags and boxes lie flat, and you can walk and push a cart over them
* The dead come back out of the subway or round a corner, at least 18 m from their own cart and as far from the others as possible
* Guns: none for 6 minutes, then one every 80 s, hidden in an alley or yard and not announced. Never more than 2 lying about. Mines from 8:30, rocket launchers from 11:00
* Traffic brakes for people and carts and honks. A cart left in the road gets shoved aside after 5 s, free of charge
* Food truck: first after 90 s, then every 75 s. Drives up and down the street and stops twice, 20 s each. It cannot be driven any more (the street is too short for it): while it stands, hold E behind it to open the doors, then E per crate. 4 crates for everybody together
* People on foot walk round parked carts and the truck, queues bend round walls, and nobody stands still because of somebody else
* The street has a life of its own (`scripts/game/life.gd`): people chat in twos and threes, fall out until one of them is on the ground, dance with others watching, sit on the benches, phone, look in shop windows, take selfies and film bodies. All for show, and a scare ends it
* Drivers honk once (one horn per 5 s in the whole street), wait 4 s and then run over whoever is in the way, players too. The food truck does the same. 15% of drivers go faster and stop for nobody; a player in front of one hears the horn. Carts are pushed off the road as before
* Unhappy customers say what was wrong (raw, burnt, bad, wrong order, too slow) and act it out: spit, throw it at the cart, stamp on it, kick the cart, rant. So-so food gets a shrug. No fines. Ruined food never sets this off by itself
* Ducking (Ctrl or C): lower, slower, quieter, no name tag
* Cooking works as it always did: aim at the grill, the toppings and the plates, and click. Easier keys and looser aim were tried and taken out again. What stayed: no punching your own queue, and loading the cart takes only the crate in hand, so others can be kept for later

## Decisions (2026-12-27)

* Match: 2–4 players, no time limit, first to $1.00 wins. Times are tough, so a plate sells for about 1¢ and money is counted in tenths of a cent
* Economy: 3 ingredient quality tiers, 10 servings per restock. Everyone starts with an empty cart and has to dig for scraps first
* Core loop: 5–10 second cooking minigame, players can be attacked while cooking
* Combat: 100 HP, weak melee, dying drops carried ingredients
* Cart: owner pushes it, no serving while moving, others can only knock it around
* Powerups: faster cooking, bigger storage, better price
* Sabotage: done in person, animated for everyone to see. Pee (E, 3 s) or poo (F, 4.2 s, double fine per victim). Owner fixes it by looking at the food and holding R, which throws the batch away (or swaps it for the crate in hand)
* Ruined food looks completely normal. No tint, smell, flies, stains or message: the only indicator is customers exploding. Bots only suspect after one does
* Stock is visible on the cart: sausages, dough and tortillas run out of the tub, the broth sinks in the pots (sight glass on the side), same level on the HUD pot
* Multiplayer: Steam lobbies through GodotSteam, test app 480 with our own lobby key, join by 5-letter code
* Look: Postal 2 era, normal-sized people. Angular low-poly shapes, nothing smoothly round
* Models: GoldSrc style, few polygons but a recognisable shape and soft shading. No plain balls or boxes standing in for food, hands, weapons or body parts
* Hands: one model with real fingers, in five grips (tool, bottle, pistol, fist, flat), used in first person and on everyone's body
* Every trade has its own cart, recognisable from across the plaza, with the player colour on the roof or curtains. Where things are cooked, stored and served is the same on all four
  * Hot Dog: New York street cart, rusty steel, gas bottle, tilted umbrella, giant hot dog on top
  * Noodles: dark lacquer with drawers, curved tiled roof, curtains, two glowing lanterns
  * Naan: painted barrow on bicycle wheels, clay tandoor on the end, peaked tent with tassels and marigolds
  * Tacos: green and tiled trailer on car wheels, arched striped awning, cut-paper flags and chilli lights, meat on a spit at the end, giant taco on top
* Bins, crates and market stalls hold real things (fish bones, banana peel, pizza, a rat, fruit), only drawn within 24 m
* Skins: a separate developer tool (`tools/skin_editor`) puts our own pictures on any asset, or on every asset that shares a texture. Not part of the game. Skins live in `skins/` and ship with the project; without one the built-in texture is used
* Everyone starts on a different part of the street
* Reason to move: every district has an appetite. Each plate sold there lowers what people pay (120% down to 50%), and it takes a while to recover. A lunch rush moves around and pays 30% extra
* Three kinds of food: scraps (bins), fresh (1.9x, only from the food truck), mystery meat (2.2x, Lee only). Fresh food never lies about in the street or in bins
* Food truck: ~~jack it and drive it~~ open the back while it stands still (see above). Hitting it does nothing
* Tab shows a map with what each district pays, the bins and the carts
* Orders: every cart has two toppings, customers want none, either or both. Wrong order pays 65%
* Taco Guy: tortillas are ready soonest (1.8 s), but carving takes about a second and the heat does not wait. Sells for a little less than hot dogs
* Poisoned customers vomit and poop, swell up and explode. The mess stays all match. Owner is fined 1¢, or 2¢ if it was poo
* Money is only lost to rivals: a cart they hit, throw or blow up costs its owner 1¢, at most every 10 s. Not for storms, and killing customers is free
* When a customer is hurt, everyone nearby runs away. The first two punches in a row only annoy a customer (forgotten after 4 s), as stray clicks happen while serving
* Noodle Guy bodies: 8 servings that sell for 2.2x scraps
* Inspector: shuts any cart with anything but fresh stock for 18 s. 4¢ bribe sends him to the leader
* Bomber: only the person who served him is told whose side he is on
* Lobby before every game, solo too: four seats, character cards with an ability sheet, ready-up, bot settings. One player per character. Late joiners pick first, then replace a bot
* Opening hours: customers only come from 9:00 to 21:00 (165 s), then everyone goes home. Night is 65 s, for stocking up and sabotage. The clock at the top counts down to the change
* Pockets: slot 1 is the character's tool, slots 2 to 4 hold crates or weapons. Number keys or mouse wheel to swap, Q drops what is in hand. Every crate after the first slows you a little. Dying drops everything
* (Before augments) Everyone has three abilities: an attack (right click), a movement or block (C) and an ultimate (V, fills by itself in 150 s, faster by serving and hitting). They replace the abilities under Characters above
  * Hot Dog: glizzy slap (3 s) / hulk smash, a leap to where he looks that hurts and throws everyone within 4.5 m (8 s) / Glizzy Airlines, a giant hot dog with wings that lands where he looks, 3.4 s of warning, hurts him too
  * Noodles: noodle hook, 18 m, pulls people in or pulls him to walls, roofs and the ground, from behind it ties up for 2.5 s (5 s) / noodle spin, 1.4 s, blocks everything and sends it back (7 s) / boil over, steam 14 m around for 12 s in which rivals see only through a thin gap and he sees everything
  * Naan: curry spray, a puddle for 8 s that slows to 45% and does 9 damage a second (5 s) / bean based diet, a gas jetpack with 3 s of fuel that leaves the old poison cloud behind / projectile vomit, a 20 m line for 4 s through everyone
  * Tacos: salsa shaker, no limit on shaking. 2 m without, never more than 28 m, two thirds of it after 4 s (2.5 s) / grease slide, 9 m through people, free again if anyone he slid into dies within 4 s, customers too (6 s) / relieve, a 15 m jet for 5 s that hurts and pushes
* Nobody can be thrown out of town: walls stop them, and the edge of the map holds above the roofs
* Hot Dog passive: pushed half as far. The noon and midnight plane is gone, because the flying hot dog is an augment now
* The dead are ragdolls (Jolt physics). The host decides who dies, which way they fly and what comes off; each computer lets them fall by itself, nudged to where the host has them
  * Killed by a hit: up to two limbs, more likely the harder it was. Bullets: what they hit. Explosions and bad food: nothing but bits. Burned, peed or puked on: all in one piece
  * At most 8 tumble at once for at most 5 s, then they leave the physics world. At most 14 lie around, for 25 s. A killing every 0.2 s costs about 1 ms per frame
* Abilities are pictures: on screen, in the lobby and on the help page. Texts are as short as they can be
* Every word on screen is in `text.cfg`, so wording can change without touching code
* Chaos, every 25 to 45 s: tornado (sweeps up players and carts and drops them elsewhere), rocket rain, gun sale, payday (double prices, daytime), zombies (night). The earthquake was not fun and is gone
* Customers are 36 people (17 men, 19 women) from a downloaded character pack, moved by our own animations. Mostly ordinary, plus a few in swimwear and stage outfits, who queue for noodles like everybody else. Raj's risen dead keep the body they died with, in green
* Models can be made from our own photos: `tools/model_maker` is an MCP server for Claude. It builds low-poly shapes painted with cut-outs of the photos, or scans a full set of photos with macOS. No Blender needed, but it reads and writes glb. A file in `assets/models/` takes the place of the built-in asset
* All other models and textures are generated by code in this repo
* Settings: two keys for everything (Esc and the wheel are fixed), mouse sensitivity and direction, window or full screen, VSync, frame limit, 3D resolution, edges, shadows, field of view, shake, and five volumes. Kept per computer. Every text that names a key asks `settings.gd` which one it is, so in `text.cfg` it is written as `{key_use}`
* Sounds are mixed by `tools/make_assets/make_sounds.py` from a CC0 pack (Essentials Series, NOX SOUND): 2 to 13 takes of nearly everything, never the same one twice in a row, moved up or down by up to a semitone each time. Customers and cooks speak with one of four recorded voices, each at their own pitch. Bells, farts and the music are not in the pack, so code still makes those
* On a Mac the game draws with Metal (Godot's Mobile renderer): OpenGL there took twice as long per frame and stuttered. Windows still uses OpenGL
* `tools/build` makes finished versions for Mac and Windows, so friends do not need Godot

## Built

All four characters, bots (3 levels), ingredient tiers, power-ups, weapons, sabotage, truck, inspector, bomber, flying hot dog, day/night, opening hours, pockets, ultimates, tornado and other disasters, sound and music, Steam.

## Still open

* Playtest the augments: which ones are fun, and whether a tier is worth its name
* A body thrown against a parked car can bend an arm or leg the wrong way
* More maps with different themes
* Try the Windows build on a real Windows PC
* Our own Steam app ID

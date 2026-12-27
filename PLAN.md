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



\### Drink Stall Guy (name tentative)

* Minigame: serve simple soft drinks, or mixed drinks. start of by collecting used drinks for scraps to make drinks. have to pour drinks into a cup from a cauldron of collected drinks
* Ability: Spray - Shake a canned soft drink and spray on enemy. the longer you shake the further they fly away.
* Ways to get sabotaged: you can piss in his drinks to poison customers, causing them to vomit -> die and lose money. No cue at all: the only sign is customers exploding. Player has to remove its current supply and source for new supply to fix this
* Uses a push cart
* Special passive: wont over or undercook food cuz theres no food to do that, earns less money in return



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


## Decisions (2026-12-27)

* Match: 2–4 players, about 15 minutes, first to $1000 wins
* Economy: 3 ingredient quality tiers, 10 servings per restock. Everyone starts with an empty cart and has to dig for scraps first
* Core loop: 5–10 second cooking minigame, players can be attacked while cooking
* Combat: 100 HP, weak melee, dying drops carried ingredients
* Cart: owner pushes it, no serving while moving, others can only knock it around
* Powerups: faster cooking, bigger storage, better price
* Sabotage: done in person, animated for everyone to see. Pee (E, 3 s) or poo (F, 4.2 s, double fine per victim). Owner fixes it by dumping supply
* Ruined food looks completely normal. No tint, smell, flies, stains or message: the only indicator is customers exploding. Bots only suspect after one does
* Stock is visible on the cart: sausages and dough run out of the tub, broth and drink levels sink in the pots (sight glass on the side), same level on the HUD pot
* Multiplayer: Steam lobbies through GodotSteam, test app 480 with our own lobby key, join by 5-letter code
* Plane passive moved from 9:11 to 12:00
* Look: Postal 2 era, normal-sized people

* Map: one small town, 96 m across, with a plaza, park, petrol station, bazaar, warehouse yard and alleys
* Orders: every cart has two toppings, customers want none, either or both. Wrong order pays 65%
* Drink Guy: sells for about half as much; pouring over the rim spills the serving
* Poisoned customers vomit and poop, swell up and explode. The mess stays all match. Owner is fined $20, or $40 if it was poo
* Killing a customer costs $15. Everyone nearby runs away
* Noodle Guy bodies: 8 servings that sell for 2.2x scraps
* Hot Dog plane: at 12:00 and 00:00 it crashes on the richest rival's cart
* Inspector: shuts any cart with non-premium stock for 18 s. $40 bribe sends him to the leader
* Bomber: only the person who served him is told whose side he is on
* Lobby before every game, solo too: four seats, character cards with an ability sheet, ready-up, bot settings. One player per character. Late joiners pick first, then replace a bot
* Day lasts 4 minutes; about half as many customers at night
* Models, textures and sounds are generated by code in this repo

## Built

All four characters, bots (3 levels), ingredient tiers, power-ups, weapons, sabotage, truck, inspector, bomber, plane, day/night, sound and music, Steam.

## Still open

* Playtest with real people over Steam, then tune prices and fighting
* More maps with different themes
* Exported builds, so friends do not need Godot
* Our own Steam app ID

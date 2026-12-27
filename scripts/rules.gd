class_name Rules
## Every tuning number lives here so playtest changes are one-line edits.

const PORT := 24565
const MAX_PLAYERS := 4
const WIN_MONEY := 1000
const MATCH_SECONDS := 900.0

# Ingredient tiers: scraps come from bins, fresh food only from the truck, mystery meat from bodies (Lee only).
enum { T_NONE, T_SCRAPS, T_FRESH, T_MEAT }
const TIER_NAMES: Array[String] = ["nothing", "scraps", "FRESH", "mystery meat"]
const TIER_PRICE: Array[float] = [0.0, 1.0, 1.9, 2.2]
const TIER_COLORS: Array[Color] = [Color.WHITE, Color(0.62, 0.55, 0.42), Color(0.45, 0.8, 0.35), Color(0.8, 0.3, 0.35)]
const CRATE_SERVINGS := 10
const SUPPLY_MAX := 20
const STORAGE_BONUS := 5
const BIN_COOLDOWN := 40.0
const BIG_BIN_SERVINGS := 16  # bins out by the edge of town are fuller
const GRAB_SECONDS := 1.0

const SLOTS := 3
const TRAY_MAX := 4
const WRONG_ORDER := 0.65
const RIGHT_ORDER_TIP := 2
const FAST_BONUS := 0.25
const PRICE_BONUS := 0.12
const POWERUP_MAX := 3

const CUSTOMERS := 36
const NPC_POOL := 42
const CUSTOMER_SPEED := 2.3
const CUSTOMER_PATIENCE := 32.0
const QUEUE_MAX := 4
const HUNGRY_RANGE := 15.0
# Every plate sold makes a district a little less hungry, and a full one pays badly. It recovers with time.
const APPETITE_PER_PLATE := 0.07
const APPETITE_SECONDS := 200.0  # from full to starving
const APPETITE_LOW := 0.5  # price multiplier when nobody is hungry
const APPETITE_HIGH := 1.2
const RUSH := 1.3  # on top, where the crowd is
const HOTSPOT_SECONDS := 70.0
const POISON_FINE := 20
const POO_FINE := 40
const MURDER_FINE := 15

const HP := 100.0
const MELEE_DAMAGE := 18.0
const MELEE_RANGE := 2.3
const MELEE_COOLDOWN := 0.5
const RESPAWN_BASE := 3.0
const RESPAWN_STEP := 2.0
const RESPAWN_MAX := 15.0
const PEE_SECONDS := 3.0
const POO_SECONDS := 4.2
const DUMP_SECONDS := 1.2
const REACH := 2.6

# The town is open from 9 to 9. The hours in between go by faster.
const OPENS := 9.0
const CLOSES := 21.0
const OPEN_SECONDS := 165.0
const CLOSED_SECONDS := 65.0
const START_HOUR := OPENS
const TRUCK_EVERY := 60.0
const TRUCK_CRATES := 4
const TRUCK_SECONDS := 100.0  # from being jacked to being towed away
const JACK_SECONDS := 1.5
const UNLOAD_SECONDS := 0.7
const INSPECTOR_EVERY := 95.0
const BOMBER_EVERY := 130.0
# Something goes wrong every so often.
const CHAOS_FIRST := 35.0
const CHAOS_MIN := 25.0
const CHAOS_MAX := 45.0
const TORNADO_SECONDS := 24.0
const TORNADO_SPEED := 6.0
const TORNADO_REACH := 3.4
const SWEPT_SECONDS := 2.6
const DOUBLE_SECONDS := 25.0
# Ultimates fill up on their own, and faster by serving and fighting.
const ULT_PER_SECOND := 100.0 / 150.0
const ULT_PER_PLATE := 6.0
const ULT_PER_HIT := 4.0
const PICKUP_EVERY := 15.0
const PICKUP_MAX := 8
const BAN_SECONDS := 18.0
const BRIBE := 40

const COLORS: Array[Color] = [Color(0.87, 0.24, 0.2), Color(0.25, 0.5, 0.95), Color(0.3, 0.75, 0.35), Color(0.95, 0.72, 0.15)]

enum { FRANK, LEE, RAJ, FIZZ }

## from/to: the perfect window in seconds. burnt: when it is ruined.
## prep: hold the button to stretch or pour, and let go inside prep_from..prep_to.
const CHARS: Array[Dictionary] = [
	{"name": "FRANK", "food": "hot dog", "raw": "sausage", "price": 10, "tops": ["ketchup", "mustard"], "flip": true, "prep": false,
		"from": 2.6, "to": 4.6, "burnt": 7.5, "ability": "KETCHUP SQUIRT", "cooldown": 4.0, "ult": "BIG FLOPPY SAUSAGE", "ult_seconds": 8.0,
		"how": "Click to grill, flip halfway, take it off golden", "power": "Right click: ketchup in the eyes. They see nothing for a while",
		"passive": "Noon and midnight: a plane comes down on the richest rival"},
	{"name": "LEE", "food": "noodles", "raw": "noodle bundle", "price": 7, "tops": ["scallion", "egg"], "flip": false, "prep": false,
		"from": 3.6, "to": 5.4, "burnt": 8.0, "ability": "NOODLE WHIP", "cooldown": 4.0, "ult": "SPAGHETTI JUNCTION", "ult_seconds": 0.0,
		"how": "Dunk noodles, pull them out before they turn to mush", "power": "Right click: long whip. From behind it ties people up",
		"passive": "Bodies make a very popular broth"},
	{"name": "RAJ", "food": "naan", "raw": "dough ball", "price": 9, "tops": ["curry", "chutney"], "flip": false, "prep": true,
		"prep_seconds": 1.1, "prep_from": 0.62, "prep_to": 0.9, "from": 3.0, "to": 5.0, "burnt": 7.5, "ability": "GAS TRAIL", "cooldown": 0.0, "ult": "THE VINDALOO", "ult_seconds": 0.0,
		"how": "Hold to stretch the dough, then slap it on the griddle", "power": "Hold right click: leave a cloud that clears queues and knocks people out",
		"passive": "Smear curry on a poisoned body and it gets back up"},
	{"name": "FIZZ", "food": "drink", "raw": "leftover drink", "price": 5, "tops": ["ice", "lemon"], "flip": false, "prep": true,
		"prep_seconds": 1.5, "prep_from": 0.74, "prep_to": 0.93, "from": 0.0, "to": 999.0, "burnt": 999.0, "ability": "SHAKEN CAN", "cooldown": 2.5, "ult": "SUGAR RUSH", "ult_seconds": 10.0,
		"how": "Hold to pour, let go just under the rim", "power": "Hold right click to shake, let go to blast people away",
		"passive": "Nothing to burn, but drinks sell for less"},
]

## What the lobby tells you about each character.
const GUIDE: Array[Dictionary] = [
	{"trade": "HOT DOGS", "cook": "Click to put a sausage on the grill, click to flip it, click again to take it off. Both sides count.",
		"power": "Squirt ketchup in their eyes. Rivals can hardly see, and customers run off.",
		"ult": "For 8 seconds, swing a metre and a half of sausage. Every swing launches people and carts.",
		"passive": "At noon and midnight a plane comes down on the richest rival's cart.",
		"good": "Best price per plate", "bad": "Most clicks per plate"},
	{"trade": "NOODLES", "cook": "Click to dunk noodles in a pot. Pull them out before they turn to mush.",
		"power": "The longest reach in town. Hit somebody from behind and they are tied up until they struggle free.",
		"ult": "Noodles fly in every direction and tie up every rival nearby.",
		"passive": "Collect bodies. They make 8 servings of broth that sell for more than double.",
		"good": "One click in, one click out", "bad": "Shortest perfect window"},
	{"trade": "NAAN & CURRY", "cook": "Hold to stretch the dough, let go in the green, then take it off the griddle when it is done.",
		"power": "Hold to leave a cloud behind you. It clears queues, and knocks out anyone who stays in it.",
		"ult": "Let everything go at once. Gas fills the whole square for 10 seconds.",
		"passive": "Smear curry on a customer who exploded. What gets up goes looking for your rivals.",
		"good": "High price, and good at emptying rival queues", "bad": "Two timings to get right"},
	{"trade": "COLD DRINKS", "cook": "Hold to pour, let go just under the rim. Pour over it and that serving is gone.",
		"power": "Hold to shake the can, let go to spray. The longer you shake, the further they fly.",
		"ult": "For 10 seconds, run like mad, spray at full power without shaking, and pour perfect drinks.",
		"passive": "Nothing to cook, so nothing can burn.",
		"good": "Fastest to serve", "bad": "Cheapest food in town"},
]

enum { W_NONE, W_PISTOL, W_ROCKET, W_MINE }
const WEAPON_NAMES: Array[String] = ["", "PISTOL", "ROCKET LAUNCHER", "LANDMINES"]
const WEAPON_AMMO: Array[int] = [0, 8, 2, 2]
const WEAPON_COOLDOWN: Array[float] = [0.0, 0.28, 1.1, 0.6]

const BOT_LEVELS: Array[Dictionary] = [
	{"name": "EASY", "think": 0.9, "slop": 1.6, "aggression": 0.12, "notice": 0.15, "speed": 0.8, "aim": 0.5},
	{"name": "NORMAL", "think": 0.45, "slop": 0.8, "aggression": 0.35, "notice": 0.5, "speed": 0.92, "aim": 0.75},
	{"name": "HARD", "think": 0.2, "slop": 0.25, "aggression": 0.6, "notice": 0.9, "speed": 1.0, "aim": 0.95},
]


static func hour_at(clock: float) -> float:
	var t := fmod(clock, OPEN_SECONDS + CLOSED_SECONDS)
	if t < OPEN_SECONDS:
		return lerpf(OPENS, CLOSES, t / OPEN_SECONDS)
	return fmod(CLOSES + (24.0 - CLOSES + OPENS) * (t - OPEN_SECONDS) / CLOSED_SECONDS, 24.0)


## The first time it is this late. The other way round from `hour_at`.
static func clock_at(hour: float) -> float:
	if hour >= OPENS and hour <= CLOSES:
		return (hour - OPENS) / (CLOSES - OPENS) * OPEN_SECONDS
	return OPEN_SECONDS + fposmod(hour - CLOSES, 24.0) / (24.0 - CLOSES + OPENS) * CLOSED_SECONDS


static func is_open(hour: float) -> bool:
	return hour >= OPENS and hour < CLOSES


## Seconds until the town opens or closes.
static func until_change(clock: float) -> float:
	var t := fmod(clock, OPEN_SECONDS + CLOSED_SECONDS)
	return OPEN_SECONDS - t if t < OPEN_SECONDS else OPEN_SECONDS + CLOSED_SECONDS - t


## How good a cooked item is, 0..1. `first` is the time on the other side, for food that gets flipped.
static func cook_quality(who: int, time: float, first: float, prep: float) -> float:
	var c := CHARS[who]
	var q := _window(time, c)
	if c.flip:
		q = (q + (_window(first, c) if first >= 0.0 else 0.0)) / 2.0
	return clampf(q * (0.4 + 0.6 * prep), 0.0, 1.0)


static func _window(time: float, c: Dictionary) -> float:
	if time < c.from:
		return 0.25 + 0.6 * time / maxf(c.from, 0.01)
	if time <= c.to:
		return 1.0
	return lerpf(0.85, 0.1, clampf((time - c.to) / (c.burnt - c.to), 0.0, 1.0))


static func prep_quality(who: int, amount: float) -> float:
	var c := CHARS[who]
	if not c.prep or (amount >= c.prep_from and amount <= c.prep_to):
		return 1.0
	return 0.6 if amount > c.prep_to else clampf(amount / c.prep_from, 0.1, 0.9)


static func quality_name(q: float) -> String:
	return "PERFECT" if q > 0.95 else ("good" if q > 0.7 else ("meh" if q > 0.45 else "awful"))


static func price(who: int, tier: int, quality: float, right: bool, price_ups: int) -> int:
	var p: float = CHARS[who].price * TIER_PRICE[tier] * lerpf(0.35, 1.0, quality) * (1.0 + PRICE_BONUS * price_ups)
	return roundi(p) + RIGHT_ORDER_TIP if right else maxi(1, roundi(p * WRONG_ORDER))

class_name Rules
## Every tuning number lives here so playtest changes are one-line edits. Every word is in text.cfg.

const PORT := 24565
const MAX_PLAYERS := 4
# Times are tough. All money is counted in tenths of a cent, so 10 is 1¢ and 1000 is a whole dollar.
const WIN_MONEY := 1000
const MATCH_SECONDS := 900.0

# Ingredient tiers: scraps come from bins, fresh food only from the truck, mystery meat from bodies (Lee only).
enum { T_NONE, T_SCRAPS, T_FRESH, T_MEAT }
const TIER_IDS: Array[String] = ["", "scraps", "fresh", "meat"]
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

# The dead. These decide what fights cost to draw: see tests/speed.gd.
const RAGDOLLS_MAX := 8  # tumbling at once. Any more just fall over
const RAGDOLL_SECONDS := 5.0  # how long one may tumble before it has to lie still
const BODIES_MAX := 14  # lying around at once; the oldest goes first
const BODY_SECONDS := 25.0  # how long they lie there. Also how long Lee has to collect one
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
const CART_FINE := 15  # for the owner, when a rival hits, throws or blows up the cart...
const CART_FINE_SECONDS := 10.0  # ...but not more often than this

const HP := 100.0
const MELEE_DAMAGE := 18.0
const MELEE_RANGE := 2.3
const MELEE_COOLDOWN := 0.5
const SHRUGS := 2  # punches in a row a customer only finds annoying, as they are easy to hit while serving
const SHRUG_SECONDS := 4.0  # without another one, and all is forgiven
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

## price: of a perfect plate of scraps, in tenths of a cent.
## from/to: the perfect window in seconds. burnt: when it is ruined.
## prep: hold the button to stretch or pour, and let go inside prep_from..prep_to.
## cooldown: of the attack. move_cooldown: of the movement or block. Names and descriptions are in text.cfg, under the id.
const CHARS: Array[Dictionary] = [
	{"id": "frank", "price": 10, "tops": ["ketchup", "mustard"], "flip": true, "prep": false,
		"from": 2.6, "to": 4.6, "burnt": 7.5, "cooldown": 3.0, "move_cooldown": 8.0, "ult_seconds": 0.0},
	{"id": "lee", "price": 7, "tops": ["scallion", "egg"], "flip": false, "prep": false,
		"from": 3.6, "to": 5.4, "burnt": 8.0, "cooldown": 5.0, "move_cooldown": 7.0, "ult_seconds": 12.0},
	{"id": "raj", "price": 9, "tops": ["curry", "chutney"], "flip": false, "prep": true, "prep_seconds": 1.1, "prep_from": 0.62, "prep_to": 0.9,
		"from": 3.0, "to": 5.0, "burnt": 7.5, "cooldown": 5.0, "move_cooldown": 0.0, "ult_seconds": 4.0},
	{"id": "fizz", "price": 5, "tops": ["ice", "lemon"], "flip": false, "prep": true, "prep_seconds": 1.5, "prep_from": 0.74, "prep_to": 0.93,
		"from": 0.0, "to": 999.0, "burnt": 999.0, "cooldown": 2.5, "move_cooldown": 6.0, "ult_seconds": 5.0},
]

# Frank
const SLAP_DAMAGE := 24.0
const SLAP_REACH := 3.3
const SMASH_DAMAGE := 38.0
const SMASH_RADIUS := 4.5
const SMASH_RISE := 9.0  # how hard he jumps; 14 is gravity
const SMASH_FAR := 11.0
const PLANE_REACH := 45.0
const PLANE_SECONDS := 3.4
const PLANE_RADIUS := 7.0
const PLANE_DAMAGE := 110.0
const FAT := 0.5  # share of every push that gets through to him
# Lee
const HOOK_DAMAGE := 12.0
const HOOK_REACH := 18.0
const HOOK_SPEED := 26.0
const HOOK_TIED := 2.5
const SPIN_SECONDS := 1.4
const PARRY_MAX := 40.0  # the most that is ever sent back
const STEAM_RADIUS := 14.0
# Raj
const CURRY_DAMAGE := 10.0  # when it lands on somebody
const CURRY_BURN := 9.0  # a second, for standing in it
const CURRY_SECONDS := 8.0
const CURRY_RADIUS := 2.4
const CURRY_SLOW := 0.45
const JET_BURN := 34.0  # of a tank of 100, a second
const JET_REFILL := 12.0
const JET_RISE := 5.2
const JET_TOP := 9.0
const VOMIT_DAMAGE := 42.0  # a second
const VOMIT_REACH := 20.0
# Fizz
const SPRAY_NEAR := 2.0  # metres somebody flies without shaking...
const SPRAY_FAR := 26.0  # ...and how much shaking can add, at the very most
const SPRAY_RATE := 4.0  # seconds of shaking for the first two thirds of that
const DASH_DAMAGE := 32.0  # customers have 30
const DASH_SPEED := 30.0
const DASH_SECONDS := 0.3
const DASH_MEMORY := 4.0  # how long after being dashed into a death still counts
const PEE_DAMAGE := 20.0  # a second
const PEE_REACH := 15.0
const PEE_PUSH := 3.2

const PUSH_FADE := 3.5  # a push of 3.5 m/s moves somebody one metre

enum { W_NONE, W_PISTOL, W_ROCKET, W_MINE }
const WEAPON_IDS: Array[String] = ["", "pistol", "rocket", "mine"]
const WEAPON_AMMO: Array[int] = [0, 8, 2, 2]
const WEAPON_COOLDOWN: Array[float] = [0.0, 0.28, 1.1, 0.6]

const BOT_LEVELS: Array[Dictionary] = [
	{"think": 0.9, "slop": 1.6, "aggression": 0.12, "notice": 0.15, "speed": 0.8, "aim": 0.5},
	{"think": 0.45, "slop": 0.8, "aggression": 0.35, "notice": 0.5, "speed": 0.92, "aim": 0.75},
	{"think": 0.2, "slop": 0.25, "aggression": 0.6, "notice": 0.9, "speed": 1.0, "aim": 0.95},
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
	return Text.of("food.perfect" if q > 0.95 else ("food.good" if q > 0.7 else ("food.meh" if q > 0.45 else "food.awful")))


static func tier_name(tier: int) -> String:
	return Text.of("food." + TIER_IDS[tier])


static func weapon_name(kind: int) -> String:
	return Text.of("weapons." + WEAPON_IDS[kind])


## How much of the full effect a can has after so many seconds of shaking. Every second adds less than the one before.
static func fizz(seconds: float) -> float:
	return 1.0 - exp(-maxf(seconds, 0.0) / SPRAY_RATE)


## Metres somebody flies when it hits them.
static func fly_distance(seconds: float) -> float:
	return SPRAY_NEAR + SPRAY_FAR * fizz(seconds)


## Money in words: 12 is "1.2¢", and from a dollar on it is "$1.00". `steady` keeps the ".0", for numbers that go up.
static func cash(amount: int, steady := false) -> String:
	if amount >= 1000:
		return "$%d.%02d" % [amount / 1000, amount % 1000 / 10]
	return "%d¢" % (amount / 10) if amount % 10 == 0 and not steady else "%d.%d¢" % [amount / 10, amount % 10]


static func price(who: int, tier: int, quality: float, right: bool, price_ups: int) -> int:
	var p: float = CHARS[who].price * TIER_PRICE[tier] * lerpf(0.35, 1.0, quality) * (1.0 + PRICE_BONUS * price_ups)
	return roundi(p) + RIGHT_ORDER_TIP if right else maxi(1, roundi(p * WRONG_ORDER))

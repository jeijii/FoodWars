class_name Augments
## What there is to choose from on reaching a level. What each is called and does is in text.cfg under [augments], its picture is
## painted by tools/make_assets/make_textures.py, and its numbers are in rules.gd.

enum { BRONZE, SILVER, GOLD }
const TIERS: Array[String] = ["bronze", "silver", "gold"]
const COLORS: Array[Color] = [Color(0.87, 0.55, 0.32), Color(0.8, 0.85, 0.92), Color(1.0, 0.8, 0.25)]
const ANYONE := -1
const KEYS: Array[String] = ["attack", "move", "ult"]  # what the three keys are called in settings.gd

## who: the only one who gets it. The ones with a `key` are used by pressing something: that is the key they would like, but they
## take another if it is in use. wait: seconds until it works again. hands: not with a crate in them. loud: gives a disguise away.
## mean: for sabotage. There is always at least one of these to choose from.
## wild: gives one from the next tier instead. bots: false for what they have no idea what to do with.
const ALL: Array[Dictionary] = [
	{"id": "bulk", "tier": BRONZE},
	{"id": "ammo", "tier": BRONZE},
	{"id": "green", "tier": BRONZE},
	{"id": "wheels", "tier": BRONZE},
	{"id": "lid", "tier": BRONZE},
	{"id": "lining", "tier": BRONZE, "wild": true},
	{"id": "shoes", "tier": BRONZE},
	{"id": "digger", "tier": BRONZE},
	{"id": "bladder", "tier": BRONZE, "mean": true},
	{"id": "stream", "tier": BRONZE, "mean": true},
	{"id": "burrito", "tier": BRONZE, "mean": true},
	{"id": "till", "tier": BRONZE, "mean": true},

	{"id": "thief", "tier": SILVER, "mean": true, "bots": false},
	{"id": "bomb", "tier": SILVER, "mean": true, "key": 0, "wait": 40.0, "bots": false},
	{"id": "ticket", "tier": SILVER, "wild": true},
	{"id": "slowfood", "tier": SILVER},
	{"id": "lamp", "tier": SILVER},
	{"id": "sticky", "tier": SILVER, "mean": true},
	{"id": "megaphone", "tier": SILVER},
	{"id": "review", "tier": SILVER, "mean": true, "key": 1, "wait": 60.0},

	{"id": "disguise", "tier": GOLD, "mean": true, "key": 1, "wait": 15.0, "bots": false},
	{"id": "trap", "tier": GOLD, "mean": true, "key": 0, "wait": 30.0, "bots": false},
	{"id": "rat", "tier": GOLD, "mean": true, "key": 1, "wait": 12.0, "bots": false},
	{"id": "star", "tier": GOLD},
	{"id": "roach", "tier": GOLD},
	{"id": "racket", "tier": GOLD},
	{"id": "snitch", "tier": GOLD, "mean": true, "key": 2, "wait": 90.0},
	{"id": "kit", "tier": GOLD},
	{"id": "outbreak", "tier": GOLD, "mean": true},

	{"id": "shot", "tier": BRONZE, "who": Rules.FRANK, "key": 0, "wait": 6.0, "hands": true, "loud": true},
	{"id": "boned", "tier": BRONZE, "who": Rules.FRANK},
	{"id": "oneflip", "tier": BRONZE, "who": Rules.FRANK},
	{"id": "slap", "tier": SILVER, "mean": true, "who": Rules.FRANK, "key": 0, "wait": 5.0, "hands": true, "loud": true},
	{"id": "smash", "tier": SILVER, "who": Rules.FRANK, "key": 1, "wait": 10.0, "loud": true},
	{"id": "plane", "tier": GOLD, "mean": true, "who": Rules.FRANK, "key": 2, "wait": 75.0, "loud": true},
	{"id": "footlong", "tier": GOLD, "who": Rules.FRANK},

	{"id": "notdog", "tier": BRONZE, "who": Rules.LEE},
	{"id": "meat", "tier": BRONZE, "who": Rules.LEE},
	{"id": "hook", "tier": SILVER, "who": Rules.LEE, "key": 0, "wait": 8.0, "hands": true, "loud": true},
	{"id": "spin", "tier": SILVER, "who": Rules.LEE, "key": 1, "wait": 8.0, "hands": true, "loud": true},
	{"id": "steam", "tier": GOLD, "who": Rules.LEE, "key": 2, "wait": 75.0},
	{"id": "broth", "tier": GOLD, "who": Rules.LEE},

	{"id": "raise", "tier": BRONZE, "who": Rules.RAJ},
	{"id": "elastic", "tier": BRONZE, "who": Rules.RAJ},
	{"id": "curry", "tier": SILVER, "mean": true, "who": Rules.RAJ, "key": 0, "wait": 8.0, "hands": true, "loud": true},
	{"id": "moreish", "tier": SILVER, "who": Rules.RAJ},
	{"id": "jet", "tier": GOLD, "who": Rules.RAJ, "key": 1, "wait": 0.0, "loud": true},
	{"id": "vomit", "tier": GOLD, "who": Rules.RAJ, "key": 2, "wait": 60.0, "loud": true},

	{"id": "stomach", "tier": BRONZE, "who": Rules.TITO},
	{"id": "tuesday", "tier": BRONZE, "who": Rules.TITO},
	{"id": "shaker", "tier": SILVER, "who": Rules.TITO, "key": 0, "wait": 5.0, "hands": true, "loud": true},
	{"id": "slide", "tier": SILVER, "who": Rules.TITO, "key": 1, "wait": 7.0, "loud": true},
	{"id": "relieve", "tier": GOLD, "who": Rules.TITO, "key": 2, "wait": 60.0, "loud": true},
	{"id": "mariachi", "tier": GOLD, "who": Rules.TITO, "key": 2, "wait": 60.0},
]


static func find(id: String) -> int:
	for i in ALL.size():
		if ALL[i].id == id:
			return i
	return -1


static func title(i: int) -> String:
	return Text.of("augments." + ALL[i].id)


static func about(i: int) -> String:
	return Text.of("augments." + ALL[i].id + "_how", {"seconds": seconds(ALL[i].id), "wait": str(ALL[i].get("wait", 0.0)).trim_suffix(".0")})


## How long it lasts, for the texts that say so.
static func seconds(id: String) -> String:
	return str({"spin": Rules.SPIN_SECONDS, "curry": Rules.CURRY_SECONDS, "steam": Rules.STEAM_SECONDS, "vomit": Rules.VOMIT_SECONDS,
		"relieve": Rules.RELIEVE_SECONDS, "roach": Rules.ROACH_EVERY, "kit": Rules.KIT_EVERY, "review": Rules.REVIEW_SECONDS}.get(id, 0.0)).trim_suffix(".0")


static func picture(i: int) -> String:
	return "aug_" + ALL[i].id


## Everything somebody could be offered in a tier.
static func pool(who: int, tier: int, bot := false) -> Array[int]:
	var out: Array[int] = []
	for i in ALL.size():
		if ALL[i].tier == tier and ALL[i].get("who", ANYONE) in [ANYONE, who] and (not bot or ALL[i].get("bots", true)):
			out.append(i)
	return out


## Which augment each of the three keys sets off, or -1.
static func on_keys(owned: Array[int]) -> Array[int]:
	var out: Array[int] = [-1, -1, -1]
	for i in owned:
		if ALL[i].has("key"):
			for k: int in [ALL[i].key, 0, 1, 2]:
				if out[k] < 0:
					out[k] = i
					break
	return out

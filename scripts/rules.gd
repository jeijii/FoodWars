class_name Rules
## Every tuning number lives here so playtest changes are one-line edits.

const PORT := 24565
const MAX_PLAYERS := 4
const WIN_MONEY := 1000

const SUPPLY_PER_RESTOCK := 10
const GRILL_SLOTS := 3
const COOK_PERFECT_FROM := 6.0
const COOK_PERFECT_TO := 9.0
const COOK_BURNT_AT := 14.0
const PRICE_PERFECT := 15
const PRICE_BAD := 8  # undercooked or overcooked

const CUSTOMER_POOL := 12
const CUSTOMER_EVERY := 3.0
const CUSTOMER_SPEED := 3.0
const CUSTOMER_PATIENCE := 25.0
const QUEUE_MAX := 3
const HOTSPOT_MOVES_EVERY := 45.0

const REACH := 3.0
const ARENA := 23.0  # half-width of the walkable square

const COLORS: Array[Color] = [
	Color(0.85, 0.2, 0.2), Color(0.2, 0.4, 0.9),
	Color(0.2, 0.7, 0.3), Color(0.9, 0.7, 0.1),
]


static func quality(cook_time: float) -> String:
	if cook_time >= COOK_BURNT_AT:
		return "burnt"
	if cook_time > COOK_PERFECT_TO:
		return "over"
	if cook_time >= COOK_PERFECT_FROM:
		return "perfect"
	return "under"

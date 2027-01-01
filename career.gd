extends RefCounted

## Small native career record. Defaults are memory-only until a bout finishes
## or training or a shorts selection succeeds. Opening the game never creates a save.
const SHORTS = [
	["Navy","254481"],["Crimson","c82b42"],["Gold","efad26"],["Jade","18ab7d"],
	["White","ecece8"],["Graphite","494d55"],["Violet","7746c7"],["Orange","f26725"],
	["Sky","52bbed"],["Rose","e55291"],["Olive","879448"],["Teal","167f89"],
	["Maroon","802238"],["Cobalt","335bea"],["Sand","d2b786"],["Lilac","b88ee9"],
	["Lime","a9d142"],["Copper","af602c"],["Mint","65dbb2"],["Steel","879fbf"]
]
const SAVE_PATH := "user://career.cfg"
const TRAINING_COST := 50
const MAX_CONDITIONING := 10
const PROMOTIONS := [
	{"name": "Harbor Fight League", "mark": "HFL", "opponent": "Leo Varga", "wins": 0, "win_purse": 180, "loss_purse": 80, "draw_purse": 100},
	{"name": "Northstar Combat", "mark": "NC", "opponent": "Marek Volkov", "wins": 2, "win_purse": 280, "loss_purse": 120, "draw_purse": 150},
	{"name": "Apex Championship", "mark": "APEX", "opponent": "Tomas Rook", "wins": 5, "win_purse": 450, "loss_purse": 180, "draw_purse": 225},
]
const EXHIBITION = PROMOTIONS[0]

var wins := 0
var losses := 0
var draws := 0
var cash := 250
var total_purse := 0
var conditioning := 2
var win_streak := 0
var shorts_index := 0

func select_shorts(delta: int):
	shorts_index=posmod(shorts_index+delta,SHORTS.size())
	_save()

func _init() -> void:
	_load()

func _promotion_index() -> int:
	var result := 0
	for i in PROMOTIONS.size():
		if wins >= PROMOTIONS[i].wins:
			result = i
	return result

func opponent_name() -> String:
	return str(PROMOTIONS[_promotion_index()].opponent)

func promotion() -> Dictionary:
	return PROMOTIONS[_promotion_index()]

func league() -> String:
	return str(promotion().name)

func record_text() -> String:
	return "%d-%d-%d | $%d purse" % [wins, losses, draws, total_purse]

func difficulty() -> float:
	var league_level := _promotion_index()
	var base: float = [0.82, 1.00, 1.18][league_level]
	base += minf(0.06, float(wins) * 0.008)
	return clampf(base, 0.8, 1.3)

func finish(outcome: int) -> void:
	var promo: Dictionary = PROMOTIONS[_promotion_index()]
	var purse: int
	if outcome > 0:
		wins += 1
		win_streak += 1
		purse = int(promo.win_purse)
	elif outcome < 0:
		losses += 1
		win_streak = 0
		purse = int(promo.loss_purse)
	else:
		draws += 1
		win_streak = 0
		purse = int(promo.draw_purse)
	cash += purse
	total_purse += purse
	_save()

func train() -> bool:
	if cash < TRAINING_COST or conditioning >= MAX_CONDITIONING:
		return false
	cash -= TRAINING_COST
	conditioning += 1
	_save()
	return true

func stamina_bonus() -> float:
	return clampf(float(conditioning - 2) / float(MAX_CONDITIONING - 2) * 0.2, 0.0, 0.2)

func _load() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	wins = maxi(0, int(config.get_value("career", "wins", 0)))
	losses = maxi(0, int(config.get_value("career", "losses", 0)))
	draws = maxi(0, int(config.get_value("career", "draws", 0)))
	cash = maxi(0, int(config.get_value("career", "cash", 250)))
	total_purse = maxi(0, int(config.get_value("career", "total_purse", 0)))
	conditioning = clampi(int(config.get_value("career", "conditioning", 2)), 2, MAX_CONDITIONING)
	win_streak = maxi(0, int(config.get_value("career", "win_streak", 0)))
	shorts_index = clampi(int(config.get_value("career","shorts_index",0)),0,SHORTS.size()-1)

func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("career", "wins", wins)
	config.set_value("career", "losses", losses)
	config.set_value("career", "draws", draws)
	config.set_value("career", "cash", cash)
	config.set_value("career", "total_purse", total_purse)
	config.set_value("career", "conditioning", conditioning)
	config.set_value("career", "win_streak", win_streak)
	config.set_value("career","shorts_index",shorts_index)
	var err := config.save(SAVE_PATH)
	if err != OK:
		push_warning("Could not save career data: %s" % error_string(err))

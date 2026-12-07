extends RefCounted

# People: generation, ageing and ability. Pure functions; Game owns the state.
const Data = preload("res://scripts/game_data.gd")

# Experience gains one year per paid hour; age gains one year per paid half-hour.
const YEAR_SECONDS = 3600.0
const AGE_YEAR_SECONDS = 1800.0
const FIND_GROWTH = 0.010
const RARE_GROWTH = 0.005
const SPEED_GROWTH = 0.008
const MAX_SPEED_GAIN = 0.35
const TIER_WEIGHTS = [30, 30, 20, 12, 8]
const PROMOTION_THRESHOLD = 0.8
const PROMOTION_RAISE = 1.1

static func make_person(id: int, name: String, tier: int, quality: float, growth: float, age: float, retire_age: float) -> Dictionary:
	var info: Dictionary = Data.STAFF[tier]
	var found = []
	found.resize(Data.FINDS.size())
	found.fill(0)
	return {
		"id": id, "name": name, "title": info.title, "tier": tier,
		"age": age, "retire_age": retire_age, "experience": 0.0,
		"start_find": minf(0.9, info.find * quality), "start_rare": minf(0.8, info.rare * quality),
		"start_seconds": info.seconds / quality, "growth": growth,
		"salary": snappedf(info.salary * quality * quality, 0.01),
		"site": -1, "training": false, "progress": 0.0, "clock": 0.0, "lunch_left": 0.0, "review_clock": 0.0, "review_value": 0.0, "boost_left": 0.0, "bonuses": 0, "found": found, "found_value": 0.0, "searches": 0,
	}

# Standard agency staff: predictable, with modest growth.
static func agency_person(rng: RandomNumberGenerator, id: int, tier: int) -> Dictionary:
	return make_person(id, random_name(rng), tier, 1.0, 0.3, 25.0, 65.0)

# HR candidates vary in starting quality and, independently, in how much they improve.
static func random_candidate(rng: RandomNumberGenerator, id: int) -> Dictionary:
	var total = 0
	for weight in TIER_WEIGHTS:
		total += weight
	var roll = rng.randi_range(1, total)
	var tier = 0
	for i in TIER_WEIGHTS.size():
		roll -= TIER_WEIGHTS[i]
		if roll <= 0:
			tier = i
			break
	var quality = rng.randf_range(0.85, 1.2)
	var person = make_person(id, random_name(rng), tier, quality, random_growth(rng), random_start_age(rng), random_retire_age(rng))
	person["hire"] = maxf(40.0, round(Data.STAFF[tier].hire * quality * 1.2))
	return person

static func random_start_age(rng: RandomNumberGenerator) -> float:
	return float(rng.randi_range(20, 48))

static func random_retire_age(rng: RandomNumberGenerator) -> float:
	return float(rng.randi_range(60, 70))

static func random_name(rng: RandomNumberGenerator) -> String:
	return Data.NAMES[rng.randi_range(0, Data.NAMES.size() - 1)]

static func random_growth(rng: RandomNumberGenerator) -> float:
	var roll = rng.randf()
	if roll < 0.25:
		return rng.randf_range(0.0, 0.15)
	if roll < 0.75:
		return rng.randf_range(0.25, 0.6)
	if roll < 0.92:
		return rng.randf_range(0.7, 1.1)
	return rng.randf_range(1.2, 1.8)

static func find_base(p: Dictionary) -> float:
	return _find_at_experience(p, p.experience)

static func rare_base(p: Dictionary) -> float:
	return _rare_at_experience(p, p.experience)

static func seconds_base(p: Dictionary) -> float:
	return _seconds_at_experience(p, p.experience)

static func _find_at_experience(p: Dictionary, experience: float) -> float:
	return minf(0.95, p.start_find + FIND_GROWTH * p.growth * experience)

static func _rare_at_experience(p: Dictionary, experience: float) -> float:
	return minf(0.9, p.start_rare + RARE_GROWTH * p.growth * experience)

static func _seconds_at_experience(p: Dictionary, experience: float) -> float:
	return p.start_seconds * (1.0 - minf(MAX_SPEED_GAIN, SPEED_GROWTH * p.growth * experience))

# Pay rises with skill. It is based on whole years of experience, so it changes as an annual raise.
static func pay_factor(p: Dictionary) -> float:
	var years = floorf(p.experience)
	var find_gain = _find_at_experience(p, years) / p.start_find - 1.0
	var speed_gain = minf(MAX_SPEED_GAIN, SPEED_GROWTH * p.growth * years)
	return 1.0 + 0.5 * find_gain + 0.5 * speed_gain

# Used by the scheduler to rank people.
static func score(p: Dictionary) -> float:
	return _score_at_experience(p, p.experience)

static func _score_at_experience(p: Dictionary, experience: float) -> float:
	var find = _find_at_experience(p, experience)
	var rare = _rare_at_experience(p, experience)
	var seconds = _seconds_at_experience(p, experience)
	return find * (1.0 + 3.0 * rare) / seconds

static func agency_score(tier: int) -> float:
	var info: Dictionary = Data.STAFF[tier]
	return info.find * (1.0 + 3.0 * info.rare) / info.seconds

static func promotion_score(p: Dictionary) -> float:
	return score(p)

static func promotion_tier(p: Dictionary) -> int:
	var tier = int(p.tier)
	if p.experience < 1.0:
		return tier
	var skill = promotion_score(p)
	for next in range(tier + 1, Data.STAFF.size()):
		if skill < PROMOTION_THRESHOLD * agency_score(next):
			break
		tier = next
	return tier

static func next_promotion_experience(p: Dictionary) -> float:
	var next = promotion_tier(p) + 1
	if next >= Data.STAFF.size():
		return INF
	var target = PROMOTION_THRESHOLD * agency_score(next)
	var low = maxf(1.0, p.experience)
	if _score_at_experience(p, low) >= target:
		return low
	var high = 1000.0
	if _score_at_experience(p, high) < target:
		return INF
	for _i in 60:
		var middle = (low + high) / 2.0
		if _score_at_experience(p, middle) >= target:
			high = middle
		else:
			low = middle
	return high

static func current_title(p: Dictionary) -> String:
	var tier = promotion_tier(p)
	return p.title if tier == int(p.tier) else Data.STAFF[tier].title

static func potential_label(p: Dictionary) -> String:
	if p.growth < 0.2:
		return "Plateaued"
	if p.growth < 0.65:
		return "Steady"
	if p.growth < 1.15:
		return "Promising"
	return "Exceptional"

static func years_left(p: Dictionary) -> float:
	return maxf(0.0, p.retire_age - p.age)

static func certificate(p: Dictionary) -> Dictionary:
	return {"name": p.name, "title": current_title(p), "age": p.age, "years": p.experience, "searches": p.searches, "found": p.found.duplicate(), "value": p.found_value}

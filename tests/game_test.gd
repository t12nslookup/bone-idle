extends SceneTree

const Game = preload("res://scripts/game.gd")
const Data = preload("res://scripts/game_data.gd")
const Crew = preload("res://scripts/crew.gd")
const Digger = preload("res://scripts/minigames/digger.gd")

var failures = 0

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + description)

func _initialize() -> void:
	test_offline()
	test_offline_simulation()
	test_incremental_offline()
	test_office_only_offline()
	test_payroll_and_investigation()
	test_site_and_assignment()
	test_discoveries_and_inventory()
	test_location_finds()
	test_prestige_and_market()
	test_bulk_upgrades()
	test_rejuvenation_shares()
	test_people_and_hr()
	test_office_roles()
	test_lunch_and_pay()
	test_skill_pay_and_bonuses()
	test_save_validation()
	test_new_progression()
	test_training_and_retirement()
	test_recruitment_and_refresh()
	test_mythical_and_property()
	test_market_accounting()
	test_delayed_automation()
	test_planets_and_scaling()
	test_worker_scaling()
	test_promotions()
	test_training_career_balance()
	test_digger()
	if failures == 0:
		print("All Bone Idle tests passed.")
	quit(1 if failures else 0)

func test_offline() -> void:
	var game = Game.new()
	check(is_equal_approx(game.offline_seconds(0), 0.0), "zero offline time")
	check(game.offline_seconds(999999) == 999999, "offline elapsed time is not capped")
	check(is_equal_approx(game.offline_seconds(-10), 0), "negative offline time")

func test_incremental_offline() -> void:
	var whole = Game.new()
	var sliced = Game.new()
	sliced.state = whole.state.duplicate(true)
	whole.state.cash = 100000.0
	sliced.state.cash = 100000.0
	whole.rng.seed = 123456
	sliced.rng.seed = 123456
	var report = whole.advance_offline(3000.5)
	sliced.begin_offline(3000.5)
	while sliced.offline_remaining > 0.0:
		sliced.step_offline(137.0)
	var sliced_report = sliced.finish_offline()
	var whole_person: Dictionary = whole.state.people[0].duplicate(true)
	var sliced_person: Dictionary = sliced.state.people[0].duplicate(true)
	for key in ["age", "experience"]:
		check(is_equal_approx(whole_person[key], sliced_person[key]), "incremental offline preserves " + key)
		whole_person.erase(key)
		sliced_person.erase(key)
	check(whole.state.sites == sliced.state.sites and whole.state.inventory == sliced.state.inventory and whole_person == sliced_person, "incremental offline simulation preserves discoveries and people")
	check(is_equal_approx(report.payroll, sliced_report.payroll), "incremental offline preserves reported payroll")
	report.erase("payroll")
	sliced_report.erase("payroll")
	check(is_equal_approx(whole.state.cash, sliced.state.cash) and report == sliced_report and whole.state.tick_fraction == sliced.state.tick_fraction, "incremental offline simulation preserves cash, report and fractional time")
	var idle = Game.new()
	idle.state.people[0].site = -1
	idle.state.cash = 100000.0
	idle.state.people[0].review_clock = 590.0
	idle.advance_offline(25.0)
	check(idle.state.people[0].review_clock == 15.0, "idle fast-forward preserves the remainder after a review")

func test_office_only_offline() -> void:
	var online = Game.new()
	online.state.people.clear()
	online.state.cash = 100000.0
	for entry in [[0, 1], [1, 2], [7, 4]]:
		online.state.store[entry[0]] = true
		online.state.roles[entry[1]].employed = true
	var offline = Game.new()
	offline.state = online.state.duplicate(true)
	online.rng.seed = 789
	offline.rng.seed = 789
	online.advance(10000)
	offline.advance_offline(10000)
	check(is_equal_approx(online.state.cash, offline.state.cash) and online.state.candidates == offline.state.candidates, "office-only fast-forward preserves payroll and HR actions")
	for i in [1, 2, 4]:
		check(is_equal_approx(online.state.roles[i].age, offline.state.roles[i].age) and is_equal_approx(online.state.roles[i].timer, offline.state.roles[i].timer) and online.state.roles[i].eating == offline.state.roles[i].eating, "office-only fast-forward preserves role timing")
	check(online.state.rotation_round == offline.state.rotation_round, "office-only fast-forward preserves scheduler actions")

func test_planets_and_scaling() -> void:
	var game = Game.new()
	game.state.cash = 1000000000
	game.state.earned = 1000000000
	check(not game.buy_site(3), "moon site requires its own shuttle")
	check(game.buy_vehicle(0) and game.buy_site(3), "moon shuttle unlocks the moon site")
	check(not game.buy_site(4), "moon shuttle cannot serve Mars")
	game.state.store[12] = true
	check(not game._property_plan_valid({"kind": "new", "site": 4, "remaining": 60.0}), "property automation cannot bypass shuttle requirements")
	check(not game.buy_vehicle(4), "bear shuttle requires its reputation drive")
	game.state.points = 1000
	check(game.buy_store(13) and game.buy_vehicle(4) and game.buy_site(7), "bear drive and shuttle unlock bear site")
	check(not game.buy_vehicle(5), "dinosaur shuttle requires its crystal")
	check(game.buy_store(14) and game.buy_vehicle(5) and game.buy_site(8), "crystal and shuttle unlock dinosaur site")
	check(game.buy_site(1), "buy a site for its initial price")
	check(game.sell_site(1) and is_equal_approx(game.site_buy_price(1), 550.0 * 1.05), "site price rises five percent after a purchase")
	game.state.earned = 1000
	check(game.prestige() and game.state.site_purchases[1] == 1 and not game.state.vehicles[0], "site history and unlocks persist but shuttles reset")
	check(is_equal_approx(game.site_buy_price(1), 550.0 * sqrt(2.0) * 1.05) and game.has_store("bear_drive"), "inflation and drive persist across companies")

	var dinosaur = Game.new()
	dinosaur.rng.seed = 123456
	dinosaur.state.upgrades[1] = 100
	for _i in 10000:
		if dinosaur.state.sites[8].searched >= Data.SITES[8].searches:
			dinosaur.state.sites[8].searched = 0
		dinosaur._search(dinosaur.state.people[0], 8)
	check(dinosaur.state.sites[8].human_finds > 0 and dinosaur.state.sites[8].investigation > 0, "sapient dinosaur remains prompt police")
	check(dinosaur.state.sites[8].investigation_species in Data.DINOSAURS, "investigations identify a real dinosaur species")
	var human_value: float = dinosaur.state.inventory[29]
	var total = dinosaur.sell_inventory()
	check(human_value > 0 and total >= human_value and dinosaur.state.earned == total, "rare human remains on Dinosaur Planet are sellable")

	var fast = Game.new()
	fast.state.cash = 100000
	fast.state.sites[7].owned = true
	fast.hire_agency(1)
	fast.hire_agency(2)
	for person in fast.state.people:
		person.site = 7
	fast.state.upgrades[3] = 1000
	fast.advance(2)
	check(fast.state.sites[7].searched > 6, "fast workers can perform multiple searches per second")
	fast.state.shares[4] = 1000000
	var million_lunch = fast.searcher_lunch()
	fast.state.shares[4] = 16000000
	check(fast.searcher_lunch() > 5.0 and fast.searcher_lunch() < million_lunch and fast.lunch_length(0) > 5.0, "millions of lunch shares continue shortening breaks above five seconds")
	var interrupted = Game.new()
	interrupted.rng.seed = 12345
	interrupted.state.cash = 100000
	interrupted.state.shares[2] = 1000000
	for _i in 200:
		interrupted.advance(1)
		if interrupted.state.sites[0].investigation > 0:
			break
	check(interrupted.state.sites[0].investigation > 0 and interrupted.state.sites[0].searched < Data.SITES[0].searches and interrupted.state.people[0].progress == 0, "a police investigation interrupts high-speed searches immediately")

func test_worker_scaling() -> void:
	var game = Game.new()
	var rookie = Crew.make_person(1, "Rookie", 0, 1.0, 0.3, 25.0, 65.0)
	var expert = Crew.make_person(2, "Expert", 4, 1.0, 0.3, 25.0, 65.0)
	check(is_equal_approx(game.worker_find_chance(rookie), Crew.find_base(rookie)) and is_equal_approx(game.worker_rare_chance(rookie), Crew.rare_base(rookie)), "unupgraded find chances match base skills")
	check(is_equal_approx(game.worker_duration(rookie), Crew.seconds_base(rookie)), "unupgraded speed matches base skill")
	game.state.upgrades[0] = 1
	game.state.upgrades[1] = 1
	var early_find_gain = game.worker_find_chance(rookie) - Crew.find_base(rookie)
	var early_rare_gain = game.worker_rare_chance(rookie) - Crew.rare_base(rookie)
	game.state.upgrades[0] = 100
	game.state.upgrades[1] = 100
	var find_before = game.worker_find_chance(rookie)
	var rare_before = game.worker_rare_chance(rookie)
	game.state.upgrades[0] = 101
	game.state.upgrades[1] = 101
	check(game.worker_find_chance(rookie) > find_before and game.worker_find_chance(rookie) - find_before < early_find_gain, "find upgrades improve with diminishing returns")
	check(game.worker_rare_chance(rookie) > rare_before and game.worker_rare_chance(rookie) - rare_before < early_rare_gain, "rare-find upgrades improve with diminishing returns")
	game.state.upgrades[0] = 1000000
	game.state.upgrades[1] = 1000000
	var rookie_find_limit = Crew.find_base(rookie) + 0.75 * (0.95 - Crew.find_base(rookie))
	var rookie_rare_limit = Crew.rare_base(rookie) + 0.75 * (0.9 - Crew.rare_base(rookie))
	check(game.worker_find_chance(rookie) < rookie_find_limit and game.worker_find_chance(expert) > game.worker_find_chance(rookie) + 0.05, "extreme find upgrades preserve meaningful skill differences")
	check(game.worker_rare_chance(rookie) < rookie_rare_limit and game.worker_rare_chance(expert) > game.worker_rare_chance(rookie) + 0.04, "extreme rare upgrades preserve meaningful skill differences")
	rookie.start_find = 0.95
	rookie.start_rare = 0.9
	check(is_equal_approx(game.worker_find_chance(rookie), 0.95) and is_equal_approx(game.worker_rare_chance(rookie), 0.9), "already capped base chances stay finite")

	game.state.upgrades[3] = 1
	var first_speed = game.worker_duration(expert)
	game.state.upgrades[3] = 2
	var early_speed_gain = first_speed - game.worker_duration(expert)
	game.state.upgrades[3] = 100
	var later_speed = game.worker_duration(expert)
	game.state.upgrades[3] = 101
	check(later_speed - game.worker_duration(expert) < early_speed_gain, "speed upgrades have diminishing returns")
	game.state.shares[2] = 1000000
	var million_speed = game.worker_duration(expert)
	game.state.shares[2] = 16000000
	check(game.worker_duration(expert) < million_speed and game.worker_duration(expert) > 0.5, "millions of speed shares still improve search duration")
	expert.boost_left = 10
	check(first_speed < Crew.seconds_base(expert) and later_speed < first_speed and game.worker_duration(expert) < later_speed and game.worker_duration(expert) > 0.5, "speed boosts approach but never cross half a second")
	game.state.shares[0] = 1000000
	var million_value = game.portfolio_multiplier()
	game.state.shares[0] = 16000000
	check(is_equal_approx(million_value, 50001.0) and is_equal_approx(game.portfolio_multiplier(), 800001.0), "value shares remain linear at millions of shares")
	game.state.shares[1] = 1000000
	check(is_equal_approx(game.portfolio_multiplier(), 950001.0), "15-percent value shares remain linear")
	game.state.upgrades[4] = 100
	var lunch_before = game.searcher_lunch()
	game.state.upgrades[4] = 101
	check(game.searcher_lunch() < lunch_before and game.searcher_lunch() > 5.0, "late canteen upgrades still shorten lunch")

	var online = Game.new()
	var offline = Game.new()
	for instance in [online, offline]:
		instance.state.cash = 100000
		instance.state.sites[7].owned = true
		instance.hire_agency(1)
		instance.hire_agency(2)
		instance.state.shares[2] = 1000000
		instance.rng.seed = 789
		for person in instance.state.people:
			person.site = 7
			person.progress = 100.0
	online.advance(1)
	offline.advance_offline(1)
	for person in online.state.people:
		check(person.searches <= 2, "each worker performs at most two searches in a second, even with saved progress")
	check(online.state.sites == offline.state.sites and online.state.inventory == offline.state.inventory, "high-speed online and offline searches match")

func test_promotions() -> void:
	var game = Game.new()
	var person: Dictionary = game.state.people[0]
	person.experience = 10.30
	check(Crew.current_title(person) == "Rookie", "crew stay at their starting rank below the skill threshold")
	person.experience = 10.31
	check(Crew.current_title(person) == "Sifter" and person.tier == 0, "reaching the skill threshold promotes an experienced rookie without changing starting tier")
	check(is_equal_approx(game.worker_salary(person), person.salary * Crew.pay_factor(person) * 1.1), "promotion adds a ten-percent raise to skill-based pay")
	game.state.upgrades[0] = 100
	game.state.upgrades[1] = 100
	game.state.upgrades[3] = 100
	game.state.shares[2] = 1000000
	check(Crew.current_title(person) == "Sifter", "company upgrades and shares do not affect rank")

	var exceptional = Crew.make_person(2, "Exceptional", 0, 1.0, 1.8, 25.0, 65.0)
	exceptional.experience = 18.0
	check(Crew.current_title(exceptional) == "Astro-excavator" and Crew.promotion_tier(exceptional) == 4, "exceptional growth can earn every rank")
	check(Crew.certificate(exceptional).title == "Astro-excavator", "retirement certificates show the earned rank")
	game.state.upgrades = [0, 0, 0, 0, 0]
	check(is_equal_approx(game.worker_salary(exceptional), exceptional.salary * Crew.pay_factor(exceptional) * pow(1.1, 4)), "successive promotion raises compound")

	var gifted = Crew.make_person(3, "Gifted", 0, 1.2, 0.0, 25.0, 65.0)
	gifted.experience = 0.999
	check(Crew.current_title(gifted) == "Rookie", "high starting skill still requires one experience year")
	gifted.experience = 1.0
	check(Crew.promotion_tier(gifted) > 0, "qualifying personal skill earns promotion at one experience year")
	var hired_expert = Crew.make_person(4, "Hired expert", 4, 0.85, 0.0, 25.0, 65.0)
	hired_expert.experience = 20.0
	check(Crew.promotion_tier(hired_expert) == 4, "workers never lose their starting rank")

	var online = Game.new()
	var offline = Game.new()
	for instance in [online, offline]:
		instance.state.cash = 100000.0
		instance.state.people[0].site = -1
		instance.state.people[0].experience = 10.3045
	online.advance(20)
	offline.advance_offline(20)
	check(Crew.current_title(online.state.people[0]) == "Sifter" and Crew.current_title(offline.state.people[0]) == "Sifter", "promotion occurs both online and offline")
	check(absf(online.state.cash - offline.state.cash) < 0.00001 and absf(online.worker_salary(online.state.people[0]) - offline.worker_salary(offline.state.people[0])) < 0.00001, "offline fast-forward charges the promotion raise at the same time as online")
	var unpaid = Game.new()
	unpaid.state.cash = 0.0
	unpaid.state.people[0].experience = 10.3045
	check(unpaid._ticks_until_retirement() > 100, "unpaid workers do not repeatedly force short offline chunks at a promotion threshold")

	var training = Game.new()
	training.state.cash = 100000
	training.state.points = 100
	training.buy_store(8)
	var trainee = Crew.make_person(0, "Trainee", 0, 1.2, 0.3, 25.0, 65.0)
	training._add_person(trainee)
	trainee.experience = 0.999
	training.assign_training(int(trainee.id))
	training.advance(2)
	check(Crew.current_title(trainee) == "Sifter", "training experience can earn a promotion")

func test_training_career_balance() -> void:
	var rookie = Crew.make_person(1, "Rookie", 0, 1.0, 0.7, 25.0, 65.0)
	var thresholds = []
	for _rank in range(1, Data.STAFF.size()):
		var next = Crew.next_promotion_experience(rookie)
		thresholds.append(next)
		rookie.experience = next + 0.00001
	check(thresholds[0] < thresholds[3] - thresholds[2], "rookie to sifter requires less experience than the final promotion")

	var untrained = Game.new()
	untrained.state.cash = 1000000.0
	untrained.state.people.clear()
	var exceptional = Crew.make_person(0, "Exceptional", 0, 1.0, 1.2, 25.0, 65.0)
	untrained._add_person(exceptional)
	untrained.advance_offline(40.0 * Crew.AGE_YEAR_SECONDS)
	check(Crew.promotion_tier(exceptional) >= 3, "a lower-end exceptional rookie reaches at least palaeontologist without a trainer")

	var trained = Game.new()
	trained.state.cash = 1000000.0
	trained.state.points = 100
	trained.buy_store(8)
	var trainer: Dictionary = trained.state.roles[trained.role_index("trainer")]
	trainer.age = 20.0
	trainer.start_age = 20.0
	trainer.retire_age = 1000.0
	trained.state.people.clear()
	var promising = Crew.make_person(0, "Promising", 0, 1.0, 0.7, 25.0, 65.0)
	trained._add_person(promising)
	trained.assign_training(int(promising.id))
	promising.clock = 120.0
	trained.advance_offline(32.0 * Crew.AGE_YEAR_SECONDS)
	check(Crew.promotion_tier(promising) == 3, "lower-end promising rookie has not reached the top early in a career with training")
	trained.advance_offline(8.0 * Crew.AGE_YEAR_SECONDS)
	check(Crew.promotion_tier(promising) == 4 and trained.state.people.is_empty(), "lower-end promising rookie reaches the top before retirement despite offset lunch breaks")

func test_offline_simulation() -> void:
	var game = Game.new()
	game.rng.seed = 12345
	game.state.cash = 10000.0
	var report = game.advance_offline(10000000)
	check(game.state.sites[0].searched == Data.SITES[0].searches, "offline searches stop at site limit")
	check(report.searches == Data.SITES[0].searches, "offline report counts searches")
	check(game.state.earned == 0.0, "offline discoveries are not sold")
	var total = 0.0
	var count = 0
	for i in Data.FINDS.size():
		total += game.state.inventory[i]
		count += report.finds[i]
	check(total > 0 and count > 0, "offline finds are stored and reported")
	check(game.state.people.is_empty() and report.retired == 1 and report.payroll > 0, "offline salary and retirement are reported")
	check(report.bonus == game.completion_bonus(0), "offline completion bonus is reported")

	var fast = Game.new()
	var normal = Game.new()
	for instance in [fast, normal]:
		instance.state.cash = 100000.0
		instance.state.people[0].site = -1
		for tier in [1, 2, 3]:
			instance.hire_agency(tier)
		instance.state.cash = 3.17
	var idle_report = fast.advance_offline(100)
	normal.advance(100)
	check(is_equal_approx(fast.state.cash, normal.state.cash), "fast-forward payroll preserves worker payment order")
	check(is_equal_approx(idle_report.payroll, 3.17 - normal.state.cash), "fast-forward payroll is reported")

	var offline = Game.new()
	var online = Game.new()
	for instance in [offline, online]:
		instance.state.cash = 100000.0
		instance.hire_agency(1)
		instance.state.people[1].site = 0
		instance.rng.seed = 98765
		instance.state.cash = 1000.0
		instance.state.sites[0].investigation = 5.0
	offline.advance_offline(3000)
	online.advance(3000)
	check(is_equal_approx(offline.state.cash, online.state.cash), "offline payroll and bonuses match online simulation")
	check(offline.state.sites == online.state.sites and offline.state.inventory == online.state.inventory, "offline searches and investigations match online simulation")
	check(is_equal_approx(offline.state.people[0].age, online.state.people[0].age), "offline ageing matches online simulation")

	var full = Game.new()
	full.state.sites[0].searched = Data.SITES[0].searches - 1
	full.state.cash = 100000.0
	full.hire_agency(1)
	full.state.people[0].progress = Data.STAFF[0].seconds - 1
	full.state.people[1].site = 0
	full.state.people[1].progress = Data.STAFF[1].seconds - 1
	full.advance_offline(1)
	check(full.state.sites[0].searched == Data.SITES[0].searches, "multiple workers cannot overrun the final search")

func test_payroll_and_investigation() -> void:
	var game = Game.new()
	game.state.sites[0].investigation = 10.0
	check(not game.sell_site(0), "site cannot be sold during a police investigation")
	game.advance(5.0)
	check(is_equal_approx(game.state.sites[0].investigation, 5.0), "investigation counts down")
	check(game.state.sites[0].searched == 0, "investigating site does not search")
	check(is_equal_approx(game.state.cash, 119.5), "salary accrues during investigation")
	game.state.cash = 0.0
	game.advance(8.0)
	check(game.state.sites[0].searched == 0 and game.state.cash == 0.0, "unpaid worker is furloughed")
	check(game.state.sites[0].police_report in ["modern", "historic"], "investigation determines age of human remains")
	game.state.cash = 10.0
	game.advance(8.0)
	check(game.state.sites[0].searched == 1, "worker resumes after payroll is funded")

func test_site_and_assignment() -> void:
	var game = Game.new()
	check(not game.buy_site(1), "locked site cannot be purchased")
	game.state.earned = Data.SITES[1].unlock
	game.state.cash = 2000.0
	check(game.buy_site(1), "unlocked site can be purchased")
	check(is_equal_approx(game.site_sale_value(1), Data.SITES[1].price * 0.25), "fresh site has full resale value")
	game.state.sites[1].searched = Data.SITES[1].searches / 2
	check(is_equal_approx(game.site_sale_value(1), Data.SITES[1].price * 0.125), "site resale value scales with remaining searches")
	check(game.hire_agency(1), "agency worker can be hired")
	var sam = int(game.state.people[1].id)
	check(game.assign(sam, 1), "hired worker can be assigned")
	check(game.sell_site(1), "owned site can be sold")
	check(game.state.people[1].site == -1, "selling a site unassigns its workers")
	check(not game.assign(sam, 1), "cannot assign to unowned site")
	check(game.buy_site(1) and game.state.sites[1].searched == 0, "repurchased site is fresh")
	game.state.sites[0].searched = Data.SITES[0].searches
	game.advance(20)
	check(game.state.sites[0].searched == Data.SITES[0].searches, "exhausted site cannot be searched")
	game.state.sites[1].searched = Data.SITES[1].searches - 1
	var cash = game.state.cash
	game._search(game.state.people[0], 1)
	check(game.state.completed_sites[1] and game.state.cash >= cash + game.completion_bonus(1), "first exhaustion awards bonus")
	check(game.site_sale_value(1) == 0.0, "exhausted site has no resale value")
	game.state.sites[1].searched = Data.SITES[1].searches - 1
	cash = game.state.cash
	game._search(game.state.people[0], 1)
	check(game.state.cash == cash, "completion bonus cannot be earned twice")

	game.state.sites[3].owned = true
	var alex = game.state.people[0]
	game.assign(int(alex.id), 3)
	check(is_equal_approx(game.worker_salary(alex), alex.salary * 2), "moon assignment adds danger pay")
	game.state.cash = 10.0
	game.advance(1)
	check(is_equal_approx(game.state.cash, 10.0 - game.worker_salary(alex) - game.worker_salary(game.state.people[1])), "danger pay is charged alongside other payroll")

func test_discoveries_and_inventory() -> void:
	var game = Game.new()
	game.rng.seed = 12345
	for _i in 300:
		game._search(game.state.people[0], 0)
		if game.state.sites[0].investigation > 0:
			break
	check(game.state.sites[0].investigation == Game.INVESTIGATION_SECONDS, "human find triggers investigation")
	var total = 0.0
	for value in game.state.inventory:
		total += value
	check(total > 0.0, "discoveries accumulate in manual inventory")
	check(not game.state.pending_discoveries.is_empty(), "new finds queue a confirmation")
	var first = int(game.state.pending_discoveries.pop_front())
	for _i in 100:
		game._search(game.state.people[0], 0)
	check(game.state.sites[0].finds[first] > 1 and first not in game.state.pending_discoveries, "repeat discoveries do not queue another confirmation")
	total = 0.0
	for value in game.state.inventory:
		total += value
	var cash = game.state.cash
	check(is_equal_approx(game.sell_inventory(), total), "selling inventory returns stored value")
	check(is_equal_approx(game.state.cash, cash + total) and is_equal_approx(game.state.earned, total), "selling inventory credits company sales")
	check(game.sell_inventory() == 0.0, "inventory cannot be sold twice")

func test_location_finds() -> void:
	for site_id in Data.SITES.size():
		var game = Game.new()
		game.rng.seed = 12345 + site_id
		for _i in 5000:
			if game.state.sites[site_id].searched == Data.SITES[site_id].searches:
				game.state.sites[site_id].searched = 0
			game._search(game.state.people[0], site_id)
		var site: Dictionary = game.state.sites[site_id]
		var pool: String = Data.SITES[site_id].pool
		var common = 0
		var rare = 0
		var inventory_total = 0.0
		for i in Data.FINDS.size():
			var count: int = site.finds[i]
			inventory_total += game.state.inventory[i]
			if pool not in Data.FINDS[i].pools:
				check(count == 0, "%s cannot find %s" % [pool, Data.FINDS[i].name])
			if Data.FINDS[i].rare:
				rare += count
			else:
				common += count
		check(common > 0 and rare > 0, "%s has common and rare discoveries" % pool)
		check(inventory_total > 0 and game.sell_inventory() == inventory_total, "%s discoveries can be stored and sold" % pool)
		check(site.human_finds > 0 if pool in ["earth", "dinosaur"] else site.human_finds == 0, "%s applies the correct investigation rule" % pool)
		check(site.investigation > 0 if pool in ["earth", "dinosaur"] else site.investigation == 0, "%s applies the correct investigation timer" % pool)

func test_prestige_and_market() -> void:
	var game = Game.new()
	check(not game.prestige(), "prestige requires earnings")
	game.state.earned = 4000.0
	check(game.prestige_reward() == 2 and game.prestige(), "prestige awards expected points")
	check(game.state.points == 2 and game.state.companies == 1 and game.state.cash == 220.0, "prestige resets company and adds starting cash")
	var timestamp = 0.0
	check(game.trade_stock(0, true, timestamp), "buy share with reputation")
	check(game.state.shares[0] == 1 and game.portfolio_multiplier() > 1.0, "share increases sale multiplier")
	game.state.earned = 1000.0
	check(game.prestige() and game.state.shares[0] == 1, "shares survive prestige")
	check(game.trade_stock(0, false, timestamp) and game.state.shares[0] == 0, "sell share")
	check(not game.trade_stock(0, false, timestamp), "cannot sell absent shares")
	game.state.points = 23
	check(game.trade_stock(0, true, timestamp, 5), "buy five shares")
	check(game.trade_stock(0, true, timestamp, 0) and game.state.shares[0] == 11 and game.state.points == 1, "buy max shares")
	check(not game.trade_stock(0, false, timestamp, 12), "bulk sale cannot exceed holdings")
	check(game.trade_stock(0, false, timestamp, 0) and game.state.shares[0] == 0 and game.state.points == 23, "sell max shares")
	game.state.discovered[0] = true
	game.state.pending_discoveries.append(0)
	game.state.completed_sites[0] = true
	game.state.earned = 1000
	game.prestige()
	check(game.state.discovered[0] and game.state.pending_discoveries == [0] and game.state.completed_sites[0], "discoveries and completion persist across companies")

func test_market_accounting() -> void:
	var game = Game.new()
	game.state.points = 100
	var high_time = (asin(0.4) - 4.0 + TAU) * 300.0
	var low_time = (PI - 4.0 + TAU) * 300.0
	check(game.stock_price(2, high_time) == 6 and game.stock_price(2, low_time) == 5, "test prices represent a fall from six to five")
	check(game.trade_stock(2, true, high_time, 2) and game.state.share_costs[2] == 12, "purchases record their reputation cost")
	game._review_market(high_time)
	check(game.state.analyst_previous_prices[2] == 0, "first review has no previous price")
	game._review_market(low_time)
	check(game.state.analyst_previous_prices[2] == 6 and game.state.analyst_prices[2] == 5, "analyst records movement between reviews")
	check(game.trade_stock(2, true, low_time, 2) and game.state.share_costs[2] == 22, "purchases at different prices accumulate their cost")
	check(game.trade_stock(2, false, low_time, 1) and is_equal_approx(game.state.share_costs[2], 16.5), "partial sale preserves average purchase cost")
	var round_trip = JSON.parse_string(JSON.stringify(game.state))
	check(game._valid_save(round_trip) and is_equal_approx(round_trip.share_costs[2], 16.5), "fractional average cost survives save validation")
	game.state.earned = 1000
	check(game.prestige() and is_equal_approx(game.state.share_costs[2], 16.5) and game.state.shares[2] == 3, "purchase costs survive selling a company")
	check(game.trade_stock(2, false, high_time, 0) and game.state.share_costs[2] == 0, "selling all shares clears their cost")
	game.state.shares[2] = 3
	game.state.unknown_shares[2] = 3
	check(game.trade_stock(2, true, high_time, 2), "new shares can be bought alongside older unknown-cost shares")
	check(game.trade_stock(2, false, low_time, 4) and game.state.unknown_shares[2] == 0 and game.state.shares[2] == 1 and game.state.share_costs[2] == 6, "sales use unknown-cost shares first and retain the known average")
	var bad = JSON.parse_string(JSON.stringify(game.state))
	bad.unknown_shares[2] = 2
	check(not game._valid_save(bad), "unknown shares cannot exceed total holdings")
	var offline = Game.new()
	offline.state.points = 20
	offline.buy_store(7)
	offline.state.people[0].site = -1
	offline.state.cash = 1000
	var started = Time.get_unix_time_from_system()
	offline.advance_offline(500)
	var finished = Time.get_unix_time_from_system()
	for i in Data.STOCKS.size():
		check(offline.state.analyst_previous_prices[i] in [offline.stock_price(i, started - 80), offline.stock_price(i, finished - 80)] and offline.state.analyst_prices[i] in [offline.stock_price(i, started - 20), offline.stock_price(i, finished - 20)], "offline analyst reviews use their simulated timestamps")

func test_bulk_upgrades() -> void:
	var game = Game.new()
	game.state.cash = 700
	check(game.buy_all_upgrades() == 0, "bulk upgrades require the licence")
	game.state.points = 10
	check(game.buy_store(3), "bulk upgrades unlock with reputation")
	check(game.buy_all_upgrades() == 3, "buy all purchases upgrades while affordable")
	check(game.state.upgrades == [1, 0, 1, 0, 1] and game.state.cash == 100, "buy all repeatedly selects the cheapest upgrade")
	check(game.buy_all_upgrades() == 0, "buy all does nothing when none are affordable")
	game.state.earned = 1000
	game.prestige()
	check(game.has_store("buy_all"), "bulk upgrade licence survives a company sale")
	var late = Game.new()
	late.state.store[3] = true
	late.state.cash = 8.99e27
	late.state.upgrades = [125975354, 159, 320, 72, 0]
	check(is_inf(late.upgrade_cost(0)) and late.upgrade_cost(1) > 9.22e18, "late upgrade costs do not overflow to the integer limit")
	check(not late.buy_upgrade(0), "unrepresentable upgrade costs cannot be purchased")
	check(late.buy_all_upgrades() > 0 and late.state.upgrades[0] == 125975354 and late.state.upgrades[1] == 159 and late.state.upgrades[3] > 72 and late.state.upgrades[4] > 0, "bulk buying advances affordable upgrades despite previously inflated levels")
	for i in Data.UPGRADES.size():
		check(not is_finite(late.upgrade_cost(i)) or late.upgrade_cost(i) > late.state.cash, "bulk buying stops only when no finite upgrade is affordable")
	late.state.cash = 1e45
	var old_cost = late.upgrade_cost(1)
	check(late.buy_upgrade(1) and late.upgrade_cost(1) > old_cost, "upgrade prices continue growing beyond the 64-bit integer limit")

func test_rejuvenation_shares() -> void:
	var game = Game.new()
	var person: Dictionary = game.state.people[0]
	var role: Dictionary = game.state.roles[0]
	role.retire_age = 65.0
	check(game.retirement_age(person) == 65.0 and game.retirement_age(role) == 65.0, "no rejuvenation shares preserves retirement ages")
	game.state.points = 10000
	check(game.trade_stock(5, true, 0, 50), "buy rejuvenation shares")
	var half = game.retirement_age(person)
	check(half > 65.0 and half < 70.0 and is_equal_approx(game.retirement_age(role), half), "fifty shares modestly raise crew and office retirement ages equally")
	check(game.trade_stock(5, true, 0, 50), "buy more rejuvenation shares")
	var more = game.retirement_age(person)
	check(more > half and more - half < half - 65.0 and more < 80.0, "additional shares give diminishing returns below eighty")
	game.state.earned = 1000
	check(game.prestige() and game.state.shares[5] == 100 and is_equal_approx(game.retirement_age(game.state.people[0]), more), "rejuvenation shares persist across companies")

	for offline in [false, true]:
		var sim = Game.new()
		sim.state.shares[5] = 50
		sim.state.store[0] = true
		sim.state.roles[1].employed = true
		sim.state.cash = 100000
		sim.state.people[0].site = -1
		sim.state.people[0].age = 65.0
		sim.state.roles[1].retire_age = 65.0
		sim.state.roles[1].age = 65.0
		if offline:
			sim.advance_offline(1)
		else:
			sim.advance(1)
		check(sim.state.people.size() == 1 and sim.state.roles[1].employed, "shares delay crew and office retirement online and offline")
		sim.state.people[0].age = sim.retirement_age(sim.state.people[0]) - 1.0 / Crew.AGE_YEAR_SECONDS
		sim.state.roles[1].age = sim.retirement_age(sim.state.roles[1]) - 1.0 / Crew.AGE_YEAR_SECONDS
		if offline:
			sim.advance_offline(1)
		else:
			sim.advance(1)
		check(sim.state.people.is_empty() and not sim.state.roles[1].employed and sim.state.retirements.size() == 2, "crew and office retire at the extended age online and offline")

	var sold = Game.new()
	sold.state.shares[5] = 50
	sold.state.unknown_shares[5] = 50
	sold.state.people[0].age = 70.0
	sold.state.store[8] = true
	sold.state.roles[5].employed = true
	sold.state.roles[5].age = 70.0
	check(sold.trade_stock(5, false, 0, 0) and sold.state.people.is_empty() and not sold.state.roles[5].employed, "selling shares immediately retires staff already past their new retirement age")
	check(sold.state.retirements.size() == 2 and sold.state.retirements[1].age == 70.0, "selling shares records actual office retirement age")
	game.state.shares[5] = 20000000
	var age_20m = game.retirement_age(game.state.people[0])
	game.state.shares[5] = 25000000
	check(age_20m >= 77.0 and age_20m < 80.0 and game.retirement_age(game.state.people[0]) > age_20m and game.retirement_age(game.state.people[0]) < 80.0, "20 to 25 million rejuvenation shares reach the high seventies without a plateau")

func test_save_validation() -> void:
	var game = Game.new()
	var round_trip = JSON.parse_string(JSON.stringify(game.state))
	check(game._valid_save(round_trip), "JSON save round trip is accepted")
	round_trip.sites = []
	check(not game._valid_save(round_trip), "malformed save is rejected")
	round_trip = JSON.parse_string(JSON.stringify(game.state))
	round_trip.people[0].site = 999
	check(not game._valid_save(round_trip), "out-of-range assignment is rejected")
	round_trip = JSON.parse_string(JSON.stringify(game.state))
	round_trip.people[0].retire_age = -1
	check(not game._valid_save(round_trip), "malformed person is rejected")
	check(not game._valid_save({"version": 999}), "unsupported save is rejected")
	round_trip = JSON.parse_string(JSON.stringify(game.state))
	round_trip.pending_discoveries = [0]
	check(not game._valid_save(round_trip), "pending discovery must be discovered")
	round_trip = JSON.parse_string(JSON.stringify(game.state))
	round_trip.people[0].review_value = 34588050888.3
	check(game._valid_save(round_trip), "high value performance reviews are valid")
	round_trip.minigame_records = {"digger": -1}
	check(not game._valid_save(round_trip), "negative mini-game records are rejected")
	round_trip.minigame_records = {"digger": 1.5}
	check(not game._valid_save(round_trip), "fractional mini-game records are rejected")

func test_digger() -> void:
	var digger = Digger.new()
	digger.start(100)
	check(digger.tools == 40 and digger.rows.size() == Digger.HEIGHT, "digger caps the upgrade bonus and creates a board")
	for y in Digger.HEIGHT:
		for x in Digger.WIDTH:
			digger.rows[y][x] = Digger.EMPTY
	check(not digger.dig(2, 1) and digger.tools == 40, "unexposed blocks cannot be dug")
	digger.rows[0][0] = Digger.TOOLS
	check(digger.clue(1, 0), "neighbouring bonus gives a clue")
	check(digger.dig(0, 0) and digger.tools == 42 and digger.depth == 1, "tools are collected after paying for a dig")
	digger.rows[1][0] = Digger.DYNAMITE
	digger.rows[2][1] = Digger.DYNAMITE
	digger.rows[3][2] = Digger.TOOLS
	check(digger.dig(0, 1) and digger.depth == 4 and digger.tools == 44, "explosions chain and collect tools without extra cost")
	check(digger.rows[3][2] == Digger.DUG, "chained blast clears its full area")
	digger.tools = 1
	digger.rows[4][2] = Digger.EMPTY
	check(digger.dig(2, 4) and digger.tools == 0 and not digger.dig(2, 5), "run ends when tools run out")
	digger.start(0)
	for y in Digger.HEIGHT:
		for x in Digger.WIDTH:
			digger.rows[y][x] = Digger.EMPTY
	for y in Digger.HEIGHT:
		check(digger.dig(0, y), "dig down through exposed blocks")
	check(digger.depth == 6 and digger.top_depth == 1 and digger.rows.size() == Digger.HEIGHT, "deep digging scrolls and generates a new bottom row")

func test_new_progression() -> void:
	var game = Game.new()
	game.state.points = 100
	game.buy_store(2)
	var cash = game.state.cash
	var points = game.state.points
	var cost = game.role_upgrade_cost(0, "speed")
	check(game.buy_role_upgrade(0, "speed") and game.state.points == points - cost and game.state.cash == cash, "office role upgrade costs reputation, not cash")
	game.state.cash = 10000
	game.state.points = 0
	check(not game.buy_role_upgrade(0, "lunch"), "cash cannot substitute for reputation")
	game.state.cash = 0.99
	game.state.inventory[0] = 1
	check(game.busk() == 0, "busking unavailable when inventory can be sold")
	game.state.inventory[0] = 0
	game.rng.seed = 42
	var amount = game.busk()
	check(amount >= 150 and amount <= 300 and is_equal_approx(game.state.cash, 0.99 + amount) and game.state.earned == 0, "busking gives emergency cash without find sales")
	check(game.busk() == 0, "busking unavailable with cash")
	game = Game.new()
	var duration = game.worker_duration(game.state.people[0])
	var value = game.portfolio_multiplier()
	game.state.shares[2] = 5
	check(game.worker_duration(game.state.people[0]) < duration and game.portfolio_multiplier() == value, "new stock speeds searches without increasing sale value")
	game.state.points = 100
	game.buy_store(7)
	game.state.people[0].site = -1
	game.state.cash = 100
	var holdings = game.state.shares.duplicate()
	game.advance(60)
	check(game.state.analyst_prices[0] > 0 and game.state.shares == holdings, "analyst reviews prices without trading shares")
	game = Game.new()
	game.state.points = 100
	game.buy_store(4)
	game.state.sites[0].searched = Data.SITES[0].searches
	game.state.sites[0].investigation = 10
	game._manage_properties()
	check(game.state.sites[0].owned and not game.state.replacement_sites[0], "manager respects investigations")
	game.state.sites[0].investigation = 0
	game._manage_properties()
	check(not game.state.sites[0].owned and game.state.replacement_sites[0] and game.state.people[0].site == -1, "manager sells an exhausted site and unassigns its crew")
	game.buy_store(10)
	game._step_property_automation(1)
	game._step_property_automation(60)
	check(game.state.sites[0].owned and game.state.sites[0].searched == 0, "manager replaces an exhausted site after a warning")
	game.state.sites[1].owned = true
	game.state.sites[1].searched = Data.SITES[1].searches
	game.state.earned = 700
	game.state.cash = 0
	game._manage_properties()
	check(not game.state.sites[1].owned and game.state.replacement_sites[1], "manager tracks unaffordable replacement")
	game.state.cash = 550
	game._step_property_automation(1)
	game._step_property_automation(60)
	check(game.state.sites[1].owned and not game.state.replacement_sites[1], "manager buys pending replacement when affordable")
	game = Game.new()
	game.state.points = 200
	game.buy_store(2)
	game.buy_store(4)
	game.buy_store(10)
	check(not game.role_active(0, true) and not game.role_active(3, true), "seller and manager do not work offline without licences")
	game.buy_store(5)
	game.buy_store(6)
	check(game.role_active(0, true) and game.role_active(3, true), "offline licences enable those roles")
	game.state.cash = 1000
	game.state.people[0].site = -1
	game.state.inventory[0] = 100
	game.state.sites[0].searched = Data.SITES[0].searches
	game.advance_offline(100)
	check(game.state.inventory[0] == 0 and game.state.earned == 100 and game.state.sites[0].searched == 0, "offline seller and manager perform their jobs")
	var online = Game.new()
	var offline = Game.new()
	for instance in [online, offline]:
		instance.state.points = 200
		for id in [2, 4, 5, 6, 10]:
			instance.buy_store(id)
		instance.state.cash = 1000
		instance.state.people[0].site = -1
		instance.state.inventory[0] = 100
		instance.state.sites[0].searched = Data.SITES[0].searches
	online.advance(240)
	offline.advance_offline(240)
	check(is_equal_approx(online.state.cash, offline.state.cash) and online.state.inventory == offline.state.inventory and online.state.sites == offline.state.sites, "offline automation matches online site replacement, sales and wages")

func test_training_and_retirement() -> void:
	var plain = Game.new()
	var trained = Game.new()
	plain.state.cash = 100000
	check(not plain.assign_training(int(plain.state.people[0].id)), "training requires an employed trainer")
	trained.state.points = 100
	trained.buy_store(8)
	trained.state.cash = 100000
	trained.assign_training(int(trained.state.people[0].id))
	plain.advance(100)
	trained.advance(100)
	check(is_equal_approx(plain.state.people[0].experience, 100.0 / Crew.YEAR_SECONDS), "crew gain experience on the job")
	check(is_equal_approx(trained.state.people[0].experience, 320.0 / Crew.YEAR_SECONDS), "working trainer provides 3.2 times training experience")
	var trainer = trained.role_index("trainer")
	check(trained.buy_role_upgrade(trainer, "speed"), "trainer can be upgraded with reputation")
	var before: float = trained.state.people[0].experience
	trained.advance(10)
	check(is_equal_approx(trained.state.people[0].experience - before, 34.0 / Crew.YEAR_SECONDS), "trainer upgrade increases training to 3.4 times")
	trained.state.roles[trainer].eating = true
	trained.state.roles[trainer].left = 10
	before = trained.state.people[0].experience
	trained.advance(1)
	check(is_equal_approx(trained.state.people[0].experience - before, 1.0 / Crew.YEAR_SECONDS), "trainer at lunch gives no bonus")
	check(is_equal_approx(trained.state.people[0].age - 22.0, 111.0 / Crew.AGE_YEAR_SECONDS), "crew ages twice as fast as experience")
	trained.state.roles[trainer].eating = false
	trained.state.roles[trainer].age = trained.state.roles[trainer].retire_age - 1.0 / Crew.AGE_YEAR_SECONDS
	trained.advance(1)
	check(not trained.state.roles[trainer].employed and not trained.role_active(trainer), "office role retires")
	check(not trained.state.people[0].training and not trained.assign_training(int(trained.state.people[0].id)), "retiring trainer unassigns trainees and prevents new training assignments")
	check(trained.state.retirements.size() == 1 and trained.state.retirements[0].office and trained.state.retirements[0].title == "Trainer", "retiring trainer receives an office certificate")
	check(trained._valid_save(JSON.parse_string(JSON.stringify(trained.state))), "office certificate and role service validate after serialization")
	check(not trained.buy_role_upgrade(trainer, "speed"), "retired role cannot be upgraded")
	var speed = trained.state.roles[trainer].speed
	var points = trained.state.points
	var cost = trained.rehire_cost(trainer)
	check(trained.rehire_role(trainer) and trained.state.points == points - cost and trained.state.roles[trainer].speed == speed, "replacement costs reputation and keeps upgrades")
	check(trained.state.roles[trainer].age == trained.state.roles[trainer].start_age and trained.state.roles[trainer].age >= 20 and trained.state.roles[trainer].age <= 48 and trained.state.roles[trainer].retire_age >= 60 and trained.state.roles[trainer].retire_age <= 70, "replacement uses the candidate age ranges and starts a new service record")
	var starting_age = trained.state.roles[trainer].start_age
	trained.state.earned = 1000
	check(trained.prestige() and trained.state.roles[trainer].start_age == starting_age, "office service record survives selling the company")

	var hires = Game.new()
	hires.rng.seed = 12345
	hires.state.points = 1000
	var ages = {}
	var retirement_ages = {}
	for store in [0, 1, 2, 4, 7, 8]:
		check(hires.buy_store(store), "office role can be hired")
	for role in hires.state.roles:
		check(role.age == role.start_age and role.age >= 20 and role.age <= 48 and role.retire_age >= 60 and role.retire_age <= 70, "first office hires use candidate age ranges")
		ages[role.age] = true
		retirement_ages[role.retire_age] = true
	check(ages.size() > 1 and retirement_ages.size() > 1, "office hires have varied starting and retirement ages")

	var scheduler = Game.new()
	scheduler.state.people[0].site = 3
	scheduler.state.sites[0].owned = false
	scheduler.state.sites[3].owned = true
	scheduler.hire_agency(0)
	scheduler.state.training_rotation = true
	scheduler._schedule()
	check(scheduler.crew_counts()[3] == 2, "training rotation keeps the only open site staffed")

	var online = Game.new()
	var offline = Game.new()
	for game in [online, offline]:
		game.rng.seed = 123
		game.state.points = 100
		game.buy_store(8)
		game.state.cash = 5000
		game.assign_training(int(game.state.people[0].id))
	online.advance(700)
	offline.advance_offline(700)
	check(is_equal_approx(online.state.cash, offline.state.cash) and is_equal_approx(online.state.people[0].experience, offline.state.people[0].experience) and online.state.roles == offline.state.roles, "trainer, lunch and payroll match offline")

func test_recruitment_and_refresh() -> void:
	var game = Game.new()
	game.state.points = 100
	game.buy_store(0)
	game.buy_store(9)
	game.state.cash = 100000
	check(game.buy_refresh() and game.refresh_cost() == 500, "first refresh costs 100 and increases next cost fivefold")
	check(game.buy_refresh() and game.refresh_cost() == 2500, "repeated refreshes escalate")
	game.advance_offline(600)
	check(game.refresh_cost() == 500, "refresh cost falls one step after ten offline minutes")
	game.advance_offline(600)
	check(game.refresh_cost() == 100, "refresh cost returns to its original price")
	game = Game.new()
	game.state.points = 100
	game.buy_store(0)
	game.buy_store(9)
	game.state.cash = 100000
	var best: Dictionary = game.state.candidates[0]
	for candidate in game.state.candidates:
		if Crew.score(candidate) > Crew.score(best):
			best = candidate
	var best_id = int(best.id)
	game.advance(1)
	check(game.find_person(best_id).is_empty() and game.state.hr_plan.candidate == best_id, "HR announces the best affordable candidate before hiring")
	game.advance(60)
	check(not game.find_person(best_id).is_empty(), "HR hires the best affordable candidate after the warning")
	var hr = game.role_index("hr")
	game.state.roles[hr].employed = false
	var count = game.state.people.size()
	game.advance(2)
	check(game.state.people.size() == count and not game.buy_refresh(), "retired HR cannot recruit or refresh")
	var online = Game.new()
	var offline = Game.new()
	for instance in [online, offline]:
		instance.rng.seed = 442
		instance.state.points = 100
		instance.buy_store(0)
		instance.buy_store(9)
		instance.state.cash = 10000
		instance.state.people[0].site = -1
	online.advance(900)
	offline.advance_offline(900)
	check(is_equal_approx(online.state.cash, offline.state.cash) and online.state.people == offline.state.people and online.state.candidates == offline.state.candidates, "automatic recruitment matches offline")

func test_mythical_and_property() -> void:
	var game = Game.new()
	game.rng.seed = 835073
	game._search(game.state.people[0], 3)
	check(game.state.mythical_found[3] and game.state.mythical_discovered[3] and game.state.mythical_inventory[3] > 0 and game.state.pending_mythical == [3], "site-specific mythical discovery is stored and announced")
	var value = game.state.mythical_inventory[3]
	game.rng.seed = 835073
	game._search(game.state.people[0], 3)
	check(game.state.mythical_inventory[3] == value, "mythical find cannot repeat in the same company")
	game.state.cash = 0
	check(game.busk() == 0, "mythical inventory prevents busking")
	check(game.sell_inventory() >= value and game.state.mythical_inventory[3] == 0, "mythical inventory can be sold")
	game.state.earned = 1000
	check(game.prestige() and not game.state.mythical_found[3] and game.state.mythical_discovered[3], "company sale resets availability but keeps discovery")
	game.state.pending_mythical.clear()
	game.rng.seed = 835073
	game._search(game.state.people[0], 3)
	check(game.state.mythical_found[3] and game.state.pending_mythical.is_empty(), "rediscovery does not repeat the first-discovery notice")
	game = Game.new()
	game.state.cash = 100000
	game.state.points = 100
	check(game.site_base_price(3) == 2 * Data.SITES[3].price, "space site prices start doubled")
	var price = game.site_buy_price(1)
	game.buy_store(4)
	check(is_equal_approx(game.site_buy_price(1), price * 0.9), "working property manager reduces purchase price")
	game.state.sites[1].owned = true
	check(is_equal_approx(game.site_sale_value(1), price * 0.25 * 1.1), "working property manager increases sale price")
	game.state.roles[game.role_index("property")].employed = false
	check(is_equal_approx(game.site_buy_price(1), price), "retired property manager provides no discount")
	game.state.companies = 3
	check(is_equal_approx(game.site_base_price(1), 2 * price), "property prices scale with square root of companies sold")

func test_delayed_automation() -> void:
	var scheduler = Game.new()
	scheduler.state.sites[1].owned = true
	scheduler.state.sites[1].investigation = 45
	scheduler.state.people[0].site = 1
	scheduler._schedule()
	check(scheduler.state.people[0].site == 0, "scheduler moves crew away from a police investigation")
	scheduler.state.sites[1].investigation = 0
	scheduler._schedule()
	check(scheduler.state.people[0].site == 1, "scheduler reconsiders a site after the investigation")

	var game = Game.new()
	game.state.points = 100
	game.buy_store(0)
	game.buy_store(9)
	game.state.cash = 10000
	game.state.people[0].site = -1
	var candidate = Crew.make_person(game.state.next_person_id, "Candidate", 1, 1.0, 0.3, 25, 65)
	candidate.hire = 100
	game.state.next_person_id += 1
	game.state.candidates = [candidate]
	game.advance(1)
	check(game.state.hr_plan.remaining == 60 and game.state.people.size() == 1, "recruitment plan gives a full warning")
	game.advance(59)
	check(game.state.people.size() == 1 and game.state.hr_plan.remaining == 1, "recruitment does not act early")
	check(game._valid_save(JSON.parse_string(JSON.stringify(game.state))), "pending recruitment survives save validation")
	game.advance(1)
	check(game.state.people.size() == 2 and game.state.people[1].site == 0, "HR hires and assigns a dig worker after the warning")
	var extra = Crew.make_person(game.state.next_person_id, "Extra", 1, 1.0, 0.3, 25, 65)
	extra.hire = 100
	game.state.next_person_id += 1
	game.state.candidates = [extra]
	game.advance(100)
	check(game.state.people.size() == 2 and game.state.hr_plan.is_empty(), "HR does not hire beyond available dig slots")
	game.state.people[1].training = true
	game.state.people[1].site = -1
	game.advance(1)
	check(game.state.hr_plan.kind == "hire", "training crew do not fill dig vacancies")

	var replacement = Game.new()
	replacement.state.points = 100
	replacement.buy_store(0)
	replacement.buy_store(11)
	replacement.state.cash = 1000
	replacement.hire_agency(0)
	replacement.assign(int(replacement.state.people[1].id), 0)
	var prospect = Crew.make_person(replacement.state.next_person_id, "Prospector", 2, 1.0, 0.3, 25, 65)
	prospect.hire = 600
	replacement.state.next_person_id += 1
	replacement.state.candidates = [prospect]
	replacement.advance(1)
	check(replacement.state.hr_plan.is_empty(), "replacement requires at least half the cash to remain")
	replacement.state.cash = 1500
	var comparable = Crew.make_person(replacement.state.next_person_id, "Similar", 0, 1.0, 0.3, 25, 65)
	comparable.hire = 100
	replacement.state.next_person_id += 1
	replacement.state.candidates = [comparable]
	replacement.advance(1)
	check(replacement.state.hr_plan.is_empty(), "replacement requires a 50 percent improvement")
	replacement.state.candidates = [prospect]
	replacement.advance(1)
	check(replacement.state.hr_plan.kind == "replace" and replacement.state.people.size() == 2, "substantially better candidate is proposed")
	var old_id = int(replacement.state.hr_plan.person)
	replacement.state.roles[replacement.role_index("hr")].eating = true
	replacement.state.roles[replacement.role_index("hr")].left = 10
	replacement.advance(10)
	check(replacement.state.hr_plan.remaining == 60 and not replacement.find_person(old_id).is_empty(), "replacement warning pauses during HR lunch")
	replacement.advance(59)
	check(not replacement.find_person(old_id).is_empty(), "replacement waits for the full warning")
	replacement.advance(1)
	check(replacement.find_person(old_id).is_empty() and not replacement.find_person(int(prospect.id)).is_empty() and replacement.find_person(int(prospect.id)).site == 0, "replacement preserves the dig assignment")
	check(replacement.automation_message.contains("replaced"), "automatic replacement is reported")
	var saved = JSON.parse_string(JSON.stringify(replacement.state))
	check(replacement._valid_save(saved), "replacement preserves a valid save")
	var independently = Game.new()
	independently.state.points = 100
	independently.buy_store(0)
	independently.buy_store(11)
	independently.state.cash = 10000
	var better = Crew.make_person(independently.state.next_person_id, "Better", 2, 1.0, 0.3, 25, 65)
	better.hire = 100
	independently.state.next_person_id += 1
	independently.state.candidates = [better]
	independently.advance(1)
	check(independently.state.hr_plan.kind == "replace", "replacement works independently of the recruitment licence")

	var cancelled = Game.new()
	cancelled.state.points = 100
	cancelled.buy_store(0)
	cancelled.buy_store(9)
	cancelled.state.cash = 10000
	cancelled.advance(1)
	var planned = int(cancelled.state.hr_plan.candidate)
	check(cancelled.hire_candidate(planned), "player can hire the planned candidate manually")
	cancelled.advance(61)
	check(cancelled.state.people.size() == 2, "manual intervention prevents the planned duplicate hire")
	var paused = Game.new()
	paused.state.points = 100
	paused.buy_store(0)
	paused.buy_store(9)
	paused.state.cash = 10000
	paused.advance(1)
	paused.state.cash = 0
	paused.advance_offline(100)
	check(paused.state.hr_plan.remaining == 60 and paused.state.people.size() == 1, "an unpaid HR plan pauses while offline")

	var property = Game.new()
	property.state.points = 100
	property.buy_store(4)
	property.buy_store(12)
	property.state.earned = 700
	property.state.cash = 2000
	property.state.people[0].site = -1
	property.advance(1)
	check(not property.state.sites[1].owned and property.state.property_plan.site == 1, "manager announces an affordable new site")
	check(property._valid_save(JSON.parse_string(JSON.stringify(property.state))), "pending property purchase survives save validation")
	property.advance(59)
	check(not property.state.sites[1].owned, "new-site purchase waits for the full warning")
	property.advance(1)
	check(property.state.sites[1].owned and property.automation_message.contains("bought"), "manager buys the new site after the warning")
	var manual = Game.new()
	manual.state.points = 100
	manual.buy_store(4)
	manual.buy_store(12)
	manual.state.earned = 700
	manual.state.cash = 2000
	manual.state.people[0].site = -1
	manual.advance(1)
	check(manual.buy_site(1), "player can buy the proposed site before the manager")
	var cash_after_manual = manual.state.cash
	manual.advance(61)
	check(manual.state.sites[1].owned and manual.state.property_plan.is_empty() and cash_after_manual - manual.state.cash < 100, "manual purchase cancels the planned purchase")

	var away = Game.new()
	away.state.points = 100
	away.buy_store(4)
	away.buy_store(12)
	away.state.earned = 700
	away.state.cash = 2000
	away.state.people[0].site = -1
	away.advance_offline(100)
	check(not away.state.sites[1].owned, "property manager needs the offline-work licence")
	away.buy_store(6)
	var report = away.advance_offline(61)
	check(away.state.sites[1].owned and report.automation_total == 1 and report.automation[0].contains("bought"), "offline property purchase is delayed and reported")

	var online = Game.new()
	var offline = Game.new()
	for instance in [online, offline]:
		instance.rng.seed = 1234
		instance.state.points = 200
		for id in [0, 9, 4, 6, 12]:
			instance.buy_store(id)
		instance.state.earned = 700
		instance.state.cash = 10000
	online.advance(220)
	offline.advance_offline(220)
	check(is_equal_approx(online.state.cash, offline.state.cash) and online.state.people == offline.state.people and online.state.sites == offline.state.sites and online.state.hr_plan == offline.state.hr_plan and online.state.property_plan == offline.state.property_plan, "delayed automation matches online and offline")

func test_people_and_hr() -> void:
	var game = Game.new()
	game.rng.seed = 7
	game.state.cash = 100000.0
	check(game.state.people.size() == 1 and game.state.people[0].name == "Alex", "new company starts with Alex")
	check(not game.buy_refresh() and not game.hire_candidate(0), "HR actions require the HR department")
	game.state.points = 100
	check(game.buy_store(0) and game.state.candidates.size() == Game.CANDIDATE_COUNT, "buying HR generates candidates")
	check(not game.buy_store(0), "store item cannot be bought twice")
	var candidate = game.state.candidates[0]
	var cost = candidate.hire
	var before = game.state.cash
	check(game.hire_candidate(int(candidate.id)) and game.state.cash == before - cost, "candidate can be hired")
	check(game.find_person(int(candidate.id)).size() > 0 and not game.find_person(int(candidate.id)).has("hire"), "hired candidate becomes a person")
	while game.state.people.size() < game.staff_capacity():
		game.hire_agency(0)
	check(not game.hire_agency(0), "staff capacity is enforced")
	check(game.buy_office() and game.staff_capacity() == Game.BASE_STAFF_CAPACITY + 1, "office expands capacity")

	# Crew limits and scheduler
	game = Game.new()
	game.state.cash = 100000.0
	for _i in 3:
		game.hire_agency(0)
	for person in game.state.people:
		game.assign(int(person.id), 0)
	check(game.crew_counts()[0] == Data.SITE_CREW[0][1], "site crew is capped at its maximum")
	game.state.people[3].site = -1
	check(not game.assign(int(game.state.people[3].id), 0), "assigning to a full site fails")
	game.state.points = 100
	game.buy_store(1)
	game.state.people[3].start_find = 0.9
	game.state.sites[1].owned = true
	game._schedule()
	check(game.state.people[3].site == 1, "scheduler sends the best person to the best open site")
	game.state.scheduler_on = false
	game.state.people[3].site = -1
	game._schedule()
	check(game.state.people[3].site == -1, "scheduler can be turned off")

	# Ageing and retirement
	game = Game.new()
	game.state.people[0].age = 64.99
	game.state.cash = 100.0
	game.advance(100)
	check(game.state.people.is_empty() and game.state.retirements.size() == 1, "paid people retire and leave a certificate")
	check(game.state.retirements[0].name == "Alex" and game._valid_save(JSON.parse_string(JSON.stringify(game.state))), "certificate is saved and valid")
	game = Game.new()
	game.state.cash = 0.0
	game.state.people[0].age = 64.99
	game.advance(100)
	check(game.state.people.size() == 1, "unpaid people do not age")
	game = Game.new()
	game.state.people[0].age = 64.99
	game.state.cash = 100.0
	var report = game.advance_offline(100)
	check(report.retired == 1 and game.state.retirements.size() == 1, "offline retirement is reported")

	# Persistence across prestige
	game = Game.new()
	game.state.points = 50
	game.buy_store(0)
	game.buy_store(1)
	game.state.retirements.append({"name": "X"})
	game.state.earned = 4000.0
	game.prestige()
	check(game.has_store("hr") and game.has_store("scheduler") and game.state.retirements.size() == 1, "store and certificates survive prestige")
	check(game.state.people.size() == 1 and game.state.candidates.size() == Game.CANDIDATE_COUNT, "new company has Alex and fresh candidates")

func test_office_roles() -> void:
	var game = Game.new()
	game.state.points = 100
	game.state.cash = 1000.0
	game.state.people[0].site = -1
	game.state.inventory[0] = 50.0
	game.advance(59)
	check(game.state.inventory[0] == 50.0, "seller is not hired until bought")
	game.buy_store(2)
	game.advance(59)
	check(game.state.inventory[0] == 50.0, "seller waits for their interval")
	game.advance(1)
	check(game.state.inventory[0] == 0.0 and game.state.earned == 50.0, "seller sells stored finds each minute")
	check(is_equal_approx(game.state.cash, 1000.0 + 50.0 - 119 * 0.10 - 60 * 0.10), "seller is paid every second alongside the crew")
	game.state.inventory[0] = 10.0
	game.advance(180)
	check(game.state.roles[0].eating or game.state.roles[0].clock < Game.ROLE_WORK_SECONDS, "role state stays consistent")
	game.advance(60)
	game.state.inventory[0] = 10.0
	var before = game.state.earned
	game.advance(60 * 5)
	check(game.state.earned == before + 10.0, "seller sells again after lunch")

	game = Game.new()
	game.state.points = 100
	game.state.cash = 1000.0
	game.buy_store(2)
	game.state.inventory[0] = 10.0
	game.state.cash = 0.05
	game.state.people[0].site = -1
	game.advance(120)
	check(game.state.inventory[0] == 10.0, "unpaid seller does not work")

	game = Game.new()
	game.state.points = 100
	game.state.cash = 1000.0
	game.buy_store(2)
	game.state.roles[0].speed = 0
	game.state.cash = 5000.0
	check(game.buy_role_upgrade(0, "speed") and game.role_interval(0) == 48.0, "speed upgrade shortens the interval")
	check(game.buy_role_upgrade(0, "lunch") and game.lunch_length(0) < 60.0 and game.lunch_length(0) > 5.0, "lunch upgrade shortens lunch")
	game.state.roles[0].speed = Game.MAX_ROLE_LEVEL
	check(not game.buy_role_upgrade(0, "speed"), "role upgrades have a maximum")

	# Offline: wages apply, the seller does not sell, and scheduling still happens.
	game = Game.new()
	game.state.points = 100
	game.state.cash = 100000.0
	game.buy_store(0)
	game.buy_store(1)
	game.buy_store(2)
	game.state.people[0].site = -1
	game.state.inventory[0] = 25.0
	game.state.cash = 100000.0
	var report = game.advance_offline(10000000)
	check(game.state.inventory[0] > 0.0 or game.state.sites[0].searched == Data.SITES[0].searches, "seller does not sell offline")
	check(game.state.inventory[0] >= 25.0 and game.state.earned == 0.0, "offline finds stay unsold")
	check(game.state.people.size() == 0 and report.retired == 1 and game.state.retirements.size() == 1 + report.office_retired.size(), "scheduled worker and office staff receive offline retirement certificates")
	check(report.payroll > 0.2 * 1000 and game.state.cash < 100000.0, "offline wages are paid")

	var offline = Game.new()
	var online = Game.new()
	for instance in [offline, online]:
		instance.state.points = 100
		instance.rng.seed = 4242
		instance.buy_store(1)
		instance.state.cash = 5000.0
		instance.state.people[0].site = -1
	offline.advance_offline(900)
	online.advance(900)
	check(absf(offline.state.cash - online.state.cash) < 0.01, "offline and online scheduler wages match")
	check(offline.state.people[0].site == online.state.people[0].site and offline.state.sites == online.state.sites, "offline scheduling matches online")

func test_lunch_and_pay() -> void:
	var game = Game.new()
	game.rng.seed = 3
	game.state.cash = 100000.0
	game.state.earned = 0.0
	var alex = game.state.people[0]
	game.advance(239)
	check(alex.searches > 0 and alex.lunch_left == 0.0, "searchers work before lunch")
	game.advance(1)
	check(alex.lunch_left == Game.LUNCH_SECONDS, "searchers take lunch after four minutes of work")
	var searches = alex.searches
	var cash = game.state.cash
	game.advance(30)
	check(alex.searches == searches and is_equal_approx(game.state.cash, cash - 30 * alex.salary), "searchers are paid but do not search at lunch")
	game.advance(30)
	check(alex.lunch_left == 0.0 and alex.clock == 0.0, "lunch ends and work resumes")
	game.state.upgrades[4] = 2
	check(game.searcher_lunch() < 60.0 and game.searcher_lunch() > 5.0, "canteen shortens searcher lunch")
	game.state.upgrades[0] = 2
	game.state.upgrades[3] = 2
	check(is_equal_approx(game.worker_salary(alex), alex.salary * 1.2), "better tools raise searcher pay")
	game.state.points = 100
	game.buy_store(2)
	var base = game.role_wage(0)
	game.state.cash = 100000.0
	game.buy_role_upgrade(0, "speed")
	game.buy_role_upgrade(0, "lunch")
	check(is_equal_approx(game.role_wage(0), base * 1.3), "office upgrades raise wages")

	# Lunch is the same offline and online.
	var offline = Game.new()
	var online = Game.new()
	for instance in [offline, online]:
		instance.rng.seed = 99
		instance.state.cash = 5000.0
	offline.advance_offline(500)
	online.advance(500)
	check(offline.state.people[0].lunch_left == online.state.people[0].lunch_left and offline.state.sites == online.state.sites, "offline lunch matches online")

func test_skill_pay_and_bonuses() -> void:
	var game = Game.new()
	var alex = game.state.people[0]
	var start = game.worker_salary(alex)
	alex.experience = 10.0
	var raised = game.worker_salary(alex)
	check(raised > start * 1.03, "experience raises pay")
	alex.experience = 10.2
	check(is_equal_approx(game.worker_salary(alex), raised), "raises apply annually")
	game.state.cash = 100000.0
	game.state.points = 100
	game.buy_store(0)
	check(game.buy_negotiation() and game.state.negotiation == 1, "HR can negotiate salaries")
	check(is_equal_approx(game.worker_salary(alex), start + (raised - start) * 0.85), "negotiation reduces the pay increase")
	var plain = Game.new()
	check(not plain.buy_negotiation(), "negotiation requires HR")

	game = Game.new()
	game.state.cash = 100000.0
	alex = game.state.people[0]
	alex.review_clock = Game.REVIEW_SECONDS - 1.0
	alex.review_value = 1000.0
	var cash = game.state.cash
	game.advance(1)
	check(alex.bonuses == 1 and alex.boost_left > 0.0, "strong performers earn a bonus and boost")
	check(is_equal_approx(game.state.cash, cash - alex.salary - alex.salary * Game.BONUS_SALARY_SECONDS), "bonus is paid from cash")
	check(game.worker_find_chance(alex) > Crew.find_base(alex) and game.worker_duration(alex) < Crew.seconds_base(alex), "boost improves performance")
	game.advance(Game.BOOST_SECONDS)
	check(alex.boost_left == 0.0, "boost is temporary")
	alex.review_clock = Game.REVIEW_SECONDS - 1.0
	alex.review_value = 0.0
	game.advance(1)
	check(alex.bonuses == 1 and alex.review_clock == 0.0, "poor performance earns no bonus")
	alex.review_clock = Game.REVIEW_SECONDS - 1.0
	alex.review_value = 1000.0
	game.state.cash = 1.0
	game.advance(1)
	check(alex.bonuses == 1, "bonus is skipped when cash is short")

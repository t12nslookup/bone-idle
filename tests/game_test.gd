extends SceneTree

const Game = preload("res://scripts/game.gd")
const Data = preload("res://scripts/game_data.gd")
const Crew = preload("res://scripts/crew.gd")

var failures = 0

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + description)

func _initialize() -> void:
	test_offline()
	test_offline_simulation()
	test_payroll_and_investigation()
	test_site_and_assignment()
	test_discoveries_and_inventory()
	test_location_finds()
	test_prestige_and_market()
	test_bulk_upgrades()
	test_people_and_hr()
	test_office_roles()
	test_lunch_and_pay()
	test_skill_pay_and_bonuses()
	test_save_validation()
	test_new_progression()
	test_training_and_retirement()
	test_recruitment_and_refresh()
	test_mythical_and_property()
	if failures == 0:
		print("All Bone Idle tests passed.")
	quit(1 if failures else 0)

func test_offline() -> void:
	var game = Game.new()
	check(is_equal_approx(game.offline_seconds(0), 0.0), "zero offline time")
	check(game.offline_seconds(999999) == 999999, "offline elapsed time is not capped")
	check(is_equal_approx(game.offline_seconds(-10), 0), "negative offline time")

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
		check(site.human_finds > 0 if pool == "earth" else site.human_finds == 0, "%s applies the correct human discovery rule" % pool)
		check(site.investigation == 0 if pool != "earth" else site.investigation > 0, "%s applies the correct investigation rule" % pool)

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
	check(game.state.sites[0].owned and game.state.sites[0].searched == 0 and game.state.people[0].site == -1, "manager replaces an exhausted site and unassigns its crew")
	game.state.sites[1].owned = true
	game.state.sites[1].searched = Data.SITES[1].searches
	game.state.earned = 700
	game.state.cash = 0
	game._manage_properties()
	check(not game.state.sites[1].owned and game.state.replacement_sites[1], "manager tracks unaffordable replacement")
	game.state.cash = 550
	game._manage_properties()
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
	game.advance_offline(60)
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
	for game in [plain, trained]:
		game.state.cash = 100000
		game.assign_training(int(game.state.people[0].id))
	trained.state.points = 100
	trained.buy_store(8)
	plain.advance(100)
	trained.advance(100)
	check(is_equal_approx(plain.state.people[0].experience, 100.0 / Crew.YEAR_SECONDS), "training without trainer earns normal experience")
	check(is_equal_approx(trained.state.people[0].experience, 200.0 / Crew.YEAR_SECONDS), "working trainer doubles training experience")
	var trainer = trained.role_index("trainer")
	check(trained.buy_role_upgrade(trainer, "speed"), "trainer can be upgraded with reputation")
	var before: float = trained.state.people[0].experience
	trained.advance(10)
	check(is_equal_approx(trained.state.people[0].experience - before, 22.0 / Crew.YEAR_SECONDS), "trainer upgrade increases training to 2.2 times")
	trained.state.roles[trainer].eating = true
	trained.state.roles[trainer].left = 10
	before = trained.state.people[0].experience
	trained.advance(1)
	check(is_equal_approx(trained.state.people[0].experience - before, 1.0 / Crew.YEAR_SECONDS), "trainer at lunch gives no bonus")
	check(is_equal_approx(trained.state.people[0].age - 22.0, 111.0 / Crew.AGE_YEAR_SECONDS), "crew ages twice as fast as experience")
	trained.state.roles[trainer].eating = false
	trained.state.roles[trainer].age = 65.0 - 1.0 / Crew.AGE_YEAR_SECONDS
	trained.advance(1)
	check(not trained.state.roles[trainer].employed and not trained.role_active(trainer), "office role retires")
	check(not trained.buy_role_upgrade(trainer, "speed"), "retired role cannot be upgraded")
	var speed = trained.state.roles[trainer].speed
	var points = trained.state.points
	var cost = trained.rehire_cost(trainer)
	check(trained.rehire_role(trainer) and trained.state.points == points - cost and trained.state.roles[trainer].speed == speed, "replacement costs reputation and keeps upgrades")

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
	check(not game.find_person(best_id).is_empty(), "HR automatically hires the best affordable candidate")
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
	check(game.buy_role_upgrade(0, "lunch") and is_equal_approx(game.lunch_length(0), 42.0), "lunch upgrade shortens lunch")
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
	check(game.state.people.size() == 0 and report.retired == 1 and game.state.retirements.size() == 1, "scheduled worker works offline until retirement")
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
	check(is_equal_approx(game.searcher_lunch(), 60.0 * 0.85 * 0.85), "canteen shortens searcher lunch")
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
	alex.experience = 10.9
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

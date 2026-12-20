extends RefCounted

const Data = preload("res://scripts/game_data.gd")
const Crew = preload("res://scripts/crew.gd")
const SAVE_PATH = "user://bone_idle_save.json"
const RESTORE_PATH = "user://bone_idle_restore.tmp"
const SAVE_VERSION = 16
const V11_SITE_COUNT = 7
const V11_FIND_COUNT = 19
const V11_STOCK_COUNT = 3
const V14_STOCK_COUNT = 5
const V11_STORE_COUNT = 13
const LEGACY_STORE_COUNT = 2
const ROLE_WORK_SECONDS = 240.0
const LUNCH_SECONDS = 60.0
const MAX_ROLE_LEVEL = 5
const MAX_NEGOTIATION = 5
# Every REVIEW_SECONDS of pay, a person who found at least BONUS_RATIO times their pay earns a bonus and a temporary boost.
const REVIEW_SECONDS = 600.0
const BONUS_RATIO = 14.0
const BONUS_SALARY_SECONDS = 120.0
const BOOST_SECONDS = 300.0
const BOOST_FIND = 0.10
const BOOST_SPEED = 1.15
const MIN_SEARCH_SECONDS = 0.5
const CHANCE_UPGRADE_FRACTION = 0.75
const LEGACY_SITE_COUNT = 5
const LEGACY_FIND_COUNT = 7
const INVESTIGATION_SECONDS = 45.0
const BASE_STAFF_CAPACITY = 5
const MAX_OFFICE = 7
const CANDIDATE_COUNT = 3
const REFRESH_COST = 100.0
const APTITUDE_COST = 500.0
const MAX_RETIREMENTS = 20
const TRAINING_MULTIPLIER = 3.2
const TRAINING_UPGRADE = 0.2
const REFRESH_DECAY_SECONDS = 600.0
const MYTHICAL_CHANCE = 1.0 / 500000.0
const AUTOMATION_DELAY = 60.0
# These survive selling the company.
const PERSISTENT_KEYS = ["store", "scheduler_on", "retirements", "discovered", "pending_discoveries", "completed_sites", "mythical_discovered", "pending_mythical", "training_rotation", "share_costs", "unknown_shares", "number_format", "auto_hire_on", "auto_replace_on", "property_automation_on", "property_development_on", "site_purchases", "tutorial_seen", "minigame_records"]

var rng = RandomNumberGenerator.new()
var state: Dictionary
var last_error = ""
var _role_changed = false
var _role_acted = false
var offline_report: Dictionary = {}
var trainer_working = false
var acting_role = -1
var simulation_time = 0.0
var automation_message = ""
var offline_remaining = 0.0
var offline_time = 0.0

func _init() -> void:
	rng.randomize()
	new_game()

func new_game(points: int = 0, shares: Array = [], companies: int = 0) -> void:
	var holdings = shares.duplicate()
	while holdings.size() < Data.STOCKS.size():
		holdings.append(0)
	state = {
		"version": SAVE_VERSION,
		"cash": 120.0 + companies * 100.0,
		"earned": 0.0,
		"points": points,
		"shares": holdings,
		"share_costs": [],
		"unknown_shares": holdings.duplicate(),
		"companies": companies,
		"sites": [],
		"people": [],
		"next_person_id": 1,
		"candidates": [],
		"roles": _new_roles(),
		"aptitude": false,
		"negotiation": 0,
		"office": 0,
		"store": [],
		"scheduler_on": true,
		"number_format": "full",
		"auto_hire_on": true,
		"auto_replace_on": true,
		"property_automation_on": true,
		"property_development_on": true,
		"hr_plan": {},
		"property_plan": {},
		"retirements": [],
		"inventory": [],
		"discovered": [],
		"pending_discoveries": [],
		"completed_sites": [],
		"replacement_sites": [],
		"site_purchases": [],
		"vehicles": [],
		"tutorial_seen": false,
		"minigame_records": {},
		"analyst_prices": [],
		"analyst_previous_prices": [],
		"mythical_found": [],
		"mythical_discovered": [],
		"mythical_inventory": [],
		"pending_mythical": [],
		"refresh_level": 0,
		"refresh_decay": 0.0,
		"training_rotation": false,
		"rotation_round": 0,
		"upgrades": [0, 0, 0, 0, 0],
		"tick_fraction": 0.0,
		"saved_at": int(Time.get_unix_time_from_system()),
	}
	for i in Data.SITES.size():
		state.sites.append(_new_site(i == 0))
		state.completed_sites.append(false)
		state.replacement_sites.append(false)
		state.site_purchases.append(0)
	for _stock in Data.STOCKS:
		state.share_costs.append(0.0)
		state.analyst_prices.append(0)
		state.analyst_previous_prices.append(0)
	for _vehicle in Data.VEHICLES:
		state.vehicles.append(false)
	for _item in Data.STORE:
		state.store.append(false)
	var alex = Crew.make_person(0, "Alex", 0, 1.0, 0.3, 22.0, 65.0)
	alex.site = 0
	_add_person(alex)
	for _find in Data.FINDS:
		state.inventory.append(0)
		state.discovered.append(false)
	for _find in Data.MYTHICAL:
		state.mythical_found.append(false)
		state.mythical_discovered.append(false)
		state.mythical_inventory.append(0.0)

func _new_roles() -> Array:
	var roles = []
	for _role in Data.ROLES:
		roles.append({"speed": 0, "lunch": 0, "timer": 0.0, "clock": 0.0, "eating": false, "left": 0.0, "employed": false, "age": 35.0, "retire_age": 65.0, "start_age": 35.0})
	return roles

func _add_person(person: Dictionary) -> void:
	person.id = state.next_person_id
	state.next_person_id += 1
	state.people.append(person)

func _new_site(owned: bool) -> Dictionary:
	var finds = []
	for _find in Data.FINDS:
		finds.append(0)
	return {"owned": owned, "searched": 0, "investigation": 0.0, "investigation_species": "", "finds": finds, "human_finds": 0, "police_report": ""}

func save_game() -> bool:
	state.saved_at = int(Time.get_unix_time_from_system())
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		last_error = "Could not save your game (error %s)." % FileAccess.get_open_error()
		return false
	file.store_string(JSON.stringify(state))
	file.flush()
	if file.get_error() != OK:
		last_error = "Could not write your save (error %s)." % file.get_error()
		return false
	last_error = ""
	return true

func load_game(path: String = SAVE_PATH) -> bool:
	if path == SAVE_PATH and not FileAccess.file_exists(path):
		return true
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		last_error = "Could not open your save (error %s)." % FileAccess.get_open_error()
		return false
	var json = JSON.new()
	if json.parse(file.get_as_text()) != OK or not _valid_save(json.data):
		last_error = "Your save is invalid or from an unsupported version. It has not been overwritten."
		return false
	state = json.data
	if state.version == 1:
		_migrate_v1()
	if state.version == 2:
		_migrate_v2()
	if state.version == 3:
		_migrate_v3()
	if state.version == 4:
		_migrate_v4()
	if state.version == 5:
		_migrate_v5()
	if state.version == 6:
		_migrate_v6()
	if state.version == 7:
		_migrate_v7()
	if state.version == 8:
		_migrate_v8()
	if state.version == 9:
		_migrate_v9()
	if state.version == 10:
		_migrate_v10()
	if state.version == 11:
		_migrate_v11()
	if state.version == 12:
		_migrate_v12()
	if state.version == 13:
		_migrate_v13()
	if state.version == 14:
		_migrate_v14()
	if state.version == 15:
		_migrate_v15()
	last_error = ""
	return true

func export_backup(path: String) -> bool:
	if path.simplify_path() == ProjectSettings.globalize_path(SAVE_PATH).simplify_path() or path == SAVE_PATH:
		last_error = "Choose a separate file for the backup, not the active save."
		return false
	var file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		last_error = "Could not open the backup for writing (error %s)." % FileAccess.get_open_error()
		return false
	var snapshot = state.duplicate(true)
	snapshot.saved_at = int(Time.get_unix_time_from_system())
	file.store_string(JSON.stringify(snapshot))
	file.flush()
	if file.get_error() != OK:
		last_error = "Could not write the backup (error %s)." % file.get_error()
		return false
	last_error = ""
	return true

func restore_backup(path: String) -> bool:
	var restored = get_script().new()
	if path == SAVE_PATH and not FileAccess.file_exists(path):
		last_error = "Could not open the backup."
		return false
	if not restored.load_game(path):
		last_error = restored.last_error
		return false
	return _replace_save(restored.state)

func _replace_save(replacement: Dictionary) -> bool:
	var snapshot = replacement.duplicate(true)
	snapshot.saved_at = int(Time.get_unix_time_from_system())
	var file = FileAccess.open(RESTORE_PATH, FileAccess.WRITE)
	if file == null:
		last_error = "Could not prepare the restored save (error %s)." % FileAccess.get_open_error()
		return false
	file.store_string(JSON.stringify(snapshot))
	file.flush()
	var write_error = file.get_error()
	file.close()
	if write_error != OK:
		last_error = "Could not write the restored save (error %s)." % write_error
		return false
	var error = DirAccess.rename_absolute(ProjectSettings.globalize_path(RESTORE_PATH), ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		last_error = "Could not replace the active save (error %s)." % error
		return false
	state = snapshot
	last_error = ""
	return true

func preserve_and_overwrite_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return _replace_save(state)
	var backup = "user://bone_idle_unreadable_%d.json" % int(Time.get_unix_time_from_system())
	var suffix = 1
	while FileAccess.file_exists(backup):
		backup = "user://bone_idle_unreadable_%d_%d.json" % [int(Time.get_unix_time_from_system()), suffix]
		suffix += 1
	var error = DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(backup))
	if error != OK:
		last_error = "Could not preserve the old save (error %s); it has not been overwritten." % error
		return false
	if not _replace_save(state):
		return false
	last_error = ProjectSettings.globalize_path(backup)
	return true

func _migrate_v1() -> void:
	# Existing indices and historical discoveries are retained, even on space sites.
	state.inventory.resize(Data.FINDS.size())
	for i in range(LEGACY_FIND_COUNT, Data.FINDS.size()):
		state.inventory[i] = 0
	for site in state.sites:
		site.finds.resize(Data.FINDS.size())
		for i in range(LEGACY_FIND_COUNT, Data.FINDS.size()):
			site.finds[i] = 0
	for _i in range(LEGACY_SITE_COUNT, Data.SITES.size()):
		state.sites.append(_new_site(false))
	state.version = 2

func _migrate_v2() -> void:
	while state.sites.size() < Data.SITES.size():
		state.sites.append(_new_site(false))
	while state.inventory.size() < Data.FINDS.size():
		state.inventory.append(0)
	for site in state.sites:
		while site.finds.size() < Data.FINDS.size():
			site.finds.append(0)
	state.discovered = []
	state.pending_discoveries = []
	state.completed_sites = []
	for i in Data.FINDS.size():
		var found = state.inventory[i] > 0
		for site in state.sites:
			found = found or site.finds[i] > 0
		state.discovered.append(found)
	for _site in Data.SITES:
		state.completed_sites.append(false)
	state.version = 3

# Fixed staff slots become individual people. Existing workers keep their site and progress.
func _migrate_v3() -> void:
	state.people = []
	state.next_person_id = 1
	state.candidates = []
	state.aptitude = false
	state.office = 0
	state.scheduler_on = true
	state.retirements = []
	state.store = []
	for _item in Data.STORE:
		state.store.append(false)
	for i in Data.STAFF.size():
		var worker: Dictionary = state.staff[i]
		if worker.hired:
			var person = Crew.make_person(0, Data.STAFF[i].name, i, 1.0, 0.3, 30.0, 65.0)
			person.site = int(worker.site)
			person.progress = float(worker.progress)
			_add_person(person)
	state.erase("staff")
	# Sites now have a maximum crew; extra workers are unassigned.
	var counts = crew_counts()
	for i in range(state.people.size() - 1, -1, -1):
		var person: Dictionary = state.people[i]
		var site_id = int(person.site)
		if site_id >= 0 and counts[site_id] > Data.SITE_CREW[site_id][1]:
			counts[site_id] -= 1
			person.site = -1
			person.progress = 0.0
	state.candidate_timer = 0.0
	state.version = 4

# Automatic sales and candidate refreshes become paid office roles. Saves that had automatic sales on keep a free Seller.
func _migrate_v4() -> void:
	while state.store.size() < Data.STORE.size():
		state.store.append(false)
	if state.auto_sell:
		state.store[2] = true
	state.erase("auto_sell")
	state.erase("candidate_timer")
	state.roles = _new_roles()
	state.version = 5

# Searchers take lunch breaks, and the Canteen upgrade is added.
func _migrate_v5() -> void:
	for person in state.people + state.candidates:
		person.clock = 0.0
		person.lunch_left = 0.0
	state.upgrades.append(0)
	state.version = 6

# Performance reviews, bonuses and salary negotiation.
func _migrate_v6() -> void:
	for person in state.people + state.candidates:
		person.review_clock = 0.0
		person.review_value = 0.0
		person.boost_left = 0.0
		person.bonuses = 0
	state.negotiation = 0
	state.version = 7

func _migrate_v7() -> void:
	while state.shares.size() < Data.STOCKS.size():
		state.shares.append(0)
	while state.store.size() < Data.STORE.size():
		state.store.append(false)
	state.store[3] = true
	while state.roles.size() < Data.ROLES.size():
		state.roles.append({"speed": 0, "lunch": 0, "timer": 0.0, "clock": 0.0, "eating": false, "left": 0.0})
	state.replacement_sites = []
	for _site in Data.SITES:
		state.replacement_sites.append(false)
	state.analyst_prices = [0, 0, 0]
	state.version = 8

func _migrate_v8() -> void:
	while state.store.size() < Data.STORE.size():
		state.store.append(false)
	if state.store[4]:
		state.store[10] = true
	while state.roles.size() < Data.ROLES.size():
		state.roles.append(_new_roles()[state.roles.size()])
	for i in Data.ROLES.size():
		state.roles[i].employed = has_store(Data.ROLES[i].id)
		state.roles[i].age = 35.0
		state.roles[i].retire_age = 65.0
	for person in state.people + state.candidates:
		person.training = false
	state.mythical_found = []
	state.mythical_discovered = []
	state.mythical_inventory = []
	state.pending_mythical = []
	for _item in Data.MYTHICAL:
		state.mythical_found.append(false)
		state.mythical_discovered.append(false)
		state.mythical_inventory.append(0.0)
	state.refresh_level = 0
	state.refresh_decay = 0.0
	state.training_rotation = false
	state.rotation_round = 0
	state.version = 9

func _migrate_v9() -> void:
	state.share_costs = []
	state.unknown_shares = state.shares.duplicate()
	state.analyst_previous_prices = []
	for _stock in Data.STOCKS:
		state.share_costs.append(0.0)
		state.analyst_previous_prices.append(0)
	state.version = 10

func _migrate_v10() -> void:
	while state.store.size() < Data.STORE.size():
		state.store.append(false)
	state.number_format = "full"
	state.auto_hire_on = true
	state.auto_replace_on = true
	state.property_automation_on = true
	state.property_development_on = true
	state.hr_plan = {}
	state.property_plan = {}
	state.version = 11

func _migrate_v11() -> void:
	while state.sites.size() < Data.SITES.size():
		state.sites.append(_new_site(false))
	for site in state.sites:
		while site.finds.size() < Data.FINDS.size():
			site.finds.append(0)
	for key in ["inventory", "discovered"]:
		while state[key].size() < Data.FINDS.size():
			state[key].append(false if key == "discovered" else 0)
	for person in state.people + state.candidates + state.retirements:
		while person.found.size() < Data.FINDS.size():
			person.found.append(0)
	if not state.roles[role_index("trainer")].employed:
		for person in state.people:
			person.training = false
	for key in ["completed_sites", "replacement_sites"]:
		while state[key].size() < Data.SITES.size():
			state[key].append(false)
	for key in ["mythical_found", "mythical_discovered", "mythical_inventory"]:
		while state[key].size() < Data.MYTHICAL.size():
			state[key].append(0.0 if key == "mythical_inventory" else false)
	for key in ["shares", "share_costs", "unknown_shares", "analyst_prices", "analyst_previous_prices"]:
		while state[key].size() < Data.STOCKS.size():
			state[key].append(0)
	while state.store.size() < Data.STORE.size():
		state.store.append(false)
	state.site_purchases = []
	for _site in Data.SITES:
		state.site_purchases.append(0)
	state.vehicles = []
	for vehicle in Data.VEHICLES:
		var owned = false
		for i in state.sites.size():
			if state.sites[i].owned and Data.SITES[i].location == vehicle.location:
				owned = true
		state.vehicles.append(owned)
	state.tutorial_seen = true
	state.version = 12

func _migrate_v12() -> void:
	for site in state.sites:
		site.investigation_species = ""
	state.version = 13

func _migrate_v13() -> void:
	for role in state.roles:
		role.start_age = minf(35.0, role.age)
	state.version = 14

func _migrate_v14() -> void:
	for key in ["shares", "share_costs", "unknown_shares", "analyst_prices", "analyst_previous_prices"]:
		while state[key].size() < Data.STOCKS.size():
			state[key].append(0)
	state.version = 15

func _migrate_v15() -> void:
	state.minigame_records = {}
	state.version = 16

func _valid_save(data: Variant) -> bool:
	if not data is Dictionary or not _whole(data.get("version"), 1, SAVE_VERSION):
		return false
	if data.version >= 16:
		if not data.get("minigame_records") is Dictionary:
			return false
		for key in data.minigame_records:
			if not key is String or key.is_empty() or not _whole(data.minigame_records[key], 0, 2147483647):
				return false
	var site_count = LEGACY_SITE_COUNT if data.version == 1 else (V11_SITE_COUNT if data.version <= 11 else Data.SITES.size())
	var find_count = LEGACY_FIND_COUNT if data.version == 1 else (V11_FIND_COUNT if data.version <= 11 else Data.FINDS.size())
	var stock_count = 2 if data.version < 8 else (V11_STOCK_COUNT if data.version <= 11 else (V14_STOCK_COUNT if data.version <= 14 else Data.STOCKS.size()))
	if data.version > 1 and data.version <= 11:
		if data.get("sites") is Array and data.sites.size() == Data.SITES.size():
			site_count = Data.SITES.size()
		if data.get("inventory") is Array and data.inventory.size() == Data.FINDS.size():
			find_count = Data.FINDS.size()
		if data.version >= 8 and data.get("shares") is Array and data.shares.size() in [V14_STOCK_COUNT, Data.STOCKS.size()]:
			stock_count = data.shares.size()
	if data.version >= 12 and data.version <= 14 and data.get("shares") is Array and data.shares.size() == Data.STOCKS.size():
		stock_count = Data.STOCKS.size()
	for key in ["cash", "earned", "points", "companies", "tick_fraction", "saved_at"]:
		if not data.get(key) is float and not data.get(key) is int:
			return false
		if not is_finite(data[key]) or data[key] < 0:
			return false
	if data.tick_fraction >= 1:
		return false
	if data.version < 5 and not data.get("auto_sell") is bool:
		return false
	var pairs = [["sites", site_count], ["inventory", find_count], ["upgrades", Data.UPGRADES.size() if data.version >= 6 else Data.UPGRADES.size() - 1], ["shares", stock_count]]
	if data.version < 4:
		pairs.append(["staff", Data.STAFF.size()])
	for pair in pairs:
		if not data.get(pair[0]) is Array or data[pair[0]].size() != pair[1]:
			return false
	for i in data.sites.size():
		var site = data.sites[i]
		if not site is Dictionary or not site.get("owned") is bool or not (site.get("searched") is float or site.get("searched") is int) or not (site.get("investigation") is float or site.get("investigation") is int):
			return false
		if site.searched < 0 or site.searched > Data.SITES[i].searches or site.searched != floor(site.searched) or site.investigation < 0 or not is_finite(site.investigation):
			return false
		if not site.get("finds") is Array or site.finds.size() != find_count or not site.get("police_report") is String:
			return false
		if data.version >= 13 and (not site.get("investigation_species") is String or (site.investigation_species != "" and (site.investigation_species not in Data.DINOSAURS or Data.SITES[i].pool != "dinosaur"))):
			return false
		if not (site.get("human_finds") is float or site.get("human_finds") is int) or site.human_finds < 0 or site.human_finds != floor(site.human_finds):
			return false
		for count in site.finds:
			if not (count is float or count is int) or count < 0 or count != floor(count):
				return false
	if data.version < 4:
		for worker in data.staff:
			if not worker is Dictionary or not worker.get("hired") is bool or not (worker.get("site") is float or worker.get("site") is int) or not (worker.get("progress") is float or worker.get("progress") is int):
				return false
			if worker.site != floor(worker.site) or worker.site < -1 or worker.site >= site_count or worker.progress < 0 or not is_finite(worker.progress):
				return false
			if worker.site >= 0 and (not worker.hired or not data.sites[int(worker.site)].owned):
				return false
	for key in ["inventory", "upgrades", "shares"]:
		for value in data[key]:
			if not (value is float or value is int) or value < 0 or not is_finite(value):
				return false
			if key != "inventory" and value != floor(value):
				return false
	if data.version >= 3:
		for pair in [["discovered", find_count], ["completed_sites", site_count]]:
			if not data.get(pair[0]) is Array or data[pair[0]].size() != pair[1]:
				return false
			for value in data[pair[0]]:
				if not value is bool:
					return false
		if not data.get("pending_discoveries") is Array:
			return false
		var pending = {}
		for id in data.pending_discoveries:
			if not (id is int or id is float) or not is_finite(id) or id != floor(id) or id < 0 or id >= find_count:
				return false
			if not data.discovered[int(id)] or pending.has(int(id)):
				return false
			pending[int(id)] = true
	if data.version >= 7 and not _valid_crew(data):
		return false
	if data.version >= 8:
		if not data.get("replacement_sites") is Array or data.replacement_sites.size() != site_count:
			return false
		for i in site_count:
			if not data.replacement_sites[i] is bool or (data.replacement_sites[i] and data.sites[i].owned):
				return false
		if not data.get("analyst_prices") is Array or data.analyst_prices.size() != stock_count:
			return false
		for price in data.analyst_prices:
			if not _whole(price, 0, 1e9):
				return false
	if data.version >= 9:
		for key in ["mythical_found", "mythical_discovered", "mythical_inventory"]:
			if not data.get(key) is Array or data[key].size() != site_count:
				return false
		for i in site_count:
			if not data.mythical_found[i] is bool or not data.mythical_discovered[i] is bool or not _number(data.mythical_inventory[i], 0, INF):
				return false
			if data.mythical_found[i] and not data.mythical_discovered[i]:
				return false
		if not data.get("pending_mythical") is Array:
			return false
		var pending_mythical = {}
		for id in data.pending_mythical:
			if not _whole(id, 0, site_count - 1) or not data.mythical_discovered[int(id)] or pending_mythical.has(int(id)):
				return false
			pending_mythical[int(id)] = true
		if not _whole(data.get("refresh_level"), 0, 400) or not _number(data.get("refresh_decay"), 0, REFRESH_DECAY_SECONDS) or not data.get("training_rotation") is bool or not _whole(data.get("rotation_round"), 0, 1e9):
			return false
	if data.version >= 10:
		for key in ["share_costs", "unknown_shares", "analyst_previous_prices"]:
			if not data.get(key) is Array or data[key].size() != stock_count:
				return false
		for i in stock_count:
			if not _number(data.share_costs[i], 0, INF) or not _whole(data.unknown_shares[i], 0, data.shares[i]) or not _whole(data.analyst_previous_prices[i], 0, 1e9):
				return false
			if data.shares[i] == data.unknown_shares[i] and data.share_costs[i] != 0:
				return false
	if data.version >= 11:
		if data.get("number_format") not in ["full", "abbreviated", "scientific"]:
			return false
		for key in ["auto_hire_on", "auto_replace_on", "property_automation_on", "property_development_on"]:
			if not data.get(key) is bool:
				return false
		if not _valid_automation_plan(data.get("hr_plan"), true, site_count) or not _valid_automation_plan(data.get("property_plan"), false, site_count):
			return false
	if data.version >= 12:
		if not data.get("tutorial_seen") is bool or not data.get("site_purchases") is Array or data.site_purchases.size() != Data.SITES.size() or not data.get("vehicles") is Array or data.vehicles.size() != Data.VEHICLES.size():
			return false
		for count in data.site_purchases:
			if not _whole(count, 0, 1e9):
				return false
		for vehicle in data.vehicles:
			if not vehicle is bool:
				return false
	return true

func _valid_automation_plan(plan: Variant, hr: bool, site_count: int) -> bool:
	if not plan is Dictionary:
		return false
	if plan.is_empty():
		return true
	if not _number(plan.get("remaining"), 0, AUTOMATION_DELAY):
		return false
	if hr:
		return plan.get("kind") in ["hire", "replace"] and _whole(plan.get("candidate"), 1, 1e9) and _whole(plan.get("person"), -1, 1e9) and ((plan.kind == "hire" and plan.person == -1) or (plan.kind == "replace" and plan.person >= 1))
	return plan.get("kind") in ["replacement", "new"] and _whole(plan.get("site"), 0, site_count - 1)

func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high

func _whole(value: Variant, low: float, high: float) -> bool:
	return _number(value, low, high) and value == floor(value)

func _valid_person(person: Variant, candidate: bool, version: int) -> bool:
	if not person is Dictionary or not person.get("name") is String or not person.get("title") is String:
		return false
	if not _whole(person.get("id"), 1, 1e9) or not _whole(person.get("tier"), 0, Data.STAFF.size() - 1) or not _whole(person.get("searches"), 0, 1e12):
		return false
	for key in ["age", "retire_age", "experience", "progress"] + (["clock", "lunch_left"] if version >= 6 else []) + (["review_clock", "boost_left"] if version >= 7 else []):
		if not _number(person.get(key), 0, 1000):
			return false
	if version >= 7 and not _number(person.get("review_value"), 0, INF):
		return false
	for key in ["start_find", "start_rare"]:
		if not _number(person.get(key), 0, 1):
			return false
	if not _number(person.get("start_seconds"), 0.1, 600) or not _number(person.get("growth"), 0, 5) or not _number(person.get("salary"), 0, 1e6) or not _number(person.get("found_value"), 0, INF):
		return false
	if version >= 7 and not _whole(person.get("bonuses"), 0, 1e9):
		return false
	if not _whole(person.get("site"), -1, Data.SITES.size() - 1) or not person.get("found") is Array or (person.found.size() != Data.FINDS.size() and not (version <= 11 and person.found.size() == V11_FIND_COUNT)):
		return false
	if version >= 9 and (not person.get("training") is bool or (person.training and person.site != -1)):
		return false
	for count in person.found:
		if not _whole(count, 0, 1e12):
			return false
	return not candidate or (_number(person.get("hire"), 0, 1e9) and person.site == -1)

func _valid_roles(roles: Variant, version: int) -> bool:
	if not roles is Array or roles.size() != (Data.ROLES.size() if version >= 9 else (5 if version == 8 else 3)):
		return false
	for role in roles:
		if not role is Dictionary or not _whole(role.get("speed"), 0, MAX_ROLE_LEVEL) or not _whole(role.get("lunch"), 0, MAX_ROLE_LEVEL):
			return false
		if not _number(role.get("timer"), 0, 1e9) or not _number(role.get("clock"), 0, 1e9) or not _number(role.get("left"), 0, 1e9) or not role.get("eating") is bool:
			return false
		if version >= 9 and (not role.get("employed") is bool or not _number(role.get("age"), 0, 1000) or not _number(role.get("retire_age"), 0, 1000)):
			return false
		if version >= 14 and not _number(role.get("start_age"), 0, role.age):
			return false
	return true

func _valid_crew(data: Dictionary) -> bool:
	if not _whole(data.get("office"), 0, MAX_OFFICE) or (data.version < 5 and not _number(data.get("candidate_timer"), 0, 1e9)) or not _whole(data.get("next_person_id"), 1, 1e9):
		return false
	if (data.version >= 7 and not _whole(data.get("negotiation"), 0, MAX_NEGOTIATION)) or not data.get("aptitude") is bool or not data.get("scheduler_on") is bool:
		return false
	var store_count = Data.STORE.size() if data.version >= 12 else (V11_STORE_COUNT if data.version == 11 else (11 if data.version >= 9 else (8 if data.version == 8 else (3 if data.version >= 5 else LEGACY_STORE_COUNT))))
	if not data.get("store") is Array or data.store.size() != store_count:
		return false
	if data.version >= 5 and not _valid_roles(data.get("roles"), data.version):
		return false
	for owned in data.store:
		if not owned is bool:
			return false
	if not data.get("people") is Array or data.people.size() > 100 or not data.get("candidates") is Array or data.candidates.size() > 10:
		return false
	var ids = {}
	var crew = []
	crew.resize(Data.SITES.size())
	crew.fill(0)
	for person in data.people:
		if not _valid_person(person, false, data.version) or person.found.size() != data.inventory.size() or ids.has(int(person.id)) or person.id >= data.next_person_id:
			return false
		ids[int(person.id)] = true
		if person.site >= 0:
			if person.site >= data.sites.size() or not data.sites[int(person.site)].owned:
				return false
			crew[int(person.site)] += 1
			if crew[int(person.site)] > Data.SITE_CREW[int(person.site)][1]:
				return false
	for person in data.candidates:
		if not _valid_person(person, true, data.version) or person.found.size() != data.inventory.size() or ids.has(int(person.id)) or person.id >= data.next_person_id:
			return false
		ids[int(person.id)] = true
	if not data.get("retirements") is Array or data.retirements.size() > MAX_RETIREMENTS:
		return false
	for entry in data.retirements:
		if not entry is Dictionary or not entry.get("name") is String or not entry.get("title") is String:
			return false
		if entry.has("office") and not entry.office is bool:
			return false
		for key in ["age", "years", "searches"]:
			if not _number(entry.get(key), 0, 1e15):
				return false
		if not _number(entry.get("value"), 0, INF):
			return false
		if not entry.get("found") is Array or entry.found.size() != data.inventory.size():
			return false
		for count in entry.found:
			if not _whole(count, 0, 1e12):
				return false
	return true

func offline_seconds(elapsed: float) -> float:
	return maxf(elapsed, 0.0)

func advance_offline(seconds: float) -> Dictionary:
	begin_offline(seconds)
	step_offline(offline_remaining)
	return finish_offline()

func begin_offline(seconds: float) -> void:
	offline_report = {"seconds": maxf(seconds, 0.0), "payroll": 0.0, "searches": 0, "human_finds": 0, "bonus": 0.0, "retired": 0, "office_retired": [], "finds": [], "mythical": [], "automation": [], "automation_total": 0}
	offline_report.finds.resize(Data.FINDS.size())
	offline_report.finds.fill(0)
	offline_remaining = maxf(seconds, 0.0)
	offline_time = Time.get_unix_time_from_system() - int(offline_remaining + state.tick_fraction)

func extend_offline(seconds: float) -> void:
	offline_remaining += maxf(seconds, 0.0)
	offline_report.seconds += maxf(seconds, 0.0)

func step_offline(seconds: float) -> void:
	var step = minf(offline_remaining, maxf(0.0, seconds))
	var ticks = int(state.tick_fraction + step)
	advance(step, true, offline_time)
	offline_time += ticks
	offline_remaining -= step

func finish_offline() -> Dictionary:
	var report = offline_report
	offline_report = {}
	return report

func advance(seconds: float, offline: bool = false, start_time: float = -1.0) -> void:
	state.tick_fraction += maxf(seconds, 0.0)
	var ticks = int(state.tick_fraction)
	state.tick_fraction -= ticks
	simulation_time = start_time if start_time >= 0.0 else Time.get_unix_time_from_system() - ticks
	# Once a round of office work changes nothing, further idle chunks can skip ahead.
	var settled = false
	var fast_forward_check = 0
	while ticks > 0:
		if offline and fast_forward_check == 0 and _can_fast_forward():
			var chunk = mini(ticks, _ticks_until_retirement())
			var office_wage = _idle_office_wage()
			if office_wage > 0.0:
				chunk = mini(chunk, maxi(1, int(floor(state.cash / office_wage))))
			if state.refresh_level > 0:
				chunk = mini(chunk, maxi(1, int(ceil(REFRESH_DECAY_SECONDS - state.refresh_decay))))
			if not settled or office_wage > 0.0:
				chunk = mini(chunk, _ticks_until_role_action(offline))
			_role_changed = false
			_role_acted = false
			_pay_idle(chunk)
			simulation_time += chunk
			_advance_roles(chunk, offline)
			_decay_refresh(chunk)
			var retired = _retire_due()
			settled = _role_acted and not _role_changed and retired == 0
			ticks -= chunk
			continue
		settled = false
		fast_forward_check = (fast_forward_check + 1) % 64
		simulation_time += 1
		_tick(offline)
		ticks -= 1

func worker_salary(person: Dictionary) -> float:
	var site_id = int(person.site)
	var multiplier: float = Data.SITES[site_id].pay_multiplier if site_id >= 0 else 1.0
	# Skill, experience and better tools raise pay. HR negotiation reduces the increase.
	var raw = (1.0 + 0.05 * (state.upgrades[0] + state.upgrades[1] + state.upgrades[3])) * Crew.pay_factor(person)
	var promotion_raise = pow(Crew.PROMOTION_RAISE, Crew.promotion_tier(person) - int(person.tier))
	return person.salary * multiplier * promotion_raise * (1.0 + (raw - 1.0) * (1.0 - 0.15 * state.negotiation))

func searcher_lunch() -> float:
	return _lunch_duration(state.upgrades[4])

func _lunch_duration(level: int) -> float:
	return 5.0 + 55.0 / (1.0 + log(1.0 + float(state.shares[4])) / log(35.0) + log(1.0 + float(level)))

# Resting (at lunch or between jobs) counts down any lunch break in progress.
func _rest(person: Dictionary, ticks: int) -> void:
	if person.lunch_left <= 0.0:
		return
	person.lunch_left -= ticks
	if person.lunch_left <= 0.0:
		person.lunch_left = 0.0
		person.clock = 0.0

func crew_counts() -> Array:
	var counts = []
	counts.resize(state.sites.size())
	counts.fill(0)
	for person in state.people:
		if person.site >= 0:
			counts[int(person.site)] += 1
	return counts

func site_open(site_id: int) -> bool:
	return state.sites[site_id].owned and state.sites[site_id].searched < Data.SITES[site_id].searches

# True if the site's crew meets its minimum, so searching can proceed.
func site_staffed(site_id: int, counts: Array) -> bool:
	return counts[site_id] >= Data.SITE_CREW[site_id][0]

func _can_fast_forward() -> bool:
	# Office payroll and actions interleave with crew pay each second.
	var office_wage = _idle_office_wage()
	if office_wage > 0.0:
		if not state.people.is_empty() or state.cash < office_wage:
			return false
		if role_active(role_index("hr"), true) and (has_store("auto_hire") or has_store("auto_replace")):
			return false
		if role_active(role_index("property"), true) and (has_store("property_automation") or has_store("property_development")):
			return false
	for site in state.sites:
		if site.investigation > 0:
			return false
	var counts = crew_counts()
	var available: float = state.cash
	for person in state.people:
		var salary = worker_salary(person)
		if available < salary:
			continue
		available -= salary
		if person.training or person.review_value > 0:
			return false
		var site_id = int(person.site)
		if site_id >= 0 and site_open(site_id) and site_staffed(site_id, counts):
			return false
	return true

func _idle_office_wage() -> float:
	var total = 0.0
	for i in Data.ROLES.size():
		if role_active(i, true) and state.cash >= role_wage(i):
			total += role_wage(i)
	return total

func _ticks_until_retirement() -> int:
	var ticks = 1 << 30
	for person in state.people:
		ticks = mini(ticks, maxi(1, int(ceil((retirement_age(person) - person.age) * Crew.AGE_YEAR_SECONDS))))
		# A pending bonus review must be evaluated at its exact time.
		if person.review_value > 0.0:
			ticks = mini(ticks, maxi(1, int(ceil(REVIEW_SECONDS - person.review_clock))))
		# Annual raises change the salary, so chunks end at each whole year of experience.
		ticks = mini(ticks, maxi(1, int(ceil((floor(person.experience) + 1.0 - person.experience) * Crew.YEAR_SECONDS - 1e-6))))
		if state.cash >= worker_salary(person):
			var promotion_experience = Crew.next_promotion_experience(person)
			if is_finite(promotion_experience):
				ticks = mini(ticks, maxi(1, int(ceil((promotion_experience - person.experience) * Crew.YEAR_SECONDS - 1e-6))))
	for i in Data.ROLES.size():
		if role_active(i, true) and state.cash >= role_wage(i):
			var role: Dictionary = state.roles[i]
			ticks = mini(ticks, maxi(1, int(ceil((retirement_age(role) - role.age) * Crew.AGE_YEAR_SECONDS))))
	return ticks

func _pay_person(person: Dictionary, salary: float, ticks: int) -> void:
	state.cash -= salary * ticks
	if not offline_report.is_empty():
		offline_report.payroll += salary * ticks
	# People only age and gain experience while they are being paid.
	person.age += ticks / Crew.AGE_YEAR_SECONDS
	person.experience += ticks / Crew.YEAR_SECONDS
	person.boost_left = maxf(0.0, person.boost_left - ticks)
	person.review_clock += ticks
	if person.review_clock >= REVIEW_SECONDS:
		if person.review_value == 0.0:
			person.review_clock = fmod(person.review_clock, REVIEW_SECONDS)
		else:
			_review(person, salary)

func _review(person: Dictionary, salary: float) -> void:
	var bonus = salary * BONUS_SALARY_SECONDS
	var earned_enough = person.review_value >= BONUS_RATIO * salary * person.review_clock
	person.review_clock = 0.0
	person.review_value = 0.0
	if not earned_enough or state.cash < bonus:
		return
	state.cash -= bonus
	if not offline_report.is_empty():
		offline_report.payroll += bonus
	person.boost_left = BOOST_SECONDS
	person.bonuses += 1

func _pay_idle(ticks: int) -> void:
	while ticks > 0:
		var payees = []
		var total = 0.0
		for person in state.people:
			if state.cash >= worker_salary(person):
				payees.append(person)
				total += worker_salary(person)
		if total <= 0.0:
			return
		var rounds = mini(ticks, int(floor(state.cash / total)))
		if rounds > 0:
			for person in payees:
				_pay_person(person, worker_salary(person), rounds)
				_rest(person, rounds)
			ticks -= rounds
		else:
			# Not everyone can be paid: pay in order, as a normal tick would.
			for person in state.people:
				var salary = worker_salary(person)
				if state.cash >= salary:
					_pay_person(person, salary, 1)
					_rest(person, 1)
			ticks -= 1

func role_index(id: String) -> int:
	for i in Data.ROLES.size():
		if Data.ROLES[i].id == id:
			return i
	return -1

func role_active(i: int, offline: bool = false) -> bool:
	var id: String = Data.ROLES[i].id
	if not has_store(id) or not state.roles[i].employed:
		return false
	return not offline or id not in ["seller", "property"] or has_store(id + "_offline")

func role_wage(i: int) -> float:
	return Data.ROLES[i].wage * (1.0 + 0.2 * state.roles[i].speed + 0.1 * state.roles[i].lunch)

func role_interval(i: int) -> float:
	return Data.ROLES[i].interval * pow(0.8, state.roles[i].speed)

func lunch_length(i: int) -> float:
	return _lunch_duration(int(state.roles[i].lunch))

func role_upgrade_cost(i: int, kind: String) -> int:
	return int((4 if kind == "speed" else 3) * pow(2.0, state.roles[i][kind]))

func buy_role_upgrade(i: int, kind: String) -> bool:
	if i < 0 or i >= Data.ROLES.size() or (kind != "speed" and kind != "lunch") or not role_active(i):
		return false
	var cost = role_upgrade_cost(i, kind)
	if state.roles[i][kind] >= MAX_ROLE_LEVEL or state.points < cost:
		return false
	state.points -= cost
	state.roles[i][kind] += 1
	return true

# Ticks until the next action by a role whose work can change what the idle simulation does.
func _ticks_until_role_action(offline: bool) -> int:
	var ticks = 1 << 30
	for i in Data.ROLES.size():
		if not role_active(i, offline) or state.cash < role_wage(i):
			continue
		var role: Dictionary = state.roles[i]
		var wait = int(ceil(role_interval(i) - role.timer))
		if role.eating:
			wait += int(ceil(role.left))
		ticks = mini(ticks, maxi(1, wait))
	return ticks

func _advance_roles(ticks: int, offline: bool) -> void:
	trainer_working = false
	for i in Data.ROLES.size():
		if role_active(i, offline):
			_advance_role(i, ticks)

# Office staff are paid every second after the crew. If the wage cannot be met they do not work.
func _advance_role(i: int, ticks: int) -> void:
	var wage = role_wage(i)
	var role: Dictionary = state.roles[i]
	var until_retirement = maxi(1, int(ceil((retirement_age(role) - role.age) * Crew.AGE_YEAR_SECONDS - 1e-6)))
	var paid = mini(until_retirement, mini(ticks, int(floor(state.cash / wage + 1e-9))))
	if paid <= 0:
		return
	var paid_total = paid
	state.cash = maxf(0.0, state.cash - wage * paid)
	if not offline_report.is_empty():
		offline_report.payroll += wage * paid
	if Data.ROLES[i].id == "trainer" and not role.eating:
		trainer_working = true
	while paid > 0:
		if role.eating:
			var rest = mini(paid, maxi(1, int(ceil(role.left - 1e-9))))
			role.left -= rest
			paid -= rest
			if role.left <= 1e-9:
				role.eating = false
				role.left = 0.0
				role.clock = 0.0
			continue
		var interval = role_interval(i)
		var until_action = maxi(1, int(ceil(interval - role.timer - 1e-9)))
		var until_lunch = maxi(1, int(ceil(ROLE_WORK_SECONDS - role.clock - 1e-9)))
		var step = mini(paid, mini(until_action, until_lunch))
		role.timer += step
		role.clock += step
		paid -= step
		if role.timer >= interval - 1e-9:
			role.timer = 0.0
			acting_role = i
			_role_act(i)
			acting_role = -1
		if Data.ROLES[i].id == "hr":
			_step_hr_automation(step)
		elif Data.ROLES[i].id == "property":
			acting_role = i
			_step_property_automation(step)
			acting_role = -1
		if role.clock >= ROLE_WORK_SECONDS - 1e-9:
			role.eating = true
			role.left = lunch_length(i)
	role.age += paid_total / Crew.AGE_YEAR_SECONDS
	if role.age >= retirement_age(role) - 1e-9:
		role.age = retirement_age(role)
		_retire_role(i)

func _retire_role(i: int) -> void:
	var role: Dictionary = state.roles[i]
	role.employed = false
	var found = []
	found.resize(Data.FINDS.size())
	found.fill(0)
	_queue_retirement({"office": true, "name": Data.ROLES[i].name, "title": Data.ROLES[i].name, "age": role.age, "years": maxf(0.0, (role.age - role.start_age) * Crew.AGE_YEAR_SECONDS / Crew.YEAR_SECONDS), "searches": 0, "found": found, "value": 0.0})
	if Data.ROLES[i].id == "trainer":
		for person in state.people:
			person.training = false
	_role_changed = true
	if not offline_report.is_empty():
		offline_report.office_retired.append(Data.ROLES[i].name)

func _role_act(i: int) -> void:
	_role_acted = true
	match Data.ROLES[i].id:
		"seller":
			if sell_inventory() > 0.0:
				_role_changed = true
		"hr":
			refresh_candidates()
		"scheduler":
			state.rotation_round = (int(state.rotation_round) + 1) % 30000000
			_schedule()
		"property":
			if has_store("property_automation") and state.property_automation_on:
				_manage_properties()
		"analyst":
			_review_market(simulation_time)

func _manage_properties() -> void:
	for i in Data.SITES.size():
		var site: Dictionary = state.sites[i]
		if site.owned and site.searched >= Data.SITES[i].searches and site.investigation <= 0.0:
			if sell_site(i):
				state.replacement_sites[i] = true
				_role_changed = true
				_report_automation("Property manager sold exhausted %s." % Data.SITES[i].name)

func _property_plan_valid(plan: Dictionary) -> bool:
	if plan.is_empty():
		return false
	var i = int(plan.site)
	if state.sites[i].owned or state.earned < Data.SITES[i].unlock or state.cash < site_buy_price(i) or not has_vehicle_for(Data.SITES[i].location):
		return false
	if plan.kind == "replacement":
		return has_store("property_automation") and state.property_automation_on and state.replacement_sites[i]
	return has_store("property_development") and state.property_development_on and not state.replacement_sites[i]

func _step_property_automation(seconds: int) -> void:
	if not _property_plan_valid(state.property_plan):
		state.property_plan = {}
		for i in Data.SITES.size():
			var plan = {"kind": "replacement", "site": i, "remaining": AUTOMATION_DELAY}
			if _property_plan_valid(plan):
				state.property_plan = plan
				return
		for i in range(Data.SITES.size() - 1, -1, -1):
			var plan = {"kind": "new", "site": i, "remaining": AUTOMATION_DELAY}
			if _property_plan_valid(plan):
				state.property_plan = plan
				return
	if state.property_plan.is_empty():
		return
	state.property_plan.remaining = maxf(0.0, state.property_plan.remaining - seconds)
	if state.property_plan.remaining <= 0:
		var i = int(state.property_plan.site)
		if buy_site(i):
			_report_automation("Property manager bought %s." % Data.SITES[i].name)
			_role_changed = true
		state.property_plan = {}

func retirement_age(person: Dictionary) -> float:
	var base: float = person.retire_age
	var shares = float(state.shares[5])
	return base + maxf(0.0, 80.0 - base) * log(1.0 + shares) / log(100000001.0 + shares)

func _retire_due() -> int:
	var retired = 0
	for i in range(state.people.size() - 1, -1, -1):
		var person: Dictionary = state.people[i]
		if person.age < retirement_age(person):
			continue
		_queue_retirement(Crew.certificate(person))
		state.people.remove_at(i)
		retired += 1
		if not offline_report.is_empty():
			offline_report.retired += 1
	return retired

func _queue_retirement(certificate: Dictionary) -> void:
	state.retirements.append(certificate)
	if state.retirements.size() > MAX_RETIREMENTS:
		state.retirements.pop_front()

# With the scheduler, the best people take the best open sites, up to each site's maximum crew.
# A site that cannot reach its minimum crew is skipped, so remaining people move to lower sites.
func _schedule() -> void:
	if not state.scheduler_on:
		return
	var open = []
	for i in Data.SITES.size():
		if site_open(i) and state.sites[i].investigation <= 0.0:
			open.append(i)
	open.sort_custom(func(a, b): return Data.SITES[a].quality > Data.SITES[b].quality)
	var pool = state.people.duplicate()
	pool.sort_custom(func(a, b): return Crew.score(a) > Crew.score(b) or (Crew.score(a) == Crew.score(b) and a.id < b.id))
	var trainee = -1
	var can_rotate = open.is_empty()
	for site_id in open:
		if pool.size() - 1 >= Data.SITE_CREW[site_id][0]:
			can_rotate = true
	if state.training_rotation and role_active(role_index("trainer")) and not pool.is_empty() and can_rotate:
		var rotation = int(state.rotation_round / 30) % pool.size()
		trainee = int(pool[rotation].id)
		pool.remove_at(rotation)
	var plan = {}
	for site_id in open:
		var limits: Array = Data.SITE_CREW[site_id]
		if pool.size() < limits[0]:
			continue
		for _n in mini(limits[1], pool.size()):
			plan[int(pool.pop_front().id)] = site_id
	for person in state.people:
		var target = plan.get(int(person.id), -1)
		var training = int(person.id) == trainee
		if int(person.site) != target or person.training != training:
			person.site = target
			person.training = training
			person.progress = 0.0
			_role_changed = true

func _tick(offline: bool = false) -> void:
	_decay_refresh(1)
	for site in state.sites:
		var was_investigating: bool = site.investigation > 0.0
		site.investigation = maxf(0.0, site.investigation - 1.0)
		if was_investigating and site.investigation <= 0.0:
			site.police_report = "modern" if rng.randf() < 0.5 else "historic"
	# Staff are furloughed for a second if the company cannot meet payroll.
	var counts = crew_counts()
	var training_people: Array = []
	for person in state.people:
		var salary = worker_salary(person)
		if state.cash < salary:
			continue
		_pay_person(person, salary, 1)
		if person.lunch_left > 0.0:
			_rest(person, 1)
			continue
		if person.training:
			training_people.append(person)
			person.clock += 1.0
			if person.clock >= ROLE_WORK_SECONDS:
				person.lunch_left = searcher_lunch()
			continue
		var site_id = int(person.site)
		if site_id < 0 or state.sites[site_id].investigation > 0.0 or not site_open(site_id) or not site_staffed(site_id, counts):
			continue
		var duration = worker_duration(person)
		person.progress = minf(person.progress, duration) + 1.0
		var searches = 0
		while searches < 2 and person.progress >= duration and site_open(site_id) and state.sites[site_id].investigation <= 0.0:
			person.progress -= duration
			_search(person, site_id, offline)
			searches += 1
		if not site_open(site_id) or state.sites[site_id].investigation > 0.0:
			person.progress = 0.0
		person.clock += 1.0
		if person.clock >= ROLE_WORK_SECONDS:
			person.lunch_left = searcher_lunch()
	_advance_roles(1, offline)
	if trainer_working:
		var trainer = state.roles[role_index("trainer")]
		for person in training_people:
			person.experience += (TRAINING_MULTIPLIER - 1.0 + TRAINING_UPGRADE * trainer.speed) / Crew.YEAR_SECONDS
	_retire_due()

func worker_find_chance(person: Dictionary) -> float:
	return _upgraded_chance(Crew.find_base(person), 0.95, 0.04 * state.upgrades[0] + (BOOST_FIND if person.boost_left > 0.0 else 0.0))

func worker_rare_chance(person: Dictionary) -> float:
	return _upgraded_chance(Crew.rare_base(person), 0.9, 0.03 * state.upgrades[1])

func _upgraded_chance(base: float, limit: float, bonus: float) -> float:
	var gap = (limit - base) * CHANCE_UPGRADE_FRACTION
	if gap <= 0.0 or bonus <= 0.0:
		return base
	return base + gap * bonus / (gap + bonus)

func worker_duration(person: Dictionary) -> float:
	var base = maxf(MIN_SEARCH_SECONDS, Crew.seconds_base(person))
	var strength = 1.0 + 0.1 * state.upgrades[3] + Data.STOCKS[2].bonus * log(1.0 + float(state.shares[2])) / log(2.0)
	if person.boost_left > 0.0:
		strength *= BOOST_SPEED
	return MIN_SEARCH_SECONDS + (base - MIN_SEARCH_SECONDS) / strength

func _search(person: Dictionary, site_id: int, offline: bool = false) -> void:
	var site: Dictionary = state.sites[site_id]
	if site.searched >= Data.SITES[site_id].searches:
		return
	site.searched += 1
	person.searches += 1
	if offline:
		offline_report.searches += 1
	if site.searched == Data.SITES[site_id].searches and not state.completed_sites[site_id]:
		state.completed_sites[site_id] = true
		var bonus = completion_bonus(site_id)
		state.cash += bonus
		if offline:
			offline_report.bonus += bonus
	if rng.randf() >= worker_find_chance(person):
		return
	var pool: String = Data.SITES[site_id].pool
	if pool == "earth" and rng.randf() < 0.025:
		site.investigation = INVESTIGATION_SECONDS
		site.investigation_species = ""
		site.human_finds += 1
		if offline:
			offline_report.human_finds += 1
		site.police_report = ""
		return
	if pool == "dinosaur" and rng.randf() < 0.015:
		site.investigation = INVESTIGATION_SECONDS
		site.investigation_species = Data.DINOSAURS[rng.randi_range(0, Data.DINOSAURS.size() - 1)]
		site.human_finds += 1
		if offline:
			offline_report.human_finds += 1
		site.police_report = ""
		return
	for i in Data.MYTHICAL.size():
		if Data.MYTHICAL[i].site != site_id or state.mythical_found[i]:
			continue
		if rng.randf() < mythical_chance(person):
			state.mythical_found[i] = true
			if not state.mythical_discovered[i]:
				state.mythical_discovered[i] = true
				state.pending_mythical.append(i)
			var value = Data.MYTHICAL[i].value * Data.SITES[site_id].quality * (1.0 + 0.2 * state.upgrades[2]) * portfolio_multiplier() * skill_value_multiplier(person)
			state.mythical_inventory[i] += value
			person.found_value += value
			person.review_value += value
			if offline:
				offline_report.mythical.append(i)
			return
	var rare = rng.randf() < worker_rare_chance(person)
	var total = 0
	for item in Data.FINDS:
		if item.rare == rare and pool in item.pools:
			total += item.weight
	var roll = rng.randi_range(1, total)
	for i in Data.FINDS.size():
		var item: Dictionary = Data.FINDS[i]
		if item.rare != rare or pool not in item.pools:
			continue
		roll -= item.weight
		if roll <= 0:
			site.finds[i] += 1
			var value = find_value(i, site_id) * skill_value_multiplier(person)
			person.found[i] += 1
			person.found_value += value
			person.review_value += value
			if not state.discovered[i]:
				state.discovered[i] = true
				state.pending_discoveries.append(i)
			if offline:
				offline_report.finds[i] += 1
			# Store the value at discovery, so changing sites cannot alter it.
			state.inventory[i] += value
			return

func skill_value_multiplier(person: Dictionary) -> float:
	return 1.0 + 0.1 * (person.start_find + person.start_rare) + 0.01 * person.growth * person.experience

func mythical_chance(person: Dictionary) -> float:
	return MYTHICAL_CHANCE * (1.0 + minf(0.25, person.growth * person.experience / 200.0))

func find_value(find_id: int, site_id: int) -> float:
	return Data.FINDS[find_id].value * Data.SITES[site_id].quality * (1.0 + 0.2 * state.upgrades[2]) * portfolio_multiplier()

func portfolio_multiplier() -> float:
	var multiplier = 1.0
	for i in Data.STOCKS.size():
		if Data.STOCKS[i].effect == "value":
			multiplier += state.shares[i] * Data.STOCKS[i].bonus
	return multiplier

func credit(amount: float) -> void:
	state.cash += amount
	state.earned += amount

func sell_inventory() -> float:
	var total = 0.0
	for i in state.inventory.size():
		total += state.inventory[i]
		state.inventory[i] = 0
	for i in state.mythical_inventory.size():
		total += state.mythical_inventory[i]
		state.mythical_inventory[i] = 0
	credit(total)
	return total

func buy_site(i: int) -> bool:
	if i < 0 or i >= Data.SITES.size() or state.sites[i].owned:
		return false
	var info: Dictionary = Data.SITES[i]
	var price = site_buy_price(i)
	if state.earned < info.unlock or state.cash < price or not has_vehicle_for(info.location):
		return false
	state.cash -= price
	state.sites[i] = _new_site(true)
	state.replacement_sites[i] = false
	state.site_purchases[i] += 1
	return true

func sell_site(i: int) -> bool:
	if i < 0 or i >= Data.SITES.size() or not state.sites[i].owned or state.sites[i].investigation > 0:
		return false
	state.cash += site_sale_value(i)
	state.sites[i].owned = false
	for person in state.people:
		if person.site == i:
			person.site = -1
			person.progress = 0.0
	return true

func site_sale_value(i: int) -> float:
	var bonus = 1.1 if property_manager_working() else 1.0
	return site_base_price(i) * 0.25 * (1.0 - float(state.sites[i].searched) / Data.SITES[i].searches) * bonus

func site_base_price(i: int) -> float:
	return Data.SITES[i].price * (2.0 if Data.SITES[i].pool != "earth" else 1.0) * sqrt(1.0 + state.companies)

func property_manager_working() -> bool:
	var i = role_index("property")
	return role_active(i) and not state.roles[i].eating and (acting_role == i or state.cash >= role_wage(i))

func site_buy_price(i: int) -> float:
	return snappedf(site_base_price(i) * (1.0 + 0.05 * state.site_purchases[i]) * (0.9 if property_manager_working() else 1.0), 0.01)

func has_vehicle_for(location: String) -> bool:
	if location == "Earth":
		return true
	for i in Data.VEHICLES.size():
		if Data.VEHICLES[i].location == location:
			return state.vehicles[i]
	return false

func buy_vehicle(i: int) -> bool:
	if i < 0 or i >= Data.VEHICLES.size() or state.vehicles[i]:
		return false
	var vehicle: Dictionary = Data.VEHICLES[i]
	if state.cash < vehicle.price or (vehicle.has("licence") and not has_store(vehicle.licence)):
		return false
	state.cash -= vehicle.price
	state.vehicles[i] = true
	return true

func completion_bonus(i: int) -> float:
	return 100.0 + site_base_price(i) * 0.25

func staff_capacity() -> int:
	return BASE_STAFF_CAPACITY + int(state.office)

func find_person(person_id: int) -> Dictionary:
	for person in state.people:
		if int(person.id) == person_id:
			return person
	return {}

func has_store(id: String) -> bool:
	for i in Data.STORE.size():
		if Data.STORE[i].id == id:
			return state.store[i]
	return false

func buy_store(i: int) -> bool:
	if i < 0 or i >= Data.STORE.size() or state.store[i] or state.points < Data.STORE[i].cost:
		return false
	state.points -= Data.STORE[i].cost
	state.store[i] = true
	var role = role_index(Data.STORE[i].id)
	if role >= 0:
		_employ_role(role)
	if Data.STORE[i].id == "hr":
		refresh_candidates()
	return true

# Standard agency hire: predictable ability, available to everyone.
func hire_agency(tier: int) -> bool:
	if tier < 0 or tier >= Data.STAFF.size() or state.people.size() >= staff_capacity() or state.cash < Data.STAFF[tier].hire:
		return false
	state.cash -= Data.STAFF[tier].hire
	_add_person(Crew.agency_person(rng, 0, tier))
	return true

func hire_candidate(person_id: int) -> bool:
	if not role_active(role_index("hr")) or state.people.size() >= staff_capacity():
		return false
	for i in state.candidates.size():
		var candidate: Dictionary = state.candidates[i]
		if int(candidate.id) != person_id or state.cash < candidate.hire:
			continue
		state.cash -= candidate.hire
		state.candidates.remove_at(i)
		candidate.erase("hire")
		state.people.append(candidate)
		return true
	return false

func refresh_candidates() -> void:
	state.candidates = []
	for _i in CANDIDATE_COUNT:
		state.candidates.append(Crew.random_candidate(rng, state.next_person_id))
		state.next_person_id += 1
	state.roles[role_index("hr")].timer = 0.0

func buy_refresh() -> bool:
	var cost = refresh_cost()
	if not role_active(role_index("hr")) or state.refresh_level >= 400 or state.cash < cost:
		return false
	state.cash -= cost
	state.refresh_level += 1
	state.refresh_decay = 0.0
	refresh_candidates()
	return true

func refresh_cost() -> float:
	return REFRESH_COST * pow(5.0, state.refresh_level)

func _decay_refresh(seconds: float) -> void:
	if state.refresh_level <= 0:
		state.refresh_decay = 0.0
		return
	state.refresh_decay += seconds
	while state.refresh_decay >= REFRESH_DECAY_SECONDS and state.refresh_level > 0:
		state.refresh_level -= 1
		state.refresh_decay -= REFRESH_DECAY_SECONDS
	if state.refresh_level == 0:
		state.refresh_decay = 0.0

func _dig_staff_target() -> int:
	var total = 0
	for i in Data.SITES.size():
		if site_open(i):
			total += Data.SITE_CREW[i][1]
	return mini(total, staff_capacity())

func _hr_needs_hire() -> bool:
	var available = 0
	for person in state.people:
		if not person.training:
			available += 1
	return state.people.size() < staff_capacity() and available < _dig_staff_target()

func _hr_hiring_enabled() -> bool:
	return has_store("auto_hire") and state.auto_hire_on and _hr_needs_hire()

func _find_candidate(person_id: int) -> Dictionary:
	for candidate in state.candidates:
		if int(candidate.id) == person_id:
			return candidate
	return {}

func _hr_plan_valid(plan: Dictionary) -> bool:
	if plan.is_empty():
		return false
	var candidate = _find_candidate(int(plan.candidate))
	if candidate.is_empty() or candidate.hire > state.cash:
		return false
	var target = _dig_staff_target()
	if plan.kind == "hire":
		return _hr_hiring_enabled()
	var person = find_person(int(plan.person))
	return has_store("auto_replace") and state.auto_replace_on and target > 0 and not _hr_hiring_enabled() and not person.is_empty() and not person.training and person.age < retirement_age(person) and candidate.hire <= state.cash * 0.5 and Crew.score(candidate) >= 1.5 * Crew.score(person)

func _step_hr_automation(seconds: int) -> void:
	if not _hr_plan_valid(state.hr_plan):
		state.hr_plan = {}
		var target = _dig_staff_target()
		var weakest: Dictionary = {}
		if target > 0 and not _hr_hiring_enabled():
			for person in state.people:
				if not person.training and person.age < retirement_age(person) and (weakest.is_empty() or Crew.score(person) < Crew.score(weakest)):
					weakest = person
		var best: Dictionary = {}
		var kind = "replace" if not weakest.is_empty() else "hire"
		for candidate in state.candidates:
			var plan = {"kind": kind, "candidate": candidate.id, "person": weakest.id if kind == "replace" else -1, "remaining": AUTOMATION_DELAY}
			if _hr_plan_valid(plan) and (best.is_empty() or Crew.score(candidate) > Crew.score(best)):
				best = candidate
		if not best.is_empty():
			state.hr_plan = {"kind": kind, "candidate": best.id, "person": weakest.id if kind == "replace" else -1, "remaining": AUTOMATION_DELAY}
		return
	state.hr_plan.remaining = maxf(0.0, state.hr_plan.remaining - seconds)
	if state.hr_plan.remaining > 0:
		return
	var candidate = _find_candidate(int(state.hr_plan.candidate))
	if state.hr_plan.kind == "hire":
		var name: String = candidate.name
		if hire_candidate(int(candidate.id)):
			_assign_automatic_hire(candidate)
			_report_automation("HR hired %s." % name)
			_role_changed = true
	else:
		var person = find_person(int(state.hr_plan.person))
		var old_name: String = person.name
		var new_name: String = candidate.name
		state.cash -= candidate.hire
		state.candidates.erase(candidate)
		candidate.erase("hire")
		candidate.site = person.site
		candidate.training = person.training
		state.people[state.people.find(person)] = candidate
		_report_automation("HR replaced %s with %s." % [old_name, new_name])
		_role_changed = true
	state.hr_plan = {}

func _assign_automatic_hire(person: Dictionary) -> void:
	var best = -1
	var counts = crew_counts()
	for i in Data.SITES.size():
		if site_open(i) and state.sites[i].investigation <= 0 and counts[i] < Data.SITE_CREW[i][1] and (best < 0 or Data.SITES[i].quality > Data.SITES[best].quality):
			best = i
	if best >= 0:
		assign(int(person.id), best)

func _report_automation(text: String) -> void:
	if offline_report.is_empty():
		automation_message = text
	else:
		offline_report.automation_total += 1
		if offline_report.automation.size() < 30:
			offline_report.automation.append(text)

func rehire_cost(i: int) -> int:
	for item in Data.STORE:
		if item.id == Data.ROLES[i].id:
			return maxi(1, int(ceil(item.cost * 0.2)))
	return 0

func rehire_role(i: int) -> bool:
	if i < 0 or i >= Data.ROLES.size() or not has_store(Data.ROLES[i].id) or state.roles[i].employed:
		return false
	var cost = rehire_cost(i)
	if state.points < cost:
		return false
	state.points -= cost
	_employ_role(i)
	return true

func _employ_role(i: int) -> void:
	var role: Dictionary = state.roles[i]
	role.employed = true
	role.age = Crew.random_start_age(rng)
	role.start_age = role.age
	role.retire_age = Crew.random_retire_age(rng)
	role.timer = 0.0
	role.clock = 0.0
	role.eating = false
	role.left = 0.0

func negotiation_cost() -> float:
	return 600.0 * pow(3.0, state.negotiation)

func buy_negotiation() -> bool:
	if not role_active(role_index("hr")) or state.negotiation >= MAX_NEGOTIATION or state.cash < negotiation_cost():
		return false
	state.cash -= negotiation_cost()
	state.negotiation += 1
	return true

func buy_aptitude() -> bool:
	if not role_active(role_index("hr")) or state.aptitude or state.cash < APTITUDE_COST:
		return false
	state.cash -= APTITUDE_COST
	state.aptitude = true
	return true

func office_cost() -> float:
	return 1000.0 * pow(2.0, state.office)

func buy_office() -> bool:
	if not role_active(role_index("hr")) or state.office >= MAX_OFFICE or state.cash < office_cost():
		return false
	state.cash -= office_cost()
	state.office += 1
	return true

func fire(person_id: int) -> bool:
	for i in state.people.size():
		if int(state.people[i].id) == person_id:
			state.people.remove_at(i)
			return true
	return false

func assign(person_id: int, site_id: int) -> bool:
	var person = find_person(person_id)
	if person.is_empty():
		return false
	if site_id != -1:
		if site_id < 0 or site_id >= Data.SITES.size() or not state.sites[site_id].owned:
			return false
		if int(person.site) != site_id and crew_counts()[site_id] >= Data.SITE_CREW[site_id][1]:
			return false
	person.site = site_id
	person.training = false
	person.progress = 0.0
	return true

func assign_training(person_id: int) -> bool:
	var person = find_person(person_id)
	if person.is_empty() or not role_active(role_index("trainer")):
		return false
	person.site = -1
	person.training = true
	person.progress = 0.0
	return true

func upgrade_cost(i: int) -> float:
	return ceil(Data.UPGRADES[i].base * pow(1.8, state.upgrades[i]))

func buy_upgrade(i: int) -> bool:
	if i < 0 or i >= Data.UPGRADES.size():
		return false
	var cost = upgrade_cost(i)
	if not is_finite(cost) or state.cash < cost:
		return false
	state.cash -= cost
	state.upgrades[i] += 1
	return true

func buy_all_upgrades() -> int:
	if not has_store("buy_all"):
		return 0
	var purchased = 0
	while true:
		var cheapest = -1
		var lowest_cost = INF
		for i in Data.UPGRADES.size():
			var cost = upgrade_cost(i)
			if is_finite(cost) and cost <= state.cash and cost < lowest_cost:
				cheapest = i
				lowest_cost = cost
		if cheapest < 0:
			return purchased
		buy_upgrade(cheapest)
		purchased += 1
	return purchased

func prestige_reward() -> int:
	return int(floor(sqrt(state.earned / 1000.0)))

func prestige() -> bool:
	var reward = prestige_reward()
	if reward < 1:
		return false
	var carried = {}
	var old_roles = state.roles.duplicate(true)
	for key in PERSISTENT_KEYS:
		carried[key] = state[key].duplicate(true) if state[key] is Array or state[key] is Dictionary else state[key]
	new_game(int(state.points) + reward, state.shares, int(state.companies) + 1)
	for key in carried:
		state[key] = carried[key]
	for i in Data.ROLES.size():
		for key in ["employed", "age", "retire_age", "start_age"]:
			state.roles[i][key] = old_roles[i][key]
	if has_store("hr"):
		refresh_candidates()
	return true

func busk() -> int:
	if state.cash >= 1.0:
		return 0
	for value in state.inventory:
		if value > 0:
			return 0
	for value in state.mythical_inventory:
		if value > 0:
			return 0
	var amount = rng.randi_range(150, 300)
	state.cash += amount
	return amount

func stock_price(i: int, timestamp: float) -> int:
	return maxi(1, int(round(Data.STOCKS[i].base * (1.0 + 0.35 * sin(timestamp / 300.0 + i * 2.0)))))

func _review_market(timestamp: float) -> void:
	for i in Data.STOCKS.size():
		state.analyst_previous_prices[i] = state.analyst_prices[i]
		state.analyst_prices[i] = stock_price(i, timestamp)

func trade_stock(i: int, buying: bool, timestamp: float, quantity: int = 1) -> bool:
	if i < 0 or i >= Data.STOCKS.size():
		return false
	var price = stock_price(i, timestamp)
	if quantity == 0:
		quantity = int(state.points / price) if buying else int(state.shares[i])
	if quantity < 1:
		return false
	if buying:
		if state.points < price * quantity:
			return false
		state.points -= price * quantity
		state.shares[i] += quantity
		state.share_costs[i] += price * quantity
	else:
		if state.shares[i] < quantity:
			return false
		var unknown_sold = mini(quantity, int(state.unknown_shares[i]))
		var known_sold = quantity - unknown_sold
		var known_owned = int(state.shares[i]) - int(state.unknown_shares[i])
		if known_sold > 0:
			if known_sold == known_owned:
				state.share_costs[i] = 0.0
			else:
				state.share_costs[i] *= float(known_owned - known_sold) / known_owned
		state.unknown_shares[i] -= unknown_sold
		state.shares[i] -= quantity
		state.points += price * quantity
		if Data.STOCKS[i].effect == "retirement":
			_retire_due()
			for role_id in Data.ROLES.size():
				var role: Dictionary = state.roles[role_id]
				if role.employed and role.age >= retirement_age(role):
					_retire_role(role_id)
	return true

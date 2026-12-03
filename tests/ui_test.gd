extends SceneTree

var failures = 0

func _initialize() -> void:
	if OS.get_environment("BONE_IDLE_UI_TEST") != "1" or not OS.get_environment("XDG_DATA_HOME").is_absolute_path() or FileAccess.file_exists("user://bone_idle_save.json"):
		printerr("UI tests require BONE_IDLE_UI_TEST=1 and a fresh isolated XDG_DATA_HOME; refusing to overwrite an existing save.")
		quit(1)
		return
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + description)

func _run() -> void:
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for tab in ["Sites", "Crew", "Office", "Finds", "Upgrades", "Company", "Settings"]:
		ui._switch_tab(tab)
		check(ui.content.get_child_count() > 0, tab + " tab renders")
	await test_touch_scroll(ui)
	ui.game.state.cash = 1000.0
	ui._hire_agency(1)
	ui._assign(int(ui.game.state.people[1].id), 0)
	check(ui.game.state.people.size() == 2 and ui.game.state.people[1].site == 0, "UI hires and assigns a worker")
	ui._assign_training(int(ui.game.state.people[1].id))
	check(ui.game.state.people[1].training and ui.game.state.people[1].site == -1, "UI assigns training")
	ui._switch_tab("Crew")
	ui._assign(int(ui.game.state.people[1].id), 0)
	ui._upgrade(0)
	check(ui.game.state.upgrades[0] == 1, "UI buys upgrade")
	ui.game.state.earned = 4000.0
	ui._prestige()
	check(ui.game.state.companies == 1, "UI sells company")
	ui.game.state.points = 10
	ui._trade(0, true)
	check(ui.game.state.shares[0] == 1, "UI buys stock")
	var saved = preload("res://scripts/game.gd").new()
	check(saved.load_game(), "UI save loads")
	check(saved.state.companies == 1 and saved.state.shares[0] == 1, "UI actions persist")
	test_analyst_display(ui)
	test_number_display(ui)
	test_automation_controls(ui)
	ui.game.state.discovered[0] = true
	ui.game.state.pending_discoveries.append(0)
	ui._save()
	var pending = preload("res://scripts/game.gd").new()
	check(pending.load_game() and pending.state.pending_discoveries.size() == 1 and int(pending.state.pending_discoveries[0]) == 0, "unconfirmed discoveries persist")
	ui._show_next_notice()
	check(ui.notice_open and ui.notice_panel.visible, "discovery opens a non-modal confirmation")
	ui._switch_tab("Crew")
	check(ui.tab == "Crew", "game controls remain usable while confirmation is open")
	ui._confirm_notice("discovery")
	check(ui.game.state.pending_discoveries.is_empty(), "confirming removes discovery from queue")
	check(pending.load_game() and pending.state.pending_discoveries.is_empty(), "confirmation persists")
	ui.game.state.points = 100
	ui._buy_store(0)
	ui._buy_store(1)
	for tab in ["Crew", "Office", "Company"]:
		ui._switch_tab(tab)
		check(ui.content.get_child_count() > 0, tab + " tab renders with HR and scheduler")
	ui.game.state.cash = 100000.0
	ui._hire_candidate(int(ui.game.state.candidates[0].id))
	check(ui.game.state.people.size() == 2, "UI hires an HR candidate")
	ui.game.state.retirements.append(preload("res://scripts/crew.gd").certificate(ui.game.state.people[0]))
	ui._show_next_notice()
	check(ui.notice_open, "retirement opens a certificate")
	ui._confirm_notice("retirement")
	check(ui.game.state.retirements.is_empty(), "confirming removes the certificate")
	test_fake_ad(ui)
	test_backup(ui)
	test_v2_save(saved)
	test_v5_save(saved)
	test_v4_save(saved)
	test_legacy_save(saved)
	test_v7_save(saved)
	test_v8_save(saved)
	test_v9_save(saved)
	test_v10_save(saved)
	ui.queue_free()
	test_blocked_save_recovery()
	if failures == 0:
		print("All Bone Idle UI tests passed.")
	quit(1 if failures else 0)

func test_touch_scroll(ui) -> void:
	var original_touch = Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	root.size = Vector2i(480, 854)
	ui.game.state.cash = 1000
	ui._switch_tab("Upgrades")
	await process_frame
	await process_frame
	var button: Button = ui.content.get_child(1).get_child(0).get_child(2)
	var point = button.get_global_rect().get_center()
	var down = InputEventMouseButton.new()
	down.position = point
	down.global_position = point
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	var motion = InputEventMouseMotion.new()
	motion.position = point + Vector2(0, -80)
	motion.global_position = motion.position
	motion.relative = Vector2(0, -80)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await process_frame
	check(ui.scroll.scroll_vertical > 0 and ui.touch_scrolling, "dragging an upgrade button scrolls the content")
	var up = InputEventMouseButton.new()
	up.position = motion.position
	up.global_position = up.position
	up.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(up)
	check(ui.game.state.upgrades[0] == 0, "scrolling from a button does not activate it")
	Input.emulate_touch_from_mouse = original_touch

func test_fake_ad(ui) -> void:
	var before: Dictionary = ui.game.state.duplicate(true)
	ui._preview_fake_ad()
	var ad = ui.get_child(ui.get_child_count() - 1)
	check(ad.seconds_left >= 3.0 and ad.seconds_left <= 5.0, "fake ad waits 3-5 seconds")
	check(not ad.close_button.visible, "fake ad cannot be closed immediately")
	ad._process(2.9)
	check(not ad.close_button.visible, "fake ad remains open before three seconds")
	ad._process(2.1)
	check(ad.close_button.visible and ad.seconds_left == 0.0, "fake ad reveals the close button by five seconds")
	check(ad.close_button.position.x >= 0 and ad.close_button.position.y >= 0 and ad.close_button.position.x + ad.close_button.size.x <= ad.size.x and ad.close_button.position.y + ad.close_button.size.y <= ad.size.y, "close button stays on screen")
	ad.close_button.pressed.emit()
	check(ad.is_queued_for_deletion(), "fake ad button closes the ad")
	check(ui.game.state == before, "fake ad gives no reward or other game changes")

func test_blocked_save_recovery() -> void:
	var game_script = preload("res://scripts/game.gd")
	var file = FileAccess.open(game_script.SAVE_PATH, FileAccess.WRITE)
	file.store_string("unreadable save")
	file.close()
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	check(ui.save_blocked, "unreadable save blocks automatic saving")
	ui.game.state.cash = 4321
	ui._overwrite_blocked_save()
	check(not ui.save_blocked, "confirmed overwrite unblocks saving")
	var game = game_script.new()
	check(game.load_game() and game.state.cash == 4321, "current session is saved persistently")
	var directory = DirAccess.open("user://")
	var preserved = false
	for name in directory.get_files():
		if name.begins_with("bone_idle_unreadable_") and FileAccess.get_file_as_string("user://" + name) == "unreadable save":
			preserved = true
	check(preserved, "unreadable original is preserved")
	ui.queue_free()

func test_v7_save(game) -> void:
	var old = game.state.duplicate(true)
	_to_v7(old)
	old.version = 7
	old.people[0].review_value = 34588050888.3
	var file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check(game.load_game(), "version 7 save with high review value loads")
	check(game.state.people[0].review_value == old.people[0].review_value and game.state.shares.size() == 3 and game.has_store("buy_all"), "migration preserves progress and existing buy-all access")

func test_v8_save(game) -> void:
	var old = game.state.duplicate(true)
	old.version = 8
	old.store.resize(8)
	old.store[4] = true
	old.roles.resize(5)
	old.roles[3].speed = 2
	for role in old.roles:
		for key in ["employed", "age", "retire_age"]:
			role.erase(key)
	for person in old.people + old.candidates:
		person.erase("training")
	var file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check(game.load_game() and game._valid_save(game.state), "version 8 save migrates to a valid current version")
	check(game.has_store("property_automation") and game.state.roles[3].employed and game.state.roles[3].speed == 2, "existing manager keeps automation, employment and upgrades")
	check(not game.state.people[0].training and game.state.mythical_found.size() == preload("res://scripts/game_data.gd").MYTHICAL.size(), "migration initializes training and mythical finds")

func test_v9_save(game) -> void:
	var old = game.state.duplicate(true)
	old.version = 9
	old.store.resize(11)
	old.shares[0] = 3
	for key in ["share_costs", "unknown_shares", "analyst_previous_prices"]:
		old.erase(key)
	var file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check(game.load_game() and game._valid_save(game.state), "version 9 save migrates")
	check(game.state.shares[0] == 3 and game.state.unknown_shares[0] == 3 and game.state.share_costs[0] == 0, "existing shares retain unknown purchase prices")
	check(game.save_game() and game.load_game() and game.state.unknown_shares[0] == 3, "unknown purchase prices persist after reload")

func test_v10_save(game) -> void:
	var old = game.state.duplicate(true)
	old.version = 10
	old.store.resize(11)
	old.store[9] = true
	for key in ["number_format", "auto_hire_on", "auto_replace_on", "property_automation_on", "property_development_on", "hr_plan", "property_plan"]:
		old.erase(key)
	var file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check(game.load_game() and game._valid_save(game.state), "version 10 save migrates")
	check(game.has_store("auto_hire") and not game.has_store("auto_replace") and not game.has_store("property_development") and game.state.number_format == "full", "existing licences remain and new paid options start locked")
	check(game.state.hr_plan.is_empty() and game.state.property_plan.is_empty(), "migration initializes empty plans")

func test_number_display(ui) -> void:
	var original: Dictionary = ui.game.state.duplicate(true)
	ui._set_number_format("abbreviated")
	check(ui.money(1234.56) == "$1.23K" and ui.money(1000000000) == "$1.00B" and ui.format_number(999999) == "1.00M", "abbreviated amounts use thousand-based suffixes and round across boundaries")
	check(ui.money(-1500000) == "-$1.50M", "abbreviated negative currency keeps its sign")
	ui.game.state.cash = 1000000
	ui.game.state.points = 1000000
	ui._refresh()
	check("CASH $1.00M" in ui.cash_label.text and "REPUTATION 1.00M" in ui.cash_label.text, "selected format applies to the cash and reputation header")
	ui._set_number_format("scientific")
	check(ui.format_number(1000000) == "1.00e6" and ui.money(-1200) == "-$1.20e3", "scientific notation formats large numbers")
	ui.game.state.earned = 1000
	check(ui.game.prestige() and ui.game.state.number_format == "scientific", "number display preference survives company sale")
	ui._set_number_format("full")
	check(ui.money(1234.56) == "$1234.56", "full format retains exact currency presentation")
	ui.game.state = original

func test_automation_controls(ui) -> void:
	var original: Dictionary = ui.game.state.duplicate(true)
	ui.game.state.points = 100
	ui.game.rng.seed = 1234
	ui.game.buy_store(0)
	ui.game.buy_store(9)
	ui.game.state.cash = 100000
	ui.game.advance(1)
	check(not ui.game.state.hr_plan.is_empty() and "HR plans to hire" in ui._pending_automation_text(), "pending recruitment is visible before spending")
	ui._save()
	var reloaded = preload("res://scripts/game.gd").new()
	check(reloaded.load_game(), "save with pending action loads: " + reloaded.last_error)
	check(reloaded.state.hr_plan.kind == ui.game.state.hr_plan.kind and int(reloaded.state.hr_plan.candidate) == int(ui.game.state.hr_plan.candidate) and is_equal_approx(reloaded.state.hr_plan.remaining, ui.game.state.hr_plan.remaining), "pending action persists through save and load")
	ui._toggle_automation("auto_hire_on")
	check(not ui.game.state.auto_hire_on and ui.game.state.hr_plan.is_empty(), "disabling recruitment cancels the pending action")
	check(reloaded.load_game() and reloaded.state.hr_plan.is_empty() and not reloaded.state.auto_hire_on, "cancellation persists immediately")
	ui.game.state = original

func test_analyst_display(ui) -> void:
	var original: Dictionary = ui.game.state.duplicate(true)
	ui.game.state.store[7] = true
	ui.game.state.shares[0] = 1
	ui.game.state.unknown_shares[0] = 0
	ui.game.state.share_costs[0] = ui.game.stock_price(0, Time.get_unix_time_from_system()) + 1
	ui.game.state.analyst_previous_prices[0] = 6
	ui.game.state.analyst_prices[0] = 5
	ui._switch_tab("Company")
	var text: String = ui.content.get_child(2).get_child(0).get_child(1).text
	check("down 1 (6 to 5)" in text and "loss 1.00 reputation" in text, "analyst shows movement and estimated loss")
	ui.game.state.share_costs[0] = ui.game.stock_price(0, Time.get_unix_time_from_system()) - 1
	ui.game.state.analyst_previous_prices[0] = 5
	ui.game.state.analyst_prices[0] = 6
	ui._switch_tab("Company")
	text = ui.content.get_child(2).get_child(0).get_child(1).text
	check("up 1 (5 to 6)" in text and "profit 1.00 reputation" in text, "analyst shows price increases and estimated profit")
	ui.game.state.unknown_shares[0] = 1
	ui.game.state.share_costs[0] = 0
	ui._switch_tab("Company")
	text = ui.content.get_child(2).get_child(0).get_child(1).text
	check("Purchase price unknown" in text and "total profit or loss is unknown" in text, "analyst does not invent older purchase prices")
	ui.game.state = original

func test_backup(ui) -> void:
	var backup_path = "user://test_backup.json"
	ui.game.state.cash = 1234.0
	check(ui.game.export_backup(backup_path), "backup exports")
	ui.game.state.cash = 999.0
	ui._save()
	check(not ui.game.export_backup(ui.game.SAVE_PATH), "export cannot overwrite active save")
	var bad = FileAccess.open("user://invalid_backup.json", FileAccess.WRITE)
	bad.store_string("{invalid")
	bad.close()
	check(not ui.game.restore_backup("user://invalid_backup.json"), "invalid backup rejected")
	check(ui.game.state.cash == 999.0, "invalid backup leaves current game intact")
	var reloaded = ui.game.get_script().new()
	check(reloaded.load_game() and reloaded.state.cash == 999.0, "invalid backup leaves saved game intact")
	ui.save_blocked = true
	ui.backup_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	ui._backup_file_selected(backup_path)
	check(not ui.save_blocked and ui.game.state.cash == 1234.0, "valid restore replaces game and unblocks saving")
	check(reloaded.load_game() and reloaded.state.cash == 1234.0, "restore persists immediately")
	check(not ui.game.restore_backup("user://missing_backup.json"), "missing backup rejected")
	check(reloaded.load_game() and reloaded.state.cash == 1234.0, "missing backup leaves save intact")
	check(not ui.game.export_backup("user://missing_directory/backup.json"), "unwritable backup is reported")
	var legacy = ui.game.state.duplicate(true)
	legacy.version = 6
	_to_v7(legacy)
	_strip_people(legacy, [])
	var file = FileAccess.open("user://legacy_backup.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(ui.game.restore_backup("user://legacy_backup.json"), "older backup restores")
	check(reloaded.load_game() and reloaded.state.version == ui.game.SAVE_VERSION and reloaded.state.cash == 1234.0, "restored older backup migrates and persists")

func test_v2_save(game) -> void:
	var legacy = game.state.duplicate(true)
	legacy.version = 2
	legacy.erase("discovered")
	legacy.erase("pending_discoveries")
	legacy.erase("completed_sites")
	_to_v3(legacy)
	legacy.sites[0].finds[0] = 2
	var file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	check(file != null, "version 2 test save opens")
	if file == null:
		return
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(game.load_game(), "version 2 save migrates")
	check(game.state.discovered[0] and game._valid_save(game.state), "migration retains known discoveries")

func test_legacy_save(game) -> void:
	var legacy = game.state.duplicate(true)
	legacy.version = 1
	legacy.erase("discovered")
	legacy.erase("pending_discoveries")
	legacy.erase("completed_sites")
	_to_v3(legacy)
	legacy.sites.resize(game.LEGACY_SITE_COUNT)
	legacy.inventory.resize(game.LEGACY_FIND_COUNT)
	for site in legacy.sites:
		site.finds.resize(game.LEGACY_FIND_COUNT)
	legacy.sites[3].owned = true
	legacy.sites[3].finds[0] = 3
	legacy.sites[3].human_finds = 1
	legacy.sites[3].investigation = 10.0
	legacy.staff[0].site = 3
	legacy.staff[1].hired = true
	legacy.staff[1].site = 3
	legacy.staff[2].hired = true
	legacy.staff[2].site = 3
	legacy.staff[3].hired = true
	legacy.staff[3].site = 3
	legacy.inventory[0] = 42.0
	var file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	check(file != null, "legacy test save opens")
	if file == null:
		return
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(game.load_game(), "legacy save loads and migrates")
	check(game.state.version == game.SAVE_VERSION and game._valid_save(game.state), "migrated save validates")
	check(game.state.inventory[0] == 42 and game.state.sites[3].finds[0] == 3, "legacy inventory and historical finds remain")
	check(game.state.people.size() == 4 and game.state.people[0].site == 3 and game.state.sites[3].investigation == 10, "legacy assignment and investigation remain")
	check(game.crew_counts()[3] == 3 and game.state.people[3].site == -1, "migration trims crews over the site maximum")
	check(game.state.sites.size() == 7 and not game.state.sites[5].owned and game.state.inventory[7] == 0, "new sites and finds start empty")
	check(game.save_game(), "migrated save persists")
	var reloaded = game.get_script().new()
	check(reloaded.load_game() and reloaded.state.sites[3].finds[0] == 3 and reloaded.state.inventory[0] == 42, "migrated save reloads without losing data")

# Builds a version 3 save: fixed staff slots instead of people.
func _to_v3(legacy: Dictionary) -> void:
	_to_v7(legacy)
	legacy.auto_sell = true
	legacy.candidate_timer = 0.0
	legacy.store = [false, false]
	legacy.upgrades.pop_back()
	for key in ["roles", "people", "next_person_id", "candidates", "candidate_timer", "aptitude", "office", "scheduler_on", "retirements"]:
		legacy.erase(key)
	var data = preload("res://scripts/game_data.gd")
	legacy.staff = []
	for i in data.STAFF.size():
		legacy.staff.append({"hired": i == 0, "site": 0 if i == 0 else -1, "progress": 0.0})

func test_v4_save(game) -> void:
	var legacy = game.state.duplicate(true)
	legacy.version = 4
	_to_v7(legacy)
	legacy.erase("roles")
	legacy.upgrades.pop_back()
	_strip_people(legacy, ["clock", "lunch_left"])
	legacy.auto_sell = true
	legacy.candidate_timer = 30.0
	legacy.store = [true, false]
	var file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(game.load_game() and game._valid_save(game.state), "version 4 save migrates")
	check(game.state.store[0] and not game.state.store[1] and game.state.store[2] and game.state.upgrades.size() == 5 and game.state.people[0].lunch_left == 0.0 and game.state.roles.size() == preload("res://scripts/game_data.gd").ROLES.size() and not game.state.has("auto_sell"), "automatic sales become a free Seller")
	legacy.auto_sell = false
	file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(game.load_game() and not game.has_store("seller"), "saves without automatic sales get no Seller")

func _strip_people(legacy: Dictionary, keys: Array) -> void:
	legacy.erase("negotiation")
	for person in legacy.people + legacy.candidates:
		for key in ["review_clock", "review_value", "boost_left", "bonuses"] + keys:
			person.erase(key)

func _to_v7(legacy: Dictionary) -> void:
	legacy.shares.resize(2)
	legacy.store.resize(3)
	legacy.roles.resize(3)
	legacy.erase("replacement_sites")
	legacy.erase("analyst_prices")

func test_v5_save(game) -> void:
	var legacy = game.state.duplicate(true)
	legacy.version = 6
	_to_v7(legacy)
	_strip_people(legacy, [])
	var file = FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(game.load_game() and game._valid_save(game.state), "version 6 save migrates")
	check(game.state.negotiation == 0 and game.state.people[0].bonuses == 0 and game.state.version == game.SAVE_VERSION, "migration adds reviews and negotiation")

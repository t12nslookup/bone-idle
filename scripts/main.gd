extends Control

const Game = preload("res://scripts/game.gd")
const Data = preload("res://scripts/game_data.gd")
const Banner = preload("res://scripts/pixel_banner.gd")
const Crew = preload("res://scripts/crew.gd")
const FakeAd = preload("res://scripts/fake_ad.gd")
const Digger = preload("res://scripts/minigames/digger.gd")
const DiggerView = preload("res://scripts/minigames/digger_view.gd")

var game = Game.new()
var tab = "Sites"
var content: VBoxContainer
var scroll: ScrollContainer
var tab_scroll: ScrollContainer
var cash_label: Label
var notice_label: Label
var save_timer = 0.0
var refresh_timer = 0.0
var suspended_at = 0.0
var save_blocked = false
var message = ""
var notice_panel: PanelContainer
var notice_content: VBoxContainer
var notice_open = false
var confirming_prestige = false
var selected_person = -1
var offline_messages: Array[String] = []
var backup_dialog: FileDialog
var restore_confirmation: ConfirmationDialog
var overwrite_confirmation: ConfirmationDialog
var touch_scrolling = false
var tutorial_dialog: AcceptDialog
var loading_panel: Control
var loading_progress: ProgressBar
var loading_total = 0.0
var loading_game = false
var starting_game = true
var digger = Digger.new()
var minigame_page = ""
var rendered_tab = ""
var rendered_minigame = ""

func _ready() -> void:
	_build_shell()
	if not game.load_game():
		save_blocked = true
		message = game.last_error
	else:
		var elapsed = maxf(0.0, Time.get_unix_time_from_system() - game.state.saved_at)
		if elapsed >= 2.0 and FileAccess.file_exists(Game.SAVE_PATH):
			_start_offline(elapsed)
			return
	_finish_startup()

func _finish_startup() -> void:
	_refresh()
	if starting_game and not save_blocked and not game.state.tutorial_seen:
		game.state.tutorial_seen = true
		_save()
		_show_tutorial()
	starting_game = false

func _start_offline(elapsed: float) -> void:
	loading_total = game.offline_seconds(elapsed)
	game.begin_offline(loading_total)
	loading_game = true
	loading_progress.value = 0.0
	loading_panel.visible = true

func _process_offline() -> void:
	var deadline = Time.get_ticks_usec() + 10000
	while game.offline_remaining > 0.0 and Time.get_ticks_usec() < deadline:
		var batch = 1000000.0 if game._can_fast_forward() else 250.0
		game.step_offline(minf(batch, game.offline_remaining))
	loading_progress.value = 100.0 * (loading_total - game.offline_remaining) / loading_total
	if game.offline_remaining <= 0.0:
		_queue_offline_report(game.finish_offline())
		loading_game = false
		loading_panel.visible = false
		_save()
		_finish_startup()

func _process(delta: float) -> void:
	if suspended_at > 0.0:
		return
	if loading_game:
		_process_offline()
		return
	game.advance(delta)
	if not game.automation_message.is_empty():
		message = game.automation_message
		game.automation_message = ""
	_show_next_notice()
	refresh_timer += delta
	save_timer += delta
	if refresh_timer >= 1.0 and not touch_scrolling and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		refresh_timer = 0.0
		_refresh()
	if save_timer >= 10.0:
		save_timer = 0.0
		_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		suspended_at = Time.get_unix_time_from_system()
		_save()
	elif what == NOTIFICATION_APPLICATION_RESUMED and suspended_at > 0.0:
		var elapsed = maxf(0.0, Time.get_unix_time_from_system() - suspended_at)
		suspended_at = 0.0
		if not save_blocked:
			if loading_game:
				game.extend_offline(elapsed)
				loading_total += elapsed
			elif elapsed > 0.0:
				_start_offline(elapsed)
		if not loading_game:
			_refresh()
			_save()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()

func _save() -> void:
	if not save_blocked and not loading_game and not game.save_game():
		message = game.last_error
		notice_label.text = message

func _build_shell() -> void:
	var background = ColorRect.new()
	background.color = Color("#19262b")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var outer = MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, 12)
	add_child(outer)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	outer.add_child(column)
	var heading = HBoxContainer.new()
	column.add_child(heading)
	var title = _label("BONE IDLE", 28, Color("#f4dfaa"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var settings_button = _button("Settings")
	settings_button.pressed.connect(_switch_tab.bind("Settings"))
	heading.add_child(settings_button)
	cash_label = _label("", 19, Color("#e5c978"))
	column.add_child(cash_label)
	column.add_child(Banner.new())
	notice_label = _label("", 14, Color("#e7bd77"))
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(notice_label)
	notice_panel = PanelContainer.new()
	notice_panel.visible = false
	column.add_child(notice_panel)
	notice_content = VBoxContainer.new()
	notice_panel.add_child(notice_content)
	tab_scroll = ScrollContainer.new()
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.scroll_deadzone = 8
	column.add_child(tab_scroll)
	var tabs = HBoxContainer.new()
	tabs.mouse_filter = Control.MOUSE_FILTER_PASS
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", 3)
	tab_scroll.add_child(tabs)
	for name in ["Sites", "Crew", "Office", "Finds", "Upgrades", "Vehicles", "Company", "Mini-games"]:
		var button = _button(name)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_switch_tab.bind(name))
		tabs.add_child(button)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	scroll.scroll_started.connect(func(): touch_scrolling = true)
	scroll.scroll_ended.connect(func(): touch_scrolling = false)
	column.add_child(scroll)
	content = VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	backup_dialog = FileDialog.new()
	backup_dialog.access = FileDialog.ACCESS_FILESYSTEM
	backup_dialog.use_native_dialog = true
	backup_dialog.filters = PackedStringArray(["*.json ; Bone Idle backup ; application/json"])
	backup_dialog.file_selected.connect(_backup_file_selected)
	add_child(backup_dialog)
	restore_confirmation = ConfirmationDialog.new()
	restore_confirmation.title = "Restore backup?"
	restore_confirmation.dialog_text = "Restoring replaces your current game. Export a backup first if you want to keep it."
	restore_confirmation.confirmed.connect(_open_restore_dialog)
	add_child(restore_confirmation)
	overwrite_confirmation = ConfirmationDialog.new()
	overwrite_confirmation.title = "Save this session?"
	overwrite_confirmation.dialog_text = "This replaces the unreadable save with your current session. A copy of the old save will be kept on this device."
	overwrite_confirmation.confirmed.connect(_overwrite_blocked_save)
	add_child(overwrite_confirmation)
	tutorial_dialog = AcceptDialog.new()
	tutorial_dialog.title = "Welcome to Bone Idle"
	var tutorial_scroll = ScrollContainer.new()
	tutorial_scroll.custom_minimum_size = Vector2(260, 250)
	tutorial_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tutorial_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tutorial_text = _label("You've always loved discovering things in the ground. Your friend Alex shares this perfectly normal hobby, so you've started a company in the waste pile beside the local utilities provider's roadworks. Glamorous!\n\nAlex needs paying every second, even while idle, investigating or enjoying a well-earned lunch. That's why your bank balance is already shrinking. Finds go into storage: sell them on Sites to pay the bills. If you're completely broke, try busking.\n\nSites buys and sells digs; Crew hires and assigns people; Office manages specialists; Finds is your collection; Upgrades improves your operation; Vehicles buys shuttles; Company sells your business for reputation and permanent shares. Settings keeps backups and can replay this tutorial.\n\nCrew learn on the job. Eventually you can hire a Trainer, visit other planets, and find things that really shouldn't be in a roadworks pile. Happy digging!", 15, Color("#d8ded2"))
	tutorial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutorial_scroll.add_child(tutorial_text)
	tutorial_dialog.add_child(tutorial_scroll)
	add_child(tutorial_dialog)
	loading_panel = ColorRect.new()
	loading_panel.color = Color("#19262b")
	loading_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_panel.visible = false
	add_child(loading_panel)
	var loading_box = VBoxContainer.new()
	loading_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	loading_box.offset_left = -150
	loading_box.offset_right = 150
	loading_box.offset_top = -45
	loading_box.offset_bottom = 45
	loading_panel.add_child(loading_box)
	loading_box.add_child(_label("BONE IDLE", 28, Color("#f4dfaa")))
	loading_box.add_child(_label("Catching up on your company...", 16, Color("#d8ded2")))
	loading_progress = ProgressBar.new()
	loading_progress.custom_minimum_size = Vector2(300, 24)
	loading_box.add_child(loading_progress)

func _switch_tab(name: String) -> void:
	tab = name
	if name == "Mini-games":
		minigame_page = ""
	scroll.scroll_vertical = 0
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(content):
		return
	var old_scroll = scroll.scroll_vertical
	cash_label.text = "CASH %s   |   REPUTATION %s" % [money(game.state.cash), format_number(game.state.points)]
	var pending = _pending_automation_text()
	notice_label.text = pending if not pending.is_empty() else (message if not message.is_empty() else "Find bones. Grow your company. Dig beyond Earth.")
	if tab == "Mini-games" and rendered_tab == tab and rendered_minigame == minigame_page:
		return
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	rendered_tab = tab
	rendered_minigame = minigame_page
	match tab:
		"Sites": _sites_view()
		"Crew": _crew_view()
		"Office": _office_view()
		"Finds": _finds_view()
		"Upgrades": _upgrades_view()
		"Vehicles": _vehicles_view()
		"Company": _company_view()
		"Mini-games": _minigames_view()
		"Settings": _settings_view()
	scroll.set_deferred("scroll_vertical", old_scroll)

func _minigames_view() -> void:
	if minigame_page == "digger":
		var box = _card("MINI-GAMES", "A little digging between digs. The company continues working while you play.")
		_action(box, "Back to mini-games", _open_minigame.bind(""))
		var view = DiggerView.new()
		view.setup(digger, int(minf(20.0, game.state.upgrades[3])), int(game.state.minigame_records.get("digger", 0)))
		view.record_reached.connect(_record_minigame_depth)
		box.add_child(view)
	else:
		var box = _card("MINI-GAMES", "Take a break and play. Mini-games are free and optional.")
		_action(box, "The Big Dig", _open_minigame.bind("digger"))
		_card("COMING SOON", "A dumper-truck jump and an asteroid shooter are planned.")

func _open_minigame(id: String) -> void:
	minigame_page = id
	scroll.scroll_vertical = 0
	_refresh()

func _record_minigame_depth(depth: int) -> void:
	if depth > int(game.state.minigame_records.get("digger", 0)):
		game.state.minigame_records["digger"] = depth
		_save()

func _settings_view() -> void:
	var backup = _card("LOCAL BACKUP", "Your game saves on this device. Export a backup to a separate file, and keep it somewhere safe. Restoring replaces your current game.")
	if OS.has_feature("web"):
		backup.add_child(_label("Backup import and export are not available in web builds yet.", 14, Color("#e7bd77")))
	else:
		_action(backup, "Export backup", _open_export_dialog, save_blocked)
		_action(backup, "Restore backup", _confirm_restore)
	if save_blocked:
		backup.add_child(_label("Export is unavailable until a valid save is restored.", 14, Color("#e7bd77")))
		_action(backup, "Save current session instead", _confirm_overwrite)
	_card("LANGUAGE", "English. Additional languages are not available yet.")
	var numbers = _card("NUMBER DISPLAY", "Current: %s. Large amounts can use K, M, B (one billion is 1,000 million), or scientific notation." % game.state.number_format)
	for format_name in ["full", "abbreviated", "scientific"]:
		_action(numbers, format_name.capitalize(), _set_number_format.bind(format_name), game.state.number_format == format_name)
	var adverts = _card("ADVERTISEMENTS", "Optional fake ads only: silly pictures, no network and no rewards yet. No real ads or purchases are available.")
	_action(adverts, "Preview a fake ad", _preview_fake_ad)
	var help = _card("HELP", "A refresher on digging, wages and the many joys of roadworks.")
	_action(help, "Replay tutorial", _show_tutorial)
	_card("CREDITS", "Brought to you by Mr LIMS Limited.\nChief programmer: Jon Adams (Uncle).\nFuture collaborators welcome!")

func _show_tutorial() -> void:
	tutorial_dialog.popup_centered_ratio(0.85)

func _preview_fake_ad() -> void:
	var focused = get_viewport().gui_get_focus_owner()
	if focused:
		focused.release_focus()
	add_child(FakeAd.new())

func _set_number_format(format_name: String) -> void:
	game.state.number_format = format_name
	_changed("Number display changed.")

func _open_export_dialog() -> void:
	backup_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	backup_dialog.current_file = "bone-idle-backup.json"
	backup_dialog.popup_centered_ratio(0.9)

func _confirm_restore() -> void:
	restore_confirmation.popup_centered()

func _confirm_overwrite() -> void:
	overwrite_confirmation.popup_centered()

func _overwrite_blocked_save() -> void:
	if game.preserve_and_overwrite_save():
		save_blocked = false
		message = "Current session saved. Previous save preserved at %s" % game.last_error
	else:
		message = game.last_error
	_refresh()

func _open_restore_dialog() -> void:
	backup_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	backup_dialog.current_file = ""
	backup_dialog.popup_centered_ratio(0.9)

func _backup_file_selected(path: String) -> void:
	if backup_dialog.file_mode == FileDialog.FILE_MODE_SAVE_FILE:
		message = "Backup exported." if game.export_backup(path) else game.last_error
	else:
		if game.restore_backup(path):
			save_blocked = false
			selected_person = -1
			confirming_prestige = false
			offline_messages.clear()
			notice_open = false
			notice_panel.visible = false
			message = "Backup restored."
		else:
			message = game.last_error
	_refresh()

func _card(title: String, description: String) -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#304047")
	style.border_color = Color("#60736c")
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	content.add_child(panel)
	var box = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	box.add_child(_label(title, 19, Color("#f4dfaa")))
	var detail = _label(description, 15, Color("#d8ded2"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(detail)
	return box

func _label(text: String, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String) -> Button:
	var button = Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.text = text
	button.custom_minimum_size.y = 38
	button.add_theme_font_size_override("font_size", 15)
	return button

func _action(box: VBoxContainer, text: String, action: Callable, disabled: bool = false) -> void:
	var button = _button(text)
	button.disabled = disabled
	button.pressed.connect(action)
	box.add_child(button)

func _sites_view() -> void:
	var stock_value = 0.0
	for value in game.state.inventory:
		stock_value += value
	for value in game.state.mythical_inventory:
		stock_value += value
	var seller = "hired (see Office tab)" if game.has_store("seller") else "not hired (buy in the reputation store)"
	var sales = _card("FIND SALES", "Seller: %s\nStored finds: %s. Values are fixed when discovered. Sell finds before selling the company, as only sold finds count." % [seller, money(stock_value)])
	for i in Data.FINDS.size():
		if game.state.inventory[i] > 0:
			sales.add_child(_label("%s: %s" % [Data.FINDS[i].name, money(game.state.inventory[i])], 14, Color("#d8ded2")))
	for i in Data.MYTHICAL.size():
		if game.state.mythical_inventory[i] > 0:
			sales.add_child(_label("%s: %s" % [Data.MYTHICAL[i].name, money(game.state.mythical_inventory[i])], 14, Color("#d8ded2")))
	_action(sales, "Sell stored finds for %s" % money(stock_value), _sell_inventory, stock_value <= 0.0)
	if game.state.cash < 1.0 and stock_value <= 0.0:
		_action(sales, "\u266a Go busking for emergency cash \u266a", _busk)
	for i in Data.SITES.size():
		var info: Dictionary = Data.SITES[i]
		var site: Dictionary = game.state.sites[i]
		var desc = "%s  |  Yield x%.1f\n" % [info.location, info.quality]
		if info.has("description"):
			desc += info.description + "\n"
		if site.owned:
			var assigned = int(game.crew_counts()[i])
			var limits: Array = Data.SITE_CREW[i]
			desc += "%s / %s searches  (%d%%)  |  crew %d (needs %d-%d)" % [format_number(site.searched), format_number(info.searches), int(100.0 * site.searched / info.searches), assigned, limits[0], limits[1]]
			if assigned < limits[0] and site.searched < info.searches:
				desc += "\nNEEDS MORE CREW: no searching until at least %d people are assigned." % limits[0]
			if site.investigation > 0:
				desc += "\nPOLICE INVESTIGATION: %ds remaining" % int(ceil(site.investigation))
				if not site.investigation_species.is_empty():
					desc += "\nInvestigating %s remains." % site.investigation_species
			elif not site.police_report.is_empty():
				desc += "\nPolice report: %s %sremains; investigation closed." % [site.police_report, site.investigation_species + " " if not site.investigation_species.is_empty() else ""]
			elif site.searched >= info.searches:
				desc += "\nExhausted. Sell and buy again for a fresh site."
			if site.searched >= info.searches and not site.police_report.is_empty() and site.investigation <= 0:
				desc += "\nExhausted. Sell and buy again for a fresh site."
			if info.pool in ["earth", "dinosaur"] or site.human_finds > 0:
				desc += "\nInvestigated remains: %s" % format_number(site.human_finds)
			for find_id in Data.FINDS.size():
				if site.finds[find_id] > 0:
					desc += "\n%s: %s" % [Data.FINDS[find_id].name, format_number(site.finds[find_id])]
			desc += "\nFirst completion bonus: %s (%s)" % [money(game.completion_bonus(i)), "claimed" if game.state.completed_sites[i] else "available"]
			var box = _card(info.name, desc)
			_action(box, "Sell site for %s" % money(game.site_sale_value(i)), _sell_site.bind(i), site.investigation > 0)
		else:
			desc += "Cost %s  |  unlock at %s company sales" % [money(game.site_buy_price(i)), money(info.unlock)]
			if not game.has_vehicle_for(info.location):
				desc += "\nA shuttle for %s is required (Vehicles)." % info.location
			var box = _card(info.name, desc)
			_action(box, "Buy site", _buy_site.bind(i), game.state.cash < game.site_buy_price(i) or game.state.earned < info.unlock or not game.has_vehicle_for(info.location))

func _vehicles_view() -> void:
	_card("SPACE TRAVEL", "Buy a named shuttle with company cash for each planet you want to operate on. Shuttles remain assigned to their destination until the company is sold. Bear Planet and Dinosaur Planet also require permanent reputation-store unlocks.")
	for i in Data.VEHICLES.size():
		var vehicle: Dictionary = Data.VEHICLES[i]
		var locked = vehicle.has("licence") and not game.has_store(vehicle.licence)
		var description = "%s  |  %s%s" % [vehicle.location, money(vehicle.price), "\nRequires its permanent travel unlock from the reputation store." if locked else ""]
		var box = _card(vehicle.name, description)
		if game.state.vehicles[i]:
			box.add_child(_label("Ready for " + vehicle.location, 15, Color("#9bd48a")))
		else:
			_action(box, "Buy shuttle for %s" % money(vehicle.price), _buy_vehicle.bind(i), locked or game.state.cash < vehicle.price)

func _crew_view() -> void:
	var warnings: Array[String] = []
	var counts = game.crew_counts()
	for person in game.state.people:
		var site_id = int(person.site)
		if site_id < 0 and not person.training:
			warnings.append("%s is unassigned" % person.name)
		elif site_id >= 0 and not game.site_open(site_id):
			warnings.append("%s is assigned to an exhausted site" % person.name)
	for i in Data.SITES.size():
		if counts[i] > 0 and not game.site_staffed(i, counts) and game.site_open(i):
			warnings.append("%s needs at least %d people" % [Data.SITES[i].name, Data.SITE_CREW[i][0]])
	var description = "Staff: %d / %d. Salaries are paid every second, even while idle or investigating; people only age and improve while paid. Off-planet assignments include danger pay. Each site has a minimum and maximum crew." % [game.state.people.size(), game.staff_capacity()]
	if not warnings.is_empty():
		description += "\nWARNING: " + "; ".join(warnings) + "."
	var intro = _card("YOUR CREW", description + "\nAfter one experience year, personal skills count towards promotion. Each rank earned adds a 10% pay rise, on top of existing skill raises. Staff who find at least 14x their pay over ten minutes earn a bonus and a temporary performance boost.")
	if game.has_store("scheduler"):
		_action(intro, "Scheduler: %s (tap to turn %s)" % ["ON" if game.state.scheduler_on else "OFF", "off" if game.state.scheduler_on else "on"], _toggle_scheduler)
		if game.role_active(game.role_index("trainer")):
			_action(intro, "Training rotation: %s" % ("ON" if game.state.training_rotation else "OFF"), _toggle_training_rotation)
	for person in game.state.people:
		_person_card(person, counts)
	var agency = _card("AGENCY", "Hire standard staff with predictable ability. HR candidates (Office tab) vary more and can improve faster.")
	var full = game.state.people.size() >= game.staff_capacity()
	for tier in Data.STAFF.size():
		var info: Dictionary = Data.STAFF[tier]
		_action(agency, "%s  %s  |  find %.0f%%  |  %s/sec" % [info.title, money(info.hire), info.find * 100, money(info.salary)], _hire_agency.bind(tier), full or game.state.cash < info.hire)

func _person_card(person: Dictionary, counts: Array) -> void:
	var id = int(person.id)
	var site_id = int(person.site)
	var desc = "%s  |  age %.0f, retires at %.1f\nPay %s/sec\nBase: find %.1f%%  |  rare %.1f%%  |  %.2fs/search\nWith bonuses: find %.1f%%  |  rare %.1f%%  |  %.2fs/search" % [Crew.current_title(person), person.age, game.retirement_age(person), money(game.worker_salary(person)), Crew.find_base(person) * 100, Crew.rare_base(person) * 100, Crew.seconds_base(person), game.worker_find_chance(person) * 100, game.worker_rare_chance(person) * 100, game.worker_duration(person)]
	desc += "\nAssigned: %s" % ("training" if person.training else (Data.SITES[site_id].name if site_id >= 0 else "none"))
	desc += "\nSkill value bonus: +%.1f%%  |  Mythical find luck: +%.1f%%" % [(game.skill_value_multiplier(person) - 1.0) * 100, (game.mythical_chance(person) / Game.MYTHICAL_CHANCE - 1.0) * 100]
	if person.boost_left > 0.0:
		desc += "  |  Bonus boost (%ds left)" % int(ceil(person.boost_left))
	if person.lunch_left > 0.0:
		desc += "  |  At lunch (back in %ds)" % int(ceil(person.lunch_left))
	var selected = id == selected_person
	if selected:
		desc += "\n--- DETAILS ---\nRetires in %.1f years  |  experience %.1f years\nPotential: %s\nBonuses earned: %s  |  searches: %s  |  finds: %s  |  value found: %s" % [maxf(0.0, game.retirement_age(person) - person.age), person.experience, Crew.potential_label(person) if game.state.aptitude else "unknown (aptitude testing in Office)", format_number(person.bonuses), format_number(person.searches), format_number(_total_found(person.found)), money(person.found_value)]
		var rank = Crew.promotion_tier(person)
		if rank > int(person.tier):
			desc += "\nPromoted from %s." % person.title
		if rank + 1 < Data.STAFF.size():
			var progress = 100.0 * Crew.promotion_score(person) / (Crew.PROMOTION_THRESHOLD * Crew.agency_score(rank + 1))
			desc += "\nNext rank: %s (%.1f%% of required personal skill; at least one experience year)." % [Data.STAFF[rank + 1].title, minf(progress, 100.0)]
		else:
			desc += "\nHighest rank attained."
		for i in Data.FINDS.size():
			if person.found[i] > 0:
				desc += "\n%s: %s" % [Data.FINDS[i].name, format_number(person.found[i])]
	var box = _card(person.name, desc)
	_action(box, "Hide details" if selected else "Details", _select_person.bind(-1 if selected else id))
	if game.role_active(game.role_index("scheduler")) and game.state.scheduler_on:
		box.add_child(_label("The scheduler controls this assignment.", 14, Color("#e7bd77")))
	else:
		_action(box, "Unassign", _assign.bind(id, -1), site_id == -1 and not person.training)
		if game.role_active(game.role_index("trainer")):
			_action(box, "Assign to training", _assign_training.bind(id), person.training)
		for s in Data.SITES.size():
			if game.state.sites[s].owned:
				var full = counts[s] >= Data.SITE_CREW[s][1] and site_id != s
				_action(box, "Assign to %s (%d/%d)" % [Data.SITES[s].name, counts[s], Data.SITE_CREW[s][1]], _assign.bind(id, s), site_id == s or full)
	_action(box, "Dismiss " + person.name, _fire.bind(id))

func _total_found(found: Array) -> int:
	var total = 0
	for count in found:
		total += int(count)
	return total

func _role_status(i: int) -> String:
	var role: Dictionary = game.state.roles[i]
	if not role.employed:
		return "Retired: recruit a replacement"
	var wage = game.role_wage(i)
	if game.state.cash < wage:
		return "Unpaid: cannot afford the wage"
	if role.eating:
		return "At lunch (back in %ds)" % int(ceil(role.left))
	return "Working (next %s in %ds)" % [Data.ROLES[i].task, int(ceil(game.role_interval(i) - role.timer))]

func _office_view() -> void:
	_card("OFFICE STAFF", "Office staff are hired in the reputation store (Company tab). They are paid every second, including while idle, after your crew; unpaid staff do not work. Speed and lunch upgrades cost reputation, raise wages and reset when the company is sold.")
	for i in Data.ROLES.size():
		var info: Dictionary = Data.ROLES[i]
		var store_id = 0
		for k in Data.STORE.size():
			if Data.STORE[k].id == info.id:
				store_id = k
		if not game.has_store(info.id):
			var locked = _card(info.name, "Not hired. " + Data.STORE[store_id].description)
			_action(locked, "Hire for %d reputation" % Data.STORE[store_id].cost, _buy_store.bind(store_id), game.state.points < Data.STORE[store_id].cost)
			continue
		var role: Dictionary = game.state.roles[i]
		if not role.employed:
			var vacant = _card(info.name, "Retired. The role licence and upgrades are retained.")
			_action(vacant, "Recruit replacement for %d reputation" % game.rehire_cost(i), _rehire_role.bind(i), game.state.points < game.rehire_cost(i))
			continue
		var details = "Wage %s/sec  |  %s\nAge %.0f, retires at %.1f\nWorks every %.1fs  |  lunch %.1fs" % [money(game.role_wage(i)), _role_status(i), role.age, game.retirement_age(role), game.role_interval(i), game.lunch_length(i)]
		if info.id == "trainer":
			details += "\nTraining experience: x%.1f while working." % (Game.TRAINING_MULTIPLIER + Game.TRAINING_UPGRADE * role.speed)
		var box = _card(info.name, details)
		for kind in ["speed", "lunch"]:
			var label = "Work faster" if kind == "speed" else "Shorter lunch"
			if role[kind] >= Game.MAX_ROLE_LEVEL:
				box.add_child(_label("%s: maximum level" % label, 14, Color("#d8ded2")))
			else:
				var cost = game.role_upgrade_cost(i, kind)
				_action(box, "%s, level %d (%d reputation, wage +%d%%)" % [label, int(role[kind]) + 1, cost, 20 if kind == "speed" else 10], _buy_role_upgrade.bind(i, kind), game.state.points < cost)
	var automation = _card("AUTOMATION", "Planned hiring, replacement and site purchases wait 60 paid working seconds. A plan pauses at lunch or when unpaid; disabling an option cancels its plan.")
	for option in [["auto_hire", "auto_hire_on", "Recruitment"], ["auto_replace", "auto_replace_on", "Staff replacement"], ["property_automation", "property_automation_on", "Exhausted-site replacement"], ["property_development", "property_development_on", "New-site purchases"]]:
		if game.has_store(option[0]):
			_action(automation, "%s: %s" % [option[2], "ON" if game.state[option[1]] else "OFF"], _toggle_automation.bind(option[1]))
	if not game.has_store("auto_hire") and not game.has_store("auto_replace") and not game.has_store("property_automation") and not game.has_store("property_development"):
		automation.add_child(_label("Automation licences are available in the reputation store.", 14, Color("#d8ded2")))
	if not game.has_store("hr"):
		return
	var options = _card("HR OPTIONS", "Staff: %d / %d. Candidates are refreshed by your HR manager (%s); a candidate who is hired leaves an empty slot until then. People are paid, age and improve at different rates: some start high and rise, some stay low, and some start low and grow." % [game.state.people.size(), game.staff_capacity(), _role_status(game.role_index("hr"))])
	var hr_retired = not game.role_active(game.role_index("hr"))
	_action(options, "Refresh candidates now (%s)" % money(game.refresh_cost()), _refresh_candidates, game.state.cash < game.refresh_cost() or not game.role_active(game.role_index("hr")))
	if game.state.aptitude:
		options.add_child(_label("Aptitude testing is active: potential is shown.", 14, Color("#d8ded2")))
	else:
		_action(options, "Aptitude testing: reveal potential (%s)" % money(Game.APTITUDE_COST), _buy_aptitude, game.state.cash < Game.APTITUDE_COST or hr_retired)
	if game.state.negotiation < Game.MAX_NEGOTIATION:
		_action(options, "Salary negotiation: raises %d%% smaller, level %d (%s)" % [15 * (game.state.negotiation + 1), game.state.negotiation + 1, money(game.negotiation_cost())], _buy_negotiation, game.state.cash < game.negotiation_cost() or hr_retired)
	else:
		options.add_child(_label("Salary negotiation is at its maximum.", 14, Color("#d8ded2")))
	if game.state.office < Game.MAX_OFFICE:
		_action(options, "Larger office: +1 staff (%s)" % money(game.office_cost()), _buy_office, game.state.cash < game.office_cost() or hr_retired)
	else:
		options.add_child(_label("The office is at its maximum size.", 14, Color("#d8ded2")))
	var full = game.state.people.size() >= game.staff_capacity()
	for candidate in game.state.candidates:
		var desc = "%s  |  age %.0f, retires at %.1f\nPay %s/sec\nStarts: find %.0f%%  |  rare %.0f%%  |  %.1fs/search\nPotential: %s" % [candidate.title, candidate.age, game.retirement_age(candidate), money(candidate.salary), candidate.start_find * 100, candidate.start_rare * 100, candidate.start_seconds, Crew.potential_label(candidate) if game.state.aptitude else "unknown"]
		var box = _card(candidate.name, desc)
		_action(box, "Hire for %s" % money(candidate.hire), _hire_candidate.bind(int(candidate.id)), full or game.state.cash < candidate.hire or not game.role_active(game.role_index("hr")))
	if game.state.candidates.is_empty():
		_card("NO CANDIDATES", "Wait for the next round of candidates, or refresh now.")

func _finds_view() -> void:
	_card("FIND ENCYCLOPEDIA", "Only discovered items appear here. Actual sale values multiply the base value by site yield, market contacts and your share bonus; stored finds keep their discovery-time value.")
	for i in Data.FINDS.size():
		if game.state.discovered[i]:
			var info: Dictionary = Data.FINDS[i]
			var locations: Array[String] = []
			for site in Data.SITES:
				if site.pool in info.pools and site.location not in locations:
					locations.append(site.location)
			var desc = "%s  |  Base value %s\nFound on: %s\nCurrent market contacts: +%s%%  |  Shares: +%s%%" % ["Rare" if info.rare else "Common", money(info.value), ", ".join(locations), format_number(20 * game.state.upgrades[2]), format_number((game.portfolio_multiplier() - 1.0) * 100)]
			for site_id in Data.SITES.size():
				if Data.SITES[site_id].pool in info.pools:
					desc += "\n%s: %s" % [Data.SITES[site_id].name, money(game.find_value(i, site_id))]
			_card(info.name, desc)
	for i in Data.MYTHICAL.size():
		if game.state.mythical_discovered[i]:
			var info: Dictionary = Data.MYTHICAL[i]
			_card(info.name, "Mythical find from %s. %s" % [Data.SITES[info.site].name, "Found in this company." if game.state.mythical_found[i] else "Not yet found in this company."])

func _upgrades_view() -> void:
	var all = _card("BUY ALL", "Buy the cheapest available upgrade repeatedly until no upgrade is affordable.")
	if game.has_store("buy_all"):
		var can_buy = false
		for i in Data.UPGRADES.size():
			can_buy = can_buy or (is_finite(game.upgrade_cost(i)) and game.state.cash >= game.upgrade_cost(i))
		_action(all, "Buy all affordable upgrades", _buy_all_upgrades, not can_buy)
	else:
		var id = 3
		_action(all, "Unlock permanently for %d reputation" % Data.STORE[id].cost, _buy_store.bind(id), game.state.points < Data.STORE[id].cost)
	for i in Data.UPGRADES.size():
		var info: Dictionary = Data.UPGRADES[i]
		var cost = game.upgrade_cost(i)
		var box = _card(info.name, "%s\nLevel %d" % [info.description, int(game.state.upgrades[i])])
		_action(box, "Upgrade for %s" % money(cost) if is_finite(cost) else "Cost exceeds supported range", _upgrade.bind(i), not is_finite(cost) or game.state.cash < cost)

func _company_view() -> void:
	var reward = game.prestige_reward()
	var box = _card("SELL THE COMPANY", "Company find sales: %s\nSell for %s reputation. Sites, crew, cash, inventory and upgrades reset; reputation, shares, discoveries and site-completion bonuses remain. Each new company starts with $100 extra." % [money(game.state.earned), format_number(reward)])
	if confirming_prestige and reward >= 1:
		var warning = _label("Sell your company? This resets your company, sites, staff, inventory and upgrades. Your reputation and shares remain.", 15, Color("#e7bd77"))
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(warning)
		_action(box, "Confirm: sell for %s reputation" % format_number(reward), _prestige)
		_action(box, "Cancel", _confirm_prestige.bind(false))
	else:
		_action(box, "Sell company for %s reputation" % format_number(reward), _confirm_prestige.bind(true), reward < 1)
	_card("STOCK MARKET", "Spend reputation on permanent shares. Prices fluctuate over time. Buy percentages use the number currently affordable; sell percentages use current holdings. 1%% and 10%% trade at least 1 and 5 shares respectively. Current sale-value bonus: +%s%%." % format_number((game.portfolio_multiplier() - 1.0) * 100, 2))
	for i in Data.STOCKS.size():
		var info: Dictionary = Data.STOCKS[i]
		var price = game.stock_price(i, Time.get_unix_time_from_system())
		var effect = "A purely tradeable share. Tea may taste slightly more cheerful."
		if info.effect == "speed":
			effect = "Shares improve speed-upgrade strength with diminishing returns, approaching 0.5s per search."
		elif info.effect == "value":
			effect = "Each share adds %d%% sale value." % int(info.bonus * 100)
		elif info.effect == "lunch":
			effect = "Shares shorten everyone's lunch breaks with diminishing returns, approaching 5 seconds."
		elif info.effect == "retirement":
			effect = "Raises crew and office retirement ages towards 80 with diminishing returns. Selling shares lowers retirement ages and may immediately retire staff."
		var description = "Price: %s reputation  |  Owned: %s\n%s" % [format_number(price), format_number(game.state.shares[i]), effect]
		if game.has_store("analyst"):
			var last_price = int(game.state.analyst_prices[i])
			if last_price == 0:
				description += "\nAnalyst: waiting for the first market review."
			else:
				var ratio: float = float(last_price) / info.base
				description += "\nAnalyst's last review: price %d was %s relative to usual; future prices are not guaranteed." % [last_price, "low" if ratio < 0.9 else ("high" if ratio > 1.1 else "near average")]
				var previous = int(game.state.analyst_previous_prices[i])
				if previous == 0:
					description += "\nPrice movement: waiting for the next review."
				else:
					var change = last_price - previous
					description += "\nSince the previous review: %s (%d to %d)." % [("up %d" % change) if change > 0 else (("down %d" % -change) if change < 0 else "unchanged"), previous, last_price]
			var owned = int(game.state.shares[i])
			var unknown = int(game.state.unknown_shares[i])
			var known = owned - unknown
			if unknown > 0:
				description += "\nPurchase price unknown for %s older shares; total profit or loss is unknown. Older shares are counted as sold first." % format_number(unknown)
			if known > 0:
				var average: float = game.state.share_costs[i] / known
				var profit: float = price * known - game.state.share_costs[i]
				var outcome = "break even" if is_zero_approx(profit) else ("%s %s reputation" % ["profit" if profit > 0 else "loss", format_number(absf(profit), 2)])
				description += "\n%sKnown shares: %s; total paid: %s reputation (average %s each). Current sale value: %s reputation; %s." % ["After selling older shares first: " if unknown > 0 else "", format_number(known), format_number(game.state.share_costs[i], 2), format_number(average, 2), format_number(price * known, 2), outcome]
		var stock = _card(info.name, description)
		_trade_row(stock, "Buy", true, i, price)
		_trade_row(stock, "Sell", false, i, price)
	_card("REPUTATION STORE", "Permanent purchases made with reputation. They remain when you sell the company.")
	for i in Data.STORE.size():
		var item: Dictionary = Data.STORE[i]
		var store_box = _card(item.name, item.description)
		if game.state.store[i]:
			store_box.add_child(_label("Owned", 15, Color("#9bd48a")))
		else:
			_action(store_box, "Buy for %d reputation" % item.cost, _buy_store.bind(i), game.state.points < item.cost)
func _trade_row(box: VBoxContainer, caption: String, buying: bool, stock_id: int, price: int) -> void:
	var row = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	var label = _label(caption, 15, Color("#d8ded2"))
	label.custom_minimum_size.x = 50
	row.add_child(label)
	var available = int(game.state.points / price) if buying else int(game.state.shares[stock_id])
	for option in [["1%", 1, 1], ["10%", 10, 5], ["Max", 100, 1]]:
		var button = _button(option[0])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = available < option[2]
		button.pressed.connect(_trade_percentage.bind(stock_id, buying, option[1]))
		row.add_child(button)

func _changed(text: String) -> void:
	message = game.last_error if save_blocked else text
	_save()
	_refresh()

func _sell_inventory() -> void:
	_changed("Sold stored finds for %s." % money(game.sell_inventory()))

func _busk() -> void:
	var amount = game.busk()
	if amount > 0:
		_changed("A little busking earned %s!" % money(amount))

func _buy_site(i: int) -> void:
	if game.buy_site(i): _changed("Site purchased.")

func _buy_vehicle(i: int) -> void:
	if game.buy_vehicle(i): _changed("Shuttle purchased.")
	else: _changed("Shuttle could not be purchased.")

func _sell_site(i: int) -> void:
	if game.sell_site(i): _changed("Site sold; assigned workers are now unassigned.")

func _hire_agency(tier: int) -> void:
	if game.hire_agency(tier): _changed("Hired. Assign them to a site.")

func _hire_candidate(person_id: int) -> void:
	if game.hire_candidate(person_id): _changed("Candidate hired. Assign them to a site.")

func _fire(person_id: int) -> void:
	if game.fire(person_id): _changed("Staff member dismissed.")

func _assign(person_id: int, site_id: int) -> void:
	if game.assign(person_id, site_id): _changed("Assignment updated.")
	else: _changed("That site is full.")

func _assign_training(person_id: int) -> void:
	if game.assign_training(person_id): _changed("Assigned to training.")
	else: _changed("Training requires an employed Trainer.")

func _select_person(person_id: int) -> void:
	selected_person = person_id
	_refresh()

func _toggle_scheduler() -> void:
	game.state.scheduler_on = not game.state.scheduler_on
	_changed("Scheduler %s." % ("on" if game.state.scheduler_on else "off"))

func _toggle_automation(key: String) -> void:
	game.state[key] = not game.state[key]
	if key in ["auto_hire_on", "auto_replace_on"]:
		game.state.hr_plan = {}
	else:
		game.state.property_plan = {}
	_changed("Automation updated.")

func _toggle_training_rotation() -> void:
	game.state.training_rotation = not game.state.training_rotation
	_changed("Training rotation %s." % ("on" if game.state.training_rotation else "off"))

func _buy_store(i: int) -> void:
	if game.buy_store(i): _changed("%s purchased." % Data.STORE[i].name)

func _buy_role_upgrade(i: int, kind: String) -> void:
	if game.buy_role_upgrade(i, kind): _changed("%s upgraded." % Data.ROLES[i].name)

func _rehire_role(i: int) -> void:
	if game.rehire_role(i): _changed("%s replacement hired." % Data.ROLES[i].name)

func _refresh_candidates() -> void:
	if game.buy_refresh(): _changed("New candidates have arrived.")

func _buy_negotiation() -> void:
	if game.buy_negotiation(): _changed("Salary negotiation improved.")

func _buy_aptitude() -> void:
	if game.buy_aptitude(): _changed("Aptitude testing complete.")

func _buy_office() -> void:
	if game.buy_office(): _changed("The office has been expanded.")

func _upgrade(i: int) -> void:
	if game.buy_upgrade(i): _changed("Upgrade purchased.")

func _buy_all_upgrades() -> void:
	var count = game.buy_all_upgrades()
	_changed("Purchased %d upgrades." % count)

func _confirm_prestige(confirming: bool = true) -> void:
	confirming_prestige = confirming
	_refresh()

func _prestige() -> void:
	confirming_prestige = false
	if game.prestige(): _changed("Company sold! Your new venture is ready.")
	else: _refresh()

func _trade(i: int, buying: bool, quantity: int = 1) -> void:
	if game.trade_stock(i, buying, Time.get_unix_time_from_system(), quantity):
		_changed("Share %s." % ("purchased" if buying else "sold"))
	else:
		_changed("Trade could not be completed; the price may have changed.")

func _trade_percentage(i: int, buying: bool, percent: int) -> void:
	var timestamp = Time.get_unix_time_from_system()
	var available = int(game.state.points / game.stock_price(i, timestamp)) if buying else int(game.state.shares[i])
	var quantity = available if percent == 100 else maxi(1 if percent == 1 else 5, int(floor(available * percent / 100.0)))
	if game.trade_stock(i, buying, timestamp, quantity):
		_changed("Share %s." % ("purchased" if buying else "sold"))
	else:
		_changed("Trade could not be completed; the price may have changed.")

func format_number(value: float, decimals: int = 0) -> String:
	var magnitude = absf(value)
	if magnitude < 1000.0 or game.state.number_format == "full":
		return ("%.2f" % value) if decimals == 2 else ("%.0f" % value)
	var sign_text = "-" if value < 0 else ""
	if game.state.number_format == "abbreviated":
		var suffixes = ["K", "M", "B", "T", "Q"]
		var scaled = magnitude / 1000.0
		var index = 0
		while scaled >= 999.995 and index < suffixes.size() - 1:
			scaled /= 1000.0
			index += 1
		if scaled < 999.995:
			return "%s%.2f%s" % [sign_text, scaled, suffixes[index]]
	var exponent = int(floor(log(magnitude) / log(10.0)))
	var mantissa = magnitude / pow(10.0, exponent)
	if mantissa < 1.0:
		mantissa *= 10.0
		exponent -= 1
	if mantissa >= 9.995:
		mantissa /= 10.0
		exponent += 1
	return "%s%.2fe%d" % [sign_text, mantissa, exponent]

func money(value: float) -> String:
	return ("-$" if value < 0 else "$") + format_number(absf(value), 2)

func _pending_automation_text() -> String:
	var messages: Array[String] = []
	var hr: Dictionary = game.state.hr_plan
	if not hr.is_empty():
		var candidate = game._find_candidate(int(hr.candidate))
		var person = game.find_person(int(hr.person))
		if not candidate.is_empty() and (hr.kind == "hire" or not person.is_empty()):
			var action = "hire %s" % candidate.name if hr.kind == "hire" else "replace %s with %s" % [person.name, candidate.name]
			messages.append("HR plans to %s for %s in %ds of paid work." % [action, money(candidate.hire), int(ceil(hr.remaining))])
	var property: Dictionary = game.state.property_plan
	if not property.is_empty():
		var i = int(property.site)
		messages.append("Property manager plans to buy %s for %s in %ds of paid work." % [Data.SITES[i].name, money(game.site_buy_price(i)), int(ceil(property.remaining))])
	return "\n".join(messages)

func _queue_offline_report(report: Dictionary) -> void:
	var text = "Away for %s seconds. Searches: %s. Payroll: %s. Site completion bonuses: %s.\n%s" % [format_number(report.seconds), format_number(report.searches), money(report.payroll), money(report.bonus), "Your Seller may have sold finds while you were away." if game.has_store("seller") and game.has_store("seller_offline") else "Finds are stored for manual sale while you are away."]
	var found = false
	for i in Data.FINDS.size():
		if report.finds[i] > 0:
			text += "\n%s: %s" % [Data.FINDS[i].name, format_number(report.finds[i])]
			found = true
	if report.human_finds > 0:
		text += "\nHuman remains: %d" % report.human_finds
		found = true
	if report.retired > 0:
		text += "\nStaff retired while you were away: %d (certificates follow)." % report.retired
	if not report.office_retired.is_empty():
		text += "\nOffice staff retired: " + ", ".join(report.office_retired)
	if not report.mythical.is_empty():
		text += "\nMythical finds: %d." % report.mythical.size()
		found = true
	if not report.automation.is_empty():
		text += "\nAutomation:\n" + "\n".join(report.automation)
		if report.automation_total > report.automation.size():
			text += "\nAnd %s more actions." % format_number(report.automation_total - report.automation.size())
	if not found:
		text += "\nNo finds this time."
	offline_messages.append(text)

func _show_next_notice() -> void:
	if notice_open:
		return
	var kind = ""
	var title = ""
	var text = ""
	if not offline_messages.is_empty():
		kind = "offline"
		title = "Welcome back!"
		text = offline_messages.pop_front()
	elif not game.state.retirements.is_empty():
		kind = "retirement"
		var entry: Dictionary = game.state.retirements[0]
		title = "Retirement party!"
		text = _certificate_text(entry)
	elif not game.state.pending_discoveries.is_empty():
		var id = int(game.state.pending_discoveries[0])
		kind = "discovery"
		title = "New discovery!"
		text = "You have found %s!\nBase value: %s" % [Data.FINDS[id].name, money(Data.FINDS[id].value)]
	elif not game.state.pending_mythical.is_empty():
		var id = int(game.state.pending_mythical[0])
		kind = "mythical"
		title = "A mythical discovery!"
		text = "You have found %s!\nBase value: %s" % [Data.MYTHICAL[id].name, money(Data.MYTHICAL[id].value)]
	else:
		return
	for child in notice_content.get_children():
		notice_content.remove_child(child)
		child.queue_free()
	notice_content.add_child(_label(title, 19, Color("#f4dfaa")))
	if kind == "discovery":
		notice_content.add_child(Banner.new())
	var details = ScrollContainer.new()
	details.custom_minimum_size.y = 56 if kind == "discovery" else 150
	details.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	notice_content.add_child(details)
	var label = _label(text, 14, Color("#d8ded2"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if kind == "retirement":
		# A framed certificate.
		var frame = PanelContainer.new()
		var style = StyleBoxFlat.new()
		style.bg_color = Color("#dce8df") if game.state.retirements[0].get("office", false) else Color("#f2e4bb")
		style.border_color = Color("#b3915b")
		style.set_border_width_all(4)
		style.set_content_margin_all(10)
		frame.add_theme_stylebox_override("panel", style)
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_color_override("font_color", Color("#3b2f1c"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		frame.add_child(label)
		details.add_child(frame)
	else:
		details.add_child(label)
	_action(notice_content, "OK", _confirm_notice.bind(kind))
	notice_open = true
	notice_panel.visible = true

func _certificate_text(entry: Dictionary) -> String:
	if entry.get("office", false):
		return "CERTIFICATE OF SERVICE\n\nAwarded to our %s\nretiring at age %.0f after %.1f years of paid service.\n\nThank you, and enjoy your retirement!" % [entry.title, entry.age, entry.years]
	var text = "CERTIFICATE OF SERVICE\n\nAwarded to %s, %s\nretiring at age %.0f after %.1f years of paid service.\n\nSearches: %s\nFinds: %s\nValue of finds: %s" % [entry.name, entry.title, entry.age, entry.years, format_number(entry.searches), format_number(_total_found(entry.found)), money(entry.value)]
	var items: Array[String] = []
	for i in Data.FINDS.size():
		if entry.found[i] > 0:
			items.append("%s: %s" % [Data.FINDS[i].name, format_number(entry.found[i])])
	if not items.is_empty():
		text += "\n\n" + "\n".join(items)
	return text + "\n\nThank you, and enjoy your retirement!"

func _confirm_notice(kind: String) -> void:
	if kind == "discovery":
		game.state.pending_discoveries.pop_front()
		_save()
	elif kind == "mythical":
		game.state.pending_mythical.pop_front()
		_save()
	elif kind == "retirement":
		game.state.retirements.pop_front()
		_save()
	notice_open = false
	notice_panel.visible = false

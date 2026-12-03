extends RefCounted

const DeskSkin = preload("res://ui/desktop_theme.gd")
const Chart = preload("res://ui/ledger_chart.gd")
const Studio = preload("res://simulation/studio.gd")
const Catalog = preload("res://content/catalog.gd")
const Commitments = preload("res://simulation/commitments.gd")
const DepthMarket = preload("res://simulation/depth_market.gd")
const Season = preload("res://simulation/season.gd")
const NETWORK := {
	"press": "The Trade Press", "social": "Signal", "forum": "Shard Forums",
	"backers": "Backer comments", "video": "Creator coverage", "mail": "Studio mail",
	"staff": "Staff messages", "finance": "Accounts", "legal": "Legal correspondence",
}
const MARKETING := [
	["quiet", "Quiet month", "Save cash and let your recent work speak."],
	["update", "Development bulletin", "Show work in progress to existing supporters."],
	["sponsored", "Sponsored appearance", "Pay for reach through the selected creator's audience."],
	["spectacle", "Presentation event", "Buy a larger audience and raise expectations about the roadmap."],
]
const OPERATIONS := [
	["steady", "Keep current team", "Keep payroll and working practices steady."],
	["hire", "Hire a developer", "Buy more sustained development capacity at a higher payroll."],
	["retain", "Retention and recovery", "Spend cash to protect morale and reduce departures."],
	["crunch", "Authorize overtime", "Gain work this month and take on debt and turnover risk."],
]
const RELEASE := [
	["hold", "Stay on current plan", "Keep the current release status."],
	["alpha", "Open paid alpha", "Begin collecting early-access revenue. Your existing promises still apply."],
	["ship", "Launch full release", "Requires enough core development and a stable build."],
]
const FOUNDER_INFO := {
	"engineer": ["The Engineer", "Builds faster and starts with a technical advantage. Has less initial reach."],
	"promoter": ["The Promoter", "Starts with more attention. High expectations follow the studio into production."],
	"producer": ["The Producer", "Starts with a better operating position. Wins runway by making careful trades."],
}
const SCENARIOS := {
	"main": "Founding campaign",
	"board_review": "Board Review (12 months)",
	"after_the_leak": "After the Leak",
	"credit_crunch": "Credit Crunch",
}
const SCENARIO_BRIEFS := {
	"main": "Start at the founding round. Over 36 months, face distinct cases about the pitch, production, and the studio's legacy.",
	"board_review": "You have 12 months, two public commitments, and a rival preparing its launch. Keep the studio going through the board review.",
	"after_the_leak": "The pitch is already public. Rebuild the studio's credibility while the staff and backers argue about what leaked.",
	"credit_crunch": "The market closed overnight. The budget has little room for missed commitments or a quiet month of campaigning.",
}
const CHALLENGE_BRIEFS := {
	"launch_weekend": "Take a public alpha through launch and keep the live game solvent and stable.",
	"independent_audit": "Inherit disputed claims and a public review. Clear the queue and rebuild credibility.",
	"retention_bet": "Take over a live game. Win back players while keeping the servers and support team funded.",
}
const ACT_TITLES := ["Founding round", "Production under pressure", "The studio on record"]
const MODIFIERS := {
	"none": "None", "no_overtime": "No overtime", "hot_market": "Hot market",
}

var desk
var _archive_page := 0
var _archive_last_channel := ""
var _archive_last_record := ""
var _requested_challenge := ""

func _init(desktop) -> void:
	desk = desktop

func render(page: String, parent: VBoxContainer) -> void:
	match page:
		"setup": setup(parent)
		"overview": overview(parent)
		"finance": finance(parent)
		"roadmap": roadmap(parent)
		"staff": staff(parent)
		"creators": creators(parent)
		"crisis": crisis(parent)
		"archive": archive(parent)
		"ending": ending(parent)
		"saves": saves(parent)
		"settings": options(parent)
		"profile": profile(parent)
		"manual": manual(parent)
		_: overview(parent)

func title(parent: Control) -> void:
	var art: TextureRect = desk.texture_rect("res://assets/brand/hero.png", Vector2.ZERO)
	if art:
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		parent.add_child(art)
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	safe.offset_left = 62
	safe.offset_top = 40
	safe.offset_bottom = -38
	safe.custom_minimum_size.x = 440
	parent.add_child(safe)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 11)
	safe.add_child(stack)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(spacer)
	stack.add_child(desk.label("INDEPENDENT STUDIO MANAGEMENT", 14, DeskSkin.LIME, "mono"))
	stack.add_child(desk.label("MMO SCAM\nSIMULATOR", 79, DeskSkin.PAPER, "display"))
	desk.para(stack, "The world is ready.\nThe collision system is under review.", 21, DeskSkin.PAPER)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 265
	actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stack.add_child(actions)
	var resume: Button
	if not desk.state.is_empty():
		resume = desk.action(actions, "Resume campaign", func():
			desk.navigate("overview" if desk.state.get("ending", "") == "" else "ending"), true)
	else:
		for item in desk.slots():
			if item["id"] == "autosave" and item["valid"]:
				resume = desk.action(actions, "Continue", func(): desk.load_from("autosave"), true)
				break
	var start: Button = desk.action(actions,
		"Play the demo" if desk.edition == "demo" else "Open a studio",
		func(): desk.navigate("setup"), resume == null)
	desk.action(actions, "Load campaign", func(): desk.navigate("saves"))
	var utility := HBoxContainer.new()
	stack.add_child(utility)
	desk.action(utility, "Settings", func(): desk.navigate("settings"))
	desk.action(utility, "Quit", desk.request_quit)
	if desk.edition == "demo":
		stack.add_child(desk.label("PLAYABLE DEMO  /  SIX-MONTH SHOWCASE", 11, DeskSkin.LIME, "mono"))
	var last_spacer := Control.new()
	last_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(last_spacer)
	desk.focus_later(resume if resume else start)

func head(parent: Container, eyebrow: String, title_text: String, copy: String = "") -> VBoxContainer:
	var group := VBoxContainer.new()
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation", 2)
	parent.add_child(group)
	group.add_child(desk.label(eyebrow, 11, DeskSkin.LIME, "mono"))
	var heading: Label = desk.label(title_text, 45, DeskSkin.PAPER, "display")
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	group.add_child(heading)
	if not copy.is_empty():
		desk.para(group, copy, 17, DeskSkin.MUTED)
	return group

func card(parent: Container, paper := false, accent := false) -> VBoxContainer:
	var fill := DeskSkin.PAPER if paper else DeskSkin.PANEL
	var rule := DeskSkin.PAPER_RULE if paper else (DeskSkin.LIME if accent else DeskSkin.RULE)
	var panel: PanelContainer = desk.box(fill, rule, 14, accent)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	return column

func chips(parent: Container, title_text: String, values: Array) -> void:
	var grid := HFlowContainer.new()
	grid.set("theme_override_constants/h_separation", 8)
	grid.set("theme_override_constants/v_separation", 8)
	parent.add_child(grid)
	for item in values:
		var chip: VBoxContainer = card(grid)
		chip.get_parent().custom_minimum_size.x = 143
		chip.add_child(desk.label(item[0], 11, DeskSkin.MUTED, "mono"))
		var tone := DeskSkin.LIME if item.size() < 3 else Color(item[2])
		chip.add_child(desk.label(item[1], 29, tone, "display"))
		chip.get_parent().tooltip_text = title_text + " · " + str(item[0])

func choice(parent: Container, title_text: String, choices: Array, key: String, hint: String, refresh := false) -> OptionButton:
	var caption: Label = desk.label(title_text, 13, DeskSkin.PAPER, "mono")
	parent.add_child(caption)
	var dropdown: OptionButton = desk.select(parent, choices, desk.draft.get(key), func(value):
		desk.change_plan({key: value}, key if refresh else ""))
	dropdown.accessibility_name = title_text.capitalize()
	dropdown.accessibility_description = hint
	dropdown.tooltip_text = hint
	caption.tooltip_text = hint
	if desk.planning_focus == key:
		desk.prefer_focus(dropdown)
	return dropdown

func field(parent: Container, title_text: String, copy: String) -> void:
	parent.add_child(desk.label(title_text, 12, DeskSkin.MUTED, "mono"))
	desk.para(parent, copy, 16, DeskSkin.WHITE)

func setup(parent: VBoxContainer) -> void:
	var is_demo: bool = desk.edition == "demo"
	head(parent, "NEW CAMPAIGN", "Open a studio",
		"Your studio already has backers, a prototype, and a deadline." if is_demo else "Choose who runs the studio and what they inherit.")
	var initial_scenario := _requested_challenge if not is_demo and Season.is_challenge(_requested_challenge) else "main"
	_requested_challenge = ""
	var values := {
		"seed": "83103" if is_demo else "", "founder": "engineer",
		"difficulty": "standard", "scenario": initial_scenario, "modifier": "none",
	}
	var row := HBoxContainer.new()
	parent.add_child(row)
	var form: VBoxContainer = card(row, false, true)
	var guide: VBoxContainer = card(row, true)
	var founder_list := []
	for key in FOUNDER_INFO:
		founder_list.append([key, FOUNDER_INFO[key][0], FOUNDER_INFO[key][1]])
	form.add_child(desk.label("FOUNDER", 13, DeskSkin.PAPER, "mono"))
	var founder: OptionButton = desk.select(form, founder_list, values["founder"], func(value): values["founder"] = value)
	founder.accessibility_name = "Founder"
	var difficulties := [["forgiving", "Forgiving", "More breathing room between cash shocks."],
		["standard", "Standard", "The market expects both updates and delivery."],
		["brutal", "Brutal", "Higher pressure and less time to absorb a bad month."]]
	form.add_child(desk.label("DIFFICULTY", 13, DeskSkin.PAPER, "mono"))
	var difficulty: OptionButton = desk.select(form, difficulties, values["difficulty"], func(value): values["difficulty"] = value)
	difficulty.accessibility_name = "Difficulty"
	if not is_demo:
		var scenarios := [["main", SCENARIOS["main"], SCENARIO_BRIEFS["main"]],
			["board_review", SCENARIOS["board_review"], SCENARIO_BRIEFS["board_review"]]]
		for id in Season.CHALLENGES:
			scenarios.append([id, _scenario_label(id) + " (12 months)", _scenario_brief(id)])
		for key in desk.profile.get("scenarios", []):
			if key not in ["main", "board_review"] and SCENARIOS.has(key):
				scenarios.append([key, SCENARIOS[key], SCENARIO_BRIEFS[key]])
		var scenario_heading: Label = desk.para(guide, _scenario_label(initial_scenario), 23, DeskSkin.INK)
		var scenario_copy: Label = desk.para(guide, _scenario_brief(initial_scenario), 17, DeskSkin.INK)
		form.add_child(desk.label("SCENARIO", 13, DeskSkin.PAPER, "mono"))
		var scenario: OptionButton = desk.select(form, scenarios, values["scenario"], func(value):
			values["scenario"] = value
			scenario_heading.text = _scenario_label(str(value))
			scenario_copy.text = _scenario_brief(str(value)))
		scenario.accessibility_name = "Scenario"
		var modifiers := [["none", MODIFIERS["none"]]]
		for key in desk.profile.get("modifiers", []):
			if key != "none" and MODIFIERS.has(key):
				modifiers.append([key, MODIFIERS[key]])
		form.add_child(desk.label("MODIFIER", 13, DeskSkin.PAPER, "mono"))
		var modifier: OptionButton = desk.select(form, modifiers, values["modifier"], func(value): values["modifier"] = value)
		modifier.accessibility_name = "Modifier"
		form.add_child(desk.label("CAMPAIGN SEED", 13, DeskSkin.PAPER, "mono"))
		var seed_entry := LineEdit.new()
		seed_entry.placeholder_text = "Leave blank for a new seed"
		seed_entry.accessibility_name = "Campaign seed"
		seed_entry.max_length = 40
		seed_entry.tooltip_text = "Repeat the starting situation with a seed from the closing report."
		seed_entry.text_changed.connect(func(value): values["seed"] = value)
		form.add_child(seed_entry)
		guide.add_child(HSeparator.new())
	guide.add_child(desk.label("A letter to the founder", 29, DeskSkin.INK, "display"))
	desk.para(guide, "The team has reviewed the list of promises from the pitch. We can show a prototype. We can show a schedule. We advise against showing both at the same meeting.", 18, DeskSkin.INK)
	desk.para(guide, "— Production", 15, DeskSkin.PAPER_MUTED)
	desk.action(form, "Begin month one  →", func(): desk.start_campaign(values), true)
	if is_demo:
		desk.para(guide, "This showcase runs for six months. Your final report reflects how you handled the studio and its public commitments.", 16, DeskSkin.PAPER_MUTED)

func _scenario_label(id: String) -> String:
	return Season.challenge_title(id) if Season.is_challenge(id) else str(SCENARIOS.get(id, "Campaign"))

func _scenario_brief(id: String) -> String:
	return str(CHALLENGE_BRIEFS[id]) if CHALLENGE_BRIEFS.has(id) else str(SCENARIO_BRIEFS.get(id, ""))

func _has_depth() -> bool:
	return int(desk.state.get("ruleset", 1)) >= 2

func overview(parent: VBoxContainer) -> void:
	var state: Dictionary = desk.state
	var month := int(state.get("month", 1))
	var period := "YEAR %d  /  MONTH %02d" % [1 + floori((month - 1) / 12.0), month]
	var scenario := str(state.get("scenario", "main"))
	if scenario == "board_review" or Season.is_challenge(scenario):
		period = "%s  /  MONTH %02d" % [_scenario_label(scenario).replace(" (12 months)", "").to_upper(), month]
	head(parent, period, "Monthly desk",
		"Choose the work, the public story, and the bills you can carry.")
	chips(parent, "Current month", [
		["CASH ON HAND", desk.money(state.get("cash", 0))],
		["BACKERS", str(state.get("backers", 0)), DeskSkin.WHITE],
		["CREDIBILITY", str(state.get("credibility", 0)) + " / 100", DeskSkin.PAPER],
		["TECHNICAL DEBT", str(state.get("debt", 0)) + " / 100", DeskSkin.ORANGE],
	])
	var season: Dictionary = state.get("season", {})
	var briefs: Container = parent
	if desk.edition == "full" and not season.is_empty():
		briefs = HBoxContainer.new()
		parent.add_child(briefs)
		_show_campaign_agenda(briefs, season)
	if _has_depth():
		_decision_brief(briefs)
	var row := HBoxContainer.new()
	parent.add_child(row)
	var decisions: VBoxContainer = card(row, false, true)
	decisions.add_child(desk.label("Set the month’s work", 27, DeskSkin.PAPER, "display"))
	var feature_choices := [["", "No feature work"]]
	for item in state.get("features", []):
		if Studio.available(state["features"], item):
			feature_choices.append([item["id"], item["name"], item.get("description", "")])
	var sprint_hint := "Unallocated capacity goes to this feature after maintenance and support." if _has_depth() else "Assign available engineering work to one feature after maintenance."
	choice(decisions, "SPRINT FOCUS", feature_choices, "feature", sprint_hint)
	var capacity_options := [[0, "0%"], [25, "25%"], [50, "50%"], [75, "75%"], [100, "100%"]]
	if _has_depth():
		choice(decisions, "MAINTENANCE SHARE", _capacity_choices("support"), "maintenance",
			"Maintenance reduces defects. Maintenance and support share the same capacity.", true)
		choice(decisions, "SUPPORT SHARE", _capacity_choices("maintenance"), "support",
			"Support helps active players stay. Every support point uses the same capacity as feature development.", true)
	else:
		choice(decisions, "MAINTENANCE SHARE", capacity_options,
			"maintenance", "Higher maintenance consumes engineering capacity now and reduces future technical debt.")
	choice(decisions, "STAFF POLICY", _staff_choices(), "staffing", "Payroll, output, and morale depend on your staffing approach.")
	if _has_depth():
		_choose_release(decisions)
	else:
		choice(decisions, "RELEASE DECISION", _release_choices(), "release", "Paid alpha requires 20% core progress. Full release requires all core work and technical debt of 55 or less.")
	var comms: VBoxContainer = card(row)
	comms.add_child(desk.label("Set the public story", 27, DeskSkin.PAPER, "display"))
	choice(comms, "MARKETING", _cost_choices(MARKETING, Studio.MARKETING_COST), "marketing", "Promotion expands reach. Existing backers cannot pledge infinitely.")
	var creator_choices := [["", "No creator selected"]]
	for creator in state.get("creators", []):
		creator_choices.append([creator["id"], creator["name"], creator.get("description", "")])
	choice(comms, "CREATOR", creator_choices, "creator", "Choose the creator directly affected by your campaign or update.")
	choice(comms, "NEW PUBLIC PROMISE", _promise_choices(), "promise", "Public commitments can raise funding and create future refund obligations.")
	var pending: Dictionary = state.get("pending_crisis", {})
	if not pending.is_empty():
		desk.para(comms, pending.get("title", "A crisis requires a response."), 16, DeskSkin.ORANGE)
		desk.action(comms, "Open the response desk", func(): desk.navigate("crisis"))
	elif month == 1:
		desk.para(comms, "The public sees the roadmap. It cannot see the sprint backlog.", 15, DeskSkin.MUTED)
	desk.set_forecast_details(desk.para(comms, "", 14, DeskSkin.MUTED))
	var warnings = state.get("warnings", [])
	if warnings is Array and not warnings.is_empty():
		var alerts: VBoxContainer = card(parent)
		alerts.add_child(desk.label("Operating watch", 25, DeskSkin.ORANGE, "display"))
		for warning in warnings:
			desk.para(alerts, str(warning), 15, DeskSkin.PAPER)
	var offer = state.get("acquisition_offer", {})
	if offer:
		var pitch: VBoxContainer = card(parent)
		pitch.add_child(desk.label("Acquisition proposal", 25, DeskSkin.PAPER, "display"))
		desk.para(pitch, "Accept to close the campaign on the proposed acquisition terms.", 16, DeskSkin.PAPER)
		var checkbox := CheckBox.new()
		checkbox.text = "Accept the acquisition"
		checkbox.button_pressed = bool(desk.draft.get("acquisition", false))
		checkbox.toggled.connect(func(value): desk.change("acquisition", value))
		pitch.add_child(checkbox)

func _decision_brief(parent: Container) -> void:
	var brief := card(parent, false, true)
	var forecast: Dictionary = desk.preview_plan(desk.draft)
	var runway := "Runway is below one month of essential costs."
	if forecast.has("runway_months"):
		var months := int(forecast["runway_months"])
		if months > 0:
			runway = "%d %s of essential costs in reserve." % [months, "month" if months == 1 else "months"]
	else:
		var payroll := Studio.payroll(desk.state["staff"], bool(desk.state.get("released", false)))
		var payroll_months := floori(float(maxi(0, int(desk.state.get("cash", 0)))) / float(maxi(1, payroll)))
		runway = "%d %s of payroll in reserve before other costs." % [payroll_months, "month" if payroll_months == 1 else "months"]
	field(brief, "RUNWAY", runway)
	var support_target := DepthMarket.support_required(desk.state)
	if support_target > 0:
		field(brief, "CURRENT SUPPORT TARGET", "%d work this month to meet player demand." % support_target)
	var urgent: Dictionary = {}
	for promise: Dictionary in desk.state.get("promises", []):
		if promise.get("status", "") in ["open", "late"] and (urgent.is_empty() or int(promise.get("due", 0)) < int(urgent.get("due", 0))):
			urgent = promise
	if not urgent.is_empty():
		var topic := "%s · %s · due M%02d" % [_promise_name(urgent), urgent.get("audience_name", "Backers"), urgent.get("due", 0)]
		field(brief, "NEXT COMMITMENT", topic)
		desk.action(brief, "Review this promise", func(): desk.show_reference(urgent["id"]))

func _show_campaign_agenda(parent: Container, season: Dictionary) -> void:
	if not season.get("objectives", []).is_empty():
		_show_challenge_objectives(parent, season)
		return
	var act := int(season.get("act", 0))
	if act < 1 or act > ACT_TITLES.size():
		return
	var agenda := card(parent)
	desk.para(agenda, "Act %d · %s" % [act, ACT_TITLES[act - 1]], 21, DeskSkin.PAPER)
	var progress := _case_schedule(season)
	if not progress.is_empty():
		desk.para(agenda, progress, 16, DeskSkin.WHITE)

func _case_schedule(season: Dictionary) -> String:
	var case_title := str(season.get("case_title", ""))
	var next_month := int(season.get("next_milestone", 0))
	if case_title.is_empty():
		return "Next case opens in Month %02d" % next_month if next_month > 0 else "All scheduled cases have been reviewed."
	var progress := "Open case · " + case_title
	if next_month > int(desk.state.get("month", 1)):
		progress += " · Review in Month %02d" % next_month
	return progress

func _show_challenge_objectives(parent: Container, season: Dictionary, final := false) -> void:
	var objectives: Array = season.get("objectives", [])
	if objectives.is_empty():
		return
	var agenda := card(parent)
	var heading := "Challenge objectives"
	if final:
		heading = str(season.get("challenge_result", ""))
		if heading.is_empty():
			heading = "Challenge objectives"
	desk.para(agenda, heading, 21, DeskSkin.PAPER)
	var met := 0
	for objective: Dictionary in objectives:
		var reached := bool(objective.get("complete", false))
		var status := "On target" if reached else "In progress"
		if final:
			status = "Met" if reached else "Missed"
		if reached:
			met += 1
		var details := str(objective.get("label", "Objective")) + " · " + status
		var unit := str(objective.get("unit", ""))
		if unit != "boolean":
			var current := _objective_value(int(objective.get("current", 0)), unit)
			var target := _objective_value(int(objective.get("target", 0)), unit)
			var direction := "or less" if objective.get("comparison", "") == "at_most" else "or more"
			details += " · %s (target %s %s)" % [current, target, direction]
		desk.para(agenda, details, 16, DeskSkin.WHITE)
	if final:
		desk.para(agenda, "%d of %d targets reached" % [met, objectives.size()], 15, DeskSkin.PAPER)
	elif not str(season.get("case_title", "")).is_empty() or int(season.get("next_milestone", 0)) > 0:
		desk.para(agenda, _case_schedule(season), 16, DeskSkin.WHITE)

func _objective_value(value: int, unit: String) -> String:
	match unit:
		"currency": return desk.money(value)
		"percent": return "%d%%" % value
		_: return str(value)

func _capacity_choices(other_key: String) -> Array:
	var remaining := 100 - int(desk.draft.get(other_key, 0))
	var choices: Array = []
	for share in [0, 25, 50, 75, 100]:
		choices.append([share, "%d%%" % share, "Reduce the other share to make room." if share > remaining else "", share > remaining])
	return choices

func _choose_release(parent: Container) -> void:
	var rows := _release_choices().slice(0, 2)
	var requirements: Array[String] = []
	var selected: String = desk.draft.get("release", "hold")
	if selected == "ship":
		selected = str(desk.draft.get("launch_scope", "focused"))
	for scope: String in ["focused", "expansive"]:
		var candidate: Dictionary = desk.draft.merged({"release": "ship", "launch_scope": scope}, true)
		var cost := Studio.release_cost(desk.state, candidate)
		var condition := Studio.launch_error(desk.state, scope)
		var detail := "A smaller audience and lower support costs." if scope == "focused" else "A broader audience and higher support costs."
		if not condition.is_empty():
			detail += " " + condition
			if not desk.state.get("released", false):
				requirements.append(scope.capitalize() + " launch · " + condition)
		rows.append([scope, "Ship %s · %s" % [scope, desk.money(cost)], detail, not condition.is_empty() or cost > int(desk.state.get("cash", 0))])
	parent.add_child(desk.label("RELEASE DECISION", 13, DeskSkin.PAPER, "mono"))
	var release_select: OptionButton = desk.select(parent, rows, selected, func(value):
		if value in ["focused", "expansive"]:
			desk.change_plan({"release": "ship", "launch_scope": value})
		else:
			desk.change("release", value))
	release_select.accessibility_name = "Release decision"
	release_select.tooltip_text = "Compare the focused and expansive launch requirements and upfront costs."
	if not desk.state.get("released", false):
		desk.para(parent, "Focused needs four core features. Expansive needs the full core roadmap and carries more support costs.", 14, DeskSkin.MUTED)
		for requirement in requirements:
			desk.para(parent, requirement, 14, DeskSkin.MUTED)
	else:
		desk.para(parent, "%s launch is live." % str(desk.state.get("launch_scope", "focused")).capitalize(), 14, DeskSkin.MUTED)

func _cost_choices(entries: Array, costs: Dictionary) -> Array:
	var rows := entries.duplicate(true)
	for row: Array in rows:
		var price := int(costs.get(row[0], 0))
		if price > 0:
			row[1] += "  ·  " + desk.money(price)
		row.append(price > int(desk.state.get("cash", 0)) and price > 0)
	return rows

func _staff_choices() -> Array:
	var rows := _cost_choices(OPERATIONS, Studio.STAFF_COST)
	rows[1][3] = rows[1][3] or desk.state["staff"].size() + desk.state["departed_ids"].size() >= Catalog.STAFF.size()
	rows[3][3] = rows[3][3] or desk.state.get("modifier", "") == "no_overtime"
	return rows

func _release_choices() -> Array:
	var rows := _cost_choices(RELEASE, Studio.RELEASE_COST)
	var progress := Studio.core_progress(desk.state["features"])
	rows[1][3] = rows[1][3] or desk.state["phase"] in ["early_access", "live"] or progress < 20
	rows[2][3] = rows[2][3] or desk.state["released"] or progress < 100 or int(desk.state["debt"]) > 55
	return rows

func _promise_choices() -> Array:
	var choices := [["", "No new promise"]]
	var posted := {}
	for promise in desk.state.get("promises", []):
		posted[promise.get("feature", "")] = true
	for item in desk.state.get("features", []):
		if not posted.has(item["id"]) and int(item.get("work", 0)) < int(item.get("required", 0)):
			choices.append([item["id"], item["name"], "Adds a public delivery obligation. " + str(item.get("description", ""))])
	return choices

func finance(parent: VBoxContainer) -> void:
	var state: Dictionary = desk.state
	var ledger: Dictionary = state.get("ledger", {})
	head(parent, "STUDIO ACCOUNTS", "Cash book", "Monthly cash movement and liabilities.")
	chips(parent, "Accounts", [
		["BALANCE", desk.money(state.get("cash", 0))],
		["LAST RECEIPTS", desk.money(ledger.get("income", 0)), DeskSkin.WHITE],
		["LAST PAYMENTS", desk.money(ledger.get("expense", 0)), DeskSkin.WHITE],
		["REFUNDS OWED", desk.money(state.get("refund_due", 0)), DeskSkin.ORANGE],
		["TOTAL RAISED", desk.money(state.get("funds_raised", 0)), DeskSkin.LIME],
	])
	var row := HBoxContainer.new()
	parent.add_child(row)
	var cash_view: VBoxContainer = card(row, false, true)
	cash_view.get_parent().size_flags_stretch_ratio = 1.45
	cash_view.add_child(desk.label("Cash, month by month", 27, DeskSkin.PAPER, "display"))
	var points: Array = state.get("history", [])
	if points.is_empty():
		points = [{"month": 0, "cash": state.get("cash", 0), "income": 0, "expense": 0}]
	var chart := Chart.new()
	chart.points = points
	chart.selected = points.size() - 1
	cash_view.add_child(chart)
	var entries := []
	for point in points:
		entries.append([point, "Month %02d" % point.get("month", 0)])
	var selected: Dictionary = points[-1]
	var readout: Label = desk.para(cash_view, _balance_line(selected), 15, DeskSkin.PAPER)
	var periods: OptionButton = desk.select(cash_view, entries, selected, func(point):
		chart.selected = points.find(point)
		readout.text = _balance_line(point))
	periods.accessibility_name = "Month to inspect"
	chart.point_selected.connect(func(index: int):
		periods.select(index)
		readout.text = _balance_line(points[index]))
	var items: VBoxContainer = card(row, true)
	items.add_child(desk.label("Last settlement", 27, DeskSkin.INK, "display"))
	if ledger.get("entries", []).is_empty():
		desk.para(items, "The first month has yet to close.", 16, DeskSkin.PAPER_MUTED)
	for entry in ledger.get("entries", []):
		var line := HBoxContainer.new()
		items.add_child(line)
		var explanation := VBoxContainer.new()
		explanation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(explanation)
		desk.para(explanation, entry.get("label", "Entry"), 16, DeskSkin.INK)
		var reason := str(entry.get("reason", entry.get("cause", "")))
		if not reason.is_empty():
			desk.para(explanation, reason, 14, DeskSkin.PAPER_MUTED)
		var amount := int(entry.get("amount", 0))
		line.add_child(desk.label(desk.money(amount), 14, DeskSkin.DARK_RED if amount < 0 else DeskSkin.INK, "mono"))
		var references: Array = entry.get("refs", [])
		if not references.is_empty():
			reference_links(items, references)
	var net := int(ledger.get("income", 0)) - int(ledger.get("expense", 0))
	desk.para(items, "Net cash  " + desk.money(net), 17, DeskSkin.DARK_RED if net < 0 else DeskSkin.INK)

func _balance_line(point: Dictionary) -> String:
	return "Month %02d  ·  Cash %s  ·  Receipts %s  ·  Payments %s" % [
		point.get("month", 0), desk.money(point.get("cash", 0)), desk.money(point.get("income", 0)),
		desk.money(point.get("expense", 0)),
	]

func roadmap(parent: VBoxContainer) -> void:
	head(parent, "PRODUCTION RECORD", "Roadmap", "Engineering work and the dates you gave the public.")
	var names := {}
	for feature in desk.state.get("features", []):
		names[feature["id"]] = feature.get("name", feature["id"])
	var promises: Array = desk.state.get("promises", [])
	if not promises.is_empty():
		var commitments: VBoxContainer = card(parent, true)
		commitments.add_child(desk.label("Public commitments", 28, DeskSkin.INK, "display"))
		for item in promises:
			var row := HBoxContainer.new()
			commitments.add_child(row)
			var description := VBoxContainer.new()
			description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(description)
			var raw_status := str(item.get("status", "open"))
			var status := "Overdue" if raw_status == "late" else raw_status.replace("_", " ").capitalize()
			desk.para(description, "%s  ·  %s  ·  due M%02d" % [
				status, names.get(item.get("feature"), item.get("feature", "Feature")),
				item.get("due", 0),
			], 16, DeskSkin.DARK_RED if status == "Overdue" else DeskSkin.INK)
			if _has_depth():
				var involved := "%s · %d backers" % [item.get("audience_name", "Backers"), item.get("backers", 0)]
				if int(item.get("claim_due", 0)) > 0:
					involved += " · %s claimed" % desk.money(item["claim_due"])
				if desk.draft.get("remedy_promise") == item["id"]:
					involved += " · Change planned"
				desk.para(description, involved, 14, DeskSkin.PAPER_MUTED)
			if int(item.get("funding_goal", 0)) > 0:
				var funding := "Funded" if item.get("funded", false) else "Funding goal"
				if not item.get("funded", false) and desk.state.get("released", false):
					funding = "Campaign target missed"
				desk.para(description, funding + "  ·  " + desk.money(item["funding_goal"]), 14, DeskSkin.PAPER_MUTED)
			var record: Button = desk.action(row, "View record", func(): desk.show_reference(item["id"]))
			record.accessibility_name = "View promise for " + _promise_name(item)
	else:
		desk.para(parent, "The studio has no public delivery obligations.", 16, DeskSkin.MUTED)
	var flow := HFlowContainer.new()
	flow.set("theme_override_constants/h_separation", 10)
	flow.set("theme_override_constants/v_separation", 10)
	parent.add_child(flow)
	for feature in desk.state.get("features", []):
		var current: int = int(feature.get("work", 0))
		var required: int = int(feature.get("required", 1))
		var group: VBoxContainer = card(flow)
		group.get_parent().custom_minimum_size.x = 265
		group.add_child(desk.label("CORE" if feature.get("core", false) else "STRETCH FEATURE", 11, DeskSkin.LIME, "mono"))
		var title: Label = desk.para(group, feature.get("name", "Feature"), 24, DeskSkin.PAPER)
		title.add_theme_font_override("font", DeskSkin.font("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"))
		desk.para(group, feature.get("description", ""), 15, DeskSkin.MUTED)
		var prerequisites := PackedStringArray()
		for prereq in feature.get("prerequisites", []):
			prerequisites.append(names.get(prereq, prereq))
		if not prerequisites.is_empty():
			desk.para(group, "Requires " + ", ".join(prerequisites), 14, DeskSkin.PAPER)
		desk.para(group, "Delivered" if current >= required else "%d / %d work" % [current, required], 14, DeskSkin.LIME)
		var bar := ProgressBar.new()
		bar.max_value = maxi(required, 1)
		bar.value = current
		bar.show_percentage = false
		bar.custom_minimum_size.y = 5
		group.add_child(bar)
		var on_plan: bool = desk.draft.get("feature") == feature["id"]
		var button: Button = desk.action(group, "Sprint focus" if on_plan else "Set sprint focus", func():
			desk.change("feature", feature["id"])
			desk.navigate("roadmap"), on_plan)
		button.disabled = not Studio.available(desk.state["features"], feature) or desk.state.get("ending", "") != ""
		button.accessibility_name = "Sprint focus: " + str(feature["name"])
		if on_plan and not button.disabled:
			desk.prefer_focus(button)

func staff(parent: VBoxContainer) -> void:
	var people: Array = desk.state.get("staff", [])
	head(parent, "PEOPLE OPERATIONS", "Staff", "Payroll buys capacity. Retention decides how much of it survives.")
	chips(parent, "Staff", [
		["HEADCOUNT", str(people.size())],
		["TEAM MORALE", str(desk.state.get("morale", 0)) + " / 100", DeskSkin.WHITE],
		["TECHNICAL DEBT", str(desk.state.get("debt", 0)) + " / 100", DeskSkin.ORANGE],
	])
	var options_box := card(parent, false, true)
	var culture: Dictionary = desk.state.get("culture", {})
	if not culture.is_empty():
		desk.para(options_box, "Engineering influence %d  ·  Commercial influence %d  ·  Internal conflict %d" % [
			culture.get("engineering", 0), culture.get("commercial", 0), culture.get("conflict", 0),
		], 15, DeskSkin.MUTED)
	choice(options_box, "THIS MONTH’S STAFF POLICY", _staff_choices(), "staffing", "The new policy takes effect when you close the month.")
	var flow := HFlowContainer.new()
	flow.set("theme_override_constants/h_separation", 9)
	flow.set("theme_override_constants/v_separation", 9)
	parent.add_child(flow)
	for person in people:
		var details := card(flow)
		details.get_parent().custom_minimum_size.x = 299
		var headshot := HBoxContainer.new()
		details.add_child(headshot)
		var portrait: TextureRect = desk.texture_rect("res://assets/portraits/%s.png" % person.get("id", ""), Vector2(64, 64))
		if portrait:
			headshot.add_child(portrait)
		var identifiers := VBoxContainer.new()
		identifiers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		headshot.add_child(identifiers)
		desk.para(identifiers, person.get("name", "Employee"), 20, DeskSkin.PAPER)
		desk.para(identifiers, str(person.get("role", "Development")).capitalize(), 14, DeskSkin.MUTED)
		desk.para(details, "Skill %s  ·  Morale %s / 100" % [person.get("skill", 0), person.get("morale", 0)], 15, DeskSkin.WHITE)
		if person.has("voice"):
			desk.para(details, str(person["voice"]), 15, DeskSkin.MUTED)

func creators(parent: VBoxContainer) -> void:
	var state: Dictionary = desk.state
	head(parent, "COMMUNICATIONS DIRECTORY", "Creator network", "A creator carries an audience, an editorial line, and a memory.")
	chips(parent, "Public response", [
		["HYPE", str(state.get("hype", 0)) + " / 100"],
		["COMMUNITY", str(state.get("community", 0)) + " / 100", DeskSkin.PAPER],
		["MARKET DEMAND", str(state.get("market", 0)) + " / 100", DeskSkin.WHITE],
		["PUBLIC EXPOSURE", str(state.get("exposure", 0)) + " / 100", DeskSkin.ORANGE],
	])
	if _has_depth():
		_audience_breakdown(parent)
	var flow := HFlowContainer.new()
	flow.set("theme_override_constants/h_separation", 9)
	flow.set("theme_override_constants/v_separation", 9)
	parent.add_child(flow)
	for person in state.get("creators", []):
		var details := card(flow)
		details.get_parent().custom_minimum_size.x = 310
		var headshot := HBoxContainer.new()
		details.add_child(headshot)
		var portrait: TextureRect = desk.texture_rect("res://assets/portraits/%s.png" % person.get("id", ""), Vector2(66, 66))
		if portrait:
			headshot.add_child(portrait)
		var identifiers := VBoxContainer.new()
		identifiers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		headshot.add_child(identifiers)
		desk.para(identifiers, person.get("name", "Creator"), 21, DeskSkin.PAPER)
		desk.para(identifiers, str(person.get("archetype", "Creator")).replace("_", " ").capitalize(), 14, DeskSkin.MUTED)
		desk.para(details, str(person.get("description", "")), 15, DeskSkin.MUTED)
		desk.para(details, "Reach %s  ·  Trust %s  ·  Credibility %s" % [
			person.get("reach", 0), person.get("trust", 0), person.get("credibility", 0),
		], 15, DeskSkin.WHITE)
		desk.para(details, "Audience %s  ·  %s" % [
			str(person.get("audience", "")).replace("_", " ").capitalize(),
			str(person.get("allegiance", "Uncommitted")).replace("_", " ").capitalize(),
		], 15, DeskSkin.LIME)
		var main: bool = person.get("id", "") == desk.draft.get("creator", "")
		desk.action(details, "Selected for promotion" if main else "Select for promotion", func():
			desk.change("creator", person["id"])
			if desk.draft.get("marketing", "quiet") == "quiet":
				desk.change("marketing", "update")
				desk.notice("Development bulletin selected so the creator has a campaign to cover.")
			desk.navigate("creators"), main)
	var paper := card(parent, true)
	paper.add_child(desk.label("Faction and market notes", 27, DeskSkin.INK, "display"))
	var factions = state.get("factions", [])
	if factions is Dictionary:
		for id in factions:
			var f = factions[id]
			var info := str(f.get("trust", f.get("sentiment", ""))) if f is Dictionary else str(f)
			desk.para(paper, str(id).replace("_", " ").capitalize() + "  ·  " + info, 15, DeskSkin.INK)
	else:
		for f in factions:
			desk.para(paper, "%s  ·  Trust %s" % [f.get("name", "Faction"), f.get("trust", f.get("sentiment", 0))], 15, DeskSkin.INK)
	for rival in state.get("rivals", []):
		desk.para(paper, "%s  ·  %s" % [
			rival.get("name", "Rival studio"), rival.get("game", rival.get("description", "Tracking production")),
		], 15, DeskSkin.PAPER_MUTED)

func _audience_breakdown(parent: VBoxContainer) -> void:
	var cohorts: Array = desk.state.get("cohorts", [])
	if cohorts.is_empty():
		return
	parent.add_child(desk.label("Audience by group", 28, DeskSkin.PAPER, "display"))
	var changes := {}
	for entry: Dictionary in desk.state.get("last_cohort_changes", []):
		changes[entry["id"]] = entry
	var audiences := HFlowContainer.new()
	parent.add_child(audiences)
	for cohort: Dictionary in cohorts:
		var group := card(audiences)
		group.get_parent().custom_minimum_size.x = 277
		desk.para(group, str(cohort.get("name", "Audience")), 21, DeskSkin.PAPER)
		desk.para(group, "%d prospects · %d pledgers" % [cohort.get("prospects", 0), cohort.get("pledgers", 0)], 16, DeskSkin.WHITE)
		desk.para(group, "%d active · %d left · %d trust" % [cohort.get("active", 0), cohort.get("churned", 0), cohort.get("trust", 0)], 15, DeskSkin.WHITE)
		var last_change: Dictionary = changes.get(cohort["id"], {})
		var reason := str(last_change.get("reason", cohort.get("headline", "")))
		if not reason.is_empty():
			desk.para(group, reason, 15, DeskSkin.MUTED)

func crisis(parent: VBoxContainer) -> void:
	var report: Dictionary = desk.state.get("pending_crisis", {})
	if report.is_empty():
		var title_text := "No response due this month" if _has_depth() else "No urgent dossier"
		head(parent, "RESPONSE DESK", title_text, "Previous incidents and responses remain in correspondence.")
		_open_case(parent)
		var season: Dictionary = desk.state.get("season", {})
		if desk.edition == "full" and int(season.get("act", 0)) > 0 and not str(season.get("case_title", "")).is_empty():
			var schedule := card(parent)
			desk.para(schedule, _case_schedule(season), 18, DeskSkin.PAPER)
		desk.action(parent, "Open correspondence", func(): desk.navigate("archive"))
		return
	head(parent, "PR DOSSIER  /  RESPONSE REQUIRED", report.get("title", "New dossier"))
	var fact_sheet := card(parent, true, true)
	fact_sheet.add_child(desk.label("ON RECORD  /  " + str(report.get("source", "Studio correspondence")), 13, DeskSkin.PAPER_MUTED, "mono"))
	desk.para(fact_sheet, report.get("body", ""), 19, DeskSkin.INK)
	reference_links(fact_sheet, report.get("refs", []))
	_open_case(parent)
	parent.add_child(desk.label("Choose the studio’s response", 25, DeskSkin.PAPER, "display"))
	var choices := HFlowContainer.new()
	choices.set("theme_override_constants/h_separation", 9)
	choices.set("theme_override_constants/v_separation", 9)
	parent.add_child(choices)
	for response in report.get("options", []):
		var option := card(choices)
		option.get_parent().custom_minimum_size.x = 253
		var price := int(response.get("cost", 0))
		option.add_child(desk.label("NO IMMEDIATE COST" if price == 0 else desk.money(price) + " IMMEDIATE COST", 12, DeskSkin.LIME, "mono"))
		var chosen: bool = desk.draft.get("crisis_choice", "") == response["id"]
		desk.para(option, response.get("label", "Respond"), 22, DeskSkin.PAPER)
		desk.para(option, response.get("description", ""), 17, DeskSkin.WHITE)
		var select_response: Button = desk.action(option, "Response selected" if chosen else "Select response", func():
			desk.change("crisis_choice", response["id"])
			desk.navigate("crisis"), chosen)
		select_response.accessibility_name = str(response.get("label", "Select response"))
		select_response.accessibility_description = str(response.get("description", ""))
		select_response.disabled = price > maxi(0, int(desk.state["cash"])) or response.get("disabled", false)
		select_response.tooltip_text = str(response.get("disabled_reason", ""))
		if chosen and not select_response.disabled:
			desk.prefer_focus(select_response)

func _open_case(parent: VBoxContainer) -> void:
	var record: Dictionary = desk.state.get("active_case", {})
	if record.is_empty():
		return
	var item := card(parent, false, true)
	var origin := resolve_reference(str(record.get("origin", "")))
	var promise := resolve_reference(str(record.get("promise", "")))
	var creator := resolve_reference(str(record.get("creator", "")))
	desk.para(item, origin.get("title", "Open investigation"), 21, DeskSkin.PAPER)
	var stage := str(record.get("label", str(record.get("stage", "open")).replace("_", " ").capitalize()))
	var due := int(record.get("due", 0))
	desk.para(item, stage + (" · Review M%02d" % due if due > 0 else ""), 15, DeskSkin.LIME)
	if not promise.is_empty():
		desk.para(item, "Commitment under review · " + _promise_name(promise), 16, DeskSkin.WHITE)
		var feature := resolve_reference(str(promise.get("feature", "")))
		var since := maxi(0, int(feature.get("work", 0)) - int(record.get("opening_work", 0)))
		var showcased := int(record.get("work_done", 0))
		desk.para(item, "%d showcase work recorded. %d feature work added since the case opened." % [showcased, since], 15, DeskSkin.MUTED)
	if not creator.is_empty():
		desk.para(item, "Following the case · " + str(creator.get("name", "Creator")), 16, DeskSkin.WHITE)
	var refs: Array = []
	for key in ["origin", "promise"]:
		var id := str(record.get(key, ""))
		if not id.is_empty() and id != desk.archived_id and not resolve_reference(id).is_empty():
			refs.append(id)
	reference_links(item, refs)

func reference_links(parent: Container, refs: Array) -> void:
	if refs.is_empty():
		return
	var links := HFlowContainer.new()
	links.set("theme_override_constants/h_separation", 6)
	links.set("theme_override_constants/v_separation", 6)
	parent.add_child(links)
	for ref in refs:
		var id := str(ref)
		var record: Dictionary = resolve_reference(id)
		var caption := str(record.get("title", record.get("name", "Record " + id)))
		if record.has("feature"):
			var feature: Dictionary = resolve_reference(str(record["feature"]))
			caption = "Promise: " + str(feature.get("name", record["feature"]))
		desk.action(links, "Open " + caption, func(): desk.show_reference(id))

func resolve_reference(id: String) -> Dictionary:
	for key in ["feed", "incidents", "promises", "features", "creators", "staff", "rivals"]:
		var values = desk.state.get(key, [])
		if values is Array:
			for row in values:
				if row is Dictionary and row.get("id") == id:
					return row
	for previous in Catalog.STAFF:
		if previous.get("id") == id and id in desk.state.get("departed_ids", []):
			return {"name": previous["name"], "description": str(previous["role"]) + " · Former employee. " + str(previous.get("voice", ""))}
	return {}

func _promise_name(record: Dictionary) -> String:
	var feature_id := str(record.get("feature", ""))
	return str(record.get("feature_name", resolve_reference(feature_id).get("name", "Public commitment")))

func archive(parent: VBoxContainer) -> void:
	head(parent, "THE INTERNET WILL KEEP THE RECEIPT", "Correspondence", "Public coverage, internal records, and the evidence a story calls back to.")
	var channels := [["all", "All channels"]]
	for id in NETWORK:
		channels.append([id, NETWORK[id]])
	var selected: String = desk.archive_channel()
	if selected != _archive_last_channel or desk.archived_id != _archive_last_record:
		_archive_page = 0
		_archive_last_channel = selected
		_archive_last_record = desk.archived_id
	var bar := HBoxContainer.new()
	parent.add_child(bar)
	var channel_select: OptionButton = desk.select(bar, channels, selected, func(channel):
		_archive_page = 0
		desk.archive_filter(channel))
	channel_select.accessibility_name = "Correspondence channel"
	var record: Dictionary = resolve_reference(desk.archived_id)
	if not desk.archived_id.is_empty():
		desk.action(bar, "Back to latest", func(): desk.archive_filter(selected))
		_archive_record(parent, record)
		var active_case: Dictionary = desk.state.get("active_case", {})
		if desk.archived_id in [active_case.get("origin"), active_case.get("promise")]:
			_open_case(parent)
	var entries: Array = desk.state.get("feed", []).duplicate()
	entries.reverse()
	if selected != "all":
		entries = entries.filter(func(item): return item.get("channel", "") == selected)
	if not desk.archived_id.is_empty():
		entries = entries.filter(func(item): return desk.archived_id in item.get("refs", []))
		parent.add_child(desk.label("Citing this record", 26, DeskSkin.PAPER, "display"))
	var length := 8
	var limit := maxi(0, ceili(entries.size() / float(length)) - 1)
	_archive_page = clampi(_archive_page, 0, limit)
	var bookends := HBoxContainer.new()
	parent.add_child(bookends)
	var newest: Button = desk.action(bookends, "← Newer", func():
		_archive_page -= 1
		desk.navigate("archive"))
	newest.disabled = _archive_page == 0
	var oldest: Button = desk.action(bookends, "Older →", func():
		_archive_page += 1
		desk.navigate("archive"))
	oldest.disabled = _archive_page >= limit
	bookends.add_child(desk.label("Page %d of %d" % [1 + _archive_page, 1 + limit], 13, DeskSkin.MUTED, "mono"))
	if entries.is_empty():
		desk.para(parent, "No correspondence is available on this channel yet.", 16, DeskSkin.MUTED)
	var issues := HFlowContainer.new()
	issues.set("theme_override_constants/h_separation", 10)
	issues.set("theme_override_constants/v_separation", 10)
	parent.add_child(issues)
	for index in range(_archive_page * length, mini((_archive_page + 1) * length, entries.size())):
		var item: Dictionary = entries[index]
		var channel: String = item.get("channel", "")
		var paper: bool = channel in ["mail", "press", "legal", "finance"]
		var document := card(issues, paper, channel in ["legal", "video"])
		document.get_parent().custom_minimum_size.x = 402
		var ink := DeskSkin.INK if paper else DeskSkin.PAPER
		var muted := DeskSkin.PAPER_MUTED if paper else DeskSkin.MUTED
		var publication := "%s  /  M%02d" % [str(NETWORK.get(channel, "Record")).to_upper(), item.get("month", 0)]
		var stamp: Label = desk.para(document, publication, 12, muted)
		stamp.add_theme_font_override("font", DeskSkin.font("res://assets/fonts/JetBrainsMono-Regular.otf"))
		desk.para(document, str(item.get("source", "")), 16, ink)
		var title_label: Label = desk.para(document, item.get("title", "Correspondence"), 26, ink)
		title_label.add_theme_font_override("font", DeskSkin.font("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"))
		desk.para(document, item.get("body", ""), 17, ink)
		reference_links(document, item.get("refs", []))

func _archive_record(parent: VBoxContainer, record: Dictionary) -> void:
	var paper := card(parent, true, true)
	paper.add_child(desk.label("ATTACHED RECORD", 12, DeskSkin.PAPER_MUTED, "mono"))
	if record.is_empty():
		desk.para(paper, "This record is referenced in the archive but is no longer on file.", 16, DeskSkin.INK)
		return
	if record.has("feature"):
		var feature: Dictionary = resolve_reference(str(record["feature"]))
		desk.para(paper, _promise_name(record), 23, DeskSkin.INK)
		desk.para(paper, "Announced M%02d  ·  Due M%02d  ·  %s  ·  %s backers" % [
			record.get("announced", 0), record.get("due", 0),
			str(record.get("status", "Open")).capitalize(), record.get("backers", 0),
		], 16, DeskSkin.INK)
		if feature.has("description"):
			desk.para(paper, feature["description"], 16, DeskSkin.PAPER_MUTED)
		if _has_depth():
			_promise_details(parent, paper, record)
	else:
		desk.para(paper, str(record.get("title", record.get("name", "Recorded incident"))), 23, DeskSkin.INK)
		desk.para(paper, str(record.get("body", record.get("description", record.get("aftermath", record.get("summary", ""))))), 17, DeskSkin.INK)
		reference_links(paper, record.get("refs", []))

func _promise_details(parent: Container, paper: Container, record: Dictionary) -> void:
	desk.para(paper, "%s · %s in claims outstanding" % [record.get("audience_name", "Backers"), desk.money(record.get("claim_due", 0))], 16, DeskSkin.INK)
	var feature := resolve_reference(str(record.get("feature", "")))
	var target_work := int(record.get("target_work", 0))
	if target_work > 0:
		desk.para(paper, "%d of %d work toward this commitment." % [mini(int(feature.get("work", 0)), target_work), target_work], 15, DeskSkin.PAPER_MUTED)
	if int(record.get("revisions", 0)) > 0:
		desk.para(paper, "Originally due M%02d. %d revisions on record." % [
			int(record.get("original_due", record.get("due", 0))), int(record.get("revisions", 0)),
		], 15, DeskSkin.PAPER_MUTED)
	for revision: Dictionary in record.get("history", []).slice(-4):
		var note := str(revision.get("note", revision.get("action", "")))
		if not note.is_empty():
			desk.para(paper, "M%02d · %s" % [int(revision.get("month", 0)), note], 15, DeskSkin.PAPER_MUTED)
	if not str(desk.state.get("ending", "")).is_empty():
		return
	var target := str(record["id"])
	var planned: String = str(desk.draft.get("remedy", "")) if desk.draft.get("remedy_promise") == target else ""
	var options := Commitments.remedy_options(desk.state, target)
	if options.is_empty() and planned.is_empty():
		return
	var section := card(parent, false, true)
	section.add_child(desk.label("Change this commitment", 25, DeskSkin.PAPER, "display"))
	desk.para(section, "A planned change takes effect when you close the month. You can change one promise per month.", 15, DeskSkin.MUTED)
	for option: Dictionary in options:
		var action_id := str(option["id"])
		var selected := planned == action_id
		var cost := int(option.get("cost", 0))
		var choice_focus := "remedy-" + action_id
		var title_text := str(option.get("label", action_id))
		var button: Button = desk.action(section, ("Planned · " if selected else "") + title_text + " · " + desk.money(cost), func():
			desk.change_plan({"remedy": action_id, "remedy_promise": target}, choice_focus), selected)
		button.disabled = cost > maxi(0, int(desk.state.get("cash", 0)))
		button.accessibility_description = str(option.get("description", ""))
		if desk.planning_focus == choice_focus:
			desk.prefer_focus(button)
		desk.para(section, str(option.get("description", "")), 15, DeskSkin.MUTED)
	if not planned.is_empty():
		var clear: Button = desk.action(section, "Clear planned change", func():
			desk.change_plan({"remedy": "", "remedy_promise": ""}, "remedy-" + planned))
		clear.tooltip_text = "Leave the current commitment in place."

func ending(parent: VBoxContainer) -> void:
	var state: Dictionary = desk.state
	var key: String = state.get("ending", "")
	var titles: Dictionary = desk.ENDINGS
	head(parent, "FINAL REPORT  /  SEED " + str(state.get("seed", "")), str(state.get("ending_title", "")) if not str(state.get("ending_title", "")).is_empty() else titles.get(key, "Closing report"))
	var paper := card(parent, true)
	paper.add_child(desk.label("Disposition", 29, DeskSkin.INK, "display"))
	var summary = state.get("ending_summary", "")
	if summary is Array:
		for line in summary:
			desk.para(paper, str(line), 18, DeskSkin.INK)
	else:
		desk.para(paper, str(summary), 18, DeskSkin.INK)
	if key == "demo_complete":
		desk.para(paper, "The full campaign continues through live release, acquisition and the farther reaches of early access.", 16, DeskSkin.PAPER_MUTED)
	reference_links(paper, state.get("closing_refs", []))
	if desk.edition == "full":
		_show_challenge_objectives(parent, state.get("season", {}), true)
	chips(parent, "Final position", [
		["CASH", desk.money(state.get("cash", 0))],
		["BACKERS", str(state.get("backers", 0)), DeskSkin.PAPER],
		["CREDIBILITY", str(state.get("credibility", 0)) + " / 100", DeskSkin.PAPER],
		["REFUNDS OWED", desk.money(state.get("refund_due", 0)), DeskSkin.ORANGE],
	])
	var legacy := card(parent)
	legacy.add_child(desk.label("Records on file", 27, DeskSkin.PAPER, "display"))
	var incidents: Array = state.get("incidents", [])
	for i in range(maxi(0, incidents.size() - 4), incidents.size()):
		var incident = incidents[i]
		if incident is Dictionary:
			desk.para(legacy, "M%02d  ·  %s" % [
				incident.get("month", 0), incident.get("title", incident.get("name", incident.get("id", ""))),
			], 16, DeskSkin.PAPER)
			reference_links(legacy, [incident.get("id", "")])
	desk.action(legacy, "Browse all correspondence", func(): desk.navigate("archive"))
	var actions := HBoxContainer.new()
	parent.add_child(actions)
	desk.action(actions, "Open another studio", func(): desk.navigate("setup"), true)
	desk.action(actions, "Return to main menu", func(): desk.navigate("title"))

func saves(parent: VBoxContainer) -> void:
	head(parent, "LOCAL STORAGE", "Save / load", "An autosave records each completed month. Manual slots can also preserve an uncommitted plan.")
	for slot in desk.slots():
		var group := card(parent)
		var row := HBoxContainer.new()
		group.add_child(row)
		var metadata := VBoxContainer.new()
		metadata.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(metadata)
		metadata.add_child(desk.label(slot["label"], 25, DeskSkin.PAPER, "display"))
		if slot["valid"]:
			var loaded_end: String = slot.get("ending", "")
			var details := "Month %02d  ·  %s" % [slot.get("month", 1), desk.FOUNDER_NAMES.get(slot.get("founder"), "Studio")]
			if not loaded_end.is_empty():
				details += "  ·  " + str(desk.ENDINGS.get(loaded_end, "Closed campaign"))
			if slot.get("recovered", false):
				details += "  ·  Backup available"
			desk.para(metadata, details, 15, DeskSkin.MUTED)
			desk.action(row, "Load", func(): desk.load_from(slot["id"]))
		else:
			var error: String = slot.get("error", "")
			desk.para(metadata, "Empty" if error.is_empty() else error, 15, DeskSkin.MUTED)
		if slot["id"] != "autosave" and not desk.state.is_empty() and not desk.showcase:
			desk.action(row, "Save here", func():
				if slot["valid"]:
					confirm_save(slot["id"], slot["label"])
				else:
					desk.save_to(slot["id"]))
	if not desk.state.is_empty():
		desk.action(parent, "Return to campaign", func():
			desk.navigate("overview" if desk.state.get("ending", "") == "" else "ending"))

func confirm_save(id: String, caption: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Replace save"
	dialog.dialog_text = "Replace %s with the current campaign?" % caption
	dialog.ok_button_text = "Replace"
	dialog.confirmed.connect(func():
		dialog.queue_free()
		desk.save_to(id))
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	desk.add_child(dialog)
	dialog.popup_centered()

func options(parent: VBoxContainer) -> void:
	head(parent, "DISPLAY AND SOUND", "Settings", "Your settings are stored on this device.")
	var settings: Dictionary = desk.settings
	var reading := card(parent)
	reading.add_child(desk.label("Display", 28, DeskSkin.PAPER, "display"))
	reading.add_child(desk.label("INTERFACE SCALE", 13, DeskSkin.PAPER, "mono"))
	desk.select(reading, [[100, "100%"], [125, "125%"], [150, "150%"]], settings.get("ui_scale", 100),
		func(value): desk.set_setting("ui_scale", value, true))
	checkbox(reading, "Reduce animations", "reduced_motion")
	checkbox(reading, "Fullscreen", "fullscreen")
	var audio := card(parent)
	audio.add_child(desk.label("Audio", 28, DeskSkin.PAPER, "display"))
	slider(audio, "Master volume", "master")
	slider(audio, "Music volume", "music")
	slider(audio, "Effects volume", "effects")
	desk.action(parent, "Back", func():
		desk.navigate("title" if desk.state.is_empty() else ("overview" if desk.state.get("ending", "") == "" else "ending")))

func checkbox(parent: Container, title_text: String, key: String) -> void:
	var control := CheckBox.new()
	control.text = title_text
	control.button_pressed = bool(desk.settings.get(key, false))
	control.toggled.connect(func(value): desk.set_setting(key, value))
	parent.add_child(control)

func slider(parent: Container, title_text: String, key: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var caption: Label = desk.label(title_text, 16, DeskSkin.PAPER)
	caption.custom_minimum_size.x = 155
	row.add_child(caption)
	var control := HSlider.new()
	control.min_value = 0
	control.max_value = 100
	control.step = 5
	control.value = int(desk.settings.get(key, 75))
	control.tooltip_text = title_text
	control.accessibility_name = title_text
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	var amount: Label = desk.label("%d%%" % control.value, 13, DeskSkin.MUTED, "mono")
	amount.custom_minimum_size.x = 52
	row.add_child(amount)
	control.value_changed.connect(func(value: float):
		amount.text = "%d%%" % value
		desk.set_setting(key, int(value)))

func profile(parent: VBoxContainer) -> void:
	head(parent, "PERMANENT RECORD", "Career record", "Run statistics, unlocked scenarios, and achievements.")
	if desk.edition == "demo":
		desk.para(parent, "The demo uses a separate profile. Career unlocks are part of the full campaign.", 17, DeskSkin.MUTED)
		return
	var career: Dictionary = desk.profile
	var ending_ids: Array = career.get("endings", [])
	chips(parent, "Career", [
		["CAMPAIGNS CLOSED", str(career.get("runs_completed", 0))],
		["DISTINCT ENDINGS", str(ending_ids.size()) + " / 7", DeskSkin.PAPER],
		["ACHIEVEMENTS", str(career.get("achievements", []).size()) + " / 20", DeskSkin.PAPER],
		["MONTHS CLOSED", str(career.get("months_played", 0)), DeskSkin.PAPER],
		["BEST CLOSING CASH", desk.money(career.get("best_closing_cash", 0)), DeskSkin.LIME],
	])
	if not ending_ids.is_empty():
		var listings := card(parent, true)
		for id in ending_ids:
			desk.para(listings, str(desk.ENDINGS.get(id, id)), 17, DeskSkin.INK)
	var unlocks := card(parent)
	unlocks.add_child(desk.label("Scenario access", 26, DeskSkin.PAPER, "display"))
	desk.para(unlocks, SCENARIOS["board_review"] + "  ·  Available", 16, DeskSkin.PAPER)
	for id in ["after_the_leak", "credit_crunch"]:
		var available: bool = id in career.get("scenarios", [])
		var condition := "Finish any campaign" if id == "after_the_leak" else "Reach two different endings"
		desk.para(unlocks, SCENARIOS[id] + "  ·  " + ("Available" if available else condition), 16, DeskSkin.PAPER)
	_show_challenge_shelf(parent, career.get("challenge_results", {}))
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://content/achievements.json"))
	if raw is Array:
		var entries := card(parent)
		entries.add_child(desk.label("Achievements", 28, DeskSkin.PAPER, "display"))
		var unlocked: Array = career.get("achievements", [])
		for item in raw:
			var earned: bool = item["id"] in unlocked
			if item.get("hidden", false) and not earned:
				desk.para(entries, "Undiscovered achievement", 15, DeskSkin.MUTED)
			else:
				desk.para(entries, ("Earned  ·  " if earned else "Locked  ·  ") + str(item["name"]), 17, DeskSkin.LIME if earned else DeskSkin.PAPER)
				desk.para(entries, str(item["description"]), 15, DeskSkin.MUTED)

func _show_challenge_shelf(parent: VBoxContainer, results: Dictionary) -> void:
	parent.add_child(desk.label("Challenge scenarios", 28, DeskSkin.PAPER, "display"))
	for id: String in Season.CHALLENGES:
		var challenge := card(parent)
		var title_text := _scenario_label(id)
		desk.para(challenge, title_text, 23, DeskSkin.PAPER)
		desk.para(challenge, _scenario_brief(id), 16, DeskSkin.WHITE)
		var result: Dictionary = results.get(id, {})
		var summary := "12 months · Unplayed"
		if not result.is_empty():
			var disposition := "Completed" if result.get("completed", false) else "Objectives missed"
			summary = "12 months · Best result · %s · %d of %d targets reached" % [disposition, result.get("met", 0), result.get("total", 0)]
		desk.para(challenge, summary, 15, DeskSkin.LIME if result.get("completed", false) else DeskSkin.MUTED)
		var launch: Button = desk.action(challenge, "Play " + title_text, func():
			_requested_challenge = id
			desk.navigate("setup"))
		launch.accessibility_name = "Play " + title_text

func manual(parent: VBoxContainer) -> void:
	head(parent, "OPERATING MANUAL", "Field guide", "Close one month at a time. The studio will remember what you committed.")
	var book := card(parent, true)
	var instructions := [
		["01. Make a plan", "Assign work to a feature and reserve maintenance if defects are piling up. Check prerequisites on the roadmap and payroll in the cash book."],
		["02. Set expectations", "Use the monthly desk to choose marketing, a creator, and a public promise. The cash forecast covers the coming month. The roadmap shows commitments with longer tails."],
		["03. Read the dossier", "A response can change what a contributor, a journalist, or a regulator does next. Open attached records to see what each source knows."],
		["04. Close the month", "Settlement applies your choices and records what happened. Review the cash book and correspondence. Save a draft manually if you want to compare a later outcome."],
	]
	if desk.state.is_empty() or _has_depth():
		instructions[0][1] = "Choose what the team builds, and set aside a share of the same capacity for maintenance and player support. Check prerequisites on the roadmap."
		instructions[1][1] = "Check which audience funded each promise and when its delivery is due. Open a promise on the roadmap to review its claim balance or plan a revision or refund."
		instructions[2][1] = "An open investigation can demand working evidence in a later month. The dossier and correspondence link to the original incident."
		instructions.insert(3, ["Choose a release", "A focused launch needs fewer core features and costs less to support. An expansive launch reaches more players and needs a stronger support plan."])
	for row in instructions:
		book.add_child(desk.label(row[0], 23, DeskSkin.INK, "display"))
		desk.para(book, row[1], 17, DeskSkin.INK)
	var keys := card(parent)
	keys.add_child(desk.label("Keyboard", 27, DeskSkin.PAPER, "display"))
	field(keys, "TAB / SHIFT+TAB", "Move focus forward or back. Enter or Space activates focused controls.")
	field(keys, "F1–F7", "Monthly desk, cash book, roadmap, staff, creators, response desk, correspondence.")
	field(keys, "CTRL+ENTER / CTRL+S", "Close the month or open save and load.")

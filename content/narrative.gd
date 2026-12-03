extends RefCounted
## Reads simulation snapshots and writes fictional correspondence. No gameplay mutations.

const Catalog = preload("res://content/catalog.gd")
const OPENING_CASES := "res://content/base_crises.json"
const FULL_CASES := "res://content/full_crises.json"
const EFFECT_FIELDS := ["hype", "credibility", "community", "morale", "debt", "exposure", "refund_due", "backers"]
const TRIGGERS := [
	"always", "showcase_history", "refund_pressure", "production_strain", "public_attention",
	"credibility_gap", "promised_feature", "rival_progress", "staff_pressure", "cash_pressure",
	"late_promise", "exposure_pressure", "backer_scale", "released", "commercial_attention"
]

const CREATOR_LINES := {
	"vesper": ["My opening timeline still says ‘expected.’ I made the word a different color.", "Placed the new studio update beneath the one where I explained why there would be no new studio update.", "The original backers have earned an answer. I would prefer the answer I have been giving."],
	"quill": ["Everyone has called the update a disaster. I've watched it twice and found one correct date.", "The studio is getting an easy time this week. That should correct itself.", "I reread my previous review. It turns out the month I predicted has happened."],
	"rusk": ["I kept the release note and left the slogan. The release note gave me something to check.", "A promising sign is that somebody in this update was allowed to say ‘we tried.’", "I want to see the developer who wrote it use the feature twice."],
	"flint": ["I had booked a reaction stream. The news arrived twelve seconds before we went live.", "The three sections I cut from this interview are available as a longer video.", "The tally on the right is live. The title was settled yesterday."],
	"trace": ["The first date and the amended date are both in the archive. The company has the same links.", "I sent a follow-up to the person listed in the old notice. The new notice has no person listed.", "I've asked for a contemporaneous record. So far there is a very detailed account of when one might be ready."],
	"vale": ["We had a name for this release process when it was internal. It would sound impolite in a press email.", "I found the handover note. I'm still in the mailing list it names.", "The screen behind the founder dates from an earlier sprint. I remember whose desk it was on."],
	"gloss": ["There were two pieces of studio material in the package this week. I have labeled both.", "The next video is about the things I could actually try. It may be a short one.", "I liked the tour. I have asked whether I can bring my own capture machine next time."],
	"morrow": ["I have a guidebook older than this studio. It assumes the game will still exist next Thursday.", "There used to be a service announcement with one sentence and a time. I've kept one.", "A decent guild needs a place to meet and a reason to go outside. I have forwarded this information."]
}

const WORK_LOGS := [
	["Internal test log", "The changelog is current through the last successful build. The copy in the pitch deck has a different revision date."],
	["Production minutes", "The team agreed on the owner of the work. The person who owns the date is listed separately."],
	["Open defects", "The build now produces a useful message in one of the situations where it used to close."],
	["Support brief", "The team moved the troubleshooting page into a place searchable from the error screen."],
	["Source control note", "The discussion about what to call this work is longer than the first commit."],
	["Review checklist", "The public roadmap has been linked from the review notes. Someone has underlined the word ‘public.’"],
	["Estimate returned", "Production accepted the estimate and asked whether the outside date referred to the calendar or the door."],
	["Last successful run", "Staff documented the steps that worked. The notes distinguish a repeatable result from a good afternoon."]
]

const QUIET_NOTES := [
	["Office hours", "Staff set aside a slot for questions. It was the first time a question on the public page had an owner."],
	["Working on the work", "No new date was published. An existing date continued to do the work of several new dates."],
	["Packing the archive", "Community staff recovered a missing attachment. The attachment contained a link to another attachment."],
	["Still on the rota", "The handover notes have outlasted a meeting about where handover notes should live."],
	["New status: documented", "One unresolved item acquired a description. Engineering has marked this as progress."],
	["Internal correspondence", "The studio declined to schedule a meeting about the unscheduled work."],
	["Capacity plan", "The calendar now has a section for maintenance. It is the first section with the same name on both versions."],
	["At the end of the mail", "The latest summary contains one plain sentence. Someone has asked for it to be promoted to the top."]
]

static var _loaded: Dictionary = {}


static func crisis_catalog(edition: String = "full") -> Array:
	return _definitions(edition).duplicate(true)


static func validate_content(edition: String = "full") -> Array[String]:
	var errors: Array[String] = []
	var cases := _definitions(edition)
	var expected := 6 if edition == "demo" else 24
	if cases.size() != expected:
		errors.append("Expected %s crisis definitions but loaded %s." % [expected, cases.size()])
	var topics: Dictionary = {}
	for row: Variant in cases:
		if not row is Dictionary or not row.has_all(["id", "title", "body", "source", "min_month", "trigger", "options"]):
			errors.append("A crisis is missing required fields.")
			continue
		var id := String(row.id)
		if id.is_empty() or topics.has(id):
			errors.append("Duplicate or empty crisis ID: " + id)
		topics[id] = true
		if String(row.title).is_empty() or String(row.body).is_empty() or String(row.source).is_empty():
			errors.append("Missing dossier text: " + id)
		if row.trigger not in TRIGGERS or int(row.min_month) < 2 or int(row.min_month) > 36:
			errors.append("Invalid trigger or opening month: " + id)
		if not row.options is Array or row.options.size() < 3:
			errors.append("Missing branches: " + id)
			continue
		_validate_options(row.options, id, errors)
	_validate_catalog(errors)
	return errors


static func _validate_options(options: Array, crisis_id: String, errors: Array[String]) -> void:
	var found_free := false
	var choices: Dictionary = {}
	for row: Variant in options:
		if not row is Dictionary or not row.has_all(["id", "label", "description", "cost", "effects", "after"]):
			errors.append("Incomplete branch: " + crisis_id)
			continue
		var id := String(row.id)
		if id.is_empty() or choices.has(id):
			errors.append("Duplicate or empty branch ID: %s/%s" % [crisis_id, id])
		choices[id] = true
		if String(row.label).is_empty() or String(row.description).is_empty() or String(row.after).is_empty():
			errors.append("Missing branch text: %s/%s" % [crisis_id, id])
		if int(row.cost) < 0 or not row.effects is Dictionary or row.effects.is_empty():
			errors.append("Invalid branch cost or effects: %s/%s" % [crisis_id, id])
			continue
		found_free = found_free or int(row.cost) == 0
		for field: String in row.effects:
			if field not in EFFECT_FIELDS or typeof(row.effects[field]) not in [TYPE_INT, TYPE_FLOAT]:
				errors.append("Unsupported branch effect: %s/%s" % [crisis_id, field])
	if not found_free:
		errors.append("No free branch: " + crisis_id)


static func _validate_catalog(errors: Array[String]) -> void:
	for group: Array in [Catalog.FEATURES, Catalog.STAFF, Catalog.CREATORS, Catalog.FACTIONS, Catalog.RIVALS, Catalog.FOUNDERS, Catalog.DIFFICULTIES, Catalog.SCENARIOS, Catalog.MODIFIERS]:
		var used: Dictionary = {}
		for row: Dictionary in group:
			var id := String(row.get("id", ""))
			if id.is_empty() or used.has(id):
				errors.append("Duplicate or empty catalog ID: " + id)
			used[id] = true
	for creator: Dictionary in Catalog.CREATORS:
		if _find(Catalog.FACTIONS, creator.audience).is_empty() or _find(Catalog.CREATORS, creator.rival).is_empty() or not CREATOR_LINES.has(creator.id):
			errors.append("Unknown audience, rival, or voice: " + String(creator.id))
	for feature: Dictionary in Catalog.FEATURES:
		for prerequisite: String in feature.prerequisites:
			if prerequisite == feature.id or _find(Catalog.FEATURES, prerequisite).is_empty():
				errors.append("Invalid dependency: %s/%s" % [feature.id, prerequisite])
	for rival: Dictionary in Catalog.RIVALS:
		if _find(Catalog.FEATURES, rival.feature).is_empty():
			errors.append("Unknown rival feature: " + String(rival.id))


static func _definitions(edition: String) -> Array:
	var key := "demo" if edition == "demo" else "full"
	if not _loaded.has(key):
		var rows := _read_json(OPENING_CASES)
		if key == "full":
			rows.append_array(_read_json(FULL_CASES))
		_loaded[key] = rows
	return _loaded[key]


static func _read_json(path: String) -> Array:
	if not FileAccess.file_exists(path):
		push_error("Missing authored content: " + path)
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Array:
		push_error("Invalid authored content: " + path)
		return []
	return parsed


static func select_crisis(state: Dictionary, roll: int) -> Dictionary:
	var definitions := _definitions(String(state.get("edition", "full")))
	var month := int(state.month)
	if month < 2:
		return {}
	if month == 2:
		return _contextualize(_find(definitions, "showcase"), state)
	var used: Array[String] = []
	for incident: Dictionary in state.incidents:
		used.append(String(incident.crisis))
	var candidates: Array = []
	var active_pressure: Array = []
	for entry: Dictionary in definitions:
		if month < int(entry.min_month) or entry.id in used or entry.id == "showcase":
			continue
		if _triggered(String(entry.trigger), state, used):
			candidates.append(entry)
			if entry.trigger != "always":
				active_pressure.append(entry)
	if candidates.is_empty():
		return {}
	var is_opening := month < 7
	# Later months leave room for the consequences of last month's decision.
	if not is_opening and posmod(roll, 100) < (20 if not active_pressure.is_empty() else 65):
		return {}
	var pool := active_pressure if not active_pressure.is_empty() and (is_opening or posmod(roll, 4) != 0) else candidates
	return _contextualize(pool[posmod(roll, pool.size())], state)


static func _triggered(trigger: String, state: Dictionary, used: Array[String]) -> bool:
	match trigger:
		"always":
			return true
		"showcase_history":
			return "showcase" in used
		"refund_pressure":
			return int(state.refund_due) >= 1200 or not _latest_promise(state, "late").is_empty()
		"production_strain":
			return int(state.morale) < 52 or int(state.debt) >= 30
		"public_attention":
			return int(state.hype) >= 39
		"credibility_gap":
			return int(state.hype) - int(state.credibility) > 18 or int(state.exposure) >= 31
		"promised_feature":
			return not state.promises.is_empty() and not bool(state.released)
		"rival_progress":
			return not _leading_rival(state).is_empty()
		"staff_pressure":
			return int(state.morale) < 57 or not state.get("departed_ids", []).is_empty()
		"cash_pressure":
			return int(state.cash) < 45000 or bool(state.get("bridge_used", false))
		"late_promise":
			return not _latest_promise(state, "late").is_empty()
		"exposure_pressure":
			return int(state.exposure) >= 39
		"backer_scale":
			return int(state.backers) >= 3500
		"released":
			return bool(state.released)
		"commercial_attention":
			return bool(state.get("acquisition_offer", false)) or int(state.hype) >= 75
	return false


static func _contextualize(definition: Dictionary, state: Dictionary) -> Dictionary:
	if definition.is_empty():
		return {}
	var entry := definition.duplicate(true)
	var refs: Array[String] = []
	var trigger := String(entry.trigger)
	if trigger in ["late_promise", "refund_pressure", "promised_feature", "exposure_pressure"]:
		var promise := _latest_promise(state, "late")
		if promise.is_empty():
			promise = _latest_promise(state)
		if not promise.is_empty():
			refs.assign([String(promise.id), String(promise.feature)])
			entry.body += " The archive lists %s for month %s, currently marked %s." % [promise.feature_name, promise.due, promise.status]
	if trigger == "showcase_history":
		for incident: Dictionary in state.incidents:
			if incident.crisis == "showcase":
				refs.append(String(incident.id))
				entry.body += " Both reports link back to the studio response in month %s." % incident.month
	if trigger == "rival_progress":
		var rival := _leading_rival(state)
		if not rival.is_empty():
			var feature := _find(state.features, String(rival.feature))
			refs.append(String(rival.feature))
			entry.body += " The comparison identifies %s by %s against your %s." % [rival.game, rival.name, feature.get("name", "roadmap")]
	if entry.id == "creator_feud":
		refs.append_array(["vesper", "quill"])
	if entry.id == "presenter_quits" and "marta" in state.get("departed_ids", []):
		entry.body = "Marta Bellwether resigned three days before the technical presentation. Her handover tells you which parts of the demonstration currently run. The invitations still say she will take questions."
		refs.append("marta")
	if entry.id in ["staff_leak", "patch_record"] and not state.incidents.is_empty():
		var recent: Dictionary = state.incidents.back()
		refs.append(String(recent.id))
		entry.body += " The request also cites the studio's correspondence in month %s." % recent.month
	entry["refs"] = refs
	_adjust_response_effects(entry, state)
	return entry


static func _adjust_response_effects(entry: Dictionary, state: Dictionary) -> void:
	match String(entry.id):
		"showcase":
			if int(state.debt) <= 16:
				var response := _find(entry.options, "disclose")
				response.effects.credibility = 14
				response.description += " Engineering has run the scene twice this week without restarting."
		"press_retraction":
			if int(_find(state.creators, "gloss").get("trust", 0)) >= 66:
				var response := _find(entry.options, "correct_together")
				response.effects.community = 8
				response.description += " Her producer has agreed to leave both responses up permanently."
		"rival_first":
			var rival := _leading_rival(state)
			if not _find(state.promises, "promise-" + String(rival.get("feature", ""))).is_empty():
				var response := _find(entry.options, "change_scope")
				response.effects["community"] = -5
				response.description += " Your backers have already paid toward the competing feature."
		"verification_letter":
			if not _latest_promise(state, "late").is_empty():
				var response := _find(entry.options, "extend")
				response.effects.exposure = 10
				response.description += " Some of the dates in the letter have already moved."


static func monthly_feed(state: Dictionary, signals: Dictionary, roll: int) -> Array:
	var records: Array = []
	var month := int(state.month)
	_write_finance(records, state, signals, month)
	_write_roadmap(records, state, signals, month, roll)
	_write_press(records, state, signals, month, roll)
	_write_correspondence(records, state, signals, month)
	return records


static func _write_finance(records: Array, state: Dictionary, signals: Dictionary, month: int) -> void:
	var ledger: Dictionary = state.ledger
	_emit(records, month, "finance", "Settlement %02d" % month, "Receipts $%s. Payments $%s. Closing cash $%s. The detailed account has %s lines." % [ledger.income, ledger.expense, state.cash, ledger.entries.size()], "Minutehand finance", [])
	var refunded := int(signals.get("refunded", 0))
	if refunded > 0:
		_emit(records, month, "backers", "Return payments posted", "Support reports $%s returned this month and $%s in unresolved claims. The community has asked for both figures to remain in next month's report." % [refunded, state.refund_due], "Crowd docket", [])


static func _write_roadmap(records: Array, state: Dictionary, signals: Dictionary, month: int, roll: int) -> void:
	var announced: Dictionary = signals.get("new_promise", {})
	if not announced.is_empty():
		_emit(records, month, "backers", "%s added to the public roadmap" % announced.feature_name, "The studio has posted month %s as the target. The first question under the announcement asks which studio calendar this refers to." % announced.due, "Crowd docket", [announced.id, announced.feature])
	for promise: Dictionary in signals.get("late", []):
		_emit(records, month, "forum", "The calendar reached %s" % promise.feature_name, "Backers recovered the announcement from month %s. It listed month %s. One participant has started a list of posts that refer to that date in the past tense." % [promise.announced, promise.due], "Receipt Keepers", [promise.id, promise.feature])
	for promise: Dictionary in signals.get("kept", []):
		_emit(records, month, "backers", "The studio marks %s delivered" % promise.feature_name, "The update links to the promise instead of making a new one. The record still shows both the target month and the delivered month.", "Crowd docket", [promise.id, promise.feature])
	var completed: Array = signals.get("completed", [])
	if not completed.is_empty():
		var feature: Dictionary = completed[0]
		_emit(records, month, "press", "%s clears its production gate" % feature.name, "The studio confirmed the milestone in the current build. Release engineering asked that readers keep the words ‘current build’ with the rest of the sentence.", "The Inventory Ledger", [feature.id])
	var work := int(signals.get("work", 0))
	var note_index := posmod(month - 1, WORK_LOGS.size())
	if work > 0:
		var log: Array = WORK_LOGS[note_index]
		_emit(records, month, "staff", String(log[0]), "%s Production recorded %s points of feature work." % [log[1], work], Catalog.STUDIO, [])
	elif completed.is_empty() and month % 2 == 0:
		var log: Array = QUIET_NOTES[posmod(roll + month, QUIET_NOTES.size())]
		_emit(records, month, "mail", String(log[0]), String(log[1]), Catalog.STUDIO, [])
	if bool(signals.get("launched", false)):
		var title := "Parish of Stars begins live operations" if bool(state.released) else "Public early access begins"
		var body := "The press copy contains a link to the build. The build contains a link to the support queue." if bool(state.released) else "Support closes the old question about when people can log in. Players have started a new question about when they should."
		_emit(records, month, "press", title, body, "The Inventory Ledger", ["netcode"])


static func _write_press(records: Array, state: Dictionary, signals: Dictionary, month: int, roll: int) -> void:
	var creator: Dictionary = signals.get("creator", {})
	var promotion := "quiet" if creator.is_empty() else String(signals.get("marketing", "quiet"))
	var changed: Dictionary = signals.get("creator_turn", {})
	var late := _latest_promise(state, "late")
	if creator.is_empty() and month % 3 == 1 and state.creators.size() > 0:
		creator = state.creators[posmod(roll + month, state.creators.size())]
	if not creator.is_empty():
		_emit_creator(records, state, month, creator, promotion, late)
	if not changed.is_empty() and changed.get("id") != creator.get("id"):
		var title := "%s revisits the studio" % changed.name
		var body := "%s now sounds %s about the studio. The audience can check the older coverage in the same archive." % [changed.name, changed.allegiance]
		var refs := [changed.id]
		if not late.is_empty():
			refs.append(late.id)
			body += " It links to the overdue %s commitment." % late.feature_name
		_emit(records, month, "social", title, body, changed.outlet, refs)
	var depth := signals.has("rivals")
	var rivals: Array = signals.get("rivals", [signals.get("rival", {})])
	for rival: Dictionary in rivals:
		if rival.is_empty():
			continue
		var feature := _find(state.features, String(rival.feature))
		var label := String(feature.get("name", "the advertised feature"))
		var refs := [rival.feature, rival.id] if depth else [rival.feature]
		_emit(records, month, "press", "%s posts playable milestone" % rival.game, "%s put a working version of %s in its public build. The comparison thread is open." % [rival.name, label], "The Inventory Ledger", refs)
	if month % 3 == 2 and not state.incidents.is_empty():
		var incident: Dictionary = state.incidents.back()
		var body := "The case file still lists ‘%s’ under month %s. The newest replies have been moved into the original thread." % [incident.title, incident.month]
		_emit(records, month, "forum", "An older thread returns", body, "Workshop Regulars", [incident.id])


static func _emit_creator(records: Array, state: Dictionary, month: int, creator: Dictionary, promotion: String, late: Dictionary) -> void:
	var lines: Array = CREATOR_LINES.get(creator.id, [])
	if lines.is_empty():
		return
	var previous_posts := 0
	for record: Dictionary in state.feed:
		if record.channel == "video" and record.source == creator.outlet:
			previous_posts += 1
	var title := "Month %02d footage with %s" % [month, creator.name]
	var text := String(lines[posmod(int(state.seed) + previous_posts, lines.size())])
	var refs := [creator.id]
	if promotion in ["sponsored", "spectacle"]:
		text += " The appearance is marked as part of the studio's paid campaign."
	if not late.is_empty() and creator.id in ["trace", "rusk", "vale"]:
		text += " The accompanying notes cite %s from month %s." % [late.feature_name, late.announced]
		refs.append(late.id)
	_emit(records, month, "video", title, text, String(creator.outlet), refs)


static func _write_correspondence(records: Array, state: Dictionary, signals: Dictionary, month: int) -> void:
	var incident: Dictionary = signals.get("crisis", {})
	if not incident.is_empty():
		_emit(records, month, "mail", "Response filed: %s" % incident.title, String(incident.get("after", "")), "The studio archive", [incident.id])
	var hiring: Dictionary = signals.get("hiring", {})
	if not hiring.is_empty():
		_emit(records, month, "staff", "Welcome, %s" % hiring.name, "%s has joined as %s. Production has left a start week free for the questions that nobody has written down." % [hiring.name, hiring.role], "People operations", [hiring.id])
	var departing: Dictionary = signals.get("departing", {})
	if not departing.is_empty():
		_emit(records, month, "staff", "Handover notice for %s" % departing.name, "%s has left the %s desk. Future assignments should use the new roster rather than the invitations already on the calendar." % [departing.name, departing.role.to_lower()], "People operations", [departing.id])
	if int(state.get("watch_since", 0)) == month:
		var refs: Array = []
		var promise := _latest_promise(state, "late")
		if not promise.is_empty():
			refs.append(promise.id)
		_emit(records, month, "legal", "Notice of preliminary review", "The Receipts Office has asked the studio to keep the public record intact while it assesses unresolved obligations. The notice gives the studio time to respond.", "Receipts Office", refs)
	if bool(state.get("acquisition_offer", false)) and month % 3 == 0:
		_emit(records, month, "mail", "A buyer has asked to see the schedule", "The interested party requested access to financial and production records. The board is prepared to consider an offer next month.", "Board correspondence", [])


static func _emit(records: Array, month: int, channel: String, title: String, body: String, source: String, refs: Array) -> void:
	records.append({
		"id": "feed-%s-%s-%s" % [month, channel, records.size()],
		"month": month, "channel": channel, "title": title, "body": body, "source": source, "refs": refs
	})


static func _latest_promise(state: Dictionary, status: String = "") -> Dictionary:
	for index: int in range(state.promises.size() - 1, -1, -1):
		var promise: Dictionary = state.promises[index]
		if status.is_empty() or promise.status == status:
			return promise
	return {}


static func _leading_rival(state: Dictionary) -> Dictionary:
	var leader := {}
	for rival: Dictionary in state.rivals:
		if int(rival.progress) >= 65 and (leader.is_empty() or int(rival.progress) > int(leader.progress)):
			leader = rival
	return leader


static func _find(records: Array, id: String) -> Dictionary:
	for record: Dictionary in records:
		if record.get("id") == id:
			return record
	return {}

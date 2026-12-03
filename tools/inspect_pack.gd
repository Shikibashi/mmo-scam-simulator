extends SceneTree

func _initialize() -> void:
	var edition := OS.get_cmdline_user_args()[0]
	var demo := edition == "demo"
	var failures: Array[String] = []
	if OS.has_feature("demo") != demo or OS.has_feature("full") == demo:
		failures.append("edition feature tags")
	if not FileAccess.file_exists("res://content/base_crises.json"):
		failures.append("base crisis data")
	for file in ["full_crises.json", "campaign_arcs.json", "achievements.json"]:
		if FileAccess.file_exists("res://content/" + file) == demo:
			failures.append("edition content split for " + file)
	for path in ["res://simulation/campaign.gd", "res://ui/main.tscn", "res://assets/audio/after_hours.ogg", "res://assets/brand/hero.png"]:
		if not ResourceLoader.exists(path):
			failures.append("required game resource " + path)
	for path in ["res://tests/acceptance.gd", "res://tools/verify_saves.gd", "res://assets/sources/draw_brand.py"]:
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			failures.append("development file included " + path)
	print("Pack %s: %d failures" % [edition, failures.size()])
	for failure in failures:
		printerr(failure)
	quit(0 if failures.is_empty() else 1)

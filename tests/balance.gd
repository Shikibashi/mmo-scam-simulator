extends SceneTree

const Campaign = preload("res://simulation/campaign.gd")
const Policies = preload("res://tests/campaign_policy.gd")

const DIFFICULTIES: Array[String] = ["forgiving", "standard", "brutal"]
const FOUNDERS: Array[String] = ["engineer", "promoter", "producer"]
const ENDINGS: Array[String] = [
	"successful_release", "perpetual_alpha", "acquisition", "bankruptcy",
	"community_revolt", "regulatory_intervention", "studio_turnaround",
]
const START_SEEDS := {"training": 100_079, "holdout": 2_013_607}
const SAMPLE_SIZES := {"training": 256, "holdout": 64}
const SEED_STEP := 1297
const GATE_PERCENT := 25.0


func _initialize() -> void:
	var began := Time.get_ticks_msec()
	var sources := _source_digest()
	var options := _parse_args()
	var reports: Dictionary = {}
	var examples: Dictionary = {}
	var failures: Array[String] = []
	for split: String in START_SEEDS:
		if str(options.get("split", split)) != split:
			continue
		var count: int = int(options.get("count", SAMPLE_SIZES[split]))
		if count <= 0:
			printerr("--count must be positive.")
			quit(2)
			return
		reports[split] = _run_split(split, count, options, examples, failures)
	var observations := _evaluate(reports, examples, options, failures)
	if _source_digest() != sources:
		failures.append("Simulation, content, or policy files changed during the run.")
	var report := {
		"engine": Engine.get_version_info().string,
		"source_sha256": sources,
		"sample_start_seeds": START_SEEDS,
		"sample_step": SEED_STEP,
		"options": options,
		"reports": reports,
		"ending_examples": examples,
		"observations": observations,
		"failures": failures,
		"elapsed_ms": Time.get_ticks_msec() - began,
	}
	var output: String = str(options.get("report", ""))
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file == null:
			failures.append("Could not write report '%s'." % output)
		else:
			file.store_string(JSON.stringify(report, "\t", false) + "\n")
			file.close()
	for observation: String in observations:
		print(observation)
	for failure: String in failures:
		printerr("FAIL: ", failure)
	print("Balance: %d failures, %.2f seconds" % [failures.size(), float(report.elapsed_ms) / 1000.0])
	quit(0 if failures.is_empty() else 1)


func _source_digest() -> Dictionary:
	var hashes := {}
	for directory: String in ["res://simulation", "res://content"]:
		for file: String in DirAccess.get_files_at(directory):
			if file.get_extension() in ["gd", "json"]:
				var path := directory.path_join(file)
				hashes[path] = FileAccess.get_sha256(path)
	for file: String in ["balance.gd", "campaign_policy.gd"]:
		var path := "res://tests".path_join(file)
		hashes[path] = FileAccess.get_sha256(path)
	return hashes


func _parse_args() -> Dictionary:
	var options := {}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--"):
			var fields := argument.substr(2).split("=", true, 1)
			options[fields[0]] = fields[1] if fields.size() > 1 else true
	return options


func _run_split(split: String, count: int, options: Dictionary, examples: Dictionary, failures: Array[String]) -> Dictionary:
	var split_result := {}
	for difficulty: String in DIFFICULTIES:
		if str(options.get("difficulty", difficulty)) != difficulty:
			continue
		var by_strategy: Dictionary = {}
		for strategy: String in Policies.IDS:
			if str(options.get("strategy", strategy)) != strategy:
				continue
			var bucket := _new_bucket()
			for sample in range(count):
				var seed_value: int = int(options.get("seed", int(START_SEEDS[split]) + SEED_STEP * sample))
				var founder: String = str(options.get("founder", FOUNDERS[sample % FOUNDERS.size()]))
				var state := _run_campaign(seed_value, founder, difficulty, strategy, failures)
				if state.is_empty():
					continue
				_add_sample(bucket, state)
				var ending: String = str(state.ending)
				if not examples.has(ending):
					examples[ending] = {"split": split, "seed": seed_value, "founder": founder, "difficulty": difficulty, "strategy": strategy, "month": int(state.month)}
			if int(bucket.count) != count:
				failures.append("%s / %s / %s completed %d of %d campaigns." % [split, difficulty, strategy, bucket.count, count])
			by_strategy[strategy] = _summarize(bucket)
			print("%s / %s / %s: %d runs, endings %s" % [split, difficulty, strategy, bucket.count, bucket.endings])
		split_result[difficulty] = by_strategy
	return split_result


func _new_bucket() -> Dictionary:
	return {
		"count": 0, "endings": {}, "cash": 0, "credibility": 0,
		"completion": 0.0, "refunds": 0, "turns": 0, "funded_alpha_runs": 0,
	}


func _run_campaign(seed_value: int, founder: String, difficulty: String, strategy: String, failures: Array[String]) -> Dictionary:
	var state: Dictionary = Campaign.new_campaign(seed_value, founder, difficulty, "main", "none", "full", 1)
	for _step in range(int(state.max_months)):
		var input: Dictionary = Policies.draft_for(state, strategy)
		var result: Dictionary = Campaign.resolve_month(state, input)
		if not result.ok:
			if failures.size() < 10:
				failures.append("Rejected policy action seed=%d founder=%s difficulty=%s strategy=%s month=%d: %s" % [seed_value, founder, difficulty, strategy, state.month, result.error])
			return {}
		state = result.state
		if not state.ending.is_empty():
			return state
	if failures.size() < 10:
		failures.append("Exceeded campaign horizon for seed=%d founder=%s difficulty=%s strategy=%s." % [seed_value, founder, difficulty, strategy])
	return {}


func _add_sample(bucket: Dictionary, state: Dictionary) -> void:
	var ending: String = str(state.ending)
	bucket.count += 1
	bucket.endings[ending] = int(bucket.endings.get(ending, 0)) + 1
	if ending == "perpetual_alpha" and "alpha_open" in state.achievements:
		bucket.funded_alpha_runs += 1
	bucket.cash += int(state.cash)
	bucket.credibility += int(state.credibility)
	bucket.completion += _work_completed(state)
	bucket.refunds += int(state.refund_due)
	bucket.turns += int(state.month)


func _work_completed(state: Dictionary) -> float:
	var total := 0
	var completed := 0
	for feature: Dictionary in state.features:
		if feature.core:
			total += int(feature.required)
			completed += mini(int(feature.work), int(feature.required))
	return 100.0 * float(completed) / float(maxi(1, total))


func _summarize(bucket: Dictionary) -> Dictionary:
	var denominator := float(maxi(1, int(bucket.count)))
	return {
		"count": bucket.count,
		"endings": bucket.endings,
		"funded_alpha_runs": bucket.funded_alpha_runs,
		"mean_cash": float(bucket.cash) / denominator,
		"mean_credibility": float(bucket.credibility) / denominator,
		"mean_core_percent": float(bucket.completion) / denominator,
		"mean_refunds_due": float(bucket.refunds) / denominator,
		"mean_ending_turn": float(bucket.turns) / denominator,
	}


func _evaluate(reports: Dictionary, examples: Dictionary, options: Dictionary, failures: Array[String]) -> Array[String]:
	var observations: Array[String] = []
	var standard: Dictionary = reports.get("holdout", {}).get("standard", {})
	if standard.has("development"):
		var development: Dictionary = standard.development
		var promotion: Dictionary = standard.get("promotion", {})
		var release_rate := _rate(development, ["successful_release", "studio_turnaround"])
		var alpha_rate := 100.0 * float(promotion.get("funded_alpha_runs", 0)) / float(maxi(1, int(promotion.get("count", 0))))
		observations.append("Standard holdout: development sustainable release %.1f%%; promotion perpetual alpha %.1f%%." % [release_rate, alpha_rate])
		if not options.has("no-gates"):
			if release_rate < GATE_PERCENT:
				failures.append("Development policy missed the %.0f%% sustainable release gate." % GATE_PERCENT)
			if not promotion.is_empty() and alpha_rate < GATE_PERCENT:
				failures.append("Promotion policy missed the %.0f%% perpetual alpha gate." % GATE_PERCENT)
	var missing := ENDINGS.filter(func(ending: String) -> bool: return not examples.has(ending))
	observations.append("Endings absent from policy sample: %s." % str(missing))
	for split: String in reports:
		for difficulty: String in reports[split]:
			var dominant := _dominant_policy(reports[split][difficulty])
			if not dominant.is_empty():
				observations.append("Balance review: %s leads all evaluated means in %s / %s." % [dominant, split, difficulty])
	return observations


func _rate(bucket: Dictionary, endings: Array[String]) -> float:
	if bucket.is_empty():
		return 0.0
	var amount := 0
	for ending: String in endings:
		amount += int(bucket.endings.get(ending, 0))
	return 100.0 * float(amount) / float(maxi(1, int(bucket.count)))


func _dominant_policy(policies: Dictionary) -> String:
	if policies.size() < 2:
		return ""
	for candidate: String in policies:
		var metrics: Dictionary = policies[candidate]
		var leads: bool = true
		for opponent: String in policies:
			if candidate == opponent:
				continue
			var other: Dictionary = policies[opponent]
			leads = leads and (
				metrics.mean_cash >= other.mean_cash
				and metrics.mean_credibility >= other.mean_credibility
				and metrics.mean_core_percent >= other.mean_core_percent
				and metrics.mean_refunds_due <= other.mean_refunds_due
				and _rate(metrics, ["successful_release", "studio_turnaround"]) >= _rate(other, ["successful_release", "studio_turnaround"])
				and _rate(metrics, ["perpetual_alpha", "acquisition"]) >= _rate(other, ["perpetual_alpha", "acquisition"])
			)
		if leads:
			return candidate
	return ""

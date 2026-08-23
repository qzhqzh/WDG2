extends SceneTree

## Read-only content router for designers and automation.
##
## Examples:
##   godot --headless --path . --script res://scripts/tools/content_query.gd -- list
##   godot --headless --path . --script res://scripts/tools/content_query.gd -- scenario tang_changan
##   godot --headless --path . --script res://scripts/tools/content_query.gd -- building TangCrossbowTerrace
##   godot --headless --path . --script res://scripts/tools/content_query.gd -- assets ming_longjiang

const SCENARIOS_PATH := "res://data/scenarios.json"
const BUILDINGS_PATH := "res://data/buildings.json"

var _scenarios: Array = []
var _buildings: Array = []


func _initialize() -> void:
	_scenarios = _load_json(SCENARIOS_PATH).get("scenarios", [])
	_buildings = _load_json(BUILDINGS_PATH).get("buildings", [])
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_print_help()
		quit(0)
		return

	var command := str(args[0]).to_lower()
	match command:
		"list":
			_print_json(_list_scenarios())
		"scenario", "route":
			if not _require_id(args, "scenario <scenario_id>"):
				return
			var scenario := _find_by_id(_scenarios, str(args[1]))
			if scenario.is_empty():
				_fail("Unknown scenario_id: %s" % args[1])
				return
			_print_json(_scenario_route(scenario))
		"building":
			if not _require_id(args, "building <building_id>"):
				return
			var building := _find_by_id(_buildings, str(args[1]))
			if building.is_empty():
				_fail("Unknown building_id: %s" % args[1])
				return
			_print_json({
				"building": building,
				"scenario": _scenario_summary(_find_by_id(_scenarios, str(building.get("scenario_id", "")))),
			})
		"assets":
			if not _require_id(args, "assets <scenario_id>"):
				return
			var scenario := _find_by_id(_scenarios, str(args[1]))
			if scenario.is_empty():
				_fail("Unknown scenario_id: %s" % args[1])
				return
			_print_json({
				"scenario": _scenario_summary(scenario),
				"assets": _scenario_assets(scenario),
			})
		"help", "--help", "-h":
			_print_help()
		_:
			_fail("Unknown command: %s" % command)
			return
	quit(0)


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_fail("Missing content file: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_fail("Cannot open content file: %s" % path)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		_fail("Invalid JSON object: %s" % path)
		return {}
	return parsed


func _find_by_id(entries: Array, entry_id: String) -> Dictionary:
	for entry in entries:
		if str(entry.get("id", "")) == entry_id:
			return entry
	return {}


func _list_scenarios() -> Dictionary:
	var entries: Array = []
	for scenario in _scenarios:
		entries.append(_scenario_summary(scenario))
	return {
		"count": entries.size(),
		"scenarios": entries,
		"next": "scenario <scenario_id>",
	}


func _scenario_summary(scenario: Dictionary) -> Dictionary:
	if scenario.is_empty():
		return {}
	return {
		"id": scenario.get("id", ""),
		"title": scenario.get("title", ""),
		"era": scenario.get("era", ""),
		"location": scenario.get("location", ""),
		"status": scenario.get("development_status", ""),
	}


func _scenario_route(scenario: Dictionary) -> Dictionary:
	var roster: Array = []
	for building_id in scenario.get("building_roster", []):
		var building := _find_by_id(_buildings, str(building_id))
		roster.append({
			"id": building.get("id", building_id),
			"name": building.get("name", ""),
			"role": building.get("role", ""),
			"placement": building.get("placement", "ground"),
			"projectile_kind": building.get("projectile_kind", ""),
			"asset": building.get("visual", {}).get("texture", ""),
			"evidence_boundary": building.get("evidence_boundary", ""),
		})
	return {
		"scenario": _scenario_summary(scenario),
		"story_summary": scenario.get("story_summary", ""),
		"historical_note": scenario.get("historical_note", ""),
		"guide_character_id": scenario.get("guide_character_id", ""),
		"spawn_rift": scenario.get("spawn_rift", {}),
		"building_roster": roster,
		"assets": _scenario_assets(scenario),
		"sources": scenario.get("sources", []),
		"canonical_files": [SCENARIOS_PATH, BUILDINGS_PATH],
	}


func _scenario_assets(scenario: Dictionary) -> Array:
	var assets: Array = [
		{"kind": "environment", "path": scenario.get("environment_texture", "")},
		{"kind": "guide_portrait", "path": scenario.get("portrait", "")},
		{"kind": "core", "path": scenario.get("core_texture", "")},
		{"kind": "spawn_rift", "path": scenario.get("spawn_rift", {}).get("texture", "")},
	]
	var seen_paths: Dictionary = {}
	for building_id in scenario.get("building_roster", []):
		var building := _find_by_id(_buildings, str(building_id))
		var texture_path := str(building.get("visual", {}).get("texture", ""))
		if not texture_path.is_empty() and not seen_paths.has(texture_path):
			seen_paths[texture_path] = true
			assets.append({"kind": "building_atlas", "path": texture_path})
	return assets


func _require_id(args: PackedStringArray, usage: String) -> bool:
	if args.size() >= 2:
		return true
	_fail("Missing id. Usage: %s" % usage)
	return false


func _print_json(value) -> void:
	print(JSON.stringify(value, "  ", false))


func _print_help() -> void:
	print("WDG2 content router")
	print("  list")
	print("  scenario <scenario_id>   # story, roster, assets, sources")
	print("  building <building_id>   # complete canonical building record")
	print("  assets <scenario_id>     # runtime asset paths")


func _fail(message: String) -> void:
	push_error(message)
	quit(2)

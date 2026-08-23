extends SceneTree

var failures: Array[String] = []

const REQUIRED_ROUTES := [
	"res://README.md",
	"res://docs/README.md",
	"res://assets/README.md",
	"res://assets/sprites/buildings/README.md",
	"res://assets/sprites/rifts/README.md",
	"res://data/README.md",
	"res://docs/engineering/内容与素材管线.md",
	"res://scripts/tools/content_query.gd",
]


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] " + message)


func _run() -> void:
	for route in REQUIRED_ROUTES:
		_check(FileAccess.file_exists(route), "内容路由存在：%s" % route)

	var scenario_data := _load_json("res://data/scenarios.json")
	var building_data := _load_json("res://data/buildings.json")
	var buildings_by_id: Dictionary = {}
	for building in building_data.get("buildings", []):
		buildings_by_id[str(building.get("id", ""))] = building

	var unique_ids: Dictionary = {}
	var unique_rift_textures: Dictionary = {}
	for scenario in scenario_data.get("scenarios", []):
		var scenario_id := str(scenario.get("id", ""))
		var roster: Array = scenario.get("building_roster", [])
		_check(roster.size() == 4, "%s 有四种专属工造" % scenario_id)
		_check(not scenario.get("sources", []).is_empty(), "%s 有史料来源路由" % scenario_id)
		var rift: Dictionary = scenario.get("spawn_rift", {})
		var rift_texture := str(rift.get("texture", ""))
		_check(not str(rift.get("id", "")).is_empty(), "%s 有裂隙稳定 ID" % scenario_id)
		_check(not str(rift.get("description", "")).is_empty(), "%s 有裂隙叙事说明" % scenario_id)
		_check(not str(rift.get("evidence_boundary", "")).is_empty(), "%s 有裂隙证据边界" % scenario_id)
		_check(not unique_rift_textures.has(rift_texture), "%s 使用时代专属裂隙素材" % scenario_id)
		unique_rift_textures[rift_texture] = true
		_check(ResourceLoader.exists(rift_texture), "%s 的裂隙运行时素材存在" % scenario_id)
		_check(float(scenario.get("path_waypoints", [[-1]])[0][0]) >= 0.0, "%s 的出怪点在可见地图内" % scenario_id)
		if bool(rift.get("matte_key", false)):
			_check(ResourceLoader.exists("res://assets/shaders/rift_matte_key.gdshader"), "%s 的浅色底抠像材质存在" % scenario_id)
		for roster_index in range(roster.size()):
			var building_id := str(roster[roster_index])
			_check(not unique_ids.has(building_id), "%s 没有被其他时代复用" % building_id)
			unique_ids[building_id] = true
			var building: Dictionary = buildings_by_id.get(building_id, {})
			_check(not building.is_empty(), "%s 有规范数据" % building_id)
			_check(building.get("scenario_id", "") == scenario_id, "%s 正确归属 %s" % [building_id, scenario_id])
			_check(not str(building.get("history_note", "")).is_empty(), "%s 有历史说明" % building_id)
			_check(not str(building.get("evidence_boundary", "")).is_empty(), "%s 有证据边界" % building_id)
			_check(not str(building.get("story_link", "")).is_empty(), "%s 有剧情关联" % building_id)
			var visual: Dictionary = building.get("visual", {})
			var texture_path := str(visual.get("texture", ""))
			_check(ResourceLoader.exists(texture_path), "%s 的运行时素材存在" % building_id)
			var region: Array = visual.get("region", [])
			_check(region.size() == 4 and float(region[2]) > 0.0 and float(region[3]) > 0.0, "%s 的图集区域有效" % building_id)
			if roster_index == 0:
				_check(building.get("placement", "") == "road", "%s 的首个工造是道路设施" % scenario_id)
				_check(bool(building.get("road_blocker", false)), "%s 的道路设施会阻挡敌人" % scenario_id)
				_check(bool(visual.get("align_to_road", false)), "%s 的拒栅会按道路方向旋转" % scenario_id)

	_check(unique_ids.size() == 12, "三时层共十二个互不复用的建筑 ID")
	_check(unique_rift_textures.size() == 3, "三时层共三套互不复用的出怪裂隙")
	var provenance := _read_text("res://assets/scenarios/ASSET_PROVENANCE.md")
	for atlas_path in [
		"assets/sprites/buildings/dragonbone/building-atlas-v1.png",
		"assets/sprites/buildings/tang/building-atlas-v1.png",
		"assets/sprites/buildings/ming/building-atlas-v1.png",
	]:
		_check(provenance.contains(atlas_path), "素材生成记录包含 %s" % atlas_path)
	for rift_path in [
		"assets/sprites/rifts/dragonbone/spawn-rift-v1.png",
		"assets/sprites/rifts/tang/spawn-rift-v1.png",
		"assets/sprites/rifts/ming/spawn-rift-v1.png",
	]:
		_check(provenance.contains(rift_path), "素材生成记录包含 %s" % rift_path)

	if failures.is_empty():
		print("[PASS] content structure regression test completed")
		quit(0)
	else:
		quit(1)


func _load_json(path: String) -> Dictionary:
	var text := _read_text(path)
	var parsed = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_as_text() if file != null else ""

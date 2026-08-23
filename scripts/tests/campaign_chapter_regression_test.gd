extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		failures.append(message)
		push_error("[FAIL] " + message)


func _run() -> void:
	var config: Node = root.get_node("ConfigSystem")
	var chapters: Array = config.get_campaign_chapters()
	_check(chapters.size() == 2, "战役配置包含零号异常和第一可信历史篇")

	var anomaly: Dictionary = config.get_campaign_chapter("chapter_00_dragonbone_anomaly")
	_check(anomaly.get("playable", false), "当前零号异常保持可玩")
	_check("period_01_paleolithic" in anomaly.get("completion_unlocks", []), "零号异常结篇指向第一可信时层")

	var paleolithic: Dictionary = config.get_campaign_chapter("chapter_01_paleolithic_migration")
	_check(paleolithic.get("status", "") == "preproduction", "旧石器篇明确标记为制作中而非伪装成可玩")
	_check(paleolithic.get("missions", []).size() == 4, "旧石器篇包含四项差异化任务")
	_check(paleolithic.get("mechanics", []).size() == 4, "旧石器篇定义迁徙、火种、石料和读迹机制")
	_check(paleolithic.get("archive_characters", []).size() == 3, "史前人物使用三个档案代号")
	_check(paleolithic.get("buildings", []).size() == 4, "旧石器篇已有首批建筑职责与史实边界")

	if failures.is_empty():
		print("[PASS] campaign chapter regression test completed")
		quit(0)
	else:
		quit(1)

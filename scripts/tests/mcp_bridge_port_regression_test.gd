extends SceneTree

const TEST_PORT := 46510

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
	var blocker := TCPServer.new()
	_check(blocker.listen(TEST_PORT, "127.0.0.1") == OK, "测试端口可以建立占用场景")

	var bridge_script: Script = load("res://addons/godot-mcp/mcp_bridge.gd")
	var bridge: Node = bridge_script.new()
	bridge.port = TEST_PORT
	root.add_child(bridge)
	_check(not bridge.start(), "端口已占用时桥接启动返回失败而不终止编辑器")
	_check(not bridge.is_listening(), "失败的桥接不会进入伪监听状态")

	bridge.stop()
	bridge.queue_free()
	blocker.stop()

	var clean_bridge: Node = bridge_script.new()
	clean_bridge.port = TEST_PORT
	root.add_child(clean_bridge)
	_check(clean_bridge.start(), "端口释放后桥接可以正常监听")
	_check(clean_bridge.is_listening(), "正常桥接会报告监听状态")
	clean_bridge.stop()
	clean_bridge.queue_free()

	if failures.is_empty():
		print("[PASS] MCP bridge port regression test completed")
		quit(0)
	else:
		quit(1)

@tool
extends EditorPlugin

func _enter_tree() -> void:
	call_deferred("_run_retarget_setup")

func _run_retarget_setup() -> void:
	print("\n=== NALLUR HEADLESS RETARGET PLUGIN ===")
	var setup_script := load("res://scripts/setup_humanoid_retarget.gd")
	if setup_script == null:
		push_error("Could not load humanoid retarget setup script.")
		return
	var setup_instance = setup_script.new()
	setup_instance.call("_run")

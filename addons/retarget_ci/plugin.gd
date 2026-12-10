@tool
extends EditorPlugin

func _enter_tree() -> void:
	# Never regenerate assets merely because the editor/project was opened.
	# Explicitly opt in for automated retarget runs.
	if OS.get_environment("NALLUR_RUN_RETARGET_SETUP") == "1":
		call_deferred("_run_retarget_setup")
	else:
		print("Retarget setup is opt-in. Set NALLUR_RUN_RETARGET_SETUP=1 to run it.")

func _run_retarget_setup() -> void:
	print("\n=== NALLUR HEADLESS RETARGET PLUGIN ===")
	var setup_script := load("res://scripts/setup_humanoid_retarget.gd")
	if setup_script == null:
		push_error("Could not load humanoid retarget setup script.")
		return
	var setup_instance = setup_script.new()
	await setup_instance.call("_run")
	# In CI, exit as soon as the awaited scan/reimport pipeline completes instead
	# of burning thousands of idle headless editor frames.
	if DisplayServer.get_name() == "headless":
		get_tree().quit()

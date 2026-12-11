extends SceneTree

# Audits the raw GLB files directly. This avoids relying on editor-generated
# .godot/imported/*.scn files, which may be absent when an Android import fails.
const PACK_DIR := "res://assets/models/candidates/male_adult_04_complete"

func _initialize() -> void:
    call_deferred("_audit")

func _audit() -> void:
    print("=== MALE ADULT 04 RAW GLB AUDIT ===")
    print("Godot: ", Engine.get_version_info().string)
    print("Pack: ", PACK_DIR)

    var files := _find_glbs(PACK_DIR)
    print("GLB files found: ", files.size())
    if files.is_empty():
        print("FAIL: No GLB files found at the configured pack path.")
        quit(1)
        return

    var loaded_count := 0
    var failed_count := 0
    var total_animations := 0
    var total_skeletons := 0

    for path in files:
        print("\n--- ", path)
        var document := GLTFDocument.new()
        var state := GLTFState.new()
        var error: Error = document.append_from_file(ProjectSettings.globalize_path(path), state)
        if error != OK:
            failed_count += 1
            print("GLB PARSE FAILED: ", error_string(error), " (", error, ")")
            continue

        var instance: Node = document.generate_scene(state)
        if instance == null:
            failed_count += 1
            print("SCENE GENERATION FAILED")
            continue

        loaded_count += 1
        root.add_child(instance)

        var skeletons: Array[Skeleton3D] = []
        var players: Array[AnimationPlayer] = []
        _collect(instance, skeletons, players)

        print("GLB parsed: YES")
        print("Skeleton3D nodes: ", skeletons.size())
        for skeleton in skeletons:
            total_skeletons += 1
            print("  Skeleton: ", skeleton.get_path(), " | bones=", skeleton.get_bone_count())
            if skeleton.get_bone_count() > 0:
                var bone_names := PackedStringArray()
                for bone_index in range(mini(skeleton.get_bone_count(), 12)):
                    bone_names.append(skeleton.get_bone_name(bone_index))
                print("  First bones: ", ", ".join(bone_names))

        print("AnimationPlayers: ", players.size())
        for player in players:
            print("  Player: ", player.get_path())
            for library_name in player.get_animation_library_list():
                var library := player.get_animation_library(library_name)
                if library == null:
                    continue
                for animation_name in library.get_animation_list():
                    var animation := library.get_animation(animation_name)
                    if animation == null:
                        continue
                    total_animations += 1
                    print("    Animation: ", animation_name,
                        " | length=", snappedf(animation.length, 0.001),
                        " | tracks=", animation.get_track_count())
                    var track_limit := mini(animation.get_track_count(), 5)
                    for track_index in range(track_limit):
                        print("      Track ", track_index, ": ",
                            animation.track_get_path(track_index))

        instance.free()

    print("\n=== AUDIT SUMMARY ===")
    print("GLBs parsed successfully: ", loaded_count, "/", files.size())
    print("GLBs failed: ", failed_count)
    print("Skeleton nodes: ", total_skeletons)
    print("Animation clips discovered: ", total_animations)
    if failed_count > 0 or loaded_count != files.size():
        print("RESULT: FAIL — resolve GLB parsing failures before integration.")
        quit(1)
    else:
        print("RESULT: RAW GLB PARSING PASSED.")
        print("NOTE: This does not prove cross-file skeleton compatibility or in-game playback.")
        quit(0)

func _find_glbs(directory: String) -> Array[String]:
    var output: Array[String] = []
    var dir := DirAccess.open(directory)
    if dir == null:
        return output
    dir.list_dir_begin()
    var entry := dir.get_next()
    while entry != "":
        var full_path := directory.path_join(entry)
        if dir.current_is_dir():
            if not entry.begins_with("."):
                output.append_array(_find_glbs(full_path))
        elif entry.to_lower().ends_with(".glb"):
            output.append(full_path)
        entry = dir.get_next()
    dir.list_dir_end()
    output.sort()
    return output

func _collect(node: Node, skeletons: Array[Skeleton3D], players: Array[AnimationPlayer]) -> void:
    if node is Skeleton3D:
        skeletons.append(node as Skeleton3D)
    if node is AnimationPlayer:
        players.append(node as AnimationPlayer)
    for child in node.get_children():
        _collect(child, skeletons, players)

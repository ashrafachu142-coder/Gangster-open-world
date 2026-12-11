extends SceneTree

const PACK_DIR := "res://assets/models/candidates/male_adult_04_animated_pack"

func _initialize() -> void:
    call_deferred("_audit")

func _audit() -> void:
    print("=== MALE ADULT 04 ANIMATED PACK AUDIT ===")
    var files := _find_glbs(PACK_DIR)
    print("GLB files found: ", files.size())
    if files.is_empty():
        print("FAIL: No staged GLB files. Run the pack installer first.")
        quit(1)
        return

    var total_animations := 0
    for path in files:
        print("\n--- ", path)
        var packed := load(path) as PackedScene
        if packed == null:
            print("Could not load as PackedScene")
            continue
        var instance := packed.instantiate()
        root.add_child(instance)
        var skeletons: Array[Skeleton3D] = []
        var players: Array[AnimationPlayer] = []
        _collect(instance, skeletons, players)
        print("Skeleton3D nodes: ", skeletons.size())
        for skeleton in skeletons:
            print("Skeleton: ", skeleton.get_path(), " | bones=", skeleton.get_bone_count())
        print("AnimationPlayers: ", players.size())
        for player in players:
            print("Player: ", player.get_path())
            for library_name in player.get_animation_library_list():
                var library := player.get_animation_library(library_name)
                if library == null:
                    continue
                for animation_name in library.get_animation_list():
                    var anim := library.get_animation(animation_name)
                    total_animations += 1
                    print("  Animation: ", animation_name,
                        " | length=", snappedf(anim.length, 0.001),
                        " | tracks=", anim.get_track_count())
        instance.queue_free()

    print("\nTotal animation clips discovered: ", total_animations)
    print("NOTE: Metadata audit only; it does not prove retargeting or in-game playback.")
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
    elif node is AnimationPlayer:
        players.append(node as AnimationPlayer)
    for child in node.get_children():
        _collect(child, skeletons, players)

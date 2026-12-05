extends CanvasLayer
## Speed-triggered directional screen blur. UI remains sharp on higher CanvasLayer layers.

var _blur_rect: ColorRect
var _shader_material: ShaderMaterial

const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform vec2 blur_direction = vec2(0.0, -1.0);
uniform float blur_strength = 0.0;
void fragment() {
    vec2 step_uv = normalize(blur_direction + vec2(0.00001)) * blur_strength;
    vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0) * 0.36;
    c += textureLod(screen_texture, SCREEN_UV + step_uv * 0.20, 0.0) * 0.16;
    c += textureLod(screen_texture, SCREEN_UV - step_uv * 0.20, 0.0) * 0.16;
    c += textureLod(screen_texture, SCREEN_UV + step_uv * 0.45, 0.0) * 0.12;
    c += textureLod(screen_texture, SCREEN_UV - step_uv * 0.45, 0.0) * 0.12;
    c += textureLod(screen_texture, SCREEN_UV + step_uv, 0.0) * 0.04;
    c += textureLod(screen_texture, SCREEN_UV - step_uv, 0.0) * 0.04;
    COLOR = vec4(c.rgb, 1.0);
}
"""

func _ready() -> void:
    layer = 5
    _blur_rect = ColorRect.new()
    _blur_rect.name = "SpeedBlurOverlay"
    _blur_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _shader_material = ShaderMaterial.new()
    var shader := Shader.new()
    shader.code = BLUR_SHADER
    _shader_material.shader = shader
    _blur_rect.material = _shader_material
    add_child(_blur_rect)
    _blur_rect.visible = false

func _read_velocity(node: Object) -> Vector3:
    if not is_instance_valid(node):
        return Vector3.ZERO
    var value: Variant = node.get("velocity")
    if value is Vector3:
        return value
    return Vector3.ZERO

func _process(_delta: float) -> void:
    if not is_instance_valid(_shader_material):
        return
    if not GameState.is_playing or GameState.is_paused:
        _blur_rect.visible = false
        return

    var driving := is_instance_valid(GameState.active_vehicle)
    var source: Object = GameState.active_vehicle if driving else GameState.player
    var world_velocity := _read_velocity(source)
    var speed := Vector2(world_velocity.x, world_velocity.z).length()
    var intensity := clampf((speed - 4.2) / 21.0, 0.0, 1.0)
    if not driving:
        intensity *= 0.42
    _blur_rect.visible = intensity > 0.025
    if not _blur_rect.visible:
        return

    var cam := get_viewport().get_camera_3d()
    var screen_dir := Vector2(0.0, -1.0)
    if is_instance_valid(cam):
        screen_dir = Vector2(world_velocity.dot(cam.global_basis.x), world_velocity.dot(cam.global_basis.y))
        if screen_dir.length() < 0.01:
            screen_dir = Vector2(0.0, -1.0)
        else:
            screen_dir = screen_dir.normalized()
    _shader_material.set_shader_parameter("blur_direction", screen_dir)
    _shader_material.set_shader_parameter("blur_strength", intensity * 0.0065)

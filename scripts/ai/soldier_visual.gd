class_name SoldierVisual
extends Node3D

## Articulated procedural tactical soldier rig (helmet, NVG mount, balaclava,
## plate carrier, mag pouches, backpack, team armbands, hinged legs, rifle and
## muzzle flash) with stride animation, crouch tuck, hit stagger and death fall.

var muzzle_point: Node3D

var _upper: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _flash: MeshInstance3D
var _walk_phase: float = 0.0
var _crouch_blend: float = 0.0
var _flash_timer: float = 0.0
var _death_blend: float = 0.0
var _stagger: float = 0.0
var _is_dead: bool = false


func build(is_enemy: bool) -> void:
	var camo_key: StringName = &"camo_enemy" if is_enemy else &"camo_ally"
	var camo_pair: Dictionary = ProceduralTextures.get_pair(camo_key)
	var uniform_mat: StandardMaterial3D = _make_tex_mat(camo_pair, Color.WHITE, 0.94, 0.0)
	var vest_col: Color = Color(0.18, 0.17, 0.15) if is_enemy else Color(0.24, 0.27, 0.20)
	var vest_mat: StandardMaterial3D = _make_solid(vest_col, 0.88, 0.04)
	var helmet_mat: StandardMaterial3D = _make_solid(
		Color(0.20, 0.19, 0.15) if is_enemy else Color(0.26, 0.29, 0.22), 0.72, 0.12
	)
	var skin_mat: StandardMaterial3D = _make_solid(Color(0.64, 0.49, 0.37), 0.88, 0.0)
	var dark_mat: StandardMaterial3D = _make_solid(Color(0.11, 0.11, 0.12), 0.65, 0.15)
	var gun_mat: StandardMaterial3D = _make_solid(Color(0.14, 0.14, 0.15), 0.42, 0.78)
	var band_col: Color = Color(0.82, 0.18, 0.14) if is_enemy else Color(0.20, 0.62, 0.92)
	var band_mat: StandardMaterial3D = _make_solid(band_col, 0.70, 0.0)

	# Hinged left and right legs with kneepads and combat boots
	_leg_l = _build_leg("LegL", Vector3(-0.11, 0.82, 0.0), uniform_mat, dark_mat)
	_leg_r = _build_leg("LegR", Vector3(0.11, 0.82, 0.0), uniform_mat, dark_mat)
	add_child(_leg_l)
	add_child(_leg_r)

	# Upper torso pivot for crouch lean, hit stagger and aim posture
	_upper = Node3D.new()
	_upper.name = "UpperBody"
	_upper.position = Vector3(0.0, 0.84, 0.0)
	add_child(_upper)

	_add_box(_upper, "Pelvis", Vector3(0.0, 0.03, 0.0), Vector3(0.36, 0.18, 0.24), uniform_mat)
	_add_box(_upper, "Torso", Vector3(0.0, 0.32, 0.0), Vector3(0.42, 0.48, 0.26), vest_mat)
	_add_box(_upper, "MagPouch", Vector3(0.0, 0.24, -0.15), Vector3(0.28, 0.16, 0.07), dark_mat)
	_add_box(_upper, "Backpack", Vector3(0.0, 0.34, 0.18), Vector3(0.32, 0.40, 0.14), vest_mat)
	# Shoulders, upper/lower arms and distinct team armband
	_add_box(_upper, "ArmL", Vector3(-0.24, 0.34, -0.16), Vector3(0.13, 0.14, 0.44), uniform_mat)
	_add_box(_upper, "ArmR", Vector3(0.24, 0.34, -0.14), Vector3(0.13, 0.14, 0.40), uniform_mat)
	_add_box(_upper, "BandL", Vector3(-0.25, 0.42, 0.0), Vector3(0.15, 0.09, 0.16), band_mat)
	_add_box(_upper, "BandR", Vector3(0.25, 0.42, 0.0), Vector3(0.15, 0.09, 0.16), band_mat)

	# Head with balaclava, visor strip, tactical helmet and NVG bracket
	_add_box(_upper, "Neck", Vector3(0.0, 0.60, 0.0), Vector3(0.13, 0.08, 0.13), dark_mat)
	_add_box(_upper, "Head", Vector3(0.0, 0.72, 0.0), Vector3(0.22, 0.24, 0.22), skin_mat)
	_add_box(_upper, "Mask", Vector3(0.0, 0.66, -0.02), Vector3(0.23, 0.12, 0.22), dark_mat)
	_add_box(_upper, "Goggles", Vector3(0.0, 0.75, -0.115), Vector3(0.19, 0.065, 0.04), dark_mat)
	_add_box(_upper, "Helmet", Vector3(0.0, 0.80, 0.0), Vector3(0.27, 0.15, 0.28), helmet_mat)
	_add_box(_upper, "NvgMount", Vector3(0.0, 0.81, -0.148), Vector3(0.07, 0.07, 0.03), dark_mat)

	# Rifle body, barrel, mag and muzzle flash
	_add_box(_upper, "RifleBody", Vector3(0.18, 0.34, -0.34), Vector3(0.055, 0.085, 0.44), gun_mat)
	_add_box(_upper, "RifleMag", Vector3(0.18, 0.24, -0.36), Vector3(0.032, 0.14, 0.055), dark_mat)
	_add_cyl(_upper, "RifleBarrel", Vector3(0.18, 0.35, -0.68), 0.015, 0.34, gun_mat)

	muzzle_point = Node3D.new()
	muzzle_point.position = Vector3(0.18, 0.35, -0.88)
	_upper.add_child(muzzle_point)

	_flash = MeshInstance3D.new()
	var sp: SphereMesh = SphereMesh.new()
	sp.radius = 0.11
	sp.height = 0.22
	sp.radial_segments = 6
	sp.rings = 4
	_flash.mesh = sp
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.80, 0.32, 0.92)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash.material_override = fm
	_flash.layers = Game.RENDER_EFFECTS
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	muzzle_point.add_child(_flash)


func trigger_flash() -> void:
	if _flash != null:
		_flash.visible = true
		_flash.scale = Vector3.ONE * randf_range(0.75, 1.35)
		_flash_timer = 0.045


func trigger_stagger() -> void:
	_stagger = 1.0


func set_dead(dead: bool) -> void:
	_is_dead = dead
	if not dead:
		_death_blend = 0.0
		_stagger = 0.0
		rotation = Vector3.ZERO
		position = Vector3.ZERO


func update_pose(delta: float, h_speed: float, want_crouch: bool) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _flash != null:
			_flash.visible = false

	if _is_dead:
		_death_blend = minf(1.0, _death_blend + delta * 3.8)
		rotation.x = lerpf(0.0, deg_to_rad(-88.0), _death_blend)
		position.y = lerpf(0.0, 0.20, _death_blend)
		return

	_stagger = maxf(0.0, _stagger - delta * 5.0)
	var c_target: float = 1.0 if want_crouch else 0.0
	_crouch_blend = lerpf(_crouch_blend, c_target, clampf(delta * 8.0, 0.0, 1.0))

	if h_speed > 0.25:
		_walk_phase += delta * (4.0 + h_speed * 2.1)
		var swing: float = sin(_walk_phase) * clampf(h_speed / 3.8, 0.2, 1.0) * 0.56
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	_upper.position.y = lerpf(0.84, 0.52, _crouch_blend)
	_upper.rotation.x = lerpf(0.0, -0.18, _crouch_blend) + _stagger * 0.24


func _build_leg(
	node_name: String,
	pivot_pos: Vector3,
	uniform_mat: StandardMaterial3D,
	dark_mat: StandardMaterial3D
) -> Node3D:
	var leg: Node3D = Node3D.new()
	leg.name = node_name
	leg.position = pivot_pos
	_add_box(leg, "Thigh", Vector3(0.0, -0.22, 0.0), Vector3(0.16, 0.42, 0.17), uniform_mat)
	_add_box(leg, "Knee", Vector3(0.0, -0.44, -0.08), Vector3(0.13, 0.12, 0.06), dark_mat)
	_add_box(leg, "Calf", Vector3(0.0, -0.60, 0.0), Vector3(0.14, 0.34, 0.15), uniform_mat)
	_add_box(leg, "Boot", Vector3(0.0, -0.78, -0.04), Vector3(0.14, 0.12, 0.25), dark_mat)
	return leg


func _add_box(
	parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D
) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.layers = Game.RENDER_CHARACTERS
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(inst)


func _add_cyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	length: float,
	mat: StandardMaterial3D
) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 8
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	inst.layers = Game.RENDER_CHARACTERS
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)


func _make_tex_mat(
	pair: Dictionary, tint: Color, rough: float, metal: float
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = metal
	mat.uv1_scale = Vector3(2.2, 2.2, 2.2)
	mat.albedo_texture = pair["albedo"] as Texture2D
	mat.normal_enabled = true
	mat.normal_texture = pair["normal"] as Texture2D
	mat.normal_scale = 0.85
	return mat


func _make_solid(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	return mat

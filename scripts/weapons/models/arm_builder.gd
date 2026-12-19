class_name ArmBuilder
extends RefCounted

## Builds anatomically aligned first-person forearms, cuffs and gloved hands
## connecting shoulder anchor points directly to exact grip/handguard wrists.


static func build_rifle_arms(
	parent: Node3D,
	mats: Dictionary,
	right_wrist: Vector3,
	left_wrist: Vector3
) -> Dictionary:
	var sleeve_mat: StandardMaterial3D = mats["sleeve"] as StandardMaterial3D
	var glove_mat: StandardMaterial3D = mats["glove"] as StandardMaterial3D
	var skin_mat: StandardMaterial3D = mats["skin"] as StandardMaterial3D

	var right_root: Node3D = Node3D.new()
	right_root.name = "RightArmRig"
	parent.add_child(right_root)
	var r_elbow: Vector3 = right_wrist + Vector3(0.18, -0.14, 0.30)
	_build_forearm_segment(
		right_root, r_elbow, right_wrist, sleeve_mat, glove_mat, skin_mat, 0.038
	)
	_build_gloved_grip_hand(right_root, right_wrist, glove_mat, true)

	var left_root: Node3D = Node3D.new()
	left_root.name = "LeftArmRig"
	parent.add_child(left_root)
	var l_elbow: Vector3 = left_wrist + Vector3(-0.22, -0.18, 0.36)
	_build_forearm_segment(left_root, l_elbow, left_wrist, sleeve_mat, glove_mat, skin_mat, 0.036)
	_build_gloved_grip_hand(left_root, left_wrist, glove_mat, false)

	return {"right_arm": right_root, "left_arm": left_root}


static func build_pistol_arms(
	parent: Node3D, mats: Dictionary, grip_wrist: Vector3
) -> Dictionary:
	var sleeve_mat: StandardMaterial3D = mats["sleeve"] as StandardMaterial3D
	var glove_mat: StandardMaterial3D = mats["glove"] as StandardMaterial3D
	var skin_mat: StandardMaterial3D = mats["skin"] as StandardMaterial3D

	var right_root: Node3D = Node3D.new()
	right_root.name = "RightArmRig"
	parent.add_child(right_root)
	var r_elbow: Vector3 = grip_wrist + Vector3(0.17, -0.13, 0.28)
	_build_forearm_segment(right_root, r_elbow, grip_wrist, sleeve_mat, glove_mat, skin_mat, 0.034)
	_build_gloved_grip_hand(right_root, grip_wrist, glove_mat, true)

	var left_root: Node3D = Node3D.new()
	left_root.name = "LeftArmRig"
	parent.add_child(left_root)
	var l_wrist: Vector3 = grip_wrist + Vector3(-0.022, -0.008, -0.004)
	var l_elbow: Vector3 = l_wrist + Vector3(-0.18, -0.14, 0.28)
	_build_forearm_segment(left_root, l_elbow, l_wrist, sleeve_mat, glove_mat, skin_mat, 0.033)
	_build_gloved_grip_hand(left_root, l_wrist, glove_mat, false)

	return {"right_arm": right_root, "left_arm": left_root}


static func _build_forearm_segment(
	parent: Node3D,
	from_pt: Vector3,
	to_pt: Vector3,
	sleeve_mat: StandardMaterial3D,
	glove_mat: StandardMaterial3D,
	skin_mat: StandardMaterial3D,
	radius: float
) -> void:
	var span: Vector3 = to_pt - from_pt
	var length: float = span.length()
	if length < 0.02:
		return
	var mid: Vector3 = (from_pt + to_pt) * 0.5
	var dir: Vector3 = span / length
	var basis: Basis = _basis_along_y(dir)

	var sleeve: MeshInstance3D = MeshInstance3D.new()
	var sc: CylinderMesh = CylinderMesh.new()
	sc.top_radius = radius * 0.88
	sc.bottom_radius = radius * 1.18
	sc.height = length * 0.84
	sc.radial_segments = 10
	sleeve.mesh = sc
	sleeve.material_override = sleeve_mat
	sleeve.transform = Transform3D(basis, mid - dir * (length * 0.08))
	sleeve.layers = Game.RENDER_VIEWMODEL
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sleeve)

	var cuff: MeshInstance3D = MeshInstance3D.new()
	var cc: CylinderMesh = CylinderMesh.new()
	cc.top_radius = radius * 0.90
	cc.bottom_radius = radius * 0.94
	cc.height = 0.035
	cc.radial_segments = 10
	cuff.mesh = cc
	cuff.material_override = glove_mat
	cuff.transform = Transform3D(basis, to_pt - dir * 0.055)
	cuff.layers = Game.RENDER_VIEWMODEL
	cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cuff)

	var wrist_skin: MeshInstance3D = MeshInstance3D.new()
	var wc: CylinderMesh = CylinderMesh.new()
	wc.top_radius = radius * 0.72
	wc.bottom_radius = radius * 0.76
	wc.height = 0.032
	wc.radial_segments = 8
	wrist_skin.mesh = wc
	wrist_skin.material_override = skin_mat
	wrist_skin.transform = Transform3D(basis, to_pt - dir * 0.03)
	wrist_skin.layers = Game.RENDER_VIEWMODEL
	wrist_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wrist_skin)


static func _build_gloved_grip_hand(
	parent: Node3D, wrist: Vector3, glove_mat: StandardMaterial3D, is_right: bool
) -> void:
	var x_sign: float = 1.0 if is_right else -1.0
	ViewmodelParts.add_box(
		parent,
		"Palm",
		wrist + Vector3(x_sign * 0.014, 0.008, -0.012),
		Vector3(0.032, 0.062, 0.072),
		glove_mat
	)
	ViewmodelParts.add_box(
		parent,
		"Fingers",
		wrist + Vector3(-x_sign * 0.012, 0.012, -0.030),
		Vector3(0.044, 0.050, 0.038),
		glove_mat
	)
	ViewmodelParts.add_box(
		parent,
		"Thumb",
		wrist + Vector3(-x_sign * 0.010, 0.038, -0.008),
		Vector3(0.022, 0.020, 0.048),
		glove_mat,
		Vector3(0.0, 0.0, x_sign * -25.0)
	)


static func _basis_along_y(up_dir: Vector3) -> Basis:
	var ref: Vector3 = Vector3.FORWARD if absf(up_dir.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var x_axis: Vector3 = ref.cross(up_dir).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
	return Basis(x_axis, up_dir, z_axis)

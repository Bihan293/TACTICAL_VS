class_name M9A3Builder
extends RefCounted

## Builds a distinct Beretta M9A3 9mm sidearm with FDE frame, accessory rail,
## beveled open-top slide, exposed cylindrical barrel, rear hammer and 3-dot
## luminescent iron sights aligned precisely at OPTIC_Y = 0.044.

const OPTIC_Y: float = 0.044


static func build(parent: Node3D, mats: Dictionary) -> Dictionary:
	var steel: StandardMaterial3D = mats["steel"] as StandardMaterial3D
	var dark: StandardMaterial3D = mats["steel_dark"] as StandardMaterial3D
	var fde: StandardMaterial3D = mats["fde"] as StandardMaterial3D
	var poly: StandardMaterial3D = mats["polymer"] as StandardMaterial3D
	var dot: StandardMaterial3D = mats["green_dot"] as StandardMaterial3D

	_b(parent, "Frame", Vector3(0.0, -0.006, -0.065), Vector3(0.034, 0.034, 0.195), fde)
	_b(parent, "AccRail", Vector3(0.0, -0.024, -0.115), Vector3(0.028, 0.012, 0.075), fde)
	var slide: MeshInstance3D = _b(
		parent, "Slide", Vector3(0.0, 0.022, -0.058), Vector3(0.036, 0.028, 0.185), dark
	)
	ViewmodelParts.add_cyl(parent, "Barrel", Vector3(0.0, 0.024, -0.165), 0.009, 0.095, steel)
	_b(parent, "Hammer", Vector3(0.0, 0.020, 0.042), Vector3(0.014, 0.024, 0.018), steel)
	_b(parent, "TriggerGuard", Vector3(0.0, -0.038, -0.052), Vector3(0.016, 0.008, 0.056), fde)
	_b(
		parent,
		"Grip",
		Vector3(0.0, -0.068, 0.012),
		Vector3(0.033, 0.098, 0.046),
		poly,
		Vector3(-16.0, 0.0, 0.0)
	)
	var mag_root: Node3D = Node3D.new()
	mag_root.name = "MagazineRig"
	mag_root.position = Vector3(0.0, -0.080, 0.016)
	parent.add_child(mag_root)
	_b(
		mag_root,
		"MagBase",
		Vector3(0.0, -0.036, 0.010),
		Vector3(0.030, 0.022, 0.044),
		dark,
		Vector3(-16.0, 0.0, 0.0)
	)

	# 3-dot luminescent iron sights aligned precisely at OPTIC_Y = 0.044
	_b(parent, "RearSightL", Vector3(-0.010, OPTIC_Y, 0.022), Vector3(0.007, 0.014, 0.012), dark)
	_b(parent, "RearSightR", Vector3(0.010, OPTIC_Y, 0.022), Vector3(0.007, 0.014, 0.012), dark)
	_b(parent, "RearDotL", Vector3(-0.010, OPTIC_Y, 0.029), Vector3(0.003, 0.003, 0.002), dot)
	_b(parent, "RearDotR", Vector3(0.010, OPTIC_Y, 0.029), Vector3(0.003, 0.003, 0.002), dot)
	_b(parent, "FrontPost", Vector3(0.0, OPTIC_Y, -0.140), Vector3(0.005, 0.014, 0.010), dark)
	_b(parent, "FrontDot", Vector3(0.0, OPTIC_Y, -0.135), Vector3(0.003, 0.003, 0.002), dot)

	var arms: Dictionary = ArmBuilder.build_pistol_arms(parent, mats, Vector3(0.004, -0.072, 0.028))
	return {
		"mag": mag_root,
		"bolt": slide,
		"left_arm": arms["left_arm"],
		"muzzle": Vector3(0.0, 0.024, -0.225),
		"eject": Vector3(0.032, 0.028, -0.035),
		"optic_y": OPTIC_Y,
	}


static func _b(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	return ViewmodelParts.add_box(parent, node_name, pos, size, mat, rot_deg)

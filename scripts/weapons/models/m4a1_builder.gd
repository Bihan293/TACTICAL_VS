class_name M4A1Builder
extends RefCounted

## Builds an unmistakable SOPMOD Block II M4A1 5.56 carbine with forged receiver,
## Picatinny top rail, quad-rail handguard, cylindrical barrel, birdcage flash
## hider, straight angled STANAG mag, crane stock, vertical foregrip and EOTech
## holographic optic whose red dot aligns precisely at OPTIC_Y = 0.088.

const OPTIC_Y: float = 0.088


static func build(parent: Node3D, mats: Dictionary) -> Dictionary:
	var steel: StandardMaterial3D = mats["steel"] as StandardMaterial3D
	var dark: StandardMaterial3D = mats["steel_dark"] as StandardMaterial3D
	var fde: StandardMaterial3D = mats["fde"] as StandardMaterial3D
	var poly: StandardMaterial3D = mats["polymer"] as StandardMaterial3D
	var glass: StandardMaterial3D = mats["optic_glass"] as StandardMaterial3D
	var dot: StandardMaterial3D = mats["red_dot"] as StandardMaterial3D

	# Forged upper & lower receiver + magwell + brass deflector
	_b(parent, "Upper", Vector3(0.0, 0.012, -0.04), Vector3(0.046, 0.046, 0.23), steel)
	_b(parent, "Lower", Vector3(0.0, -0.022, -0.03), Vector3(0.044, 0.034, 0.19), dark)
	_b(parent, "Magwell", Vector3(0.0, -0.046, -0.105), Vector3(0.042, 0.036, 0.068), dark)
	_b(parent, "Deflector", Vector3(0.028, 0.012, -0.005), Vector3(0.016, 0.022, 0.032), steel)
	var bolt: MeshInstance3D = _b(
		parent, "BoltCarrier", Vector3(0.024, 0.016, -0.055), Vector3(0.012, 0.018, 0.068), dark
	)
	_b(parent, "TopRail", Vector3(0.0, 0.038, -0.10), Vector3(0.024, 0.010, 0.34), dark)

	# Free-float FDE quad-rail handguard + rail covers + vertical foregrip
	_b(parent, "Handguard", Vector3(0.0, 0.012, -0.275), Vector3(0.048, 0.048, 0.24), fde)
	_b(parent, "RailCoverL", Vector3(-0.027, 0.012, -0.28), Vector3(0.010, 0.026, 0.18), poly)
	_b(parent, "RailCoverR", Vector3(0.027, 0.012, -0.28), Vector3(0.010, 0.026, 0.18), poly)
	ViewmodelParts.add_cyl(
		parent, "Foregrip", Vector3(0.0, -0.056, -0.285), 0.016, 0.095, poly, Vector3.ZERO
	)

	# Cylindrical barrel, front gas block/sight A-post and birdcage flash hider
	ViewmodelParts.add_cyl(parent, "Barrel", Vector3(0.0, 0.014, -0.45), 0.010, 0.22, steel)
	_b(parent, "FrontSight", Vector3(0.0, 0.032, -0.40), Vector3(0.018, 0.042, 0.026), dark)
	ViewmodelParts.add_cyl(parent, "FlashHider", Vector3(0.0, 0.014, -0.565), 0.013, 0.050, dark)

	# Straight angled STANAG 5.56 magazine
	var mag_root: Node3D = Node3D.new()
	mag_root.name = "MagazineRig"
	mag_root.position = Vector3(0.0, -0.095, -0.105)
	parent.add_child(mag_root)
	_b(mag_root, "MagBody", Vector3.ZERO, Vector3(0.028, 0.135, 0.058), steel, Vector3(6.0, 0, 0))
	_b(
		mag_root,
		"MagBase",
		Vector3(0.0, -0.070, 0.008),
		Vector3(0.032, 0.014, 0.064),
		poly,
		Vector3(6.0, 0, 0)
	)

	# Slanted pistol grip & trigger guard
	_b(
		parent,
		"PistolGrip",
		Vector3(0.0, -0.078, 0.034),
		Vector3(0.032, 0.098, 0.042),
		poly,
		Vector3(-18.0, 0.0, 0.0)
	)
	_b(parent, "TriggerGuard", Vector3(0.0, -0.044, -0.028), Vector3(0.018, 0.008, 0.056), dark)

	# Cylindrical buffer tube + SOPMOD crane stock + rubber buttpad
	ViewmodelParts.add_cyl(parent, "BufferTube", Vector3(0.0, 0.010, 0.155), 0.016, 0.19, dark)
	_b(parent, "CraneStock", Vector3(0.0, -0.012, 0.215), Vector3(0.044, 0.088, 0.145), fde)
	_b(parent, "ButtPad", Vector3(0.0, -0.014, 0.292), Vector3(0.046, 0.098, 0.018), poly)

	# EOTech holographic sight centered exactly at Y = OPTIC_Y (0.088)
	var oz: float = -0.055
	_b(parent, "HoloBase", Vector3(0.0, 0.050, oz), Vector3(0.046, 0.018, 0.090), dark)
	_b(parent, "HoloLeft", Vector3(-0.024, OPTIC_Y, oz), Vector3(0.008, 0.062, 0.056), dark)
	_b(parent, "HoloRight", Vector3(0.024, OPTIC_Y, oz), Vector3(0.008, 0.062, 0.056), dark)
	_b(parent, "HoloTop", Vector3(0.0, OPTIC_Y + 0.030, oz), Vector3(0.056, 0.008, 0.056), dark)
	_b(parent, "HoloGlass", Vector3(0.0, OPTIC_Y, oz), Vector3(0.040, 0.050, 0.003), glass)
	_b(parent, "HoloReticle", Vector3(0.0, OPTIC_Y, oz), Vector3(0.004, 0.004, 0.004), dot)

	var arms: Dictionary = ArmBuilder.build_rifle_arms(
		parent, mats, Vector3(0.004, -0.082, 0.055), Vector3(-0.012, -0.055, -0.280)
	)
	return {
		"mag": mag_root,
		"bolt": bolt,
		"left_arm": arms["left_arm"],
		"muzzle": Vector3(0.0, 0.014, -0.60),
		"eject": Vector3(0.042, 0.018, -0.05),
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

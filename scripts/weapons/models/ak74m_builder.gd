class_name AK74MBuilder
extends RefCounted

## Builds an unmistakable AK-74M with stamped steel receiver, ribbed dust cover,
## wooden handguards, gas tube, 74 muzzle brake, hooded front sight, curved
## 4-segment bakelite 5.45 magazine, fixed wood stock and Kobra red-dot optic
## aligned precisely at OPTIC_Y = 0.086.

const OPTIC_Y: float = 0.086


static func build(parent: Node3D, mats: Dictionary) -> Dictionary:
	var steel: StandardMaterial3D = mats["steel"] as StandardMaterial3D
	var dark: StandardMaterial3D = mats["steel_dark"] as StandardMaterial3D
	var wood: StandardMaterial3D = mats["ak_wood"] as StandardMaterial3D
	var bake: StandardMaterial3D = mats["bakelite"] as StandardMaterial3D
	var poly: StandardMaterial3D = mats["polymer"] as StandardMaterial3D
	var glass: StandardMaterial3D = mats["optic_glass"] as StandardMaterial3D
	var dot: StandardMaterial3D = mats["green_dot"] as StandardMaterial3D

	# Stamped receiver + ribbed rounded dust cover + charging handle + selector
	_b(parent, "Receiver", Vector3(0.0, -0.008, -0.04), Vector3(0.040, 0.056, 0.27), steel)
	_b(parent, "DustCover", Vector3(0.0, 0.025, -0.01), Vector3(0.036, 0.020, 0.21), dark)
	var bolt: MeshInstance3D = _b(
		parent, "ChargingHandle", Vector3(0.034, 0.014, -0.095), Vector3(0.030, 0.012, 0.018), steel
	)
	_b(
		parent,
		"Selector",
		Vector3(0.023, 0.004, -0.025),
		Vector3(0.005, 0.014, 0.090),
		dark,
		Vector3(8.0, 0.0, 0.0)
	)

	# Rear tangent sight block + wooden lower/upper handguard + cylindrical gas tube
	_b(parent, "RearSight", Vector3(0.0, 0.034, -0.175), Vector3(0.026, 0.024, 0.058), dark)
	_b(parent, "HandLow", Vector3(0.0, -0.010, -0.265), Vector3(0.042, 0.034, 0.165), wood)
	_b(parent, "HandTop", Vector3(0.0, 0.026, -0.265), Vector3(0.034, 0.024, 0.145), wood)
	ViewmodelParts.add_cyl(parent, "GasTube", Vector3(0.0, 0.028, -0.345), 0.011, 0.18, dark)

	# Barrel + classic AK-74 muzzle brake + tall hooded front sight tower
	ViewmodelParts.add_cyl(parent, "Barrel", Vector3(0.0, 0.004, -0.45), 0.010, 0.30, steel)
	ViewmodelParts.add_cyl(parent, "MuzzleBrake", Vector3(0.0, 0.004, -0.605), 0.014, 0.068, dark)
	_b(parent, "FrontSight", Vector3(0.0, 0.028, -0.535), Vector3(0.018, 0.046, 0.022), dark)
	_b(parent, "SightHood", Vector3(0.0, 0.054, -0.535), Vector3(0.024, 0.018, 0.018), dark)

	# Distinct curved banana 5.45 bakelite magazine
	var mag_root: Node3D = Node3D.new()
	mag_root.name = "MagazineRig"
	mag_root.position = Vector3(0.0, -0.088, -0.125)
	parent.add_child(mag_root)
	_b(
		mag_root,
		"Mag0",
		Vector3(0.0, 0.040, 0.014),
		Vector3(0.028, 0.054, 0.056),
		bake,
		Vector3(8, 0, 0)
	)
	_b(
		mag_root,
		"Mag1",
		Vector3(0.0, 0.0, -0.004),
		Vector3(0.028, 0.052, 0.056),
		bake,
		Vector3(22, 0, 0)
	)
	_b(
		mag_root,
		"Mag2",
		Vector3(0.0, -0.040, -0.028),
		Vector3(0.028, 0.054, 0.056),
		bake,
		Vector3(36, 0, 0)
	)
	_b(
		mag_root,
		"MagFloor",
		Vector3(0.0, -0.066, -0.046),
		Vector3(0.030, 0.012, 0.060),
		dark,
		Vector3(36.0, 0.0, 0.0)
	)

	# Angled bakelite grip & fixed wooden AK stock sloping slightly downward
	_b(
		parent,
		"PistolGrip",
		Vector3(0.0, -0.078, 0.045),
		Vector3(0.030, 0.095, 0.040),
		bake,
		Vector3(-22.0, 0.0, 0.0)
	)
	_b(
		parent,
		"Stock",
		Vector3(0.0, -0.028, 0.215),
		Vector3(0.038, 0.088, 0.25),
		wood,
		Vector3(-7.0, 0.0, 0.0)
	)
	_b(parent, "ButtPlate", Vector3(0.0, -0.044, 0.340), Vector3(0.040, 0.102, 0.014), dark)

	# Side-rail OKP/Kobra style red-dot frame aligned precisely at Y = OPTIC_Y (0.086)
	var oz: float = -0.040
	_b(parent, "MountSide", Vector3(-0.026, 0.022, oz), Vector3(0.010, 0.064, 0.072), dark)
	_b(parent, "OpticDeck", Vector3(0.0, 0.052, oz), Vector3(0.044, 0.014, 0.078), dark)
	_b(parent, "OpticRingL", Vector3(-0.022, OPTIC_Y, oz), Vector3(0.006, 0.052, 0.024), dark)
	_b(parent, "OpticRingR", Vector3(0.022, OPTIC_Y, oz), Vector3(0.006, 0.052, 0.024), dark)
	_b(parent, "OpticHood", Vector3(0.0, OPTIC_Y + 0.026, oz), Vector3(0.048, 0.006, 0.024), poly)
	_b(parent, "OpticGlass", Vector3(0.0, OPTIC_Y, oz), Vector3(0.038, 0.044, 0.003), glass)
	_b(parent, "OpticDot", Vector3(0.0, OPTIC_Y, oz), Vector3(0.004, 0.004, 0.004), dot)

	var arms: Dictionary = ArmBuilder.build_rifle_arms(
		parent, mats, Vector3(0.004, -0.084, 0.062), Vector3(-0.014, -0.030, -0.268)
	)
	return {
		"mag": mag_root,
		"bolt": bolt,
		"left_arm": arms["left_arm"],
		"muzzle": Vector3(0.0, 0.004, -0.645),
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

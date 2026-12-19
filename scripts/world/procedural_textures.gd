class_name ProceduralTextures
extends RefCounted

## Generates lightweight seamless 128x128 ImageTextures at startup so sandbags,
## crates, brick walls, dirt, hazard stripes, gun metal, camo fabric and decals
## all have crisp surface detail and normal relief with zero missing assets.

const TEX_SIZE: int = 128

static var _cache: Dictionary = {}


static func get_pair(kind: StringName) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind] as Dictionary
	var pair: Dictionary = _build_pair(kind)
	_cache[kind] = pair
	return pair


static func get_bullet_decal() -> ImageTexture:
	var key: StringName = &"decal_bullet"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var center: float = 31.5
	for y in range(64):
		for x in range(64):
			var dx: float = float(x) - center
			var dy: float = float(y) - center
			var dist: float = sqrt(dx * dx + dy * dy) / 30.0
			var noise: float = _hash(x, y, 73) * 0.14
			var alpha: float = clampf(1.0 - (dist + noise) * 1.1, 0.0, 1.0)
			if dist < 0.28:
				img.set_pixel(x, y, Color(0.03, 0.03, 0.03, 0.96))
			elif dist < 0.62:
				img.set_pixel(x, y, Color(0.18, 0.17, 0.15, alpha * 0.85))
			else:
				img.set_pixel(x, y, Color(0.30, 0.28, 0.25, alpha * 0.35))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_smoke_puff() -> ImageTexture:
	var key: StringName = &"fx_smoke_puff"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var c: float = 31.5
	for y in range(64):
		for x in range(64):
			var dx: float = (float(x) - c) / 30.0
			var dy: float = (float(y) - c) / 30.0
			var r: float = sqrt(dx * dx + dy * dy)
			var wisp: float = _value_noise(x, y, 14, 131) * 0.28 + _hash(x, y, 149) * 0.08
			var edge: float = clampf(1.0 - (r + (wisp - 0.14) * 0.8), 0.0, 1.0)
			var alpha: float = edge * edge * (3.0 - 2.0 * edge)
			var shade: float = clampf(0.76 + wisp * 0.35 - r * 0.22, 0.45, 0.96)
			img.set_pixel(x, y, Color(shade, shade, shade * 0.98, alpha * 0.92))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_blood_splat() -> ImageTexture:
	var key: StringName = &"fx_blood_splat"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var img: Image = Image.create(48, 48, false, Image.FORMAT_RGBA8)
	var c: float = 23.5
	for y in range(48):
		for x in range(48):
			var dx: float = (float(x) - c) / 21.0
			var dy: float = (float(y) - c) / 21.0
			var r: float = sqrt(dx * dx + dy * dy)
			var n: float = _hash(x, y, 211) * 0.32
			var alpha: float = clampf(1.0 - (r + n) * 1.15, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.56 - r * 0.18, 0.05, 0.04, alpha * 0.90))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_grass_tuft() -> ImageTexture:
	var key: StringName = &"env_grass_tuft"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var blades: Array[Dictionary] = [
		{"x0": 14.0, "h": 42.0, "w": 4.2, "lean": -6.0},
		{"x0": 22.0, "h": 54.0, "w": 4.0, "lean": -3.0},
		{"x0": 31.0, "h": 60.0, "w": 4.5, "lean": 1.5},
		{"x0": 40.0, "h": 50.0, "w": 4.0, "lean": 4.5},
		{"x0": 49.0, "h": 38.0, "w": 4.2, "lean": 7.0},
		{"x0": 26.0, "h": 36.0, "w": 3.5, "lean": -5.0},
		{"x0": 36.0, "h": 44.0, "w": 3.6, "lean": 3.0},
	]
	for b in blades:
		var x0: float = float(b["x0"])
		var bh: float = float(b["h"])
		var bw: float = float(b["w"])
		var lean: float = float(b["lean"])
		for row in range(int(bh)):
			var t: float = float(row) / bh
			var y: int = 63 - row
			var cx: float = x0 + lean * t * t
			var half_w: float = maxf(0.5, bw * (1.0 - t * 0.92))
			var shade: float = lerpf(0.52, 1.0, t)
			var col: Color = Color(
				0.34 * shade,
				0.42 * shade + t * 0.04,
				0.19 * shade,
				1.0
			)
			for x in range(maxi(0, int(floor(cx - half_w))), mini(64, int(ceil(cx + half_w)))):
				img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _build_pair(kind: StringName) -> Dictionary:
	var height: PackedFloat32Array = PackedFloat32Array()
	height.resize(TEX_SIZE * TEX_SIZE)
	var albedo_img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	match kind:
		&"brick":
			_fill_brick(albedo_img, height)
		&"sandbag":
			_fill_sandbag(albedo_img, height)
		&"wood":
			_fill_wood(albedo_img, height)
		&"dirt":
			_fill_dirt(albedo_img, height)
		&"hazard":
			_fill_hazard(albedo_img, height)
		&"gun_metal":
			_fill_gun_metal(albedo_img, height)
		&"camo_enemy":
			_fill_camo(albedo_img, height, Color(0.30, 0.26, 0.19), Color(0.19, 0.17, 0.13), 17)
		&"camo_ally":
			_fill_camo(albedo_img, height, Color(0.28, 0.32, 0.22), Color(0.19, 0.22, 0.15), 41)
		_:
			_fill_dirt(albedo_img, height)
	albedo_img.generate_mipmaps()
	var normal_img: Image = _height_to_normal(height, _normal_strength(kind))
	normal_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}


static func _normal_strength(kind: StringName) -> float:
	if kind == &"brick":
		return 3.4
	if kind == &"sandbag":
		return 2.2
	if kind == &"wood":
		return 1.8
	if kind == &"gun_metal":
		return 0.9
	return 1.4


static func _fill_brick(img: Image, height: PackedFloat32Array) -> void:
	for y in range(TEX_SIZE):
		var row: int = y / 16
		var ly: int = y % 16
		var x_off: int = 16 if (row % 2) == 1 else 0
		for x in range(TEX_SIZE):
			var bx: int = (x + x_off) % 32
			var col_id: int = (x + x_off) / 32
			var is_mortar: bool = ly < 2 or bx < 2
			var grit: float = _hash(x, y, 11) * 0.12
			var h: float = 0.22 if is_mortar else 0.78 + grit
			height[y * TEX_SIZE + x] = h
			if is_mortar:
				img.set_pixel(x, y, Color(0.46 + grit * 0.3, 0.43 + grit * 0.3, 0.39 + grit * 0.3))
			else:
				var tone: float = (_hash(col_id, row, 29) - 0.5) * 0.14
				var c: Color = Color(
					clampf(0.56 + tone + grit * 0.4, 0.0, 1.0),
					clampf(0.36 + tone * 0.7 + grit * 0.3, 0.0, 1.0),
					clampf(0.28 + tone * 0.5 + grit * 0.2, 0.0, 1.0)
				)
				img.set_pixel(x, y, c)


static func _fill_sandbag(img: Image, height: PackedFloat32Array) -> void:
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			var wx: float = sin(float(x) * 0.78) * 0.5 + 0.5
			var wy: float = sin(float(y) * 0.78) * 0.5 + 0.5
			var weave: float = lerpf(wx, wy, 0.5) * 0.28
			var blotch: float = _value_noise(x, y, 16, 53) * 0.22
			var seam: float = 0.0
			if (y % 64) < 3:
				seam = -0.35
			var h: float = 0.5 + weave + blotch * 0.4 + seam
			height[y * TEX_SIZE + x] = h
			var base: float = 0.46 + blotch * 0.26 + weave * 0.18 + seam * 0.35
			img.set_pixel(x, y, Color(base * 1.12, base * 0.98, base * 0.72))


static func _fill_wood(img: Image, height: PackedFloat32Array) -> void:
	for y in range(TEX_SIZE):
		var plank: int = y / 32
		var seam: bool = (y % 32) < 2
		var tone: float = (_hash(plank, 3, 61) - 0.5) * 0.12
		for x in range(TEX_SIZE):
			var wave: float = sin(float(y) * 0.55 + _value_noise(x, y, 16, 19) * 3.0) * 0.5 + 0.5
			var streak: float = _value_noise(x / 2, y, 16, 23) * 0.20
			var h: float = 0.15 if seam else 0.55 + wave * 0.18 + streak * 0.25
			height[y * TEX_SIZE + x] = h
			var shade: float = -0.18 if seam else (tone + wave * 0.09 + streak * 0.14)
			img.set_pixel(
				x,
				y,
				Color(
					clampf(0.46 + shade, 0.0, 1.0),
					clampf(0.32 + shade * 0.82, 0.0, 1.0),
					clampf(0.19 + shade * 0.60, 0.0, 1.0)
				)
			)


static func _fill_dirt(img: Image, height: PackedFloat32Array) -> void:
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			var n1: float = _value_noise(x, y, 16, 7)
			var n2: float = _hash(x, y, 13) * 0.28
			var h: float = n1 * 0.65 + n2
			height[y * TEX_SIZE + x] = h
			var b: float = 0.28 + n1 * 0.20 + n2 * 0.14
			img.set_pixel(x, y, Color(b * 1.12, b * 0.96, b * 0.78))


static func _fill_hazard(img: Image, height: PackedFloat32Array) -> void:
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			var stripe: int = ((x + y) / 16) % 2
			var wear: float = _value_noise(x, y, 12, 89) * 0.25
			var grit: float = _hash(x, y, 97) * 0.08
			height[y * TEX_SIZE + x] = 0.55 + grit - wear * 0.2
			if stripe == 0:
				img.set_pixel(
					x,
					y,
					Color(
						clampf(0.78 - wear * 0.35 + grit, 0.0, 1.0),
						clampf(0.56 - wear * 0.30 + grit, 0.0, 1.0),
						clampf(0.12 + grit * 0.5, 0.0, 1.0)
					)
				)
			else:
				var d: float = 0.14 + wear * 0.12 + grit * 0.4
				img.set_pixel(x, y, Color(d, d, d))


static func _fill_gun_metal(img: Image, height: PackedFloat32Array) -> void:
	for y in range(TEX_SIZE):
		var brush: float = (_hash(0, y, 31) - 0.5) * 0.07
		for x in range(TEX_SIZE):
			var speck: float = (_hash(x, y, 37) - 0.5) * 0.05
			var h: float = 0.5 + brush * 1.5 + speck
			height[y * TEX_SIZE + x] = h
			var v: float = clampf(0.78 + brush + speck, 0.55, 0.95)
			img.set_pixel(x, y, Color(v, v, v))


static func _fill_camo(
	img: Image, height: PackedFloat32Array, col_a: Color, col_b: Color, seed_val: int
) -> void:
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			var blot: float = _value_noise(x, y, 18, seed_val)
			var weave: float = (_hash(x, y, seed_val + 5) - 0.5) * 0.08
			var t: float = clampf((blot - 0.36) * 3.0, 0.0, 1.0)
			var c: Color = col_a.lerp(col_b, t)
			height[y * TEX_SIZE + x] = 0.5 + weave * 2.0 + t * 0.12
			img.set_pixel(
				x,
				y,
				Color(
					clampf(c.r + weave, 0.0, 1.0),
					clampf(c.g + weave, 0.0, 1.0),
					clampf(c.b + weave, 0.0, 1.0)
				)
			)


static func _height_to_normal(height: PackedFloat32Array, strength: float) -> Image:
	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	for y in range(TEX_SIZE):
		var ym: int = (y - 1 + TEX_SIZE) % TEX_SIZE
		var yp: int = (y + 1) % TEX_SIZE
		for x in range(TEX_SIZE):
			var xm: int = (x - 1 + TEX_SIZE) % TEX_SIZE
			var xp: int = (x + 1) % TEX_SIZE
			var dx: float = (height[y * TEX_SIZE + xp] - height[y * TEX_SIZE + xm]) * strength
			var dy: float = (height[yp * TEX_SIZE + x] - height[ym * TEX_SIZE + x]) * strength
			var n: Vector3 = Vector3(-dx, -dy, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return img


static func _value_noise(x: int, y: int, period: int, seed_val: int) -> float:
	var gx: float = float(x) / float(period)
	var gy: float = float(y) / float(period)
	var x0: int = int(floor(gx))
	var y0: int = int(floor(gy))
	var wrap: int = maxi(1, int(ceil(float(TEX_SIZE) / float(period))))
	var fx: float = gx - float(x0)
	var fy: float = gy - float(y0)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var ix0: int = x0 % wrap
	var ix1: int = (x0 + 1) % wrap
	var iy0: int = y0 % wrap
	var iy1: int = (y0 + 1) % wrap
	var n00: float = _hash(ix0, iy0, seed_val)
	var n10: float = _hash(ix1, iy0, seed_val)
	var n01: float = _hash(ix0, iy1, seed_val)
	var n11: float = _hash(ix1, iy1, seed_val)
	return lerpf(lerpf(n00, n10, fx), lerpf(n01, n11, fx), fy)


static func _hash(ix: int, iy: int, seed_val: int) -> float:
	var n: int = (ix * 374761393 + iy * 668265263 + seed_val * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0

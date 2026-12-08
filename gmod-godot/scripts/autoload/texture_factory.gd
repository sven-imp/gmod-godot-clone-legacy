extends Node

## Procedural PBR texture & material generator (Albedo, Normal, Roughness, AO) for gm_construct, props, and weapons.

var _bundles: Dictionary = {}
var _materials: Dictionary = {}
var _pbr_surface_materials: Array[StandardMaterial3D] = []


func get_texture(tex_name: String) -> ImageTexture:
	return _get_bundle(tex_name)["albedo"]


func get_pbr_bundle(tex_name: String) -> Dictionary:
	return _get_bundle(tex_name)


func make_material(
	tex_name: String,
	uv_scale: Vector2 = Vector2.ONE,
	roughness: float = 0.85,
	metallic: float = 0.0,
	normal_scale: float = 1.0
) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f_%.2f_%.2f_%s" % [
		tex_name,
		uv_scale.x,
		uv_scale.y,
		roughness,
		metallic,
		normal_scale,
		"terrible" if SandboxManager.terrible_textures else "normal",
	]
	if _materials.has(key):
		return _materials[key]

	var b := _get_bundle(tex_name)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = b["albedo"]
	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	mat.texture_filter = _texture_filter()
	mat.metallic = metallic
	mat.roughness = roughness
	mat.roughness_texture = b["roughness"]
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = b["normal"]
	mat.normal_scale = normal_scale
	mat.ao_enabled = true
	mat.ao_texture = b["ao"]
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.ao_light_affect = 0.65

	_materials[key] = mat
	return mat


func make_pbr_surface(
	albedo_col: Color,
	detail_kind: String,
	roughness: float = 0.45,
	metallic: float = 0.0,
	uv_scale: Vector2 = Vector2.ONE,
	normal_scale: float = 0.65,
	clearcoat: float = 0.0,
	emit_energy: float = 0.0,
	alpha: float = 1.0
) -> StandardMaterial3D:
	var b := _get_bundle(detail_kind)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(albedo_col.r, albedo_col.g, albedo_col.b, alpha)
	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	mat.texture_filter = _texture_filter()
	mat.metallic = metallic
	mat.roughness = roughness
	mat.roughness_texture = b["roughness"]
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = b["normal"]
	mat.normal_scale = normal_scale
	mat.ao_enabled = true
	mat.ao_texture = b["ao"]
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.ao_light_affect = 0.5
	if clearcoat > 0.01:
		mat.clearcoat_enabled = true
		mat.clearcoat = clearcoat
		mat.clearcoat_roughness = 0.12
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = albedo_col
		mat.emission_energy_multiplier = emit_energy
	_pbr_surface_materials.append(mat)
	return mat


func set_terrible_textures(enabled: bool) -> void:
	for key in _materials:
		var mat: StandardMaterial3D = _materials[key]
		mat.texture_filter = (
			BaseMaterial3D.TEXTURE_FILTER_NEAREST
			if enabled
			else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		)
	for mat in _pbr_surface_materials:
		mat.texture_filter = (
			BaseMaterial3D.TEXTURE_FILTER_NEAREST
			if enabled
			else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		)


func _texture_filter() -> BaseMaterial3D.TextureFilter:
	return (
		BaseMaterial3D.TEXTURE_FILTER_NEAREST
		if SandboxManager.terrible_textures
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	)


func _get_bundle(tex_name: String) -> Dictionary:
	if _bundles.has(tex_name):
		return _bundles[tex_name]
	var b: Dictionary
	match tex_name:
		"grass":
			b = _gen_grass_pbr()
		"concrete":
			b = _gen_concrete_pbr(Color(0.56, 0.56, 0.54), true)
		"concrete_dark":
			b = _gen_concrete_pbr(Color(0.36, 0.37, 0.38), true)
		"concrete_clean":
			b = _gen_concrete_pbr(Color(0.68, 0.68, 0.66), false)
		"brick":
			b = _gen_brick_pbr()
		"wood_crate":
			b = _gen_crate_pbr(Color(0.58, 0.42, 0.24))
		"wood_plank":
			b = _gen_plank_pbr()
		"metal_plate":
			b = _gen_metal_pbr(Color(0.48, 0.51, 0.55), true)
		"metal_dark":
			b = _gen_metal_pbr(Color(0.24, 0.26, 0.28), true)
		"brushed_metal":
			b = _gen_metal_pbr(Color(0.85, 0.87, 0.90), false)
		"knurled":
			b = _gen_knurled_pbr()
		"rubber_tread":
			b = _gen_tread_pbr()
		"fabric":
			b = _gen_fabric_pbr()
		"dev_orange":
			b = _gen_dev_grid_pbr(Color(0.82, 0.44, 0.14), Color(0.95, 0.62, 0.28))
		"dev_grey":
			b = _gen_dev_grid_pbr(Color(0.42, 0.44, 0.46), Color(0.56, 0.58, 0.60))
		"white_studio":
			b = _gen_concrete_pbr(Color(0.96, 0.96, 0.97), false)
		"dark_room":
			b = _gen_concrete_pbr(Color(0.08, 0.08, 0.09), true)
		"hazard":
			b = _gen_hazard_pbr()
		"water":
			b = _gen_water_pbr()
		_:
			b = _gen_concrete_pbr(Color(0.6, 0.6, 0.6), false)
	_bundles[tex_name] = b
	return b


func _finalize_bundle(albedo_img: Image, heights: PackedFloat32Array, roughs: PackedFloat32Array, aos: PackedFloat32Array, size: int, normal_strength: float) -> Dictionary:
	var n_img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var r_img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var a_img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var mask := size - 1

	for y in size:
		var ym := (y - 1) & mask
		var yp := (y + 1) & mask
		var row_off := y * size
		for x in size:
			var xm := (x - 1) & mask
			var xp := (x + 1) & mask
			var idx := row_off + x

			var hl := heights[row_off + xm]
			var hr := heights[row_off + xp]
			var hu := heights[ym * size + x]
			var hd := heights[yp * size + x]
			var nx := (hl - hr) * normal_strength
			var ny := (hu - hd) * normal_strength
			var inv_len := 1.0 / sqrt(nx * nx + ny * ny + 1.0)
			n_img.set_pixel(x, y, Color(nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, inv_len * 0.5 + 0.5))

			var rv := clampf(roughs[idx], 0.05, 1.0)
			r_img.set_pixel(x, y, Color(rv, rv, rv))

			var av := clampf(aos[idx], 0.1, 1.0)
			a_img.set_pixel(x, y, Color(av, av, av))

	albedo_img.generate_mipmaps()
	n_img.generate_mipmaps()
	r_img.generate_mipmaps()
	a_img.generate_mipmaps()

	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(n_img),
		"roughness": ImageTexture.create_from_image(r_img),
		"ao": ImageTexture.create_from_image(a_img),
	}


func _gen_grass_pbr() -> Dictionary:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for y in size:
		for x in size:
			var idx := y * size + x
			var n := sin(x * 0.09) * cos(y * 0.09) * 0.04 + sin((x + y) * 0.21) * 0.025
			var blade := rng.randf_range(-0.06, 0.06)
			img.set_pixel(x, y, Color(
				clampf(0.24 + n + blade * 0.7, 0.0, 1.0),
				clampf(0.43 + n + blade, 0.0, 1.0),
				clampf(0.17 + n * 0.6 + blade * 0.4, 0.0, 1.0)
			))
			h[idx] = 0.5 + n * 2.5 + blade * 4.5
			r[idx] = clampf(0.88 - blade * 1.2, 0.72, 1.0)
			a[idx] = clampf(0.85 + blade * 2.0, 0.55, 1.0)
	return _finalize_bundle(img, h, r, a, size, 3.2)


func _gen_concrete_pbr(base: Color, with_seams: bool) -> Dictionary:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base.r * 1000.0 + base.g * 500.0)
	for y in size:
		for x in size:
			var idx := y * size + x
			var grit := rng.randf_range(-0.04, 0.04)
			var stain := sin(x * 0.05) * cos(y * 0.07) * 0.025
			var c := Color(
				clampf(base.r + grit + stain, 0.0, 1.0),
				clampf(base.g + grit + stain, 0.0, 1.0),
				clampf(base.b + grit + stain, 0.0, 1.0)
			)
			var hv := 0.65 + grit * 2.2 + stain * 1.5
			var rv := clampf(0.84 + stain * 2.5 + grit, 0.55, 1.0)
			var av := clampf(0.92 + grit, 0.7, 1.0)
			if with_seams:
				var seam := x < 2 or y < 2 or (x >= 127 and x <= 128) or (y >= 127 and y <= 128)
				if seam:
					c = c.darkened(0.24)
					hv = 0.15
					rv = 0.96
					av = 0.35
			img.set_pixel(x, y, c)
			h[idx] = hv
			r[idx] = rv
			a[idx] = av
	return _finalize_bundle(img, h, r, a, size, 3.8)


func _gen_brick_pbr() -> Dictionary:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var brick_h := 32
	var brick_w := 64
	for y in size:
		var row := y / brick_h
		var y_in := y % brick_h
		var x_off := (row % 2) * (brick_w / 2)
		for x in size:
			var idx := y * size + x
			var x_shifted := (x + x_off) % size
			var col := x_shifted / brick_w
			var x_in := x_shifted % brick_w
			var grit := rng.randf_range(-0.04, 0.04)
			if y_in < 3 or x_in < 3:
				var m := 0.56 + grit * 0.7
				img.set_pixel(x, y, Color(m, m * 0.98, m * 0.95))
				h[idx] = 0.2 + grit
				r[idx] = 0.96
				a[idx] = 0.42
			else:
				var hue := float((row * 31 + col * 17) % 11) / 11.0
				img.set_pixel(x, y, Color(
					clampf(0.56 + hue * 0.14 + grit, 0.0, 1.0),
					clampf(0.28 + hue * 0.07 + grit, 0.0, 1.0),
					clampf(0.22 + hue * 0.05 + grit, 0.0, 1.0)
				))
				var bevel := 1.0
				if y_in < 5 or x_in < 5 or y_in > brick_h - 3 or x_in > brick_w - 3:
					bevel = 0.72
				h[idx] = 0.8 * bevel + grit * 1.8
				r[idx] = clampf(0.76 + grit * 1.5, 0.55, 0.95)
				a[idx] = 0.92 * bevel + 0.08
	return _finalize_bundle(img, h, r, a, size, 4.5)


func _gen_crate_pbr(base: Color) -> Dictionary:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for y in size:
		for x in size:
			var idx := y * size + x
			var border: bool = x < 22 or x >= size - 22 or y < 22 or y >= size - 22
			var diag: bool = absi(x - y) < 12 or absi((size - 1 - x) - y) < 12
			var grain := sin(y * 0.35 + sin(x * 0.08) * 2.0) * 0.035 + rng.randf_range(-0.02, 0.02)
			var c := base
			var hv := 0.5 + grain * 1.8
			var rv := 0.80 + grain * 2.0
			var av := 0.92
			if border:
				c = base.lightened(0.1)
				hv = 0.85 + grain * 1.5
				rv = 0.70
			elif diag:
				c = base.lightened(0.05)
				hv = 0.72 + grain * 1.5
				rv = 0.74
			else:
				c = base.darkened(0.08)
				if (y % 48) < 2:
					c = c.darkened(0.28)
					hv = 0.18
					av = 0.45
			if x == 22 or x == size - 23 or y == 22 or y == size - 23:
				c = c.darkened(0.32)
				hv = 0.25
				av = 0.48
			c = Color(clampf(c.r + grain, 0.0, 1.0), clampf(c.g + grain, 0.0, 1.0), clampf(c.b + grain, 0.0, 1.0))
			img.set_pixel(x, y, c)
			h[idx] = hv
			r[idx] = rv
			a[idx] = av
	return _finalize_bundle(img, h, r, a, size, 4.2)


func _gen_plank_pbr() -> Dictionary:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for y in size:
		for x in size:
			var idx := y * size + x
			var grain := sin(x * 0.25 + sin(y * 0.08) * 3.0) * 0.035 + rng.randf_range(-0.02, 0.02)
			var seam := (y % 64) < 2
			var c := Color(0.62 + grain, 0.46 + grain * 0.8, 0.27 + grain * 0.6)
			var hv := 0.7 + grain * 2.0
			var av := 0.94
			if seam:
				c = c.darkened(0.3)
				hv = 0.2
				av = 0.42
			img.set_pixel(x, y, c)
			h[idx] = hv
			r[idx] = clampf(0.76 + grain * 2.2, 0.5, 0.95)
			a[idx] = av
	return _finalize_bundle(img, h, r, a, size, 3.6)


func _gen_metal_pbr(base: Color, with_rivets: bool) -> Dictionary:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	for y in size:
		for x in size:
			var idx := y * size + x
			var brush := sin(x * 0.45) * 0.018 + rng.randf_range(-0.015, 0.015)
			var c := Color(clampf(base.r + brush, 0.0, 1.0), clampf(base.g + brush, 0.0, 1.0), clampf(base.b + brush, 0.0, 1.0))
			var hv := 0.55 + brush * 2.2
			var rv := clampf(0.68 + brush * 3.0, 0.38, 0.95)
			var av := 0.95
			if with_rivets:
				if x < 3 or y < 3 or x >= size - 3 or y >= size - 3:
					c = c.darkened(0.25)
					hv = 0.2
					av = 0.45
					rv = 0.88
				elif (absi(x - 16) <= 3 or absi(x - (size - 17)) <= 3) and (absi(y - 16) <= 3 or absi(y - (size - 17)) <= 3):
					c = c.lightened(0.2)
					hv = 0.92
					rv = 0.42
			img.set_pixel(x, y, c)
			h[idx] = hv
			r[idx] = rv
			a[idx] = av
	return _finalize_bundle(img, h, r, a, size, 3.5)


func _gen_knurled_pbr() -> Dictionary:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	for y in size:
		for x in size:
			var idx := y * size + x
			var diamond := absf(sin((x + y) * 0.45)) * absf(sin((x - y) * 0.45))
			img.set_pixel(x, y, Color(0.7 + diamond * 0.3, 0.7 + diamond * 0.3, 0.7 + diamond * 0.3))
			h[idx] = diamond
			r[idx] = mix_f(0.95, 0.55, diamond)
			a[idx] = 0.45 + diamond * 0.55
	return _finalize_bundle(img, h, r, a, size, 4.5)


func _gen_tread_pbr() -> Dictionary:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	for y in size:
		for x in size:
			var idx := y * size + x
			var groove := ((x + (y / 16) * 8) % 32) < 6 or (y % 16) < 3
			img.set_pixel(x, y, Color(0.85, 0.85, 0.85) if not groove else Color(0.45, 0.45, 0.45))
			h[idx] = 0.15 if groove else 0.88
			r[idx] = 0.95 if groove else 0.78
			a[idx] = 0.35 if groove else 0.98
	return _finalize_bundle(img, h, r, a, size, 4.8)


func _gen_fabric_pbr() -> Dictionary:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	for y in size:
		for x in size:
			var idx := y * size + x
			var weave := (sin(x * 1.1) * 0.5 + 0.5) * 0.5 + (cos(y * 1.1) * 0.5 + 0.5) * 0.5
			img.set_pixel(x, y, Color(0.85 + weave * 0.15, 0.85 + weave * 0.15, 0.85 + weave * 0.15))
			h[idx] = weave
			r[idx] = 0.92
			a[idx] = 0.65 + weave * 0.35
	return _finalize_bundle(img, h, r, a, size, 2.8)


func _gen_dev_grid_pbr(bg: Color, line: Color) -> Dictionary:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	for y in size:
		for x in size:
			var idx := y * size + x
			var major := (x < 3 or y < 3 or x >= size - 2 or y >= size - 2)
			var mid := ((x % 128) < 2 or (y % 128) < 2)
			var minor := ((x % 32) == 0 or (y % 32) == 0)
			if major:
				img.set_pixel(x, y, line.lightened(0.2))
				h[idx] = 0.25
				r[idx] = 0.9
				a[idx] = 0.5
			elif mid:
				img.set_pixel(x, y, line)
				h[idx] = 0.4
				r[idx] = 0.82
				a[idx] = 0.72
			elif minor:
				img.set_pixel(x, y, bg.lerp(line, 0.45))
				h[idx] = 0.55
				r[idx] = 0.78
				a[idx] = 0.88
			else:
				img.set_pixel(x, y, bg)
				h[idx] = 0.65
				r[idx] = 0.74
				a[idx] = 0.96
	return _finalize_bundle(img, h, r, a, size, 2.8)


func _gen_hazard_pbr() -> Dictionary:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	for y in size:
		for x in size:
			var idx := y * size + x
			var stripe := ((x + y) / 16) % 2 == 0
			img.set_pixel(x, y, Color(0.92, 0.72, 0.1) if stripe else Color(0.14, 0.14, 0.14))
			h[idx] = 0.65 if stripe else 0.55
			r[idx] = 0.48 if stripe else 0.62
			a[idx] = 0.95
	return _finalize_bundle(img, h, r, a, size, 1.8)


func _gen_water_pbr() -> Dictionary:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var a := PackedFloat32Array()
	h.resize(size * size)
	r.resize(size * size)
	a.resize(size * size)
	for y in size:
		for x in size:
			var idx := y * size + x
			var wave := sin(x * 0.16 + y * 0.12) * 0.5 + cos(y * 0.2 - x * 0.08) * 0.5
			img.set_pixel(x, y, Color(0.18, 0.52, 0.66, 0.78))
			h[idx] = 0.5 + wave * 0.4
			r[idx] = 0.08
			a[idx] = 1.0
	return _finalize_bundle(img, h, r, a, size, 2.5)


func mix_f(a: float, b: float, t: float) -> float:
	return a + (b - a) * t

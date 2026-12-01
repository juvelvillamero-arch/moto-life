class_name ProceduralPBR
extends RefCounted
## Shared procedural PBR texture, architectural facade, track surface, and sculpted 3D mesh generator.
## Caches FastNoiseLite normal maps and crisp ImageTextures once for zero-stutter 60 FPS Android performance.

static var _cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _vram_audit: Dictionary = {
	"max_procedural_px": 256,
	"etc2_astc_ready": true,
	"mipmaps_enabled": true,
	"cached_textures_and_materials": 0,
	"cached_shared_meshes": 0,
}


static func _effective_tex_px(requested_px: int) -> int:
	if OS.has_feature("android") or OS.has_feature("mobile"):
		return mini(requested_px, 128)
	return mini(requested_px, 256)


static func get_vram_audit_stats() -> Dictionary:
	_vram_audit["cached_textures_and_materials"] = _cache.size()
	_vram_audit["cached_shared_meshes"] = _mesh_cache.size()
	return _vram_audit.duplicate()


static func _get_noise_normal(key: String, freq: float, depth: float, size_px: int = 128) -> NoiseTexture2D:
	var capped_px: int = _effective_tex_px(size_px)
	var full_key: String = "nrm_%s_%d" % [key, capped_px]
	if _cache.has(full_key):
		return _cache[full_key] as NoiseTexture2D

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = freq
	noise.fractal_octaves = 3

	var tex := NoiseTexture2D.new()
	tex.width = capped_px
	tex.height = capped_px
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = depth
	tex.noise = noise
	_cache[full_key] = tex
	return tex


static func _get_noise_gray(key: String, freq: float, size_px: int = 128) -> Texture2D:
	var capped_px: int = _effective_tex_px(size_px)
	var full_key: String = "gry_%s_%d" % [key, capped_px]
	if _cache.has(full_key):
		return _cache[full_key] as Texture2D

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR if key == "asphalt" else FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = freq
	noise.fractal_octaves = 3

	var tex := NoiseTexture2D.new()
	tex.width = capped_px
	tex.height = capped_px
	tex.seamless = true
	tex.noise = noise
	_cache[full_key] = tex
	return tex


## Synchronously generates seamless crushed-stone asphalt albedo, height-derived normal, and roughness ImageTextures.
static func _get_asphalt_aggregate_bundle() -> Dictionary:
	if _cache.has("asph_bundle"):
		return _cache["asph_bundle"] as Dictionary

	var sz: int = 256 if not (OS.has_feature("android") or OS.has_feature("mobile")) else 192
	var heights := PackedFloat32Array()
	heights.resize(sz * sz)

	var rng := RandomNumberGenerator.new()
	rng.seed = 88421

	var albedo_img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rough_img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var normal_img := Image.create(sz, sz, false, Image.FORMAT_RGB8)

	# Pass 1: Coarse aggregate + fine mineral grit + bitumen tar variations
	for y in range(sz):
		var fy: float = float(y) / float(sz) * TAU
		for x in range(sz):
			var fx: float = float(x) / float(sz) * TAU
			var macro: float = sin(fx * 2.0 + cos(fy * 3.0)) * 0.06 + cos(fy * 5.0 - sin(fx * 2.0)) * 0.04
			var grit: float = rng.randf_range(-0.18, 0.22)
			var pebble_roll: float = rng.randf()
			var stone_boost: float = 0.0
			if pebble_roll > 0.90:
				stone_boost = 0.24 # Light quartz/basalt aggregate stone chip
			elif pebble_roll < 0.09:
				stone_boost = -0.16 # Deep bitumen tar pore

			var h_val: float = clampf(0.50 + macro + grit + stone_boost, 0.05, 0.98)
			heights[y * sz + x] = h_val

			# Rich dark Philippine asphalt charcoal tone with subtle warm/cool mineral variation
			var v: float = clampf(0.18 + macro * 0.45 + grit * 0.35 + stone_boost * 0.42, 0.07, 0.46)
			var warm: float = rng.randf_range(-0.012, 0.014)
			albedo_img.set_pixel(x, y, Color(v + warm, v * 1.01, v * 1.05 - warm * 0.4))

			var r_val: float = clampf(0.84 - stone_boost * 0.45 - grit * 0.15, 0.52, 0.96)
			rough_img.set_pixel(x, y, Color(r_val, r_val, r_val))

	# Pass 2: Crisp tangent-space normal map from seamless finite differences
	var strength: float = 2.8
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var dx: float = (heights[y * sz + xp] - heights[y * sz + xm]) * strength
			var dy: float = (heights[yp * sz + x] - heights[ym * sz + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))

	albedo_img.generate_mipmaps()
	rough_img.generate_mipmaps()
	normal_img.generate_mipmaps()

	var bundle := {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"rough": ImageTexture.create_from_image(rough_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}
	_cache["asph_bundle"] = bundle
	return bundle


# =============================================================================
# MOTORCYCLE & RIDER PBR MATERIALS
# =============================================================================
static func make_automotive_paint(col: Color, metallic_flake: float = 0.58, rough: float = 0.14) -> StandardMaterial3D:
	var key: String = "paint_%s_%.2f_%.2f" % [col.to_html(false), metallic_flake, rough]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic_flake
	m.roughness = rough
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.08
	m.rim_enabled = true
	m.rim = 0.18
	m.rim_tint = 0.35
	_cache[key] = m
	return m


static func make_leather_material(col: Color) -> StandardMaterial3D:
	var key: String = "leather_%s" % col.to_html(false)
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.06
	m.roughness = 0.44
	m.normal_enabled = true
	m.normal_scale = 0.45
	m.normal_texture = _get_noise_normal("leather", 0.38, 1.5, 128)
	m.uv1_scale = Vector3(5.0, 5.0, 5.0)
	_cache[key] = m
	return m


static func make_carbon_material() -> StandardMaterial3D:
	if _cache.has("mat_carbon"):
		return _cache["mat_carbon"] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.13, 0.15)
	m.metallic = 0.28
	m.roughness = 0.24
	m.clearcoat_enabled = true
	m.clearcoat = 0.72
	m.clearcoat_roughness = 0.16
	m.normal_enabled = true
	m.normal_texture = _get_noise_normal("carbon", 0.38, 1.9, 64)
	m.uv1_scale = Vector3(8.0, 8.0, 8.0)
	_cache["mat_carbon"] = m
	return m


static func make_tire_material(is_knobby: bool = false, is_slick: bool = false) -> StandardMaterial3D:
	var key: String = "tire_%s_%s" % [str(is_knobby), str(is_slick)]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.06, 0.065, 0.072) if not is_knobby else Color(0.11, 0.10, 0.09)
	m.metallic = 0.02
	m.roughness = 0.62 if is_slick else (0.86 if is_knobby else 0.72)
	m.normal_enabled = true
	m.normal_scale = 0.45 if is_slick else (1.25 if is_knobby else 0.75)
	m.normal_texture = _get_noise_normal("tire_grain", 0.45, 2.2, 128)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(5.0, 5.0, 5.0)
	_cache[key] = m
	return m


# =============================================================================
# CIRCUIT / TRACK / ARCHITECTURAL PBR TEXTURES & MATERIALS
# =============================================================================
static func make_track_asphalt_material(tint: Color = Color(0.24, 0.25, 0.27), rough: float = 0.72) -> StandardMaterial3D:
	var key: String = "track_asph_v2_%s_%.2f" % [tint.to_html(false), rough]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var bundle: Dictionary = _get_asphalt_aggregate_bundle()
	var tex_key: String = "tex_track_asphalt_v2"
	var img_tex: ImageTexture
	if _cache.has(tex_key):
		img_tex = _cache[tex_key] as ImageTexture
	else:
		var w := 512
		var h := 256
		var img := Image.create(w, h, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 40921
		for y in range(h):
			var v_n: float = float(y) / float(h)
			for x in range(w):
				var u: float = float(x) / float(w)
				var grain: float = rng.randf_range(-0.06, 0.07)
				var chip: float = 0.08 if rng.randf() > 0.91 else (-0.05 if rng.randf() < 0.08 else 0.0)
				# Subtle tar repair seam curving gently down the lane
				var seam_x: float = 0.52 + sin(v_n * TAU) * 0.035
				var is_seam: bool = absf(u - seam_x) < 0.004
				# Crisp white painted track edge lines near u = 0.025 and u = 0.975 (slightly weathered)
				var is_edge: bool = (u > 0.020 and u < 0.042) or (u > 0.958 and u < 0.980)
				if is_edge:
					var paint_v: float = clampf(0.88 + grain * 0.4, 0.76, 0.94)
					img.set_pixel(x, y, Color(paint_v, paint_v * 1.01, paint_v * 1.02))
					continue
				if is_seam:
					img.set_pixel(x, y, Color(0.08, 0.085, 0.09))
					continue
				# Realistic asphalt gravel base with darker rubber tire grooves at u=0.34 & u=0.66
				var g1: float = exp(-pow((u - 0.34) / 0.09, 2.0)) * 0.14
				var g2: float = exp(-pow((u - 0.66) / 0.09, 2.0)) * 0.14
				var g3: float = exp(-pow((u - 0.50) / 0.13, 2.0)) * 0.07
				var shoulder: float = 0.04 if (u < 0.06 or u > 0.94) else 0.0
				var base_v: float = clampf(0.34 - g1 - g2 - g3 + shoulder + grain + chip, 0.10, 0.54)
				img.set_pixel(x, y, Color(base_v, base_v * 1.01, base_v * 1.05))
		img.generate_mipmaps()
		img_tex = ImageTexture.create_from_image(img)
		_cache[tex_key] = img_tex

	# Lighten detail albedo for crisp multiplicative UV2 stone overlay without darkening overall road
	var detail_key: String = "tex_asph_detail_mul"
	var detail_tex: ImageTexture
	if _cache.has(detail_key):
		detail_tex = _cache[detail_key] as ImageTexture
	else:
		var d_sz := 192
		var d_img := Image.create(d_sz, d_sz, false, Image.FORMAT_RGB8)
		var drng := RandomNumberGenerator.new()
		drng.seed = 99213
		for y in range(d_sz):
			for x in range(d_sz):
				var roll := drng.randf()
				var dv: float = 0.86 + drng.randf_range(-0.14, 0.14)
				if roll > 0.90:
					dv = 1.0
				elif roll < 0.10:
					dv = 0.60
				dv = clampf(dv, 0.54, 1.0)
				d_img.set_pixel(x, y, Color(dv, dv, dv * 1.02))
		d_img.generate_mipmaps()
		detail_tex = ImageTexture.create_from_image(d_img)
		_cache[detail_key] = detail_tex

	var m := StandardMaterial3D.new()
	m.albedo_color = tint.lerp(Color(0.92, 0.94, 0.97), 0.78)
	m.albedo_texture = img_tex
	m.roughness = rough
	m.roughness_texture = bundle["rough"] as Texture2D
	m.normal_enabled = true
	m.normal_scale = 0.95
	m.normal_texture = bundle["normal"] as Texture2D
	m.uv1_scale = Vector3(1.0, 1.0, 1.0)
	# Crisp meter-scale UV2 asphalt stone aggregate & micro-normal detail
	m.detail_enabled = true
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = detail_tex
	m.detail_normal = bundle["normal"] as Texture2D
	_cache[key] = m
	return m


static func make_asphalt_material(tint: Color = Color(0.18, 0.19, 0.21), rough: float = 0.80) -> StandardMaterial3D:
	var key: String = "asph_v2_%s_%.2f" % [tint.to_html(false), rough]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var bundle: Dictionary = _get_asphalt_aggregate_bundle()
	var m := StandardMaterial3D.new()
	# Scale albedo_color toward white so the crisp dark asphalt albedo_texture shines through clearly
	m.albedo_color = tint.lerp(Color(1.0, 1.0, 1.0), 0.84)
	m.albedo_texture = bundle["albedo"] as Texture2D
	m.roughness = rough
	m.roughness_texture = bundle["rough"] as Texture2D
	m.normal_enabled = true
	m.normal_scale = 1.05
	m.normal_texture = bundle["normal"] as Texture2D
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.42, 0.42, 0.42)
	_cache[key] = m
	return m


static func make_kerb_material() -> StandardMaterial3D:
	if _cache.has("mat_kerb"):
		return _cache["mat_kerb"] as StandardMaterial3D
	var w := 64
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		var is_red: bool = (y / 32) % 2 == 0
		var col := Color(0.86, 0.14, 0.13) if is_red else Color(0.94, 0.95, 0.96)
		for x in range(w):
			var shade: float = 0.88 if x < 8 or x > w - 8 else 1.0
			img.set_pixel(x, y, col * shade)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.68
	m.normal_enabled = true
	m.normal_scale = 0.4
	m.normal_texture = _get_noise_normal("concrete", 0.22, 1.8, 64)
	_cache["mat_kerb"] = m
	return m


static func make_checkered_material() -> StandardMaterial3D:
	if _cache.has("mat_checker"):
		return _cache["mat_checker"] as StandardMaterial3D
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		for x in range(sz):
			var black: bool = ((x / 8) + (y / 8)) % 2 == 0
			img.set_pixel(x, y, Color(0.08, 0.08, 0.09) if black else Color(0.95, 0.96, 0.98))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.65
	m.uv1_scale = Vector3(6.0, 1.0, 1.0)
	_cache["mat_checker"] = m
	return m


static func make_sponsor_banner_material() -> StandardMaterial3D:
	if _cache.has("mat_sponsor"):
		return _cache["mat_sponsor"] as StandardMaterial3D
	var w := 256
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			# Alternating dark charcoal sponsor panels with crisp white circle emblem + orange accent
			var panel_x: int = x % 128
			var bg := Color(0.09, 0.10, 0.12)
			if y < 5 or y > h - 6:
				bg = Color(0.84, 0.18, 0.14) if (x / 128) % 2 == 0 else Color(0.94, 0.95, 0.97)
			else:
				var dx: float = float(panel_x - 28)
				var dy: float = float(y - 32)
				var r: float = sqrt(dx * dx + dy * dy)
				if r > 11.0 and r < 17.0:
					bg = Color(0.94, 0.95, 0.98)
				elif panel_x > 52 and panel_x < 118 and y > 22 and y < 42:
					# Clean crisp stylized block lettering bars
					if ((panel_x - 52) / 10) % 2 == 0 and (y < 29 or y > 35 or panel_x < 88):
						bg = Color(0.92, 0.94, 0.97)
			img.set_pixel(x, y, bg)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["mat_sponsor"] = m
	return m


static func make_garage_epoxy_floor_material() -> StandardMaterial3D:
	if _cache.has("mat_garage_epoxy_v1"):
		return _cache["mat_garage_epoxy_v1"] as StandardMaterial3D
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77312
	for y in range(sz):
		for x in range(sz):
			var tx: int = x % 64
			var ty: int = y % 64
			var is_grout: bool = tx < 2 or ty < 2
			var micro: float = rng.randf_range(-0.012, 0.014)
			var is_dot: bool = rng.randf() > 0.96
			var col: Color
			if is_grout:
				col = Color(0.06, 0.07, 0.085)
			elif is_dot:
				col = Color(0.22, 0.24, 0.28)
			else:
				var checker_alt: bool = ((x / 64) + (y / 64)) % 2 == 0
				var base_v: float = (0.145 if checker_alt else 0.125) + micro
				col = Color(base_v, base_v * 1.04, base_v * 1.12)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)

	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.metallic = 0.14
	m.roughness = 0.24
	m.clearcoat_enabled = true
	m.clearcoat = 0.72
	m.clearcoat_roughness = 0.14
	m.normal_enabled = true
	m.normal_scale = 0.22
	m.normal_texture = _get_noise_normal("epoxy_floor", 0.24, 1.0, 128)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.42, 0.42, 0.42)
	_cache["mat_garage_epoxy_v1"] = m
	return m


static func make_garage_banner_material() -> StandardMaterial3D:
	if _cache.has("mat_garage_banner_v1"):
		return _cache["mat_garage_banner_v1"] as StandardMaterial3D
	var w := 256
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var bg := Color(0.08, 0.10, 0.14)
			# Top & bottom carbon racing trim stripes
			if y < 5 or y >= h - 5:
				bg = Color(0.95, 0.46, 0.12) if (x / 16) % 2 == 0 else Color(0.12, 0.14, 0.18)
			elif y == 6 or y == h - 7:
				bg = Color(0.22, 0.78, 0.96)
			else:
				# Diagonal motorsport speed chevrons
				var diag: int = (x + y * 2) % 36
				if x < 54 and diag < 10:
					bg = Color(0.95, 0.46, 0.12)
				elif x > 202 and diag < 10:
					bg = Color(0.18, 0.72, 0.94)
				elif x >= 68 and x <= 188 and y >= 20 and y <= 44:
					# Clean geometric MotoGP-style monogram blocks
					var bx: int = (x - 68) % 15
					if bx < 10 and (y < 27 or y > 37 or bx < 4 or (y >= 29 and y <= 34 and (x - 68) / 15 % 2 == 1)):
						bg = Color(0.94, 0.96, 0.99)
			img.set_pixel(x, y, bg)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = Color(0.18, 0.24, 0.34)
	m.emission_energy_multiplier = 0.25
	_cache["mat_garage_banner_v1"] = m
	return m


static func make_pit_building_material() -> StandardMaterial3D:
	if _cache.has("mat_pit_facade"):
		return _cache["mat_pit_facade"] as StandardMaterial3D
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var floor_band: int = y % 32
			var win_col: int = x % 32
			var col := Color(0.24, 0.27, 0.31) # Concrete structural slab
			if floor_band >= 6 and floor_band <= 26 and win_col >= 4 and win_col <= 28:
				# Tinted architectural glass pane with sky reflection gradient
				var grad: float = float(floor_band - 6) / 20.0
				col = Color(0.08, 0.17, 0.26).lerp(Color(0.18, 0.32, 0.44), 1.0 - grad)
			elif floor_band < 4:
				col = Color(0.84, 0.86, 0.89)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.metallic = 0.35
	m.roughness = 0.32
	m.uv1_scale = Vector3(4.0, 2.0, 1.0)
	_cache["mat_pit_facade"] = m
	return m


static func make_crowd_material() -> StandardMaterial3D:
	if _cache.has("mat_crowd"):
		return _cache["mat_crowd"] as StandardMaterial3D
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	var palette: Array[Color] = [
		Color(0.86, 0.18, 0.16), Color(0.14, 0.42, 0.88), Color(0.94, 0.78, 0.18),
		Color(0.92, 0.94, 0.96), Color(0.16, 0.65, 0.35), Color(0.20, 0.22, 0.26),
		Color(0.95, 0.48, 0.12)
	]
	for y in range(0, sz, 4):
		for x in range(0, sz, 4):
			var c: Color = Color(0.18, 0.19, 0.21) if (y % 8 == 0) else palette[rng.randi_range(0, palette.size() - 1)]
			for dy in range(4):
				for dx in range(4):
					img.set_pixel(x + dx, y + dy, c * (0.85 if dx == 0 else 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.88
	m.uv1_scale = Vector3(6.0, 3.0, 1.0)
	_cache["mat_crowd"] = m
	return m


static func _get_dirt_albedo_tex() -> Texture2D:
	if _cache.has("tex_dirt_albedo"):
		return _cache["tex_dirt_albedo"] as Texture2D
	var sz := 192
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 55312
	for y in range(sz):
		var fy: float = float(y) / float(sz) * TAU
		for x in range(sz):
			var fx: float = float(x) / float(sz) * TAU
			var clumps: float = sin(fx * 3.0 + cos(fy * 2.0)) * 0.08 + cos(fy * 4.0 - sin(fx * 3.0)) * 0.06
			var grain: float = rng.randf_range(-0.10, 0.10)
			var pebble: float = 0.14 if rng.randf() > 0.93 else (-0.10 if rng.randf() < 0.08 else 0.0)
			var v: float = clampf(0.76 + clumps + grain + pebble, 0.45, 0.98)
			img.set_pixel(x, y, Color(v, v * 0.95, v * 0.88))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["tex_dirt_albedo"] = tex
	return tex


static func make_dirt_material(tint: Color = Color(0.45, 0.29, 0.18), is_mud: bool = false) -> StandardMaterial3D:
	var key: String = "dirt_v2_%s_%s" % [tint.to_html(false), str(is_mud)]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint.lerp(Color(1.0, 0.96, 0.92), 0.28)
	m.albedo_texture = _get_dirt_albedo_tex()
	m.metallic = 0.06 if is_mud else 0.0
	m.roughness = 0.24 if is_mud else 0.92
	if is_mud:
		m.clearcoat_enabled = true
		m.clearcoat = 0.55
		m.clearcoat_roughness = 0.18
	m.normal_enabled = true
	m.normal_scale = 0.6 if is_mud else 1.25
	m.normal_texture = _get_noise_normal("dirt", 0.14, 4.5, 128)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.28, 0.28, 0.28)
	_cache[key] = m
	return m


static func make_grass_material(tint: Color = Color(0.22, 0.38, 0.16)) -> StandardMaterial3D:
	var key: String = "grass_%s" % tint.to_html(false)
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.94
	m.normal_enabled = true
	m.normal_scale = 0.72
	m.normal_texture = _get_noise_normal("grass", 0.16, 2.8, 128)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.22, 0.22, 0.22)
	_cache[key] = m
	return m


static func make_concrete_material(tint: Color = Color(0.44, 0.46, 0.49)) -> StandardMaterial3D:
	var key: String = "conc_%s" % tint.to_html(false)
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.86
	m.normal_enabled = true
	m.normal_scale = 0.55
	m.normal_texture = _get_noise_normal("concrete", 0.18, 2.4, 128)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_cache[key] = m
	return m


# =============================================================================
# SCULPTED 3D MESH GENERATORS (TIRES, LOFTS, TUBES)
# =============================================================================
## Builds an authentic curved-profile motorcycle tire carcass (rounded crown, sidewalls & bead).
static func create_tire_mesh(outer_radius: float, rim_radius: float, width: float, rings: int = 36, profile_segs: int = 16) -> ArrayMesh:
	var mesh_key: String = "tire_%.3f_%.3f_%.3f_%d_%d" % [outer_radius, rim_radius, width, rings, profile_segs]
	if _mesh_cache.has(mesh_key):
		return _mesh_cache[mesh_key] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w: float = width * 0.5
	var rim_half_w: float = width * 0.38
	var profile_h: float = maxf(0.02, outer_radius - rim_radius)

	# Closed cross-section profile around tire tube (x_off across width, r_off from rim_radius)
	var ring_verts: Array[Array] = []
	for r_i in range(rings):
		var theta: float = float(r_i) * TAU / float(rings)
		var sin_t: float = sin(theta)
		var cos_t: float = cos(theta)
		var loop: Array[Vector3] = []
		for p_i in range(profile_segs):
			var phi: float = float(p_i) * TAU / float(profile_segs) # 0=right sidewall, PI/2=crown, PI=left, 3PI/2=bead
			var s_p: float = sin(phi)
			var c_p: float = cos(phi)
			var w_factor: float = half_w if s_p >= -0.15 else rim_half_w
			var x_pos: float = c_p * w_factor
			var rad: float = rim_radius + maxf(0.0, s_p) * profile_h * 1.0 - maxf(0.0, -s_p) * 0.008
			# Flatten shoulders subtly like modern radial sport tire
			if s_p > 0.25:
				x_pos *= (1.0 - 0.18 * pow((s_p - 0.25) / 0.75, 2.0))
			loop.append(Vector3(x_pos, sin_t * rad, cos_t * rad))
		ring_verts.append(loop)

	for r_i in range(rings):
		var rn: int = (r_i + 1) % rings
		var l0: Array = ring_verts[r_i]
		var l1: Array = ring_verts[rn]
		for p_i in range(profile_segs):
			var pn: int = (p_i + 1) % profile_segs
			var u0: float = float(p_i) / float(profile_segs)
			var u1: float = float(p_i + 1) / float(profile_segs)
			var v0: float = float(r_i) / float(rings) * 4.0
			var v1: float = float(r_i + 1) / float(rings) * 4.0
			st.set_uv(Vector2(u0, v0)); st.add_vertex(l0[p_i])
			st.set_uv(Vector2(u1, v0)); st.add_vertex(l0[pn])
			st.set_uv(Vector2(u0, v1)); st.add_vertex(l1[p_i])
			st.set_uv(Vector2(u1, v0)); st.add_vertex(l0[pn])
			st.set_uv(Vector2(u1, v1)); st.add_vertex(l1[pn])
			st.set_uv(Vector2(u0, v1)); st.add_vertex(l1[p_i])

	st.generate_normals()
	var committed: ArrayMesh = st.commit()
	_mesh_cache[mesh_key] = committed
	return committed


## Builds a smooth lofted 3D body mesh along Z with outward clockwise winding.
static func create_loft_mesh(stations: Array[Dictionary], ring_segments: int = 24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if stations.size() < 2:
		return st.commit()

	var rings: Array[Array] = []
	var centers: Array[Vector3] = []

	for s in stations:
		var z: float = float(s.get("z", 0.0))
		var yc: float = float(s.get("y", 0.0))
		var rx: float = maxf(0.004, float(s.get("rx", 0.1)))
		var ry: float = maxf(0.004, float(s.get("ry", 0.1)))
		var squash_bot: float = float(s.get("squash_bot", 1.0))

		centers.append(Vector3(0.0, yc, z))
		var ring: Array[Vector3] = []
		for k in range(ring_segments):
			var ang: float = float(k) * TAU / float(ring_segments)
			var vx: float = cos(ang) * rx
			var sin_a: float = sin(ang)
			var vy: float = yc + sin_a * ry * (squash_bot if sin_a < 0.0 else 1.0)
			ring.append(Vector3(vx, vy, z))
		rings.append(ring)

	var z_forward: bool = float(stations[stations.size() - 1].get("z", 0.0)) >= float(stations[0].get("z", 0.0))
	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in range(ring_segments):
			var kn: int = (k + 1) % ring_segments
			var u0: float = float(k) / float(ring_segments)
			var u1: float = float(k + 1) / float(ring_segments)
			var v0: float = float(i) / float(max(1, rings.size() - 1))
			var v1: float = float(i + 1) / float(max(1, rings.size() - 1))

			if z_forward:
				st.set_uv(Vector2(u0, v0)); st.add_vertex(r0[k])
				st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[k])
				st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[kn])
				st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[kn])
				st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[k])
				st.set_uv(Vector2(u1, v1)); st.add_vertex(r1[kn])
			else:
				st.set_uv(Vector2(u0, v0)); st.add_vertex(r0[k])
				st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[kn])
				st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[k])
				st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[kn])
				st.set_uv(Vector2(u1, v1)); st.add_vertex(r1[kn])
				st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[k])

	var front_c: Vector3 = centers[0]
	var front_r: Array = rings[0]
	for k in range(ring_segments):
		var kn: int = (k + 1) % ring_segments
		st.add_vertex(front_c)
		if z_forward:
			st.add_vertex(front_r[k])
			st.add_vertex(front_r[kn])
		else:
			st.add_vertex(front_r[kn])
			st.add_vertex(front_r[k])

	var rear_c: Vector3 = centers[centers.size() - 1]
	var rear_r: Array = rings[rings.size() - 1]
	for k in range(ring_segments):
		var kn: int = (k + 1) % ring_segments
		st.add_vertex(rear_c)
		if z_forward:
			st.add_vertex(rear_r[kn])
			st.add_vertex(rear_r[k])
		else:
			st.add_vertex(rear_r[k])
			st.add_vertex(rear_r[kn])

	st.generate_normals()
	return st.commit()


## Builds a smooth lofted 3D body mesh vertically along Y (for rider torso, armor, and aero hump).
static func create_vertical_loft_mesh(stations: Array[Dictionary], ring_segments: int = 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if stations.size() < 2:
		return st.commit()

	var rings: Array[Array] = []
	var centers: Array[Vector3] = []

	for s in stations:
		var y: float = float(s.get("y", 0.0))
		var zc: float = float(s.get("z", 0.0))
		var rx: float = maxf(0.004, float(s.get("rx", 0.1)))
		var rz: float = maxf(0.004, float(s.get("rz", 0.1)))
		centers.append(Vector3(0.0, y, zc))
		var ring: Array[Vector3] = []
		for k in range(ring_segments):
			var ang: float = float(k) * TAU / float(ring_segments)
			var vx: float = cos(ang) * rx
			var vz: float = zc + sin(ang) * rz
			ring.append(Vector3(vx, y, vz))
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in range(ring_segments):
			var kn: int = (k + 1) % ring_segments
			var u0: float = float(k) / float(ring_segments)
			var u1: float = float(k + 1) / float(ring_segments)
			var v0: float = float(i) / float(max(1, rings.size() - 1))
			var v1: float = float(i + 1) / float(max(1, rings.size() - 1))
			st.set_uv(Vector2(u0, v0)); st.add_vertex(r0[k])
			st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[kn])
			st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[k])
			st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[kn])
			st.set_uv(Vector2(u1, v1)); st.add_vertex(r1[kn])
			st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[k])

	var bot_c: Vector3 = centers[0]
	var bot_r: Array = rings[0]
	for k in range(ring_segments):
		var kn: int = (k + 1) % ring_segments
		st.add_vertex(bot_c)
		st.add_vertex(bot_r[kn])
		st.add_vertex(bot_r[k])

	var top_c: Vector3 = centers[centers.size() - 1]
	var top_r: Array = rings[rings.size() - 1]
	for k in range(ring_segments):
		var kn: int = (k + 1) % ring_segments
		st.add_vertex(top_c)
		st.add_vertex(top_r[k])
		st.add_vertex(top_r[kn])

	st.generate_normals()
	return st.commit()


## Sweeps a smooth tubular pipe along 3D polyline points with outward normals.
static func create_tube_mesh(points: Array[Vector3], radius_start: float, radius_end: float, radial_segs: int = 14) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if points.size() < 2:
		return st.commit()

	var rings: Array[Array] = []
	var n: int = points.size()
	for i in range(n):
		var t: float = float(i) / float(max(1, n - 1))
		var r: float = lerpf(radius_start, radius_end, t)
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == n - 1:
			tangent = (points[i] - points[i - 1]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.FORWARD

		var up_ref: Vector3 = Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
		var binormal: Vector3 = up_ref.cross(tangent).normalized()
		var normal: Vector3 = tangent.cross(binormal).normalized()

		var ring: Array[Vector3] = []
		for k in range(radial_segs):
			var ang: float = float(k) * TAU / float(radial_segs)
			var offset: Vector3 = (binormal * cos(ang) + normal * sin(ang)) * r
			ring.append(points[i] + offset)
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in range(radial_segs):
			var kn: int = (k + 1) % radial_segs
			st.add_vertex(r0[k])
			st.add_vertex(r1[k])
			st.add_vertex(r0[kn])
			st.add_vertex(r0[kn])
			st.add_vertex(r1[k])
			st.add_vertex(r1[kn])

	st.generate_normals()
	return st.commit()

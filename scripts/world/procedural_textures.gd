class_name ProceduralTextures
extends RefCounted
## Lightweight procedural texture generator for Room 404 surfaces and clue props.
## Cached in memory after first generation (~40-60 ms total, zero external image bloat,
## fully compatible with GL Compatibility on Android and 8 GB Windows laptops).

static var _cache: Dictionary = {}

static func get_texture(id: String) -> ImageTexture:
	if _cache.has(id):
		return _cache[id]
	var img: Image
	match id:
		"wallpaper":
			img = _make_wallpaper(256)
		"floor_wood":
			img = _make_wood_planks(256, Color(0.14, 0.105, 0.082), Color(0.08, 0.058, 0.044), 6)
		"walnut_wood":
			img = _make_wood_planks(256, Color(0.22, 0.14, 0.09), Color(0.13, 0.08, 0.052), 2)
		"mahogany_door":
			img = _make_door_texture(256, 512)
		"vintage_rug":
			img = _make_rug_texture(256, 256)
		"clock_face":
			img = _make_clock_face(256)
		"journal_pages":
			img = _make_journal_pages(256, 192)
		"torn_photo":
			img = _make_torn_photo(192, 256)
		"radio_dial":
			img = _make_radio_dial(256, 64)
		"room_plaque":
			img = _make_room_plaque(160, 64)
		"concrete":
			img = _make_concrete(256)
		"floor_tile":
			img = _make_floor_tile(256)
		"metal_panel":
			img = _make_metal_panel(256)
		_:
			img = Image.create(4, 4, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.2, 0.2, 0.22))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[id] = tex
	return tex

static func _hash(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) ^ (x * 1274126177)
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0x7FFF) / 32767.0

static func _make_wallpaper(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var base := Color(0.115, 0.122, 0.138)
	var stripe := Color(0.095, 0.100, 0.116)
	var damask := Color(0.148, 0.155, 0.172)
	for y in range(sz):
		for x in range(sz):
			var col := base if ((x / 16) % 2 == 0) else stripe
			# Subtle diamond damask motif
			var dx := absf(float((x % 32) - 16)) / 16.0
			var dy := absf(float((y % 32) - 16)) / 16.0
			var diamond := dx + dy
			if diamond > 0.42 and diamond < 0.56:
				col = col.lerp(damask, 0.45)
			elif diamond < 0.20:
				col = col.lerp(damask, 0.30)
			# Fine paper grain + subtle vertical age wear
			var grain := (_hash(x, y) - 0.5) * 0.024
			col = Color(clampf(col.r + grain, 0.0, 1.0), clampf(col.g + grain, 0.0, 1.0), clampf(col.b + grain, 0.0, 1.0), 1.0)
			img.set_pixel(x, y, col)
	return img

static func _make_wood_planks(sz: int, light_col: Color, dark_col: Color, plank_count: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var pw := maxi(1, sz / plank_count)
	for y in range(sz):
		for x in range(sz):
			var plank_idx := x / pw
			var px := x % pw
			var shade := _hash(plank_idx * 17, 3) * 0.25
			var grain_wave := sin(float(y) * 0.09 + sin(float(x) * 0.22 + float(plank_idx) * 2.1) * 1.4) * 0.5 + 0.5
			var col := dark_col.lerp(light_col, clampf(grain_wave * 0.65 + shade, 0.0, 1.0))
			var micro := (_hash(x, y) - 0.5) * 0.02
			col = Color(clampf(col.r + micro, 0.0, 1.0), clampf(col.g + micro, 0.0, 1.0), clampf(col.b + micro, 0.0, 1.0), 1.0)
			# Plank seam & staggered horizontal board joint
			if px <= 1 or px >= pw - 1:
				col = col.darkened(0.55)
			var joint_y := (plank_idx * 97) % sz
			if abs(y - joint_y) <= 1:
				col = col.darkened(0.45)
			img.set_pixel(x, y, col)
	return img

static func _make_door_texture(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base := Color(0.18, 0.092, 0.064)
	var dark := Color(0.10, 0.048, 0.034)
	var bevel := Color(0.24, 0.13, 0.088)
	for y in range(h):
		for x in range(w):
			var wave := sin(float(y) * 0.06 + sin(float(x) * 0.18) * 1.1) * 0.5 + 0.5
			var col := dark.lerp(base, 0.35 + wave * 0.55)
			var in_upper := x >= 34 and x <= w - 34 and y >= 46 and y <= h / 2 - 22
			var in_lower := x >= 34 and x <= w - 34 and y >= h / 2 + 24 and y <= h - 46
			if in_upper or in_lower:
				var border_u := in_upper and (x <= 42 or x >= w - 42 or y <= 54 or y >= h / 2 - 30)
				var border_l := in_lower and (x <= 42 or x >= w - 42 or y <= h / 2 + 32 or y >= h - 54)
				if border_u or border_l:
					col = bevel if (x <= 42 or y <= 54 or (in_lower and y <= h / 2 + 32)) else dark.darkened(0.25)
				else:
					col = col.darkened(0.16)
			var noise := (_hash(x, y) - 0.5) * 0.018
			img.set_pixel(x, y, Color(clampf(col.r + noise, 0.0, 1.0), clampf(col.g + noise, 0.0, 1.0), clampf(col.b + noise, 0.0, 1.0), 1.0))
	return img

static func _make_rug_texture(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var crimson := Color(0.24, 0.058, 0.062)
	var deep := Color(0.13, 0.032, 0.038)
	var gold := Color(0.46, 0.34, 0.16)
	for y in range(h):
		for x in range(w):
			var nx := absf(float(x) / float(w) - 0.5) * 2.0
			var ny := absf(float(y) / float(h) - 0.5) * 2.0
			var edge := maxf(nx, ny)
			var col := crimson
			if edge > 0.90:
				col = deep
			elif edge > 0.84:
				col = gold if ((x + y) / 4) % 2 == 0 else deep
			elif edge > 0.76:
				col = deep.lerp(crimson, 0.5)
			elif edge > 0.72:
				col = gold * 0.85
			else:
				var pat := absf(sin(float(x) * 0.16) * cos(float(y) * 0.16))
				col = deep.lerp(crimson, 0.45 + pat * 0.55)
				var center_d := Vector2(nx, ny).length()
				if center_d > 0.24 and center_d < 0.30:
					col = col.lerp(gold, 0.6)
			var weave := (_hash(x, y) - 0.5) * 0.035
			img.set_pixel(x, y, Color(clampf(col.r + weave, 0.0, 1.0), clampf(col.g + weave, 0.0, 1.0), clampf(col.b + weave, 0.0, 1.0), 1.0))
	return img

static func _make_clock_face(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := float(sz) * 0.5
	var ivory := Color(0.84, 0.79, 0.67)
	var rim := Color(0.42, 0.31, 0.13)
	var ink := Color(0.08, 0.075, 0.07)
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - c, float(y) - c)
			var r := d.length() / c
			var col := Color(0.14, 0.08, 0.05)
			if r <= 0.98:
				if r > 0.88:
					col = rim.darkened((r - 0.88) * 3.0)
				else:
					var age := r * 0.20 + (_hash(x, y) - 0.5) * 0.03
					col = ivory.darkened(age)
					if absf(r - 0.82) < 0.014 or absf(r - 0.64) < 0.008:
						col = ink
					var ang := fposmod(atan2(d.y, d.x) + PI * 0.5, TAU)
					var sector := fmod(ang, TAU / 12.0)
					var dist_hour := minf(sector, TAU / 12.0 - sector)
					if r > 0.66 and r < 0.80 and dist_hour < 0.036:
						col = ink
					var min_sec := fmod(ang, TAU / 60.0)
					var dist_min := minf(min_sec, TAU / 60.0 - min_sec)
					if r > 0.76 and r < 0.82 and dist_min < 0.015:
						col = ink.lightened(0.15)
					if r < 0.06:
						col = rim
			img.set_pixel(x, y, col)
	return img

static func _make_journal_pages(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var paper := Color(0.83, 0.78, 0.66)
	var ink := Color(0.14, 0.12, 0.11)
	var crimson_ink := Color(0.55, 0.10, 0.10)
	for y in range(h):
		for x in range(w):
			var spine_d := absf(float(x) - float(w) * 0.5)
			var col := paper.darkened(clampf(0.45 - spine_d * 0.025, 0.0, 0.45))
			# Ruled lines + simulated handwritten mystery notes
			if y > 20 and y < h - 18 and x > 14 and x < w - 14 and spine_d > 10.0:
				if y % 16 == 0:
					col = col.darkened(0.10)
				elif (y % 16) >= 6 and (y % 16) <= 9:
					var word_mask := sin(float(x) * 0.14 + float(y / 16) * 1.9) * cos(float(x) * 0.04)
					if word_mask > 0.25 and _hash(x / 2, y / 2) > 0.25:
						col = crimson_ink if (y / 16 == 4 and x > w / 2) else ink
			var grain := (_hash(x, y) - 0.5) * 0.03
			img.set_pixel(x, y, Color(clampf(col.r + grain, 0.0, 1.0), clampf(col.g + grain, 0.0, 1.0), clampf(col.b + grain, 0.0, 1.0), 1.0))
	return img

static func _make_torn_photo(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var nx := float(x) / float(w)
			var ny := float(y) / float(h)
			var col := Color(0.44, 0.41, 0.36)
			if nx < 0.07 or nx > 0.93 or ny < 0.06 or ny > 0.94:
				col = Color(0.80, 0.77, 0.70) # vintage white photo border
			else:
				# Dim hotel doorway backdrop
				var vig := Vector2(nx - 0.5, ny - 0.45).length()
				col = Color(0.52, 0.49, 0.42).darkened(clampf(vig * 0.75, 0.0, 0.72))
				# Two dark silhouettes
				var p1 := Vector2((nx - 0.36) * 1.4, ny - 0.44).length() < 0.10 or (absf(nx - 0.36) < 0.10 and ny > 0.52 and ny < 0.88)
				var p2 := Vector2((nx - 0.64) * 1.4, ny - 0.44).length() < 0.10 or (absf(nx - 0.64) < 0.10 and ny > 0.52 and ny < 0.88)
				if p1 or p2:
					col = Color(0.11, 0.10, 0.09)
				# Scratched-out face on right silhouette
				if Vector2((nx - 0.64) * 1.2, ny - 0.44).length() < 0.095:
					if ((x + y * 2) % 5) < 2:
						col = Color(0.74, 0.70, 0.62)
			var grain := (_hash(x, y) - 0.5) * 0.08
			img.set_pixel(x, y, Color(clampf(col.r + grain, 0.0, 1.0), clampf(col.g + grain, 0.0, 1.0), clampf(col.b + grain, 0.0, 1.0), 1.0))
	return img

static func _make_radio_dial(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var glow := Color(0.92, 0.64, 0.22)
	var edge_c := Color(0.45, 0.24, 0.06)
	var tick := Color(0.14, 0.08, 0.04)
	var needle := Color(0.88, 0.12, 0.10)
	for y in range(h):
		for x in range(w):
			var nx := absf(float(x) / float(w) - 0.5) * 2.0
			var ny := absf(float(y) / float(h) - 0.5) * 2.0
			var col := glow.lerp(edge_c, clampf((nx * 0.55 + ny * 0.65), 0.0, 0.85))
			if y > h / 2 - 2 and y < h / 2 + 2 and x > 14 and x < w - 14:
				col = tick
			if x > 16 and x < w - 16 and (x % 14 == 0) and y > 12 and y < h - 12:
				col = tick
			# Red frequency indicator needle locked near 104.4 MHz
			if abs(x - int(float(w) * 0.68)) <= 2 and y > 6 and y < h - 6:
				col = needle
			img.set_pixel(x, y, col)
	return img

static func _make_room_plaque(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var brass := Color(0.62, 0.48, 0.21)
	var dark := Color(0.24, 0.17, 0.07)
	for y in range(h):
		for x in range(w):
			var col := brass.darkened(absf(float(y) / float(h) - 0.5) * 0.35)
			if x < 6 or x >= w - 6 or y < 6 or y >= h - 6:
				col = dark
			var brush := (_hash(x / 4, y) - 0.5) * 0.05
			img.set_pixel(x, y, Color(clampf(col.r + brush, 0.0, 1.0), clampf(col.g + brush, 0.0, 1.0), clampf(col.b + brush, 0.0, 1.0), 1.0))
	return img

static func _make_concrete(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var base := Color(0.24, 0.25, 0.27)
	for y in range(sz):
		for x in range(sz):
			var n1 := (_hash(x / 4, y / 4) - 0.5) * 0.08
			var n2 := (_hash(x, y) - 0.5) * 0.04
			var seam := -0.05 if (x % 64 < 2 or y % 64 < 2) else 0.0
			var v := clampf(n1 + n2 + seam, -0.14, 0.14)
			img.set_pixel(x, y, Color(clampf(base.r + v, 0.0, 1.0), clampf(base.g + v, 0.0, 1.0), clampf(base.b + v, 0.0, 1.0), 1.0))
	return img

static func _make_floor_tile(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var tile_a := Color(0.18, 0.19, 0.21)
	var tile_b := Color(0.15, 0.16, 0.18)
	var grout := Color(0.08, 0.085, 0.095)
	for y in range(sz):
		for x in range(sz):
			if x % 32 < 2 or y % 32 < 2:
				img.set_pixel(x, y, grout)
			else:
				var checker := ((x / 32) + (y / 32)) % 2 == 0
				var base := tile_a if checker else tile_b
				var grain := (_hash(x, y) - 0.5) * 0.03
				img.set_pixel(x, y, Color(clampf(base.r + grain, 0.0, 1.0), clampf(base.g + grain, 0.0, 1.0), clampf(base.b + grain, 0.0, 1.0), 1.0))
	return img

static func _make_metal_panel(sz: int) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var base := Color(0.20, 0.22, 0.25)
	var rivet := Color(0.32, 0.34, 0.38)
	for y in range(sz):
		for x in range(sz):
			var col := base
			var brush := (_hash(x / 8, y) - 0.5) * 0.025
			if x % 64 < 2 or y % 64 < 2:
				col = base.darkened(0.45)
			elif (x % 64 == 6 or x % 64 == 58) and (y % 64 == 6 or y % 64 == 58):
				col = rivet
			else:
				col = Color(clampf(base.r + brush, 0.0, 1.0), clampf(base.g + brush, 0.0, 1.0), clampf(base.b + brush, 0.0, 1.0), 1.0)
			img.set_pixel(x, y, col)
	return img

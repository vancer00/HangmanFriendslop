class_name DungeonTextures
extends RefCounted

## Procedural texture generator for gritty cobblestone, stone walls, scarred oak,
## rusted iron, and crimson splatter decals. Cached per session.

static var _cache: Dictionary = {}


static func get_cobblestone_texture() -> ImageTexture:
	if _cache.has("cobble"):
		return _cache["cobble"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	# Base dark mortar
	img.fill(Color(0.09, 0.09, 0.1, 1.0))

	var rows := 8
	var cols := 8
	var cell_w := size / cols
	var cell_h := size / rows
	for r in rows:
		var offset := (cell_w / 2) if (r % 2 == 1) else 0
		for c in range(-1, cols + 1):
			var shade := rng.randf_range(0.16, 0.28)
			var stone_col := Color(shade, shade * 0.96, shade * 0.92, 1.0)
			var x0 := c * cell_w + offset + 3
			var y0 := r * cell_h + 3
			var w := cell_w - 6
			var h := cell_h - 6
			for py in range(maxi(0, y0), mini(size, y0 + h)):
				for px in range(maxi(0, x0), mini(size, x0 + w)):
					var n := rng.randf_range(-0.025, 0.025)
					img.set_pixel(px, py, Color(
						clampf(stone_col.r + n, 0.0, 1.0),
						clampf(stone_col.g + n, 0.0, 1.0),
						clampf(stone_col.b + n, 0.0, 1.0),
						1.0
					))
	var tex := ImageTexture.create_from_image(img)
	_cache["cobble"] = tex
	return tex


static func get_stone_wall_texture() -> ImageTexture:
	if _cache.has("wall"):
		return _cache["wall"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	img.fill(Color(0.07, 0.07, 0.08, 1.0))
	var rows := 6
	var cols := 4
	var cell_w := size / cols
	var cell_h := size / rows
	for r in rows:
		var offset := (cell_w / 2) if (r % 2 == 1) else 0
		for c in range(-1, cols + 1):
			var shade := rng.randf_range(0.13, 0.22)
			var x0 := c * cell_w + offset + 2
			var y0 := r * cell_h + 2
			for py in range(maxi(0, y0), mini(size, y0 + cell_h - 4)):
				for px in range(maxi(0, x0), mini(size, x0 + cell_w - 4)):
					var n := rng.randf_range(-0.02, 0.02)
					img.set_pixel(px, py, Color(shade + n, shade * 0.95 + n, shade * 0.92 + n, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_cache["wall"] = tex
	return tex


static func get_wood_texture() -> ImageTexture:
	if _cache.has("wood"):
		return _cache["wood"]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	for y in size:
		var streak := sin(float(y) * 0.25) * 0.03
		for x in size:
			var grain := sin(float(x) * 0.12 + float(y) * 0.04) * 0.02 + rng.randf_range(-0.015, 0.015)
			var r := clampf(0.22 + streak + grain, 0.08, 0.4)
			var g := clampf(0.14 + streak * 0.7 + grain, 0.05, 0.28)
			var b := clampf(0.09 + streak * 0.5 + grain, 0.03, 0.2)
			img.set_pixel(x, y, Color(r, g, b, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_cache["wood"] = tex
	return tex


static func get_splat_texture(base_color: Color = Color(0.72, 0.05, 0.04, 1.0)) -> ImageTexture:
	var key := "splat_" + base_color.to_html()
	if _cache.has(key):
		return _cache[key]
	var size := 96
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var center := Vector2(size * 0.5, size * 0.5)
	for y in size:
		for x in size:
			var d := Vector2(x, y).distance_to(center) / (size * 0.45)
			var angle := atan2(y - center.y, x - center.x)
			var lobe := 0.72 + 0.28 * sin(angle * 7.0) + 0.15 * cos(angle * 11.0)
			if d < lobe:
				var alpha := clampf((lobe - d) * 3.0, 0.0, 0.92)
				var dark := rng.randf_range(0.8, 1.05)
				img.set_pixel(x, y, Color(base_color.r * dark, base_color.g * dark, base_color.b * dark, alpha))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

extends RefCounted
# Cope cages and APS, drawn in code. Every part is made in the vehicle's own space (x right, y up, -z forward) with the
# turret straight ahead, then moved to the turret's origin so it can hang under the turret node. The same kind always
# gives the same mesh, so every machine draws the same.
# parts() -> { section: Pen }: "roof", "left" ... ; a section's chains are "<section>~" up close and "<section>~~" further off.
# hang() puts what is left of them on a turret as one mesh for each distance, so a cage costs one or two draws.

const RUST = Color(0.37, 0.28, 0.21)
const STEEL = Color(0.30, 0.29, 0.27)
const DARK = Color(0.11, 0.11, 0.11)
const SHEET = Color(0.42, 0.38, 0.31)
const EAST_GREEN = Color(0.33, 0.36, 0.22)
const WEST_GREEN = Color(0.32, 0.37, 0.29)
const RADAR = Color(0.74, 0.72, 0.62)
const CHAIN_NEAR = 45.0      # metres: full chains up to here,
const CHAIN_FAR = 110.0      # fewer and thicker ones up to here, then none

# posts: where a post stands on the turret (x, y, z) and where it meets the roof (x, z)
# low: chains end above this, or above low_out once they are further than r_out from the turret's middle
const KINDS = {
	12: {"style": "east", "turret": Vector3(0, 1.3, -0.25), "roof_y": 2.88, "x": 1.62, "front": -1.6, "back": 1.6, "skirt": 2.32, "skirt_rear": 2.32,
		"low": 1.95, "r_out": 2.06, "low_out": 1.66,
		"posts": [[-1.05, 1.80, -0.6, -1.45, -1.2], [1.05, 1.80, -0.6, 1.45, -1.2], [-0.95, 1.80, 0.9, -1.5, 1.0], [0.95, 1.80, 0.9, 1.5, 1.0], [-0.5, 1.90, 1.3, -0.9, 1.5], [0.5, 1.90, 1.3, 0.9, 1.5]],
		"plates": [[-1.35, -0.75, -1.1, 0.1], [-0.6, 0.15, 0.15, 1.2], [0.75, 1.45, 0.35, 1.3]],
		"gap": [-0.34, 0.44, 2.66]},
	7: {"style": "west", "turret": Vector3(0, 1.57, -0.71), "roof_y": 2.98, "x": 1.42, "front": -2.0, "back": 2.45, "skirt": 2.58, "skirt_rear": 2.36,
		"low": 1.90, "r_out": 9.0, "low_out": 1.90,
		"posts": [[-1.0, 2.26, -1.5, -1.0, -1.6], [1.0, 2.26, -1.5, 1.0, -1.6], [-1.1, 2.40, 0.4, -1.3, 0.4], [1.1, 2.40, 0.4, 1.3, 0.4], [-1.0, 2.38, 2.0, -1.2, 2.2], [0.8, 2.38, 1.9, 1.2, 2.2]],
		"plates": [], "gap": [0.70, 2.08, 0.0]},
	# BMP-3. Its gun goes up to 60 degrees, so the roof starts behind where it swings.
	8: {"style": "east", "turret": Vector3(0.016, 1.894, -0.184), "roof_y": 3.06, "x": 1.42, "front": -0.86, "back": 1.5, "skirt": 2.62, "skirt_rear": 2.62,
		"low": 2.24, "r_out": 9.0, "low_out": 2.24,
		"posts": [[-0.98, 2.26, -0.5, -1.3, -0.68], [0.92, 2.30, -0.5, 1.3, -0.68], [-0.82, 2.30, 0.62, -1.3, 1.1], [0.82, 2.30, 0.62, 1.3, 1.1], [-0.35, 2.34, 0.82, -0.6, 1.4], [0.35, 2.34, 0.82, 0.6, 1.4]],
		"plates": [[-1.2, -0.55, -0.45, 0.35], [-0.35, 0.3, 0.45, 1.3], [0.55, 1.25, -0.3, 0.55]],
		"brace": [0.95, 2.28, [-0.35, 0.55]], "brace_rear": [2.30, 0.80],
		"radars": [[0.62, 2.62, -0.80, 20.0], [0.98, 2.54, -0.58, 62.0], [0.80, 2.56, 0.66, 135.0]], "pod": [2.38, 0.0], "gap": [-0.40, 0.40, 3.2]},
	# Bradley. The turret sits 0.19 m right of the middle; these numbers are from 0.1 m right of it, so the turret's own shift is less that.
	# The roof clears the missile box (left) and the commander's sight (right).
	9: {"style": "west", "paint": Color(0.34, 0.35, 0.25), "aps": "twin", "turret": Vector3(0.092, 2.04, 0.36), "roof_y": 3.56, "x": 1.60, "front": -0.95, "back": 2.05, "skirt": 3.14, "skirt_rear": 3.0,
		"low": 2.42, "r_out": 9.0, "low_out": 2.42,
		"posts": [[-0.16, 2.70, -0.34, -0.16, -0.86], [0.85, 2.72, -0.34, 1.12, -0.86], [-0.68, 2.60, 1.10, -1.45, 1.35], [0.80, 2.66, 1.12, 1.45, 1.45], [-0.45, 2.62, 1.28, -0.75, 1.98], [0.45, 2.62, 1.24, 0.75, 1.98]],
		"plates": [], "gap": [1.22, 1.86, 0.0]},
}

static var _made := {}

# with_aps: the cage leaves room for the launchers
static func parts(kind: int, what: StringName, with_aps := false) -> Dictionary:
	if not KINDS.has(kind): return {}
	var key := "%d %s %s" % [kind, what, with_aps]
	if not _made.has(key):
		var k: Dictionary = KINDS[kind]
		var east: bool = k.style == "east"
		_made[key] = (_cage_east(k, with_aps) if east else _cage_west(k, with_aps)) if what == &"cage" else (_aps_east(k) if east else _aps_twin(k) if k.has("aps") else _aps_west(k))
	return _made[key]

# one mesh of every section that is not in `gone`; layer "" solid, "~" chains, "~~" distant chains
static func mesh(kind: int, what: StringName, with_aps: bool, gone: Array, layer: String) -> ArrayMesh:
	var key := "%d %s %s %s %s mesh" % [kind, what, with_aps, gone, layer]
	if not _made.has(key):
		var all := Pen.new(Vector3.ZERO); var P: Dictionary = parts(kind, what, with_aps)
		for n: String in P:
			var bare := n.rstrip("~")
			if n.length() - bare.length() == layer.length() and not gone.has(bare): all.P.append_array(P[n].P); all.N.append_array(P[n].N); all.C.append_array(P[n].C)
		_made[key] = all.done() if all.P.size() else null
	return _made[key]

static func hang(turret: Node3D, kind: int, what: StringName, with_aps := false, gone := []) -> Node3D:
	var old := turret.get_node_or_null(NodePath("dfl_" + what))
	if old != null: old.name = "gone"; old.queue_free()
	var holder := Node3D.new(); holder.name = "dfl_" + what; turret.add_child(holder)
	for layer: String in ["", "~", "~~"]:
		var m := mesh(kind, what, with_aps, gone, layer)
		if m == null: continue
		var i := MeshInstance3D.new(); i.mesh = m; i.material_override = material(); i.name = ["solid", "chains", "chains_far"][layer.length()]
		if layer != "": i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if layer == "~": i.visibility_range_end = CHAIN_NEAR
		if layer == "~~": i.visibility_range_begin = CHAIN_NEAR; i.visibility_range_end = CHAIN_FAR
		holder.add_child(i)
	return holder

static func material() -> StandardMaterial3D:
	if not _made.has("material"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
		m.roughness = 0.85; m.metallic = 0.15
		_made["material"] = m
	return _made["material"]

# ---------------------------------------------------------------- cages

static func _cage_east(k: Dictionary, with_aps: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = 90
	var o: Vector3 = k.turret; var y: float = k.roof_y; var x: float = k.x
	var posts := Pen.new(o); var roof := Pen.new(o)
	for p in k.posts:
		var foot := Vector3(p[0], p[1], p[2]); var head := Vector3(p[3], y, p[4])
		posts.bar(foot + Vector3(0, -0.05, 0), head, 0.065, 0.065, _worn(STEEL, rng))
		posts.bar(foot + Vector3(-0.1, 0, 0), foot + Vector3(0.1, 0, 0), 0.2, 0.04, _worn(STEEL, rng))
	# roof: a welded frame, uneven bars both ways, scrap sheet over the worst gaps
	var a := Vector3(-x, y, k.front); var b := Vector3(x, y, k.front); var c := Vector3(x, y, k.back); var d := Vector3(-x, y, k.back)
	for e in [[a, b], [b, c], [c, d], [d, a]]: roof.bar(e[0], e[1], 0.085, 0.085, _worn(STEEL, rng))
	for q in [-0.33, 0.33]: roof.bar(Vector3(x * q, y - 0.05, k.front), Vector3(x * q, y - 0.05, k.back), 0.07, 0.07, _worn(STEEL, rng), false)
	var z: float = k.front + 0.17
	while z < k.back - 0.05:
		roof.bar(Vector3(-x, y + rng.randf_range(-0.01, 0.025), z + rng.randf_range(-0.03, 0.03)), Vector3(x, y + rng.randf_range(-0.01, 0.025), z + rng.randf_range(-0.03, 0.03)), 0.035, 0.03, _worn(RUST, rng), false)
		z += 0.17
	var at := -x + 0.18
	while at < x - 0.05:
		roof.bar(Vector3(at + rng.randf_range(-0.03, 0.03), y + 0.03, k.front), Vector3(at + rng.randf_range(-0.03, 0.03), y + 0.03, k.back), 0.035, 0.03, _worn(RUST, rng), false)
		at += 0.18
	for p in k.plates:
		roof.box(Vector3((p[0] + p[1]) * 0.5, y + 0.06 + rng.randf_range(0, 0.015), (p[2] + p[3]) * 0.5), Vector3(p[1] - p[0], 0.02, p[3] - p[2]), _worn(SHEET, rng), rng.randf_range(-0.05, 0.05))
	var out := {"posts": posts, "roof": roof}
	_front_chains(out, k, x, 0.085, 0.30, 0.10, rng)
	for side: float in [-1.0, 1.0]:
		var pen := Pen.new(o); var n := "left" if side < 0 else "right"
		_slats(pen, Vector3(side * (x + 0.02), y - 0.04, k.front + 0.2), Vector3(side * (x + 0.02), y - 0.04, k.back), Vector3(side * 0.12, k.skirt - y, 0), 6, 5, 0.05, RUST, rng, 0.02, k.gap if with_aps else [])
		var brace: Array = k.get("brace", [1.0, 1.82, [-0.55, 0.9]])
		for q: float in brace[2]: pen.bar(Vector3(side * brace[0], brace[1], q), Vector3(side * (x + 0.10), k.skirt + 0.05, q), 0.05, 0.05, _worn(STEEL, rng))
		out[n] = pen
		_chains(out, n, k, Vector3(side * (x + 0.14), k.skirt, k.front + 0.2), Vector3(side * (x + 0.14), k.skirt, k.back), 0.085, 0.14, rng, k.gap if with_aps else [])
	var rear := Pen.new(o)
	_slats(rear, Vector3(-x + 0.08, y - 0.04, k.back + 0.03), Vector3(x - 0.08, y - 0.04, k.back + 0.03), Vector3(0, k.skirt_rear - y, 0.12), 6, 5, 0.05, RUST, rng, 0.02)
	var stay: Array = k.get("brace_rear", [1.90, 1.3])
	for q in [-0.45, 0.45]: rear.bar(Vector3(q, stay[0], stay[1]), Vector3(q, k.skirt_rear + 0.05, k.back + 0.12), 0.05, 0.05, _worn(STEEL, rng))
	out["rear"] = rear
	_chains(out, "rear", k, Vector3(-x + 0.08, k.skirt_rear, k.back + 0.15), Vector3(x - 0.08, k.skirt_rear, k.back + 0.15), 0.085, 0.14, rng)
	return out

static func _cage_west(k: Dictionary, with_aps: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var o: Vector3 = k.turret; var y: float = k.roof_y; var x: float = k.x; var cut := 0.45
	var paint: Color = k.get("paint", WEST_GREEN); var frame := paint.darkened(0.25)
	var posts := Pen.new(o); var roof := Pen.new(o)
	for p in k.posts:
		var foot := Vector3(p[0], p[1], p[2])
		posts.bar(foot + Vector3(0, -0.04, 0), Vector3(p[3], y, p[4]), 0.06, 0.06, frame)
		posts.box(foot + Vector3(0, 0.015, 0), Vector3(0.18, 0.03, 0.18), frame)
	# roof: a clean frame with the front corners cut, split in framed panels of even mesh
	var ring := [Vector3(-x + cut, y, k.front), Vector3(x - cut, y, k.front), Vector3(x, y, k.front + cut), Vector3(x, y, k.back), Vector3(-x, y, k.back), Vector3(-x, y, k.front + cut)]
	for i in ring.size(): roof.bar(ring[i], ring[(i + 1) % ring.size()], 0.07, 0.07, frame)
	for q in [k.front + cut, lerpf(k.front + cut, k.back, 0.36), lerpf(k.front + cut, k.back, 0.68)]: roof.bar(Vector3(-x, y, q), Vector3(x, y, q), 0.06, 0.06, frame, false)
	roof.bar(Vector3(0, y, k.front), Vector3(0, y, k.back), 0.06, 0.06, frame, false)
	var z: float = k.front + 0.12
	while z < k.back - 0.05:
		var w: float = x if z > k.front + cut else x - cut + (z - k.front)
		roof.bar(Vector3(-w, y, z), Vector3(w, y, z), 0.022, 0.022, paint, false)
		z += 0.12
	var at := -x + 0.12
	while at < x - 0.05:
		var from: float = k.front + maxf(0.0, absf(at) - (x - cut))
		roof.bar(Vector3(at, y + 0.012, from), Vector3(at, y + 0.012, k.back), 0.022, 0.022, paint, false)
		at += 0.12
	var out := {"posts": posts, "roof": roof}
	_front_chains(out, k, x - cut, 0.10, 0.24, 0.0, rng)
	for side: float in [-1.0, 1.0]:
		var pen := Pen.new(o); var n := "left" if side < 0 else "right"
		_slats(pen, Vector3(side * x, y - 0.03, k.front + cut), Vector3(side * x, y - 0.03, k.back), Vector3(side * 0.1, k.skirt - y, 0), 5, 6, 0.045, paint, rng, 0.0)
		out[n] = pen
		_chains(out, n, k, Vector3(side * (x + 0.1), k.skirt, k.front + cut), Vector3(side * (x + 0.1), k.skirt, k.back), 0.10, 0.0, rng, k.gap if with_aps else [])
	var rear := Pen.new(o)
	_slats(rear, Vector3(-x, y - 0.03, k.back), Vector3(x, y - 0.03, k.back), Vector3(0, k.skirt_rear - y, 0.1), 7, 5, 0.045, paint, rng, 0.0)
	out["rear"] = rear
	_chains(out, "rear", k, Vector3(-x, k.skirt_rear, k.back + 0.1), Vector3(x, k.skirt_rear, k.back + 0.1), 0.10, 0.0, rng)
	return out

# a slat screen: from a to b along the top, `drop` down to its lower edge. gap [from z, to z, y]: open there below y
static func _slats(pen, a: Vector3, b: Vector3, drop: Vector3, rows: int, ribs: int, size: float, colour: Color, rng, rough: float, gap := []) -> void:
	for i in rows:
		var f := float(i) / (rows - 1)
		var p := a + drop * f + Vector3(0, rng.randf_range(-rough, rough), 0); var q := b + drop * f + Vector3(0, rng.randf_range(-rough, rough), 0)
		var c: Color = _worn(colour, rng) if rough > 0.0 else colour
		if gap.size() and p.y < gap[2]:
			pen.bar(p, p.lerp(q, (gap[0] - p.z) / (q.z - p.z)), 0.018, size, c); pen.bar(p.lerp(q, (gap[1] - p.z) / (q.z - p.z)), q, 0.018, size, c)
		else: pen.bar(p, q, 0.018, size, c, false)
	var at := []
	for i in ribs: at.append(float(i) / (ribs - 1))
	if gap.size(): at = at.filter(func(f): return lerpf(a.z, b.z, f) < gap[0] or lerpf(a.z, b.z, f) > gap[1]) + [(gap[0] - a.z) / (b.z - a.z), (gap[1] - a.z) / (b.z - a.z)]
	for f in at:
		var top := a.lerp(b, f); pen.bar(top, top + drop, 0.045, 0.045, (_worn(STEEL, rng) if rough > 0.0 else colour.darkened(0.25)))

# strands with a ball at the end, along the edge a-b; messy: how uneven (m). The far copy has every third one, thicker.
static func _chains(out: Dictionary, name: String, k: Dictionary, a: Vector3, b: Vector3, step: float, messy: float, rng, gap := [], longest := 9.0) -> void:
	for n in [name + "~", name + "~~"]: if not out.has(n): out[n] = Pen.new(k.turret)
	var count := int(a.distance_to(b) / step)
	for i in count:
		var p := a.lerp(b, (i + 0.5) / count)
		if gap.size() and p.z > gap[0] - 0.05 and p.z < gap[1] + 0.05: continue
		var r := Vector2(p.x - k.turret.x, p.z - k.turret.z).length()
		var low: float = maxf((k.low if r < k.r_out or p.z < 0.0 else k.low_out), p.y - longest) + rng.randf_range(0.0, messy)
		var sway := Vector3(rng.randf_range(-messy, messy), 0, rng.randf_range(-messy, messy)) * 0.2
		var tip := Vector3(p.x, low + 0.03, p.z) + sway; var c := DARK.lightened(rng.randf_range(0.0, 0.16))
		var near = out[name + "~"]; var mid := p.lerp(tip, 0.55) - sway * 0.35
		near.tube(p, mid, 0.011, 0.011, 3, c, false); near.tube(mid, tip, 0.011, 0.011, 3, c, false); near.ball(tip, 0.031, c)
		if i % 3 == 1: out[name + "~~"].tube(p, tip, 0.028, 0.034, 3, c, false)
	if messy > 0.0 and gap.is_empty():   # slack lengths looped along the edge
		for i in 4:
			var p := a.lerp(b, i / 4.0); var q := a.lerp(b, (i + 1) / 4.0); var last := p; var sag: float = rng.randf_range(0.10, 0.2)
			for j in 6:
				var f := (j + 1) / 6.0; var now := p.lerp(q, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0)
				out[name + "~"].tube(last, now, 0.014, 0.014, 3, DARK.lightened(0.1), false); last = now

# short ones over the front edge, clear of the gun
static func _front_chains(out: Dictionary, k: Dictionary, x: float, step: float, long: float, messy: float, rng) -> void:
	for side: float in [-1.0, 1.0]: _chains(out, "roof", k, Vector3(side * 0.5, k.roof_y - 0.03, k.front - 0.03), Vector3(side * x, k.roof_y - 0.03, k.front - 0.03), step, messy, rng, [9.0, 9.0], long)

static func _worn(c: Color, rng) -> Color: return c.lightened(rng.randf_range(0.0, 0.10)) if rng.randf() > 0.5 else c.darkened(rng.randf_range(0.0, 0.22))

# ---------------------------------------------------------------- APS

# East, after Arena-M: pairs of flat radar boxes on the front cheeks, one at each rear corner, and on each side of the
# roof a cluster of six fat launch tubes
static func _aps_east(k: Dictionary) -> Dictionary:
	var o: Vector3 = k.turret; var g := EAST_GREEN; var out := {}; var radar := Pen.new(o)
	for side: float in [-1.0, 1.0]:
		for r in k.get("radars", [[0.84, 2.06, -1.32, 22.0], [1.14, 2.02, -1.02, 62.0], [1.06, 1.97, 0.56, 128.0]]):
			radar.radar(Vector3(side * r[0], r[1], r[2]), -side * deg_to_rad(r[3]), 0.2, Vector3(0.33, 0.25, 0.13), g)
			radar.bar(Vector3(side * r[0], r[1] - 0.24, r[2]), Vector3(side * r[0], r[1] - 0.1, r[2]), 0.12, 0.12, g.darkened(0.3))
		var pod: Array = k.get("pod", [1.90, 0.05]); var h: float = pod[0]; var rack := Pen.new(o); var caps := Pen.new(o); var z: float = pod[1]
		rack.box(Vector3(side * 1.08, h, z), Vector3(0.34, 0.14, 0.46), g.darkened(0.3))
		rack.bar(Vector3(side * 1.1, h + 0.08, z), Vector3(side * 1.42, h + 0.22, z), 0.3, 0.12, g.darkened(0.2))
		var way := Vector3(side, 0.36, 0).normalized(); var up := Vector3(-side * 0.36, 1, 0).normalized()
		for row in 2: for i in 3:
			var p := Vector3(side * 1.36, h + 0.15, z + (i - 1) * 0.2 + (0.05 if row else -0.05)) + up * row * 0.18
			rack.tube(p, p + way * 0.5, 0.098, 0.098, 8, g.lightened(0.04))
			rack.tube(p + way * 0.5, p + way * 0.503, 0.082, 0.082, 8, DARK)
			caps.tube(p + way * 0.49, p + way * 0.54, 0.09, 0.078, 8, RADAR)
		var n := "left" if side < 0 else "right"
		out[n] = rack; out[n + " ready"] = caps
	out["radar"] = radar
	return out

# West, after Trophy on the Leopard 2A7A1/2A8: a radar box on each side of the gun, and a big pod on each side of the
# turret with a rear radar and, on top, the launcher behind its upright shield
static func _aps_west(k: Dictionary) -> Dictionary:
	var o: Vector3 = k.turret; var g := WEST_GREEN; var out := {}; var radar := Pen.new(o)
	for side: float in [-1.0, 1.0]:
		radar.radar(Vector3(side * 1.10, 2.02, -1.93), -side * deg_to_rad(33.0), 0.16, Vector3(0.66, 0.44, 0.34), g)
		var pen := Pen.new(o); var caps := Pen.new(o); var w := side; var b := Vector3(side * 1.12, 0, 0)
		pen.prism([Vector2(0, 0.76), Vector2(0.44 * w, 0.76), Vector2(0.72 * w, 1.0), Vector2(0.72 * w, 1.74), Vector2(0.46 * w, 2.02), Vector2(0, 2.02)], b, 2.02, 2.42, g)
		pen.prism([Vector2(0, 0.82), Vector2(0.40 * w, 0.82), Vector2(0.60 * w, 1.04), Vector2(0.60 * w, 1.70), Vector2(0.40 * w, 1.96), Vector2(0, 1.96)], b, 1.91, 2.02, g.darkened(0.3))
		pen.bar(b + Vector3(0.725 * w, 2.22, 1.08), b + Vector3(0.725 * w, 2.22, 1.66), 0.03, 0.28, g.darkened(0.14))   # side hatch
		pen.bar(b + Vector3(0.05 * w, 2.43, 0.86), b + Vector3(0.40 * w, 2.43, 0.86), 0.12, 0.03, g.darkened(0.14))
		pen.radar(b + Vector3(0.58 * w, 2.22, 1.88), -side * deg_to_rad(137.0), 0.08, Vector3(0.34, 0.34, 0.10), g)
		# launcher: turntable, twin barrels facing out, the tall shield leaning behind them
		var t := b + Vector3(0.56 * w, 2.42, 1.36)
		pen.tube(t, t + Vector3(0, 0.06, 0), 0.2, 0.18, 10, g.darkened(0.3))
		pen.bar(t + Vector3(-0.07 * w, 0.04, 0), t + Vector3(-0.13 * w, 0.52, 0), 0.52, 0.06, g.lightened(0.03))
		for z in [-0.12, 0.12]:
			var p := t + Vector3(-0.08 * w, 0.20, z); var way := Vector3(0.34 * w, 0.10, 0)
			pen.bar(p, p + way, 0.19, 0.2, g.darkened(0.12)); pen.bar(p + way, p + way * 1.01, 0.15, 0.15, DARK)
			caps.bar(p + way * 0.98, p + way * 1.12, 0.165, 0.17, RADAR)
		var n := "left" if side < 0 else "right"
		out[n] = pen; out[n + " ready"] = caps
	out["radar"] = radar
	return out

# After Iron Fist on the Bradley: a small flat radar at each corner of the turret, and on each side at the back a turning
# head with two fat tubes on a bracket, one charge in each
static func _aps_twin(k: Dictionary) -> Dictionary:
	var o: Vector3 = k.turret; var g: Color = k.paint; var dark := g.darkened(0.3); var out := {}; var radar := Pen.new(o)
	for r in [[-0.42, 2.93, -0.52, 24.0], [1.02, 2.90, -0.42, -40.0], [-0.62, 2.88, 1.36, 142.0], [0.72, 2.88, 1.36, -142.0]]:
		radar.radar(Vector3(r[0], r[1], r[2]), deg_to_rad(r[3]), 0.12, Vector3(0.36, 0.26, 0.10), g)
		radar.bar(Vector3(r[0], r[1] - 0.26, r[2] + (0.04 if r[2] < 0.0 else -0.04)), Vector3(r[0], r[1] - 0.1, r[2]), 0.10, 0.08, dark)
	for side: float in [-1.0, 1.0]:
		var pen := Pen.new(o); var caps := Pen.new(o); var at := Vector3(side * 1.22, 2.70, 1.54)
		pen.bar(Vector3(side * 0.62, 2.52, 1.30), at + Vector3(0, -0.06, 0), 0.16, 0.10, dark)
		pen.bar(Vector3(side * 0.62, 2.36, 1.24), at + Vector3(-side * 0.1, -0.10, 0), 0.07, 0.07, dark)
		pen.tube(at + Vector3(0, -0.08, 0), at + Vector3(0, 0.04, 0), 0.21, 0.19, 12, dark)
		pen.box(at + Vector3(-side * 0.06, 0.17, 0), Vector3(0.26, 0.26, 0.20), g)
		pen.box(at + Vector3(-side * 0.21, 0.20, 0), Vector3(0.05, 0.36, 0.56), g.lightened(0.04))
		var way := Vector3(side, 0.30, 0).normalized()
		for z in [-0.18, 0.18]:
			var p := at + Vector3(-side * 0.16, 0.16, z)
			pen.tube(p, p + way * 0.52, 0.125, 0.125, 10, g.darkened(0.08)); pen.tube(p + way * 0.10, p + way * 0.16, 0.14, 0.14, 10, dark)
			pen.tube(p + way * 0.52, p + way * 0.524, 0.105, 0.105, 10, DARK)
			caps.tube(p + way * 0.51, p + way * 0.57, 0.12, 0.10, 10, RADAR)
		var n := "left" if side < 0 else "right"
		out[n] = pen; out[n + " ready"] = caps
	out["radar"] = radar
	return out

# ---------------------------------------------------------------- drawing

class Pen:
	var o: Vector3
	var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray()
	func _init(origin: Vector3) -> void: o = origin
	func tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3, col: Color) -> void:
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-14: return
		n = n.normalized()
		if n.dot(out) < 0.0: n = -n
		else: var t := b; b = c; c = t   # the engine wants clockwise fronts
		for q in [a, b, c]: P.append(q - o); N.append(n); C.append(col)
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, col: Color) -> void: tri(a, b, c, out, col); tri(a, c, d, out, col)
	# a square bar from a to b, w across and h up
	func bar(a: Vector3, b: Vector3, w: float, h: float, col: Color, ends := true) -> void:
		var f := (b - a).normalized(); var up := Vector3.UP if absf(f.y) < 0.9 else Vector3.BACK
		var r := f.cross(up).normalized() * w * 0.5; var u := r.cross(f).normalized() * h * 0.5
		var s := [-r - u, r - u, r + u, -r + u]
		for i in 4: var j := (i + 1) % 4; quad(a + s[i], a + s[j], b + s[j], b + s[i], s[i] + s[j], col)
		if ends: quad(a + s[0], a + s[1], a + s[2], a + s[3], -f, col); quad(b + s[0], b + s[1], b + s[2], b + s[3], f, col)
	func box(at: Vector3, size: Vector3, col: Color, yaw := 0.0) -> void:
		var d := Vector3(0, 0, size.z * 0.5).rotated(Vector3.UP, yaw); bar(at - d, at + d, size.x, size.y, col)
	func tube(a: Vector3, b: Vector3, ra: float, rb: float, n: int, col: Color, ends := true) -> void:
		var f := (b - a).normalized(); var r := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.BACK).normalized(); var u := r.cross(f)
		for i in n:
			var p := r * cos(TAU * i / n) + u * sin(TAU * i / n); var q := r * cos(TAU * (i + 1) / n) + u * sin(TAU * (i + 1) / n)
			quad(a + p * ra, a + q * ra, b + q * rb, b + p * rb, p + q, col)
			if ends: tri(a, a + p * ra, a + q * ra, -f, col); tri(b, b + p * rb, b + q * rb, f, col)
	func ball(at: Vector3, r: float, col: Color) -> void:
		for y in [-r, r]: for i in 4:
			var p := Vector3(cos(TAU * i / 4), 0, sin(TAU * i / 4)) * r; var q := Vector3(cos(TAU * (i + 1) / 4), 0, sin(TAU * (i + 1) / 4)) * r
			tri(at + p, at + q, at + Vector3(0, y, 0), p + q + Vector3(0, y, 0), col)
	# a flat radar: a box with a pale eight-sided face, looking along -z turned by yaw and leaning back by tilt
	func radar(at: Vector3, yaw: float, tilt: float, size: Vector3, col: Color) -> void:
		var B := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt); var h := size * 0.5
		var c := []
		for z in [-h.z, h.z]: for p in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: c.append(at + B * Vector3(p[0] * h.x, p[1] * h.y, z))
		quad(c[0], c[1], c[2], c[3], -B.z, col); quad(c[4], c[5], c[6], c[7], B.z, col)
		for i in 4: var j := (i + 1) % 4; quad(c[i], c[j], c[j + 4], c[i + 4], (c[i] + c[j]) * 0.5 - at - B.z * (B.z.dot((c[i] + c[j]) * 0.5 - at)), col)
		for s in [[0.90, 0.008, col.darkened(0.45)], [0.80, 0.018, RADAR]]:
			var w: float = h.x * s[0]; var t: float = h.y * s[0]; var k := minf(w, t) * 0.55; var z: float = -h.z - s[1]
			var ring := [Vector3(-w + k, -t, z), Vector3(w - k, -t, z), Vector3(w, -t + k, z), Vector3(w, t - k, z), Vector3(w - k, t, z), Vector3(-w + k, t, z), Vector3(-w, t - k, z), Vector3(-w, -t + k, z)]
			for i in 8: tri(at + B * Vector3(0, 0, z), at + B * ring[i], at + B * ring[(i + 1) % 8], -B.z, s[2])
	func prism(shape: Array, at: Vector3, low: float, high: float, col: Color) -> void:
		var mid := Vector2.ZERO
		for p in shape: mid += p / shape.size()
		for i in shape.size():
			var p: Vector2 = shape[i]; var q: Vector2 = shape[(i + 1) % shape.size()]; var m: Vector2 = (p + q) * 0.5 - mid
			quad(at + Vector3(p.x, low, p.y), at + Vector3(q.x, low, q.y), at + Vector3(q.x, high, q.y), at + Vector3(p.x, high, p.y), Vector3(m.x, 0, m.y), col)
			for e in [[low, Vector3.DOWN], [high, Vector3.UP]]: tri(at + Vector3(mid.x, e[0], mid.y), at + Vector3(p.x, e[0], p.y), at + Vector3(q.x, e[0], q.y), e[1], col)
	func done() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

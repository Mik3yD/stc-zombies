extends SceneTree
## The raised landings' outlines (cineplex_walkway.gd's landing_polygon): each is a simple polygon
## (no edge crosses another), every point just behind its front (on the landing) is inside it and
## every point just in front (the lobby) is outside, so its floor ends exactly at its front edge.
## Run: godot --headless --path . -s res://tests/landing_outline_test.gd
var fails := 0
var W  ## cineplex_walkway.gd, loaded once the autoloads are up


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _process(_delta: float) -> bool:
	W = load("res://scripts/cineplex_walkway.gd")
	for spec: Array in [["A", W.LANDING_A, W.LANDING_A_FRONT], ["B", W.LANDING_B, W.LANDING_B_FRONT]]:
		var poly: PackedVector2Array = W.landing_polygon(spec[1], spec[2])
		var n := poly.size()
		var crossings := 0
		for i in n:
			for j in range(i + 2, n):
				if i == 0 and j == n - 1:
					continue  # neighbours round the wrap
				if Geometry2D.segment_intersects_segment(poly[i], poly[(i + 1) % n], poly[j], poly[(j + 1) % n]) != null:
					crossings += 1
		_check(crossings == 0, "landing %s: its outline crosses itself %d times" % [spec[0], crossings])
		# Points just behind each piece of the front (towards the far wall) are on the landing.
		var front: Array = spec[2]
		var ends: Array = [W.NORTH[spec[1][1]]] + front + [W.NORTH[spec[1][0]]]  # the front is listed from the last end
		var outside := 0
		var spill := 0
		var probes := 0
		var lobby: PackedVector2Array = W.ground_polygon()
		for k in ends.size() - 1:
			var a: Vector2 = ends[k]
			var b: Vector2 = ends[k + 1]
			var off := (b - a).normalized().orthogonal() * 0.3
			var lobby_here := Geometry2D.is_point_in_polygon((a + b) * 0.5 + off, lobby)
			var lobby_there := Geometry2D.is_point_in_polygon((a + b) * 0.5 - off, lobby)
			if not lobby_here and not lobby_there:
				continue  # not a front facing the lobby (beside the back rooms)
			if lobby_here:
				off = -off  # towards the landing, away from the lobby
			for f: float in [0.25, 0.5, 0.75]:
				probes += 1
				if not Geometry2D.is_point_in_polygon(a.lerp(b, f) + off, poly):
					outside += 1
				if Geometry2D.is_point_in_polygon(a.lerp(b, f) - off, poly):
					spill += 1
		_check(outside == 0, "landing %s: %d of %d points just behind its front are off its floor" % [spec[0], outside, probes])
		_check(spill == 0, "landing %s: %d of %d points just in front of it (the lobby) are on its floor" % [spec[0], spill, probes])
	print("DONE fails=%d" % fails)
	return true

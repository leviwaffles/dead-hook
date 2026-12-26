class_name Wayfinder extends RefCounted
## The way on foot round fences, walls and parked cars. Looks straight ahead first; only when something is in between does it search a grid,
## a little of it each frame. Where there is no way round, the fence is climbed.
const CELL := 0.45
const MOST := 3200                        # cells looked at before giving up
const STEP := 110                         # of them in one frame
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
var state := ""                           # "", search, path, none
var goal := Vector3.INF
var path: Array[Vector3] = []
var wait := 0.0
var base := Vector3.ZERO
var free := {}
var cost := {}
var back := {}
var closed := {}
var heap: Array = []                      # [guess, cell], the smallest first
var target := Vector2i.ZERO
var shape := CapsuleShape3D.new()
var over := 0.0                           # on his way over a fence: seconds left, how long in all, how high
var long := 0.0
var high := 0.0


func _init() -> void:
	shape.radius = 0.29
	shape.height = 1.15


func reset() -> void:
	state = ""
	path.clear()
	goal = Vector3.INF
	wait = 0.0


func _space(n: CollisionObject3D) -> PhysicsDirectSpaceState3D:
	return n.get_world_3d().direct_space_state


## Nothing in between that a man has to walk round. What stands right at the end doesn't count, unless it is a wall or a fence.
func clear(n: CollisionObject3D, a: Vector3, b: Vector3) -> bool:
	var to := (b - a) * Vector3(1, 0, 1)
	var far := to.length()
	if far < 0.05:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 2
	q.exclude = [n.get_rid()]
	q.transform.origin = Vector3(a.x, a.y + 0.98, a.z)
	q.motion = to
	var safe: float = _space(n).cast_motion(q)[0]
	if safe >= 0.999:
		return true
	return far * (1.0 - safe) < 0.75 and reach(n, a + to * safe, b)


## No wall and no fence between a hand and what it reaches for.
func reach(n: CollisionObject3D, a: Vector3, b: Vector3) -> bool:
	var h := n.global_position.y + 0.65
	return _space(n).intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x, h, a.z), Vector3(b.x, h, b.z), 1, [n.get_rid()])).is_empty()


## The next place to walk to on the way there.
func next(n: CollisionObject3D, to: Vector3, dt: float) -> Vector3:
	wait -= dt
	var at := n.global_position
	if absf(to.y - at.y) > 1.2:
		return to
	if goal != Vector3.INF and goal.distance_to(to) > 1.3 and state != "":
		reset()
	match state:
		"":
			if wait <= 0.0:
				wait = 0.2
				if not clear(n, at, to):
					_begin(n, to)
		"search":
			_search(n)
		"path":
			while not path.is_empty() and Vector2(path[0].x - at.x, path[0].z - at.z).length() < 0.32:
				path.pop_front()
			if wait <= 0.0:
				wait = 0.25
				if path.size() > 1 and clear(n, at, path[1]):
					path.pop_front()
			if path.is_empty():
				state = ""
				return to
			return path[0]
		"none":
			if wait <= 0.0:
				state = ""
	return to


func _begin(n: CollisionObject3D, to: Vector3) -> void:
	goal = to
	state = "search"
	path.clear()
	free.clear()
	cost.clear()
	back.clear()
	closed.clear()
	heap.clear()
	base = n.global_position
	target = Vector2i(roundi((to.x - base.x) / CELL), roundi((to.z - base.z) / CELL))
	cost[Vector2i.ZERO] = 0.0
	free[Vector2i.ZERO] = true
	_push(_guess(Vector2i.ZERO), Vector2i.ZERO)


func _guess(c: Vector2i) -> float:
	var d := (target - c).abs()
	return maxi(d.x, d.y) + 0.414 * mini(d.x, d.y)


func _spot(c: Vector2i) -> Vector3:
	return base + Vector3(c.x * CELL, 0, c.y * CELL)


func _is_free(n: CollisionObject3D, c: Vector2i) -> bool:
	if not free.has(c):
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = 1 | 2
		q.exclude = [n.get_rid()]
		q.transform.origin = _spot(c) + Vector3.UP * 0.98
		free[c] = _space(n).intersect_shape(q, 1).is_empty()
	return free[c]


## Room for him to stand here, on the ground he is on, with nothing between him and where he was but what he is caught in.
func fits(n: Npc, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 2
	q.exclude = [n.get_rid()]
	q.transform.origin = at + Vector3.UP * 0.98
	if not _space(n).intersect_shape(q, 1).is_empty():
		return false
	var hit := _space(n).intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.6, 1, [n.get_rid()]))
	return not hit.is_empty()


## The nearest place round here where he can stand, or INF.
func room_near(n: Npc, at: Vector3, most := 3.6, towards := Vector3.INF) -> Vector3:
	var r := 0.3
	while r <= most:
		var best := Vector3.INF
		for i in 12:
			var o := at + Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) * r
			if fits(n, o) and (best == Vector3.INF or towards != Vector3.INF and o.distance_to(towards) < best.distance_to(towards)):
				best = o
		if best != Vector3.INF:
			return best
		r += 0.35
	return Vector3.INF


func _search(n: CollisionObject3D) -> void:
	for i in STEP:
		if heap.is_empty() or closed.size() > MOST:
			state = "none"
			wait = 2.5
			return
		var c: Vector2i = _pop()
		if closed.has(c):
			continue
		closed[c] = true
		if _guess(c) < 2.3 and (_guess(c) < 0.5 or reach(n, _spot(c), goal)):
			_found(n, c)
			return
		for s in AROUND:
			var o := c + s
			if closed.has(o) or absi(o.x) > 90 or absi(o.y) > 90 or not _is_free(n, o):
				continue
			if s.x != 0 and s.y != 0 and not (_is_free(n, c + Vector2i(s.x, 0)) and _is_free(n, c + Vector2i(0, s.y))):
				continue
			var far: float = cost[c] + (1.414 if s.x != 0 and s.y != 0 else 1.0)
			if far < float(cost.get(o, 1e9)):
				cost[o] = far
				back[o] = c
				_push(far + _guess(o) * 1.05, o)


func _found(n: CollisionObject3D, c: Vector2i) -> void:
	var all: Array[Vector3] = []
	while c != Vector2i.ZERO:
		all.push_front(_spot(c))
		c = back[c]
	path.clear()
	var from := base
	var i := 0
	while i < all.size(): # only the corners
		var k := i
		while k + 1 < all.size() and k - i < 40 and clear(n, from, all[k + 1]):
			k += 1
		path.append(all[k])
		from = all[k]
		i = k + 1
	state = "path"
	wait = 0.25


func _push(k: float, c: Vector2i) -> void:
	heap.append([k, c])
	var i := heap.size() - 1
	while i > 0:
		var up := (i - 1) >> 1
		if heap[up][0] <= heap[i][0]:
			break
		var q: Array = heap[up]
		heap[up] = heap[i]
		heap[i] = q
		i = up


func _pop() -> Vector2i:
	var top: Vector2i = heap[0][1]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i := 0
		while true:
			var l := i * 2 + 1
			if l >= heap.size():
				break
			if l + 1 < heap.size() and heap[l + 1][0] < heap[l][0]:
				l += 1
			if heap[i][0] <= heap[l][0]:
				break
			var q: Array = heap[i]
			heap[i] = heap[l]
			heap[l] = q
			i = l
	return top


## Up one side and down the other. Called when he is stuck and there is no way round. False when it is a wall.
func climb(n: Npc, to: Vector3) -> bool:
	var way := ((to - n.global_position) * Vector3(1, 0, 1)).normalized()
	var top := 0.0
	for i in range(2, 15):
		var at := n.global_position + way * i * 0.09
		var hit := _space(n).intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.5, at + Vector3.UP * 0.4, 1 | 2, [n.get_rid()]))
		if hit:
			top = maxf(top, hit.position.y - n.global_position.y)
	if top <= 0.0 or top > 3.0:
		return false
	high = top
	long = 0.9 + top * 0.5
	over = long
	return true


## How high he is on it now, while it lasts.
func lift(dt: float) -> float:
	over = maxf(0.0, over - dt)
	return high * smoothstep(0.0, 0.35, 1.0 - over / long) * smoothstep(0.0, 0.30, over / long)

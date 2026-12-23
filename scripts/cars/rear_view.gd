class_name RearView extends Node
## Working mirrors for the driver's seat. One small camera looks back from the driver's place, past the car itself, and
## the mirror shader shows each mirror its own part of that picture. Costs nothing in the other views.
const OWN := 1 << 11                      # what only the driver's eye sees: the car they sit in, and themself
const SIZE := [Vector2i(384, 176), Vector2i(640, 292), Vector2i(896, 408)]
const HALF := 0.30                        # tangent of half the picture's height

var vp: SubViewport
var cam: Camera3D
var env: Environment
var mat: ShaderMaterial
var car: Vehicle
var body: MeshInstance3D
var surface := -1
var plain: Material
var was: Dictionary = {}                  # GeometryInstance3D -> layers it had
var tick := 0


func _ready() -> void:
	vp = SubViewport.new()
	vp.own_world_3d = false
	vp.use_hdr_2d = true # stays linear: the main picture does the tone mapping
	vp.positional_shadow_atlas_size = 0
	vp.mesh_lod_threshold = 6.0
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = rad_to_deg(atan(HALF)) * 2.0
	cam.near = 0.3
	cam.far = 140.0
	cam.cull_mask = 0xFFFFF & ~OWN
	vp.add_child(cam)
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/mirror.gdshader")


## Call every frame with the car whose driver's seat the camera is in, or null.
func run(v: Vehicle, eye: Vector3) -> void:
	if v != car or (car and not is_instance_valid(body)):
		_leave()
		if v:
			_enter(v)
	if car == null:
		return
	mat.set_shader_parameter("eye", eye)
	tick += 1
	if tick % 2 == 0:
		return
	if tick % 60 == 1: # a load, a passenger or a wiper may have been added since
		_hide_own()
	_match_sky()
	var size: Vector2i = SIZE[Settings.quality]
	if vp.size != size:
		vp.size = size
	cam.global_transform = car.get_global_transform_interpolated() * Transform3D(Basis(Vector3.UP, PI), Vector3(0, eye.y + 0.05, eye.z))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _enter(v: Vehicle) -> void:
	car = v
	body = v.visual.body
	body.set_instance_shader_parameter("inside", 1.0)
	surface = -1
	for i in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(i).resource_name == "mirror":
			surface = i
	if surface < 0:
		return
	plain = body.get_surface_override_material(surface)
	body.set_surface_override_material(surface, mat)
	var at := PackedVector3Array()
	for m: Array in v.d.mirrors:
		at.append(Vector3(m[0], m[1], m[2]))
	mat.set_shader_parameter("at", at)
	mat.set_shader_parameter("view", vp.get_texture())
	mat.set_shader_parameter("span", Vector2(HALF * SIZE[1].x / SIZE[1].y, HALF))
	tick = 0
	_hide_own()


func _leave() -> void:
	for g: Variant in was:
		if is_instance_valid(g):
			g.layers = was[g]
	was.clear()
	if is_instance_valid(body):
		body.set_instance_shader_parameter("inside", 0.0)
		if surface >= 0:
			body.set_surface_override_material(surface, plain)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	car = null
	body = null


func _hide_own() -> void:
	for root: Node in [car, Game.world.player]:
		for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
			if not was.has(g):
				was[g] = g.layers
				g.layers = OWN


## The same air and light as outside, without the costly screen effects.
func _match_sky() -> void:
	var from: Environment = Settings.env
	if from == null:
		return
	if env == null:
		env = from.duplicate()
		env.ssr_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.glow_enabled = false
		env.volumetric_fog_enabled = false
		env.adjustment_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0
		cam.environment = env
	env.ambient_light_energy = from.ambient_light_energy
	env.fog_light_color = from.fog_light_color
	env.fog_light_energy = from.fog_light_energy
	env.fog_density = from.fog_density * 1.25
	env.background_energy_multiplier = from.background_energy_multiplier

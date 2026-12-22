class_name Session extends Node3D
## One playthrough: everything that is thrown away and rebuilt on restart. The city and weather outlive it.
var city: City
var weather: Weather
var lens: ShaderMaterial
var traffic: Traffic
var crowd: Crowd
var police: Police
var player: Player
var mission: Mission


func begin(c: City, w: Weather, lens_mat: ShaderMaterial, checkpoint: int) -> void:
	city = c
	weather = w
	lens = lens_mat
	Game.world = self
	Game.reset()
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(c)
	crowd = Crowd.new()
	add_child(crowd)
	police = Police.new()
	add_child(police)
	player = Player.new()
	add_child(player)
	player.setup()
	mission = Mission.new()
	add_child(mission)
	mission.begin(checkpoint)
	crowd.populate()

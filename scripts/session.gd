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
var sleepers: Sleepers


func begin(c: City, w: Weather, lens_mat: ShaderMaterial, checkpoint: int) -> void:
	city = c
	weather = w
	lens = lens_mat
	Game.world = self
	Game.reset()
	Junk.reset()
	var free := Game.night == 0
	w.roam = free
	c.set_power(true)
	w.change = 150.0
	w.set_kind("rain" if Game.mode == Game.Mode.TITLE else (["rain", "drizzle", "after", "fog", "overcast"].pick_random() if free else Nights.LIST[Game.night - 1].weather), true)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(c, Game.night)
	crowd = Crowd.new()
	add_child(crowd)
	police = Police.new()
	add_child(police)
	player = Player.new()
	add_child(player)
	player.setup()
	sleepers = Sleepers.new()
	add_child(sleepers)
	add_child(Rooftops.new())
	if free:
		add_child(BikeSpots.new(traffic))
		add_child(Under.new())
		add_child(Derby.new())
		add_child(Cup.new())
	add_child(Bank.new())
	mission = Mission.new()
	add_child(mission)
	mission.begin(checkpoint)
	add_child(Chatter.new())
	crowd.populate()

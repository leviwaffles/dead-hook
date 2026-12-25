class_name CarSpecs
## Every vehicle in the city: what it's called, how it drives, how it takes a hit, what it's worth and how often it turns up.
## kg: weight. push: engine force in newtons. top: m/s before air drag. grip: 1 is an ordinary car.
## hurt: share of crash damage it takes (lower is tougher). ram: how hard it throws other cars aside.
## pay: what the garage gives for a clean one. parked / driven: how common it is at the kerb and in traffic. All makes are invented.
const ALL := {
	# family and full-size cars
	"sedan": {"name": "Halloran Marshal", "type": "Full-size sedan", "kg": 1680.0, "push": 11200.0, "top": 60.0, "grip": 1.0, "hurt": 1.0, "ram": 1.05, "pay": 550, "parked": 14, "driven": 15},
	"yacht": {"name": "Halloran Regent", "type": "Land yacht", "kg": 2150.0, "push": 12800.0, "top": 57.0, "grip": 0.88, "hurt": 0.75, "ram": 1.3, "pay": 700, "parked": 8, "driven": 8},
	"luxury": {"name": "Belgrave Mayfair", "type": "Luxury sedan", "kg": 1960.0, "push": 12600.0, "top": 62.0, "grip": 0.96, "hurt": 0.9, "ram": 1.15, "pay": 1900, "parked": 6, "driven": 7},
	"limo": {"name": "Belgrave Mayfair Long", "type": "Limousine", "kg": 2700.0, "push": 14800.0, "top": 54.0, "grip": 0.88, "hurt": 0.8, "ram": 1.35, "pay": 2600, "parked": 0, "driven": 2},
	"hearse": {"name": "Belgrave Evenfall", "type": "Hearse", "kg": 2300.0, "push": 12400.0, "top": 52.0, "grip": 0.9, "hurt": 0.85, "ram": 1.25, "pay": 1100, "parked": 1, "driven": 1},
	"interceptor": {"name": "Halloran Marshal P9", "type": "Pursuit sedan", "kg": 1790.0, "push": 15600.0, "top": 74.0, "grip": 1.12, "hurt": 0.6, "ram": 1.6, "pay": 1600, "parked": 2, "driven": 2},
	"midsize": {"name": "Halloran Meridian", "type": "Mid-size sedan", "kg": 1430.0, "push": 9400.0, "top": 58.0, "grip": 1.06, "hurt": 1.05, "ram": 1.0, "pay": 800, "parked": 11, "driven": 13},
	"compact": {"name": "Tamura Sora", "type": "Compact", "kg": 1050.0, "push": 6600.0, "top": 54.0, "grip": 1.04, "hurt": 1.2, "ram": 0.8, "pay": 350, "parked": 11, "driven": 11},
	"econo": {"name": "Moreau Pica", "type": "Economy car", "kg": 930.0, "push": 5400.0, "top": 49.0, "grip": 1.0, "hurt": 1.35, "ram": 0.7, "pay": 220, "parked": 11, "driven": 10},
	# small cars
	"mini": {"name": "Tamura Mochi", "type": "City car", "kg": 740.0, "push": 4600.0, "top": 45.0, "grip": 1.12, "hurt": 1.5, "ram": 0.55, "pay": 260, "parked": 7, "driven": 6},
	"hatch": {"name": "Brennick Pip", "type": "Hatchback", "kg": 980.0, "push": 6400.0, "top": 56.0, "grip": 1.04, "hurt": 1.2, "ram": 0.8, "pay": 300, "parked": 9, "driven": 8},
	"hothatch": {"name": "Reinholt Kobold", "type": "Hot hatch", "kg": 1060.0, "push": 10200.0, "top": 68.0, "grip": 1.24, "hurt": 1.1, "ram": 0.85, "pay": 1400, "parked": 3, "driven": 3},
	"euro": {"name": "Reinholt R26", "type": "Sport sedan", "kg": 1290.0, "push": 10200.0, "top": 69.0, "grip": 1.14, "hurt": 1.0, "ram": 0.95, "pay": 1700, "parked": 6, "driven": 7},
	"exec": {"name": "Reinholt Kanzler", "type": "Executive sedan", "kg": 1760.0, "push": 13600.0, "top": 72.0, "grip": 1.08, "hurt": 0.8, "ram": 1.15, "pay": 2300, "parked": 4, "driven": 5},
	"sportsedan": {"name": "Reinholt R26 Rennwerk", "type": "Touring car", "kg": 1310.0, "push": 14600.0, "top": 80.0, "grip": 1.32, "hurt": 1.0, "ram": 0.95, "pay": 3200, "parked": 1, "driven": 2},
	# coupes and fast cars
	"coupe": {"name": "Halloran Nightjar SS", "type": "Coupe", "kg": 1480.0, "push": 12400.0, "top": 74.0, "grip": 1.05, "hurt": 1.0, "ram": 1.0, "pay": 1000, "parked": 8, "driven": 7},
	"personal": {"name": "Belgrave Soiree", "type": "Personal luxury", "kg": 1980.0, "push": 13800.0, "top": 63.0, "grip": 0.92, "hurt": 0.8, "ram": 1.2, "pay": 1200, "parked": 5, "driven": 5},
	"pony": {"name": "Brennick Mesquite 5.0", "type": "Pony car", "kg": 1400.0, "push": 13400.0, "top": 77.0, "grip": 1.08, "hurt": 1.0, "ram": 1.0, "pay": 1300, "parked": 5, "driven": 5},
	"muscle": {"name": "Brennick Hellion", "type": "Muscle car", "kg": 1610.0, "push": 16400.0, "top": 80.0, "grip": 0.97, "hurt": 0.8, "ram": 1.3, "pay": 1500, "parked": 4, "driven": 3},
	"fastback": {"name": "Halloran Vandal", "type": "Muscle fastback", "kg": 1520.0, "push": 15600.0, "top": 82.0, "grip": 1.0, "hurt": 0.85, "ram": 1.2, "pay": 2100, "parked": 2, "driven": 2},
	"turbo": {"name": "Tamura Kaze Turbo", "type": "Turbo coupe", "kg": 1230.0, "push": 13400.0, "top": 82.0, "grip": 1.26, "hurt": 1.1, "ram": 0.85, "pay": 2200, "parked": 3, "driven": 3},
	"sports": {"name": "Halloran Stiletto", "type": "Sports car", "kg": 1240.0, "push": 14200.0, "top": 86.0, "grip": 1.24, "hurt": 1.15, "ram": 0.85, "pay": 2400, "parked": 2, "driven": 3},
	"gt": {"name": "Vasari Notturno", "type": "Grand tourer", "kg": 1580.0, "push": 17800.0, "top": 90.0, "grip": 1.24, "hurt": 1.0, "ram": 1.0, "pay": 4200, "parked": 1, "driven": 2},
	"wedge": {"name": "Vasari Falce", "type": "Supercar", "kg": 1340.0, "push": 18800.0, "top": 100.0, "grip": 1.42, "hurt": 1.35, "ram": 0.75, "pay": 6500, "parked": 1, "driven": 1},
	"roadster": {"name": "Wexcombe Lark", "type": "Roadster", "kg": 890.0, "push": 8000.0, "top": 63.0, "grip": 1.26, "hurt": 1.45, "ram": 0.6, "pay": 950, "parked": 3, "driven": 2},
	# wagons, vans and 4x4s
	"wagon": {"name": "Halloran Homestead", "type": "Family wagon", "kg": 1820.0, "push": 10800.0, "top": 56.0, "grip": 0.96, "hurt": 0.95, "ram": 1.1, "pay": 600, "parked": 7, "driven": 7},
	"eurowagon": {"name": "Lindqvist Vasa Estate", "type": "Safe wagon", "kg": 1480.0, "push": 8800.0, "top": 53.0, "grip": 1.02, "hurt": 0.55, "ram": 1.2, "pay": 650, "parked": 6, "driven": 6},
	"minivan": {"name": "Halloran Wayfarer", "type": "Minivan", "kg": 1580.0, "push": 8800.0, "top": 51.0, "grip": 0.96, "hurt": 1.05, "ram": 1.0, "pay": 700, "parked": 6, "driven": 7},
	"van": {"name": "Ironside Porter", "type": "Panel van", "kg": 2150.0, "push": 11000.0, "top": 47.0, "grip": 0.92, "hurt": 0.8, "ram": 1.3, "pay": 650, "parked": 5, "driven": 6},
	"conversion": {"name": "Ironside Vagabond", "type": "Custom van", "kg": 2280.0, "push": 12200.0, "top": 50.0, "grip": 0.94, "hurt": 0.8, "ram": 1.3, "pay": 900, "parked": 3, "driven": 3},
	"suv": {"name": "Halloran Timberline", "type": "4x4 wagon", "kg": 1950.0, "push": 12200.0, "top": 55.0, "grip": 1.02, "hurt": 0.75, "ram": 1.35, "pay": 900, "parked": 6, "driven": 6},
	"bigsuv": {"name": "Ironside Great Divide", "type": "Heavy 4x4", "kg": 2650.0, "push": 15600.0, "top": 54.0, "grip": 0.96, "hurt": 0.6, "ram": 1.6, "pay": 1300, "parked": 4, "driven": 4},
	"boxer": {"name": "Reinholt Feldwagen", "type": "Expedition 4x4", "kg": 2350.0, "push": 13400.0, "top": 47.0, "grip": 1.02, "hurt": 0.45, "ram": 1.75, "pay": 1900, "parked": 2, "driven": 2},
	# pickups
	"minitruck": {"name": "Tamura Hauler", "type": "Small pickup", "kg": 1200.0, "push": 7400.0, "top": 50.0, "grip": 0.98, "hurt": 1.0, "ram": 0.95, "pay": 450, "parked": 6, "driven": 5},
	"pickup": {"name": "Ironside Drover", "type": "Pickup", "kg": 1880.0, "push": 11800.0, "top": 54.0, "grip": 0.95, "hurt": 0.75, "ram": 1.3, "pay": 750, "parked": 6, "driven": 6},
	"offroad": {"name": "Ironside Drover High Country", "type": "Lifted pickup", "kg": 2450.0, "push": 16800.0, "top": 52.0, "grip": 1.0, "hurt": 0.5, "ram": 1.8, "pay": 1500, "parked": 2, "driven": 2},
	"dually": {"name": "Ironside Drover Twin", "type": "Dual-wheel pickup", "kg": 3300.0, "push": 20500.0, "top": 50.0, "grip": 1.0, "hurt": 0.45, "ram": 1.9, "pay": 1600, "parked": 0, "driven": 3},
	# working trucks
	"crewcab": {"name": "Ironside Drover Crew 8", "type": "Crew cab dually, 8-foot bed", "kg": 3150.0, "push": 21500.0, "top": 52.0, "grip": 1.02, "hurt": 0.45, "ram": 1.9, "pay": 1700, "parked": 3, "driven": 4},
	"tow": {"name": "Ironside Wrecker", "type": "Tow truck", "kg": 4600.0, "push": 28500.0, "top": 50.0, "grip": 1.0, "hurt": 0.35, "ram": 2.1, "pay": 0, "parked": 0, "driven": 0},
	"boxtruck": {"name": "Ironside Mover 20", "type": "Box truck", "kg": 4800.0, "push": 24500.0, "top": 41.0, "grip": 0.92, "hurt": 0.45, "ram": 2.0, "pay": 1100, "parked": 0, "driven": 4},
	"freight": {"name": "Ironside Longhaul", "type": "Cargo truck", "kg": 8200.0, "push": 38500.0, "top": 38.0, "grip": 0.93, "hurt": 0.25, "ram": 2.7, "pay": 1900, "parked": 0, "driven": 5},
	"flatbed": {"name": "Ironside Stakebed", "type": "Flatbed truck", "kg": 4700.0, "push": 25500.0, "top": 43.0, "grip": 0.94, "hurt": 0.4, "ram": 2.1, "pay": 1000, "parked": 0, "driven": 3},
	"ambulance": {"name": "Ironside Mercy", "type": "Ambulance", "kg": 4100.0, "push": 25500.0, "top": 52.0, "grip": 1.0, "hurt": 0.5, "ram": 1.8, "pay": 1700, "parked": 0, "driven": 2},
	"garbage": {"name": "Ironside Collector", "type": "Garbage truck", "kg": 9500.0, "push": 45000.0, "top": 33.0, "grip": 0.95, "hurt": 0.12, "ram": 3.0, "pay": 1400, "parked": 0, "driven": 2},
	"step": {"name": "Ironside Parcel", "type": "Delivery truck", "kg": 3100.0, "push": 15600.0, "top": 38.0, "grip": 0.9, "hurt": 0.6, "ram": 1.6, "pay": 800, "parked": 1, "driven": 3},
	"armored": {"name": "Ironside Vault", "type": "Armored truck", "kg": 7200.0, "push": 38500.0, "top": 40.0, "grip": 0.98, "hurt": 0.08, "ram": 2.8, "pay": 3500, "parked": 0, "driven": 1},
	"citybus": {"name": "Ironside Metro", "type": "City bus", "kg": 11500.0, "push": 52000.0, "top": 30.0, "grip": 0.95, "hurt": 0.12, "ram": 3.2, "pay": 1600, "parked": 0, "driven": 0},
	"bus": {"name": "Ironside Scholar", "type": "School bus", "kg": 7800.0, "push": 36000.0, "top": 36.0, "grip": 0.92, "hurt": 0.25, "ram": 2.6, "pay": 1200, "parked": 0, "driven": 2},
}

## Motorcycles have a list of their own, so that no street, order or ship that draws from the cars changes.
## turn: how quickly it drops into a corner. stoop: how far the rider leans forward. extra: what is strapped to the back.
const BIKES := {
	"scooter": {"name": "Moreau Cigale", "type": "Scooter", "kg": 105.0, "push": 330.0, "top": 24.0, "grip": 0.98, "hurt": 1.5, "ram": 0.15, "pay": 180, "parked": 0, "driven": 0, "turn": 6.5, "stoop": 0.04, "engine": "moped", "lot": 10},
	"courier": {"name": "Tamura Dart 200", "type": "Courier bike", "kg": 128.0, "push": 720.0, "top": 37.0, "grip": 1.08, "hurt": 1.4, "ram": 0.18, "pay": 320, "parked": 0, "driven": 0, "turn": 7.5, "stoop": 0.12, "engine": "single", "extra": "courier box", "lot": 7},
	"cruiser": {"name": "Ironside Sovereign", "type": "Cruiser", "kg": 295.0, "push": 2050.0, "top": 47.0, "grip": 0.98, "hurt": 0.9, "ram": 0.32, "pay": 1150, "parked": 0, "driven": 0, "turn": 3.9, "stoop": -0.08, "engine": "twin", "extra": "saddlebags", "lot": 5},
	"sport": {"name": "Tamura Hayate 750", "type": "Sport bike", "kg": 205.0, "push": 3100.0, "top": 68.0, "grip": 1.16, "hurt": 1.4, "ram": 0.25, "pay": 1900, "parked": 0, "driven": 0, "turn": 5.6, "stoop": 0.62, "engine": "race", "lot": 3},
	"policebike": {"name": "Halloran Patrolman", "type": "Police motorcycle", "kg": 285.0, "push": 2700.0, "top": 56.0, "grip": 1.10, "hurt": 0.8, "ram": 0.34, "pay": 1300, "parked": 0, "driven": 0, "turn": 4.6, "stoop": 0.0, "engine": "twin", "extra": "panniers", "lot": 0},
}


static func of(kind: String) -> Dictionary:
	return BIKES[kind] if BIKES.has(kind) else ALL.get(kind, ALL.sedan)


static func knows(kind: String) -> bool:
	return ALL.has(kind) or BIKES.has(kind)


## How much harder than an ordinary car it brakes: 1 up to about 60 m/s of top speed, then more the faster it is.
static func brakes(s: Dictionary) -> float:
	return 1.0 + 0.62 * clampf((s.top - 60.0) / 28.0, 0.0, 1.0)


## Four bars from 0 to 1, as shown when you get in.
static func bars(kind: String) -> Array:
	var s := of(kind)
	return [["Speed", clampf((s.top - 25.0) / 72.0, 0.05, 1.0)], ["Pull", clampf((s.push / s.kg - 3.5) / 10.5, 0.05, 1.0)], ["Handling", clampf((s.grip - 0.8) / 0.62, 0.05, 1.0)], ["Ramming", clampf((s.ram * sqrt(s.kg / 1500.0) - 0.3) / 6.0, 0.05, 1.0)]]


static func weights(where: String) -> Dictionary:
	var out := {}
	for k: String in ALL:
		if ALL[k][where] > 0:
			out[k] = ALL[k][where]
	return out

class_name Under extends Node3D
## Everything below the street: stations, tunnels and what runs in them. Nothing of it exists until somebody is near.


## Whether a point is in a part of the city that lies under the road.
static func holds(_p: Vector3) -> bool:
	return false

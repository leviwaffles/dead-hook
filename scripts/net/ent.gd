class_name Ent extends RefCounted
## One person or vehicle that more than one PC knows about, and who works it out.
var id := 0
var node: Node3D
var car := false
var owner := 0
var epoch := 0                   # goes up with every change of hands; an older word never beats a newer one
var seen := {}                   # as its owner: who has been told about it
var said := []                   # what was last told about it, apart from where it is
var doors := {}
var next_ask := 0.0
var given := 0.0                 # when it last changed hands
# as a guest here
var t := -1.0
var at := Vector3.ZERO
var q := Quaternion.IDENTITY
var v := Vector3.ZERO
var w := Vector3.ZERO
var rest := false
var buf: Array = []
var limp: Array = []             # [when, frame kind, frame ref, parts]
var limp_was: Array = []
var hook := 0                    # the truck that holds it
var still_for := 0.0
var limp_sent := []

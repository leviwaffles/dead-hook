class_name Till
## The list on the office computer: what was bought, sold and earned while there were several of them, and by whom.
## Whoever earns or spends says what for; the host writes it down, and the list travels with the rest of the house.
const MOST := 30
static var why: Array = []       # [sum, what for], since the last package


static func said(amount: int, what: String) -> void:
	if Net.me and amount != 0:
		why.append([amount, what])


static func taken() -> Array:
	var out := why
	why = []
	return out


## A package has been carried out. What nobody gave a reason for goes under small things.
static func book(name_: String, ops: Array, reasons: Array) -> void:
	var sum := 0
	for op: Array in ops:
		if op[1] == "add" and op[0] == ["cash"]:
			sum += int(op[2])
	if sum == 0:
		return
	var lines: Array = []
	for q: Array in reasons.slice(0, 12):
		if q.size() == 2 and str(q[1]) != "":
			lines.append([int(q[0]), str(q[1]).left(48)])
			sum -= int(q[0])
	if sum != 0:
		lines.append([sum, "Found and earned" if sum > 0 else "Small things"])
	var list: Array = Save.house.get("till", []).duplicate(true)
	for q: Array in lines:
		var last: Dictionary = list[-1] if not list.is_empty() else {}
		if last.get("n", "") == name_ and last.get("w", "") == q[1] and signf(last.m) == signf(q[0]):
			last.m = int(last.m) + int(q[0])
			last.x = int(last.get("x", 1)) + 1
		else:
			list.append({"n": name_, "w": q[1], "m": q[0], "x": 1})
	Save.house.till = list.slice(maxi(0, list.size() - MOST))


static func page(back := Callable()) -> void:
	var list: Array = Save.house.get("till", [])
	var rows: Array = []
	var per := {}
	for e: Dictionary in list:
		var q: Array = per.get(e.n, [0, 0])
		q[0 if e.m > 0 else 1] += absi(int(e.m))
		per[e.n] = q
	for n: String in per:
		rows.append(["%s: $%s in, $%s out" % [n, Style.money(per[n][0]), Style.money(per[n][1])], null])
	for i in range(list.size() - 1, -1, -1):
		var e: Dictionary = list[i]
		rows.append(["      %s$%s  %s%s, %s" % ["+" if e.m > 0 else "-", Style.money(absi(int(e.m))), e.w, " x%d" % e.x if int(e.x) > 1 else "", e.n], null])
	if back.is_valid():
		rows.append(["Back", back])
	Hideout.page("The books", "The last %d things that were bought, sold and earned" % list.size(), rows)

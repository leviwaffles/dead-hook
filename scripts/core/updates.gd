class_name Updates extends Node
## Looks on GitHub for a newer release, fetches its installer, checks it against the checksum GitHub gives for it, and starts it.
## It only asks: nothing is downloaded or installed until the player says so. The question carries no information about the player.
signal changed
enum S { IDLE, ASKING, NEWEST, FOUND, LOADING, CHECKING, READY, FAILED }
const REPO := "leviwaffles/dead-hook"
const DIR := "user://updates"
var state := S.IDLE
var version := ""
var why := ""
var size := 0
var sum := ""
var link := ""
var file := ""
var started := ""                          # what was run, for the tests
var http: HTTPRequest
var tick := 0.0


## On Linux the game is a folder somebody has unpacked somewhere. It isn't replaced from in here: the player is told where the new one is.
static func by_hand() -> bool:
	return OS.has_feature("linux") or Settings.user_args.get("system", "") == "linux"


static func package(v: String) -> String:
	return ("DeadHook-Linux-%s.tar.gz" if by_hand() else "DeadHook-Setup-%s.exe") % v


## Where a person can fetch it: opens that page.
func page() -> void:
	started = "https://github.com/%s/releases/latest" % REPO
	if not Settings.user_args.has("test"):
		OS.shell_open(started)


static func here() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


## 3.10.0 is newer than 3.9.2.
static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false


## Tests talk to a server on this computer instead.
static func _local() -> String:
	var a: String = Settings.user_args.get("updates", "")
	return a if Settings.user_args.has("test") and a.begins_with("http://127.0.0.1:") else ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	http = HTTPRequest.new()
	http.use_threads = true
	add_child(http)
	if not Settings.user_args.has("test"):
		_tidy()
		if Settings.updates and not OS.has_feature("editor"):
			ask()


func _tidy() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			if f.begins_with("DeadHook-Setup-"):
				DirAccess.remove_absolute(DIR + "/" + f)


func _go(s: S, reason := "") -> void:
	state = s
	why = reason
	changed.emit()


func busy() -> bool:
	return state in [S.ASKING, S.LOADING, S.CHECKING]


func ask() -> void:
	if busy() or state == S.READY:
		return
	_go(S.ASKING)
	http.timeout = 12.0
	http.max_redirects = 4
	http.download_file = ""
	var base := _local()
	var url := base + "/latest" if base != "" else "https://api.github.com/repos/%s/releases/latest" % REPO
	if http.request(url, ["User-Agent: DeadHook-Updater", "Accept: application/vnd.github+json"]) != OK:
		_go(S.FAILED, "Couldn't look for updates. Are you online?")
		return
	var r: Array = await http.request_completed
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		_go(S.FAILED, "Couldn't look for updates. Are you online?")
		return
	var d: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if d is Dictionary:
		_read(d)
	else:
		_go(S.FAILED, "GitHub sent something unexpected. Try again later")


func _read(d: Dictionary) -> void:
	var v := str(d.get("tag_name", "")).trim_prefix("v")
	var plain := RegEx.create_from_string("^\\d+(\\.\\d+){1,3}$")
	if plain.search(v) == null:
		_go(S.FAILED, "GitHub sent something unexpected. Try again later")
		return
	if not newer(v, here()):
		_go(S.NEWEST)
		return
	var base := _local() + "/" if _local() != "" else "https://github.com/%s/releases/download/" % REPO
	var list: Variant = d.get("assets", [])
	for a: Variant in (list if list is Array else []):
		if a is Dictionary and a.get("name", "") == package(v):
			var s := str(a.get("digest", ""))
			var u := str(a.get("browser_download_url", ""))
			if s.begins_with("sha256:") and s.length() == 71 and u.begins_with(base):
				version = v
				size = int(a.get("size", 0))
				sum = s.trim_prefix("sha256:").to_lower()
				link = u
				_go(S.FOUND)
				return
	_go(S.FAILED, "Version %s is out, but its %s isn't up yet" % [v, "Linux folder" if by_hand() else "installer"])


func got() -> float:
	return clampf(float(http.get_downloaded_bytes()) / maxf(1.0, size), 0.0, 1.0) if state == S.LOADING else 0.0


func fetch() -> void:
	if by_hand():
		return
	if state != S.FOUND and not (state == S.FAILED and link != ""):
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	file = "%s/DeadHook-Setup-%s.exe" % [DIR, version]
	_go(S.LOADING)
	http.timeout = 0.0
	http.max_redirects = 8
	http.download_file = file
	if http.request(link, ["User-Agent: DeadHook-Updater"]) != OK:
		_go(S.FAILED, "The download didn't start")
		return
	var r: Array = await http.request_completed
	http.download_file = "" # lets go of the file
	if state != S.LOADING:
		return
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		_drop("The download broke off. Check your connection and the free space on your disk")
		return
	_go(S.CHECKING)
	if await _whole():
		_go(S.READY)
	else:
		_drop("The download was damaged, so it was thrown away")


func _drop(reason: String) -> void:
	DirAccess.remove_absolute(file)
	_go(S.FAILED, reason)


func stop() -> void:
	if state == S.LOADING:
		http.cancel_request()
		http.download_file = ""
		DirAccess.remove_absolute(file)
		_go(S.FOUND)


## The same bytes GitHub has?
func _whole() -> bool:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() != size:
		return false
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	while f.get_position() < size:
		h.update(f.get_buffer(mini(8 << 20, size - f.get_position())))
		await get_tree().process_frame
	f.close()
	return h.finish().hex_encode() == sum


## Starts the installer and leaves, so it can replace the game. It starts the game again when it is done.
func install() -> void:
	if state != S.READY:
		return
	var path := ProjectSettings.globalize_path(file).replace("/", "\\")
	var all := OS.get_executable_path().replace("/", "\\").to_lower().begins_with(OS.get_environment("ProgramFiles").to_lower() + "\\")
	var args := ["/SILENT", "/NORESTART", "/RELAUNCH=1", "/ALLUSERS" if all else "/CURRENTUSER"]
	started = path
	if Settings.user_args.has("test"):
		return
	if OS.create_process(path, args) < 0:
		_go(S.FAILED, "Windows didn't start the installer")
		return
	get_tree().quit()

extends Node
## Community kill counter client (story 004). A child of the Game autoload, so it lives across restarts.
## Implements: production/epics/stc-zombies/story-004-community-kill-counter.md
##
## Talks to tools/kill_counter_server.py:
##   GET  <server_url>/total -> {"total": n}
##   POST <server_url>/kills <- {"runs": [{"kills": k, "round": r}]} -> {"total": n, "accepted": a, "rejected": j}
## A run is reported once, at game over. Runs that can't be sent are saved to PENDING_PATH (on the
## player's PC) and sent with the next report or the next start; the game plays normally offline.
##
## data/kill_counter.json:
##   enabled           false = switched off: no requests, nothing saved, nothing shown (off for now;
##                     the feature returns in a later phase)
##   server_url        base URL of the kill counter server
##   unlock_total      community total at which the lower level unlocks for everyone
##   timeout_seconds   a request that takes longer counts as offline

## The total changed, or we went online or offline. total is -1 until the server has answered once.
signal total_changed(total: int, online: bool)
## The community total reached unlock_total (emitted once per session).
signal unlock_reached

const CONFIG_PATH := "res://data/kill_counter.json"
const DEFAULTS := {"enabled": false, "server_url": "http://127.0.0.1:8787", "unlock_total": 1000000, "timeout_seconds": 5.0}
const PENDING_PATH := "user://kill_counter_pending.json"

var config: Dictionary = {}
## Last total the server gave; -1 = not heard from it yet.
var total := -1
var online := false
var unlocked := false
## Runs not yet accepted by the server: [{"kills": k, "round": r}, ...]. Saved to PENDING_PATH.
var pending: Array = []
var _busy := false


func _ready() -> void:
	config = _load_config()
	if not enabled():
		return
	pending = _load_pending()
	sync()


## False while the community counter is switched off in data/kill_counter.json.
func enabled() -> bool:
	return bool(config.get("enabled", false))


## Total needed to unlock the lower level.
func unlock_total() -> int:
	return int(config["unlock_total"])


## Kills still waiting to be sent (from runs that couldn't reach the server).
func pending_kills() -> int:
	var n := 0
	for run in pending:
		n += int(run["kills"])
	return n


## Records a finished run and sends it with any earlier unsent runs.
func report(kills: int, round_number: int) -> void:
	if not enabled():
		return
	if kills > 0:
		pending.append({"kills": kills, "round": maxi(round_number, 1)})
		_save_pending()  # before sending, so a crash or quit mid-request loses nothing
		total_changed.emit(total, online)  # the HUD's "waiting to send" count changed
	sync()


## Sends pending runs if there are any, otherwise just reads the total.
func sync() -> void:
	if _busy or not enabled():
		return
	_busy = true
	var http := HTTPRequest.new()
	http.timeout = float(config["timeout_seconds"])
	# Replies are tiny. With gzip on, Fly.io's proxy compresses them and HTTPRequest hands back an
	# empty body (seen with Godot 4.7.2), so the game would think it's offline after the server counted.
	http.accept_gzip = false
	add_child(http)
	var url := str(config["server_url"]).trim_suffix("/")
	var sent := pending.size()
	var err: Error
	if sent > 0:
		var body := JSON.stringify({"runs": pending.slice(0, sent)})
		err = http.request(url + "/kills", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	else:
		err = http.request(url + "/total")
	if err != OK:
		_finish(http, false, {}, 0)
		return
	var result: Array = await http.request_completed
	var ok: bool = result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200
	var parsed: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8()) if ok else null
	_finish(http, ok and parsed is Dictionary and parsed.has("total"), parsed if parsed is Dictionary else {}, sent)


func _finish(http: HTTPRequest, ok: bool, data: Dictionary, sent: int) -> void:
	http.queue_free()
	_busy = false
	online = ok
	if ok:
		total = int(data["total"])
		if sent > 0:
			# The server counted the valid runs and dropped the faked ones; either way they're done.
			pending = pending.slice(sent)
			_save_pending()
	total_changed.emit(total, online)
	if ok and not unlocked and total >= unlock_total():
		unlocked = true
		unlock_reached.emit()
	if ok and not pending.is_empty():
		sync()  # runs added while this request was in flight


func _load_config() -> Dictionary:
	var cfg := DEFAULTS.duplicate()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH)) if FileAccess.file_exists(CONFIG_PATH) else null
	if parsed is Dictionary:
		cfg.merge(parsed, true)
	else:
		push_warning("KillCounter: %s missing or invalid, using defaults" % CONFIG_PATH)
	return cfg


func _load_pending() -> Array:
	if not FileAccess.file_exists(PENDING_PATH):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PENDING_PATH))
	var runs: Array = []
	if parsed is Array:
		for run in parsed:
			if run is Dictionary and run.has("kills") and run.has("round"):
				runs.append({"kills": int(run["kills"]), "round": int(run["round"])})
	return runs


func _save_pending() -> void:
	var f := FileAccess.open(PENDING_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(pending))

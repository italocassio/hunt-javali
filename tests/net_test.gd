extends Node
## tests/net_test.tscn: multiplayer end-to-end suite over the real relay server (docs/multiplayer.md section 9,
## phases F2, F4 and F5). Every scenario runs in a child Godot process (see tests/lib/child_runner.gd) against
## the local Bun room server, and its "checks=N failures=M" summary becomes one "PASS/FAIL/SKIP" line plus the
## usual "RESULT: N passed, M failed, K skipped".
##
## Scenarios (short name -> orchestrator scene):
##   relay_normal      net_e2e: lobby -> room -> hunt_go -> walking -> remote hunter within 0.5 m, version mismatch,
##                     fifth peer and late join refused; the client leaves at the end and the host sees it
##   relay_host_drops  net_e2e --host-drops: the host process exits mid-hunt, the client ends DISCONNECTED
##   deadlines         net_e2e --deadlines (F5): stall warning, host_timeout_s, peer_timeout_s, load timeout,
##                     Net.flush, locked room, ping/pong, dead server
##   relay_rejoin      net_e2e --rejoin (F8, section 4.7): a client cut for 2 s comes back in the same slot (full sync once),
##                     half-open socket found by the probe, forged token, cut past the grace, cut past rejoin_timeout_s,
##                     explicit leave, backoff steps
##   victory           net_hunt_e2e (N3): client and host bots split the boars -> VICTORY on both, same scoreboard
##   crop              net_hunt_e2e: the crop is drained -> DEFEAT_CROP on both, same eaten patches
##   death             net_hunt_e2e: the client dies (hunt goes on), then the host -> DEFEAT_DEATH on both
##   host_drop         net_hunt_e2e (N4): the host process dies -> client DISCONNECTED within host_timeout_s + 2 s
##   host_freeze       net_hunt_e2e (N4): the host stays up but its Net stops -> client DISCONNECTED by timeout
##   client_drop       net_hunt_e2e (N5): the client process dies -> the host sees hunter_left and wins alone
##   dogs              net_hunt_e2e (N6, F7): each player brings a dog; puppets, commands, marks, messages, owner leaves
##   rejoin            net_hunt_e2e (F8): the client is cut for 5 s mid-hunt and comes back: same boars, patches and
##                     scoreboard on both, away/back on the host, VICTORY on both
##   relay_horde       net_e2e --horde (docs/horda.md 9.1): the host picks "Horda Javali" in the room; the client sees the
##                     mode in its lobby before L_START and both HuntRequests come out horde / mato_grosso / contract 0
##   relay_horde2     net_e2e --level2 (docs/plano_horda_nivel2.md 4.8): the host picks horde mode AND level 2 in the room; the
##                     client sees the level in its lobby (L_LOBBY) and both HuntRequests come out horde_level 2
##   horde             net_hunt_e2e --scenario=horde (docs/horda.md 14): 8 waves with two players over the relay -> VICTORY
##                     on both, result.mode == horde on both, kills add up to the planned total
##   predator          net_predator_test (pantanal F3, docs/plano_pantanal.md): host and client hunt in ONE child process
##                     (no relay, no Bun) over the real record byte paths: the predator replicated on the client
##                     (R_PREDATOR in the snapshot), the ally seeing EV_HUNTER_HELD, the client escaping with the knife
##                     and C_GRAB_ESCAPE, and the 65 damage ceiling of the encounter
##   knife             tests/net_knife_e2e (F4, docs/plano_faca_mochila_folego.md 2.8): the "victory" scenario with a client that
##                     kills ONLY with the level 4 knife (C_SHOT weapon byte 254): VICTORY on both, same killers, scoreboard,
##                     money and crop, the client's magazine untouched, every claim accepted by the host
## Without Bun (PATH, $BUN, ~/.bun/bin or -- --bun=<path>) every selected scenario is reported as SKIP, explicitly.
## Exit code 1 if any scenario fails, times out or the child dies without its summary line.
##
## Run (all, ~9.5 min): tools/godot.sh --headless --path . res://tests/net_test.tscn
## Subset:              ... res://tests/net_test.tscn -- --only=victory,crop     (short names, or the groups
##                      "relay" and "hunt"; an unknown name is a FAIL, never a silent pass)
## Other user args:     --bun=<bun executable>

const TestCase := preload("res://tests/lib/test_case.gd")
const ChildRunner := preload("res://tests/lib/child_runner.gd")

const E2E_SCENE: String = "res://src/net/debug/net_e2e.tscn"
const KNIFE_SCENE: String = "res://tests/net_knife_e2e.tscn"
const PREDATOR_SCENE: String = "res://src/hunt/debug/net_predator_test.tscn"
const HUNT_SCENE: String = "res://src/hunt/debug/net_hunt_e2e.tscn"
const ONLY_ARG: String = "--only="
const WATCHDOG_SLACK_S: float = 30.0
## "limit_s" is the per-scenario limit, about 2x the time measured on 2026-11-13 (F7 full run: 353 s; relay_normal 15 s,
## relay_host_drops 16, deadlines 82, victory 71, crop 23, death 25, host_drop 14, host_freeze 34, client_drop 72).
## The dogs scenario was added in F7 (about 100 s measured, limit 200 s).
## F8 (full run 2026-11-15: 562 s, 12 of 12): relay_rejoin 55 s, deadlines 86 s, client_drop 79 s (peer_timeout_s 30 -> 45 s),
## dogs 73 s, rejoin 72 s. Limits stay about 1.7x to 2x the measured time (relay_rejoin 120, rejoin 150).
## The global watchdog is the sum of the limits of the selected scenarios plus WATCHDOG_SLACK_S (990 s for all),
## so a filtered run gets a proportionally short watchdog.
const SCENARIOS: Array[Dictionary] = [
	{"name": "relay_normal", "group": "relay", "scene": E2E_SCENE, "args": [], "limit_s": 40.0},
	{"name": "relay_host_drops", "group": "relay", "scene": E2E_SCENE, "args": ["--host-drops"], "limit_s": 40.0},
	{"name": "relay_rejoin", "group": "relay", "scene": E2E_SCENE, "args": ["--rejoin"], "limit_s": 120.0},
	{"name": "deadlines", "group": "relay", "scene": E2E_SCENE, "args": ["--deadlines"], "limit_s": 180.0},
	{"name": "victory", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=victory"], "limit_s": 150.0},
	{"name": "crop", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=crop"], "limit_s": 50.0},
	{"name": "death", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=death"], "limit_s": 50.0},
	{"name": "host_drop", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=host_drop"], "limit_s": 40.0},
	{"name": "host_freeze", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=host_freeze"], "limit_s": 80.0},
	{"name": "client_drop", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=client_drop"], "limit_s": 150.0},
	{"name": "dogs", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=dogs"], "limit_s": 200.0},
	{"name": "rejoin", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=rejoin"], "limit_s": 150.0},
	{"name": "relay_horde", "group": "relay", "scene": E2E_SCENE, "args": ["--horde"], "limit_s": 60.0},
	{"name": "relay_horde2", "group": "relay", "scene": E2E_SCENE, "args": ["--level2"], "limit_s": 60.0},
	{"name": "horde", "group": "hunt", "scene": HUNT_SCENE, "args": ["--scenario=horde"], "limit_s": 400.0},
	# F4 (2026-11-23): about 70 s measured; the limit is 2x like the others.
	{"name": "knife", "group": "hunt", "scene": KNIFE_SCENE, "args": ["--scenario=victory"], "limit_s": 150.0},
	# Pantanal F3 (docs/plano_pantanal.md): the three checks the owner asked for by name — the predator replicated
	# on the client (R_PREDATOR), the ally getting EV_HUNTER_HELD and the client escaping with C_GRAB_ESCAPE.
	# It is the only scenario here that does NOT use the relay: the two hunts live in one child process and talk
	# through the same record byte paths (no socket, no room server), so it also runs without Bun.
	{"name": "predator", "group": "hunt", "scene": PREDATOR_SCENE, "args": [], "limit_s": 200.0, "needs_bun": false,
		"must_pass": ["client_got_the_predator", "ev_hunter_held_crossed", "ally_sees_the_grab",
			"c_grab_escape_crossed", "host_applied_the_claim", "encounter_under_the_65_ceiling"]},
]

var _totals: Dictionary = {}
var _start_ms: int = 0
var _finished: bool = false
var _watchdog_s: float = 0.0
var _runner: ChildRunner = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_ms = Time.get_ticks_msec()
	_totals = TestCase.new_totals()
	_runner = ChildRunner.new(self)
	_run.call_deferred()


func _process(_delta: float) -> void:
	if not _finished and _watchdog_s > 0.0 and float(Time.get_ticks_msec() - _start_ms) / 1000.0 > _watchdog_s:
		_finished = true
		print("FAIL watchdog: net_test excedeu %d s" % int(_watchdog_s))
		_totals["fail"] = int(_totals["fail"]) + 1
		_quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _runner != null:
			_runner.kill()


func _quit() -> void:
	_runner.kill()
	_runner.cleanup_logs()
	get_tree().quit(TestCase.finish(_totals))


func _abort_requested() -> bool:
	return _finished


## Scenarios selected by "-- --only=a,b" (all when absent). Returns null after reporting an unknown name.
func _select() -> Variant:
	var spec: String = ChildRunner.user_arg(ONLY_ARG)
	if spec == "":
		return SCENARIOS
	var wanted: PackedStringArray = spec.split(",", false)
	var known: Dictionary = {}
	for s: Dictionary in SCENARIOS:
		known[s["name"]] = true
		known[s["group"]] = true
	var unknown: Array[String] = []
	for w: String in wanted:
		if not known.has(w.strip_edges()):
			unknown.append(w)
	if not unknown.is_empty() or wanted.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for s: Dictionary in SCENARIOS:
			names.append(str(s["name"]))
		TestCase.report("FAIL", "net_test::--only", ["nome(s) desconhecido(s): %s (validos: %s e os grupos relay, hunt)" % [
			str(unknown), ", ".join(names)]], _totals)
		return null
	var out: Array[Dictionary] = []
	for s: Dictionary in SCENARIOS:
		if str(s["name"]) in wanted or str(s["group"]) in wanted:
			out.append(s)
	return out


func _run() -> void:
	var selected: Variant = _select()
	if selected == null:
		_finished = true
		_quit()
		return
	var list: Array[Dictionary] = []
	list.assign(selected)
	var total_limit: float = WATCHDOG_SLACK_S
	for s: Dictionary in list:
		total_limit += float(s["limit_s"])
	_watchdog_s = total_limit
	var bun: String = ChildRunner.find_bun()
	if bun == "":
		# Without Bun only the scenarios that need the room server are skipped; "needs_bun": false still runs
		# (pantanal F3: the predator scenario is two hunts in ONE process, over the same record byte paths).
		var runnable: Array[Dictionary] = []
		for s: Dictionary in list:
			if bool(s.get("needs_bun", true)):
				TestCase.report("SKIP", "net_test::%s" % s["name"],
					["Bun nao encontrado (PATH, $BUN, ~/.bun/bin ou -- --bun=<caminho>): cenario de rede NAO executado"], _totals)
			else:
				runnable.append(s)
		list = runnable
		if list.is_empty():
			_finished = true
			_quit()
			return
	print("net_test: Bun em %s; %d cenario(s), watchdog %d s" % [bun if bun != "" else "(ausente)", list.size(), int(_watchdog_s)])
	for s: Dictionary in list:
		if _finished:
			return
		await _run_scenario(s, bun)
	if not _finished:
		_finished = true
		print("net_test: tempo total %.1f s" % (float(Time.get_ticks_msec() - _start_ms) / 1000.0))
		_quit()


func _run_scenario(scenario: Dictionary, bun: String) -> void:
	var label: String = "net_test::%s" % scenario["name"]
	var user_args: Array = []
	if bun != "":
		user_args.append(ChildRunner.BUN_ARG + bun)
	user_args.append_array(scenario["args"])
	var r: Dictionary = await _runner.run(scenario["scene"], str(scenario["name"]), [], user_args,
		float(scenario["limit_s"]), _abort_requested)
	if bool(r["aborted"]):
		return
	var detail: Array = ChildRunner.problems(r, "NET_E2E / NET_HUNT_E2E checks= / RESULT: N passed")
	# "must_pass": a scenario that silently dropped one of its named checks is a FAIL, not a green summary line.
	if detail.is_empty() and scenario.has("must_pass"):
		var log_text: String = FileAccess.get_file_as_string(str(r["log_path"])) if FileAccess.file_exists(str(r["log_path"])) else ""
		for check_name: String in scenario["must_pass"]:
			if not log_text.contains("PASS %s" % check_name):
				detail.append("o filho nao imprimiu 'PASS %s' (a verificacao sumiu ou falhou); log %s" % [check_name, r["log_path"]])
	if detail.is_empty():
		TestCase.report("PASS", "%s (%d verificacoes, %.1f s)" % [label, int(r["checks"]), float(r["secs"])], [], _totals)
	else:
		TestCase.report("FAIL", label, detail, _totals)

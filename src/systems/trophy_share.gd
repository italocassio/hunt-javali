class_name TrophyShare
extends RefCounted
## Pure rules of the trophy share (roadmap A1): which kill is the trophy, the message text, the card info.
## Every text and number comes from data/game.json "share"; nothing here touches a screen or the browser.

const MODE_WEB: StringName = &"web"
const MODE_DESKTOP: StringName = &"desktop"
const MODE_NONE: StringName = &"none"
const CARD_SCENE_PATH: String = "res://assets/ui/share/trophy_card.tscn"


static func config() -> Dictionary:
	return Data.get_game().get("share", {})


## Where the share goes: the browser (Web Share / download), a file in Pictures (desktop) or nowhere (mobile native).
static func mode_for(is_web: bool, is_android: bool, is_ios: bool) -> StringName:
	if is_web:
		return MODE_WEB
	if is_android or is_ios:
		return MODE_NONE
	return MODE_DESKTOP


static func current_mode() -> StringName:
	return mode_for(OS.has_feature("web"), OS.has_feature("android"), OS.has_feature("ios"))


## Heaviest kill made by `slot` (null when that hunter killed nothing). Ties keep the first one.
static func pick_trophy(kills: Array, slot: int) -> KillInfo:
	var best: KillInfo = null
	for entry: Variant in kills:
		var kill: KillInfo = entry as KillInfo
		if kill == null or kill.killer_slot != slot:
			continue
		if best == null or kill.weight_kg > best.weight_kg:
			best = kill
	return best


## Whole kilograms shown to people (the card and the message use the same number).
static func weight_text(weight_kg: float) -> String:
	return str(roundi(maxf(weight_kg, 0.0)))


static func place_text(map_id: StringName, map_name: String, cfg: Dictionary) -> String:
	var prefix: String = str(cfg.get("place_prefix", {}).get(String(map_id), cfg.get("place_default_prefix", "")))
	return ("%s %s" % [prefix, map_name]).strip_edges()


static func build_message(weight_kg: float, map_id: StringName, map_name: String, url: String, cfg: Dictionary) -> String:
	return str(cfg.get("message", "")).format({
		"weight": weight_text(weight_kg),
		"place": place_text(map_id, map_name, cfg),
		"url": url,
	})


## `web_url` is window.location.origin + pathname on the Web ("" elsewhere): it wins over the URL in the data.
static func resolve_url(web_url: String, cfg: Dictionary) -> String:
	if web_url.strip_edges() != "":
		return web_url.strip_edges()
	return str(cfg.get("url", ""))


## URL as printed on the card: no scheme, no trailing slash.
static func url_display(url: String) -> String:
	var text: String = url.strip_edges()
	for scheme: String in ["https://", "http://"]:
		if text.begins_with(scheme):
			text = text.substr(scheme.length())
	return text.rstrip("/")


## "Contrato N: name" or "Horda Javali, X de Y ondas".
static func subtitle_for(result: HuntResult, cfg: Dictionary) -> String:
	if result.is_horde():
		return str(cfg.get("subtitle_horde", "")).format({"cleared": result.horde_waves_cleared, "total": result.horde_wave_count})
	var contract_name: String = ""
	if Data.get_map_ids().has(result.map_id) and result.contract_index >= 0 and result.contract_index < Data.get_contract_count(result.map_id):
		contract_name = str(Data.get_contract(result.map_id, result.contract_index).get("name", ""))
	return str(cfg.get("subtitle_contract", "")).format({"n": result.contract_index + 1, "name": contract_name})


## Dictionary for trophy_card.gd `setup` (contract of the art-director, docs/roteiro.md A1).
static func build_card_info(result: HuntResult, kill: KillInfo, boar_name: String, map_name: String, url: String, cfg: Dictionary) -> Dictionary:
	return {
		"boar_type_id": kill.type_id,
		"boar_name": boar_name,
		"weight_kg": kill.weight_kg,
		"map_id": result.map_id,
		"map_name": map_name,
		"mode": result.mode,
		"subtitle": subtitle_for(result, cfg),
		"victory": result.is_victory(),
		"url_text": url_display(url),
	}

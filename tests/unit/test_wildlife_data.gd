extends "res://tests/lib/test_case.gd"
## F5 data: the porco-monteiro (appended last: the boar type travels as an index on the wire) and the protected
## wildlife with its fine (docs/plano_pantanal.md section 5).

const PANTANAL_BOARS: Array[int] = [7, 10, 13, 16, 19]


func test_monteiro_is_last_and_order_is_kept() -> void:
	var ids: Array[StringName] = Data.get_boar_type_ids()
	eq(ids.size(), 6, "seis tipos de javali")
	eq(ids[ids.size() - 1], Ids.MONTEIRO, "monteiro e o ultimo")
	eq(ids.slice(0, 5), [Ids.PIGLET, Ids.SOW, Ids.BOAR, Ids.ALPHA, Ids.BOSS], "cinco primeiros na ordem de sempre")


func test_monteiro_is_leaner_than_the_male() -> void:
	var m: Dictionary = Data.get_boar_type(Ids.MONTEIRO)
	var b: Dictionary = Data.get_boar_type(Ids.BOAR)
	var m_max: float = float(m["weight_max_kg"]) * float(m["health_per_kg"])
	var b_min: float = float(b["weight_min_kg"]) * float(b["health_per_kg"])
	ok(m_max < b_min, "vida maxima do monteiro (%s) < vida minima do macho (%s)" % [m_max, b_min])
	ok(float(m["run_speed_mps"]) > float(b["run_speed_mps"]), "monteiro mais rapido")
	ok(float(m["charge_damage"]) < float(b["charge_damage"]), "monteiro bate menos")


func test_critter_defs() -> void:
	for id: StringName in [Ids.WL_CAPYBARA, Ids.WL_JABIRU, Ids.WL_MARSH_DEER]:
		var d: Dictionary = Data.get_critter_def(id)
		ok(not d.is_empty(), "especie %s" % id)
		ok(int(d.get("fine_money", -1)) > 0, "multa de %s" % id)
	eq(Data.get_critter_def(&"onca").is_empty(), true, "id desconhecido devolve {}")
	eq(Data.get_load_errors().size(), 0, "sem erros de carga: %s" % str(Data.get_load_errors()))


func test_wildlife_sum_within_cap() -> void:
	var cap: int = int(Data.get_wildlife().get("max_alive", 0))
	for map_id: StringName in Data.get_map_ids():
		for ci: int in Data.get_contract_count(map_id):
			var w: Dictionary = Data.get_contract(map_id, ci).get("wildlife", {})
			var total: int = 0
			for k: Variant in w:
				total += int(w[k])
			ok(total <= cap, "%s contrato %d: %d <= %d" % [map_id, ci, total, cap])


func test_validation_rejects_over_cap_and_unknown_species() -> void:
	var base: int = Data._errors.size()
	Data._validate_contract_wildlife({"capybara": 3, "jabiru": 3, "marsh_deer": 1}, "t")
	eq(Data._errors.size() - base, 1, "soma acima do teto")
	Data._errors.resize(base)
	Data._validate_contract_wildlife({"onca": 1}, "t")
	eq(Data._errors.size() - base, 1, "especie desconhecida")
	Data._errors.resize(base)
	Data._validate_contract_wildlife({"capybara": -1}, "t")
	eq(Data._errors.size() - base, 1, "contagem negativa")
	Data._errors.resize(base)
	Data._validate_contract_wildlife({"capybara": 2}, "t")
	eq(Data._errors.size() - base, 0, "controle valido")
	# Broken species table.
	var saved: Variant = (Data._raw["wildlife"] as Dictionary).duplicate(true)
	Data._raw["wildlife"]["species"][0]["fine_money"] = -1
	Data._raw["wildlife"]["species"][1]["id"] = "capybara"
	Data._validate_wildlife()
	ok(Data._errors.size() - base >= 2, "multa negativa e id repetido")
	Data._errors.resize(base)
	Data._raw["wildlife"] = saved


func test_pantanal_boar_totals_and_mato_grosso_untouched() -> void:
	for ci: int in Data.get_contract_count(&"pantanal"):
		var c: Dictionary = Data.get_contract(&"pantanal", ci)
		var total: int = 0
		var monteiro: int = 0
		for g: Dictionary in c["groups"]:
			total += (g["members"] as Array).size()
			monteiro += (g["members"] as Array).count("monteiro")
		eq(total, PANTANAL_BOARS[ci], "pantanal contrato %d: total de javalis" % ci)
		if ci == 0:
			eq(monteiro, 0, "contrato 1 sem monteiro")
		ok(c.has("wildlife"), "pantanal contrato %d declara fauna" % ci)
	for ci: int in Data.get_contract_count(&"mato_grosso"):
		var c: Dictionary = Data.get_contract(&"mato_grosso", ci)
		ok(not c.has("wildlife"), "mato_grosso contrato %d sem fauna" % ci)
		for g: Dictionary in c["groups"]:
			ok(not (g["members"] as Array).has("monteiro"), "mato_grosso sem monteiro")

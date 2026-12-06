extends Node
## Renders the trophy card for sample data and saves PNGs, then quits. Needs a window.
## Usage: tools/godot.sh --path . res://assets/preview/trophy_card_preview.tscn -- --out=C:/abs/dir

const CARD := preload("res://assets/ui/share/trophy_card.tscn")
const SAMPLES := [
	{"boar_type_id": &"boar", "boar_name": "Macho", "weight_kg": 87.4, "map_id": &"mato_grosso", "map_name": "Mato Grosso",
		"mode": &"contract", "subtitle": "Contrato 2: Roça do Seu Zé", "victory": true, "url_text": "italocassio.github.io/hunt-javali"},
	{"boar_type_id": &"boss", "boar_name": "Cachaço rei", "weight_kg": 631.0, "map_id": &"pantanal", "map_name": "Pantanal",
		"mode": &"horde", "subtitle": "Horda Javali, 7 de 10 ondas", "victory": false, "url_text": "italocassio.github.io/hunt-javali"},
	{"boar_type_id": &"piglet", "boar_name": "Leitão", "weight_kg": 31.0, "map_name": "Campanha Gaúcha"},
]


func _ready() -> void:
	var out := "."
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	for i in SAMPLES.size():
		var vp := SubViewport.new()
		vp.size = Vector2i(1080, 1080)
		vp.transparent_bg = false
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(vp)
		var card := CARD.instantiate()
		vp.add_child(card)
		var t0 := Time.get_ticks_usec()
		card.call("setup", SAMPLES[i])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		print("card %d: %d us, nodes=%d" % [i, Time.get_ticks_usec() - t0, 1])
		img.save_png("%s/card_%d.png" % [out, i])
		var small := img.duplicate() as Image
		small.resize(300, 300, Image.INTERPOLATE_LANCZOS)
		small.save_png("%s/card_%d_300.png" % [out, i])
		vp.queue_free()
	get_tree().quit()

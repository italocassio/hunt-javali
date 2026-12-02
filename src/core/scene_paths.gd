class_name ScenePaths
extends RefCounted
## Scene paths and asset path conventions. Single source for every load().

const BOOT: String = "res://src/ui/boot/boot.tscn"
const MAIN_MENU: String = "res://src/ui/main_menu/main_menu.tscn"
const MAP_SELECT: String = "res://src/ui/map_select/map_select.tscn"
const PREPARATION: String = "res://src/ui/preparation/preparation.tscn"
const SHOP: String = "res://src/ui/shop/shop.tscn"
const RESULT: String = "res://src/ui/result/result.tscn"
const DONATE: String = "res://src/ui/donate/donate.tscn"
const SETTINGS: String = "res://src/ui/settings/settings.tscn"
const SETTINGS_PANEL: String = "res://src/ui/settings/settings_panel.tscn"
const HUNT: String = "res://src/hunt/hunt.tscn"
const PLAYER: String = "res://src/player/player.tscn"
const HUD: String = "res://src/hud/hud.tscn"
const BOAR: String = "res://src/boars/boar.tscn"
const DOG: String = "res://src/dogs/dog.tscn"
const LOBBY: String = "res://src/ui/lobby/lobby.tscn"
const REMOTE_HUNTER: String = "res://src/player/remote_hunter.tscn"

const BOAR_VISUAL: String = "res://assets/models/boar/boar_visual.tscn"
const DOG_VISUAL: String = "res://assets/models/dog/dog_visual.tscn"
const HUNTER_VISUAL: String = "res://assets/models/hunter/hunter_visual.tscn"
const BARN_CORN: String = "res://assets/models/props/barn_corn.tscn"   # horde corn stock (CornStockVisualBase)
const AMMO_CRATE: String = "res://assets/models/props/ammo_crate.tscn"   ## Horde level 2 ammo crate visual
const FLORA_LIBRARY: String = "res://assets/models/flora/flora_library.gd"
const TERRAIN_MATERIAL: String = "res://assets/materials/terrain.tres"
const WATER_MATERIAL: String = "res://assets/materials/water.tres"
const UI_THEME: String = "res://assets/ui/theme.tres"
const SCOPE_SHADER: String = "res://assets/ui/scope_overlay.gdshader"
const LOADING_BOAR: String = "res://assets/ui/loading_boar.tscn"   # LoadingOverlay progress widget (set_progress)
# Menu backgrounds: painted art supplied by the game owner (the only raster art in the project).
const MENU_BACKGROUND: String = "res://assets/ui/main_menu_cerrado.png"
const PREPARATION_BACKGROUND: String = "res://assets/ui/preparation_cerrado.png"
const DISPLAY_FONT: String = "res://assets/ui/fonts/display_font.tres"   # FontVariation for poster-style menu text
const GAME_LOGO: String = "res://assets/ui/game_logo.tscn"               # main menu logo (Control, 600x300)
const FAUNA_DIR: String = "res://assets/models/fauna/"                   # predators and wildlife (predator_visual)


static func map_scene(map_id: StringName) -> String:
	return "res://src/world/maps/%s/%s_map.tscn" % [map_id, map_id]


static func weapon_view(weapon_id: StringName) -> String:
	return "res://assets/models/weapons/%s_view.tscn" % weapon_id


static func prop(prop_id: StringName) -> String:
	return "res://assets/models/props/%s.tscn" % prop_id


## First-person item in the hands (ItemViewBase; docs §7.13): medkit, energy_drink, corn_bait, scout_drone.
static func item_view(item_id: StringName) -> String:
	return "res://assets/models/items/%s_view.tscn" % item_id


## Weapon portrait for the shop and loadout (rendered from the HD model by tools/render_weapon_art.gd).
static func weapon_art(weapon_id: StringName) -> String:
	return "res://assets/ui/weapons/%s.png" % weapon_id


static func environment(map_id: StringName) -> String:
	return "res://assets/env/%s_env.tscn" % map_id


## Predator of the hazards front (docs/plano_pantanal.md): caiman, anaconda. Extends PredatorVisualBase.
static func predator_visual(kind: StringName) -> String:
	return FAUNA_DIR + "%s_visual.tscn" % kind


## Protected wildlife of the Pantanal (docs/plano_pantanal.md F5): capybara, jabiru, marsh_deer.
## Extends CritterVisualBase.
static func critter_visual(species: StringName) -> String:
	return FAUNA_DIR + "%s_visual.tscn" % species


## Water of one map, when the shared WATER_MATERIAL does not fit its biome (docs/arquitetura.md section 7.6).
## Missing file = the map keeps the shared material. Only maps whose MapRoot sets map_id look for it.
static func water_material(map_id: StringName) -> String:
	return "res://assets/materials/water_%s.tres" % map_id


static func vfx(vfx_id: StringName) -> String:
	return "res://assets/vfx/%s.tscn" % vfx_id


static func icon(icon_id: StringName) -> String:
	return "res://assets/ui/icons/%s.svg" % icon_id

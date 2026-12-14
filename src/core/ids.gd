class_name Ids
extends RefCounted
## Shared StringName ids. Data ids must match data/*.json.

# Hit zones
const ZONE_HEAD: StringName = &"head"
const ZONE_VITAL: StringName = &"vital"
const ZONE_BODY: StringName = &"body"
const ZONE_REAR: StringName = &"rear"
const ZONE_DOG: StringName = &"dog"

# Currencies
const MONEY: StringName = &"money"
const GOLD: StringName = &"gold"

# Boar types
const PIGLET: StringName = &"piglet"
const SOW: StringName = &"sow"
const BOAR: StringName = &"boar"
const ALPHA: StringName = &"alpha"
const BOSS: StringName = &"boss"      ## Horde level 2: the boss of the last wave (docs/plano_horda_boss.md)
const MONTEIRO: StringName = &"monteiro"   ## Pantanal (plano_pantanal F5): leaner, faster boar of the Pantanal

# Boar states
const BS_WANDER: StringName = &"wander"
const BS_TO_CROP: StringName = &"to_crop"
const BS_EAT: StringName = &"eat"
const BS_TO_BAIT: StringName = &"to_bait"
const BS_ALERT: StringName = &"alert"
const BS_FLEE: StringName = &"flee"
const BS_SCRAPE: StringName = &"scrape"
const BS_CHARGE: StringName = &"charge"
const BS_RECOVER: StringName = &"recover"
const BS_BAYED: StringName = &"bayed"
const BS_HELD: StringName = &"held"
const BS_DEAD: StringName = &"dead"

# Dog states and commands
const DS_FOLLOW: StringName = &"follow"
const DS_SEEK: StringName = &"seek"
const DS_POINT: StringName = &"point"
const DS_BAY: StringName = &"bay"
const DS_HOLD: StringName = &"hold"
const DS_RETREAT: StringName = &"retreat"
const DS_RETURN: StringName = &"return"
const CMD_ATTACK: StringName = &"attack"
const CMD_RECALL: StringName = &"recall"

# Weapons
const W_CARBINE_22: StringName = &"carbine_22"
const W_SHOTGUN_12: StringName = &"shotgun_12"
const W_RIFLE_308: StringName = &"rifle_308"
const W_RIFLE_3006: StringName = &"rifle_3006"
const W_RIFLE_338: StringName = &"rifle_338"
const W_DUAL_BERETTAS: StringName = &"dual_berettas"

# Equipment
const I_BINOCULARS: StringName = &"binoculars"
const I_LEATHER_VEST: StringName = &"leather_vest"
const I_MEDKIT: StringName = &"medkit"
const I_CORN_BAIT: StringName = &"corn_bait"
const I_EXTRA_AMMO: StringName = &"extra_ammo"
const I_THERMAL_SCOPE: StringName = &"thermal_scope"
const I_SCOUT_DRONE: StringName = &"scout_drone"
const I_ENERGY_DRINK: StringName = &"energy_drink"
const I_RUBBER_BOOTS: StringName = &"rubber_boots"   # pantanal 1.0 (F2): halves the stingray risk

# Dogs
const D_CARAMELO: StringName = &"caramelo"
const D_FOXHOUND: StringName = &"foxhound"
const D_DOGO: StringName = &"dogo"

# Quality
const Q_LOW: StringName = &"low"
const Q_MEDIUM: StringName = &"medium"
const Q_HIGH: StringName = &"high"

# Game modes and horde phases (docs/horda.md section 4)
const MODE_CONTRACT: StringName = &"contract"
const MODE_HORDE: StringName = &"horde"
const HP_INTERMISSION: StringName = &"intermission"
const HP_WAVE: StringName = &"wave"

# Upgrades bought with money (docs/plano_faca_mochila_folego.md). KNIFE is also HitInfo.weapon_id of a knife hit.
const BACKPACK: StringName = &"backpack"
const KNIFE: StringName = &"knife"

# Hazards of the Pantanal front (docs/plano_pantanal.md). H_* are the kinds in data/hazards.json.
const H_CAIMAN: StringName = &"caiman"
const H_ANACONDA: StringName = &"anaconda"
const H_STINGRAY: StringName = &"stingray"
const H_WASPS: StringName = &"wasps"
const H_MUD: StringName = &"mud"

# Predator states (NetCodec.PREDATOR_STATES keeps the wire order)
const PS_SUBMERGED: StringName = &"submerged"
const PS_BASKING: StringName = &"basking"
const PS_STALK: StringName = &"stalk"
const PS_LUNGE: StringName = &"lunge"
const PS_HOLD: StringName = &"hold"
const PS_RETREAT: StringName = &"retreat"

# Protected wildlife of the Pantanal (docs/plano_pantanal.md F5). WL_* are the species in data/wildlife.json
# (WL_, not W_: W_ is the weapon prefix, and test_data checks every W_ against weapons.json).
# No combat: shooting one costs a fine in R$ taken off the hunt reward, never a kill.
const WL_CAPYBARA: StringName = &"capybara"
const WL_JABIRU: StringName = &"jabiru"
const WL_MARSH_DEER: StringName = &"marsh_deer"

# Hunter statuses shown by the HUD (PlayerBase.get_status / GameEvents.hunter_status_changed)
const S_WADING: StringName = &"wading"
const S_MUD: StringName = &"mud"
const S_BLEEDING: StringName = &"bleeding"
const S_SWARMED: StringName = &"swarmed"
const S_HELD: StringName = &"held"

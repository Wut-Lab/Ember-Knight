extends RefCounted
## Game data for the First Playable: dice faces, defenses, spirits,
## map stops and wave sizes. Tune numbers here.

# ------------------------------------------------------------ dice
## Every face that exists. "kindle" (star) goes on the fire to power up Char.
## Every other face must be a key in DEFENSES.
const DIE_FACES := ["kindle", "torch", "vent", "mortar", "guide", "bellows", "brazier", "wall", "mire", "lure", "votive", "pine", "mend", "ward", "reliquary", "spark", "ashes", "cinder"]
## Fire faces go on the fire instead of a tile.
const FIRE_FACES := ["kindle", "pine", "mend", "ward", "reliquary", "spark"]
const ASH_FACES := ["ashes", "cinder"]   ## faces that count as Ashes while unplaced
const CINDER_SHOTS := 3


## True for a face that counts as Ashes when left unplaced (Ashes, Cinder Spitter).
static func is_ash(face: String) -> bool:
	return base_face(face) in ASH_FACES
const SMOKE_EVERY := 3.0    ## Oath of Smoke Signals: Bellows/Guide Light pulse interval (s)
const SMOKE_R := 60.0        ## ...pulse radius
const SMOKE_DMG := [2.0, 3.0, 4.0]   ## ...damage by level
const SMOKE_SLOW := 0.2      ## ...slow (doesn't stack: strongest slow wins)
const SMOKE_SLOW_TIME := 1.5
const SCALD_MULT := 1.25   ## Oath of Scalding Steam: damage taken inside a Steam Vent
const SLAYER_MULT := 1.2   ## Oath of the Giant-Slayer: damage to elites
const SPARK_PER_KILL := 0.01   ## Spark: Char and firing defenses +1% attack speed per spirit banished this wave...
const TINDERBOX_BANISH := 15  ## spirits banished in one wave to unlock the Tinderbox Die
## Glow around Char for each face placed on him (aiming ring and landing pulse).
const FIRE_GLOW := {"kindle": Color("#fff0b0"), "spark": Color("#fffaf0"), "pine": Color("#e0c28e"),
	"mend": Color("#ff7a5c"), "ward": Color("#b9a8d8"), "reliquary": Color("#e8c66a")}
const RAMPART_AT := 200.0  ## Oath of the Ashen Rampart: new walls rise this far from the fire
const WARMTH_HEAL := 3.0   ## Oath of Warmth: flame at night start per owned die with Ember Mend
const DRY_KINDLING := 0.03      ## Oath of Dry Kindling: Spark cap +3% per Pine Log on Char...
const DRY_KINDLING_MAX := 0.09  ## ...up to +9%
const SPARK_CAP := 0.15        ## ...up to +15% per Spark (each Spark stacks)
## Spark rerolls one unused die, picking from the first group that has one:
## Ashes, then faces that neither attack nor slow, then slows (anything else attacks).
const SPARK_ORDER := [["ashes"], ["kindle", "pine", "mend", "reliquary", "spark", "guide", "bellows", "brazier", "votive"], ["vent", "mire", "lure", "ward"]]
## A die is a D6: a list of 6 faces. Opposite sides are i and 5 - i.
## The player starts every run with STARTING_DICE copies of the starter die.
const STARTER_DIE := ["torch", "vent", "kindle", "kindle", "vent", "torch"]
const STARTING_DICE := 3
const LOADOUT_SIZE := 3   ## dice slots on leg 1 (+1 per leg finished: Defs.dice_slots)

## Dice kinds the player can own. Opposite faces are i and 5 - i.
const DICE := {
	"ember": {"name": "Ember Die", "faces": STARTER_DIE},
	"torch": {"name": "Torchbearer Die", "faces": ["torch", "kindle", "torch", "vent", "kindle", "torch"]},
	"steam": {"name": "Boiler Die", "faces": ["vent", "kindle", "vent", "torch", "kindle", "vent"]},
	## Long-range themed die: 3 Mortar, 2 Guide Light, 1 Ashes (a blank that
	## pays for the strong faces).
	"artillery": {"name": "Artillery Die", "faces": ["mortar", "guide", "mortar", "ashes", "guide", "mortar"]},
	## Torch+ places a Torch at level 2 (or adds two levels): one die doing
	## the work of two.
	"blazing": {"name": "Blazing Die", "faces": ["torch+", "torch", "kindle", "ashes", "torch", "torch+"]},
	## Two blanks pay for three "+" faces: strong but swingy.
	## Pine Logs feed the fire: a small heal and longer Torch reach for the wave.
	"stoking": {"name": "Stoking Die", "faces": ["kindle", "pine", "kindle", "ashes", "pine", "kindle"]},
	## Two Kindle and two Pine Logs heal; a Torch and an Ashes keep it honest.
	"healing": {"name": "Healing Die", "faces": ["kindle", "pine", "torch", "kindle", "ashes", "pine"]},
	## Ashen Dice: four blanks pay for a "++" face (places a level-3 defense)
	## and a "+" face. Weak alone; built to feed the Ash Oaths.
	"ashen_torch": {"name": "Ashen Torch Die", "faces": ["torch++", "ashes", "ashes", "torch+", "ashes", "ashes"]},
	"ashen_mortar": {"name": "Ashen Mortar Die", "faces": ["mortar++", "ashes", "ashes", "mortar+", "ashes", "ashes"]},
	"ashen_vent": {"name": "Ashen Vent Die", "faces": ["vent++", "ashes", "ashes", "vent+", "ashes", "ashes"]},
	## Mason Die: Ember Walls hold spirits where the Mortars can land on them.
	"mason": {"name": "Mason Die", "faces": ["wall", "mortar", "wall+", "ashes", "mortar", "wall"]},
	"ward": {"name": "Ward Die", "faces": ["ward", "vent", "kindle", "ward", "vent", "kindle"]},
	## Stalwart Die (unlockable): Walls hold spirits in the Vents' steam while
	## the Torch and Mortar work on them. Stalls more than it kills.
	"stalwart": {"name": "Stalwart Die", "faces": ["wall", "vent", "torch", "mortar", "vent", "wall"]},
	"crazy": {"name": "Crazy Die", "faces": ["torch", "mortar", "vent", "wall", "guide", "ashes"]},
	## Wayfinder Die: Guide Lights with Torches to light and a Wall to hold the line.
	"wayfinder": {"name": "Wayfinder Die", "faces": ["guide", "torch", "guide", "wall", "torch", "ashes"]},
	"bombardment": {"name": "Bombardment Die", "faces": ["mortar+", "ashes", "vent+", "kindle", "ashes", "mortar+"]},
	## Forge Die: two Bellows to drive a patch of Torches and Vents.
	"forge": {"name": "Forge Die", "faces": ["bellows", "torch", "vent", "ashes", "torch", "bellows"]},
	## Fire Support Die: no attackers at all, only patch buffs (opposite faces match).
	"fire_support": {"name": "Fire Support Die", "faces": ["guide", "bellows", "brazier", "brazier", "bellows", "guide"]},
	## Mender's Die (unlocked by healing 200 flame): Ember Mends heal big but leave Char as he is.
	"mender": {"name": "Mender's Die", "faces": ["mend", "pine", "mend", "kindle", "torch", "ashes"]},
	## Tinderbox Die (unlocked by banishing 15 spirits in one wave): Sparks speed
	## up Char and the defenses as spirits fall; the Brazier sets those hits burning.
	"tinderbox": {"name": "Tinderbox Die", "faces": ["spark", "torch", "kindle", "brazier", "mortar", "spark"]},
	## Hearth Die (bought for 50 Essence, SHOP_DICE): a step up from the Ember Die,
	## one of everything with a Spark to speed it all up.
	"hearth": {"name": "Hearth Die", "faces": ["spark", "torch", "kindle", "pine", "mortar", "vent"]},
	## Watchman's Die (bought for 70 Essence, SHOP_DICE): hold the line. Walls and
	## steam stall spirits, an Ash Ward for the bad moments, a Torch and a Kindle.
	"watchman": {"name": "Watchman's Die", "faces": ["wall", "vent", "ward", "kindle", "torch", "wall"]},
	## Soot Die (bought for 40 Essence, SHOP_DICE): built for the Ash Oaths. Ashes
	## left showing pay out; Ash Wards catch you if that gamble goes wrong.
	"soot": {"name": "Soot Die", "faces": ["ward", "ashes", "spark", "torch", "ashes", "ward"]},
	## Ember Pit Die (bought for 40 Essence, SHOP_DICE): Torches with a Pine Log to
	## stretch them, a Cinder Spitter, and Ashes for the Ash Oaths.
	"ember_pit": {"name": "Ember Pit Die", "faces": ["torch", "ashes", "cinder", "pine", "ashes", "torch"]},
	## Scorched Die (unlocked by rolling 75 Ashes or Cinder Spitters): Spitter volleys
	## hit three spirits, and the Brazier sets every one of them smouldering.
	"scorched": {"name": "Scorched Die", "faces": ["cinder+", "brazier", "ashes", "ward", "pine", "cinder"]},
	## Woodpile Die: Pine Logs stretch Torch reach, and it brings its own Torches.
	## Merchant dice (MERCHANT_ONLY_DICE): only sold by the merchant.
	## Pedlar's Die: a little of everything, no blanks, one "+".
	"pedlar": {"name": "Pedlar's Die", "faces": ["torch+", "vent", "mortar", "guide", "pine", "kindle"]},
	## Fireside Die: all for Char and the fire. Heals, levels Char, and its Sparks reroll the rest.
	"fireside": {"name": "Fireside Die", "faces": ["kindle", "pine", "spark", "kindle", "pine", "spark"]},
	"woodpile": {"name": "Woodpile Die", "faces": ["pine", "torch", "pine", "ashes", "torch", "pine+"]},
	## Swamp dice (SWAMP_DICE): only offered at dawn after a Swamp Turnpike night.
	## Bog Die: Mire patches on the trails hold spirits for the Torches.
	"bog": {"name": "Bog Die", "faces": ["mire", "torch+", "vent", "ashes", "torch+", "mire"]},
	## Will-o'-Wisp Die: Wisp Lanterns bunch spirits up for Mortars and Braziers.
	"will_o_wisp": {"name": "Will-o'-Wisp Die", "faces": ["lure", "mortar", "brazier", "ashes", "mortar", "lure"]},
	## Bone Die: no Ashes at all, three "+" faces. Plain, raw power.
	"bone": {"name": "Bone Die", "faces": ["torch+", "mortar+", "guide", "wall", "vent+", "kindle"]},
	## Chapel dice (CHAPEL_DICE): only offered at dawn after a Sunken Chapel night.
	## Votive Die: candles that mend the fire as spirits fall near them.
	"votive": {"name": "Votive Die", "faces": ["votive", "torch+", "kindle", "ashes", "vent", "votive+"]},
	## Reliquary Die: a blessed box on the fire soaks up the first hurts of a wave.
	"reliquary": {"name": "Reliquary Die", "faces": ["reliquary", "mortar", "ward", "ashes", "torch", "reliquary+"]},
	## Pilgrim Die: heal, ward and wall; next to no attack of its own.
	"pilgrim": {"name": "Pilgrim Die", "faces": ["pine+", "ward+", "kindle", "wall", "guide", "pine"]},
	## Mist dice (MIST_DICE): only offered after banishing Moira, the Mist Mother.
	## Mistweaver Die: the core slow die.
	## Ash Die: added to the bag by the Oath of the Ash Queen (FONT_DICE: never offered at dawn).
	"ash": {"name": "Ash Die", "faces": ["ashes", "cinder", "ward", "pine", "cinder", "ashes"]},
	"mistweaver": {"name": "Mistweaver Die", "faces": ["vent", "vent+", "mire", "ward", "kindle", "ashes"]},
	## Mourner's Die: slows and heals, no damage of its own.
	"mourners": {"name": "Mourner's Die", "faces": ["vent", "vent", "ward", "ward", "mire", "pine"]},
	## Shrouding Die: Vents hold them, Mortars drop shells on them. No Ashes.
	"shrouding": {"name": "Shrouding Die", "faces": ["vent", "vent", "vent", "vent+", "mortar", "mortar"]},
}
const MIST_DICE := ["mistweaver", "mourners", "shrouding"]
## The merchant's shelves (12 dice, 12 Oaths; Commons, Uncommons and Rares
## only). The *_ONLY ones are sold nowhere else (never offered at dawn).
const MERCHANT_ONLY_DICE := ["pedlar", "fireside"]
const MERCHANT_DICE := ["torch", "blazing", "artillery", "woodpile", "healing", "mason", "ward", "wayfinder",
	"forge", "fire_support", "pedlar", "fireside"]
const MERCHANT_OATHS := ["simplicity", "warm_coals", "sturdy_stones", "roaring_forge", "bright_beacon", "deep_burns",
	"giant_slayer", "crossfire", "healthy_nights", "shifting_embers", "long_road", "fine_wares"]
## Merchant prices, paid from the run's Essence purse (Profile.purse).
const MERCHANT_DIE_PRICE := [8, 11, 14]   ## plain; one "+" face; a "++" face or two "+" faces
const MERCHANT_OATH_PRICE := {"common": 8, "uncommon": 12, "rare": 18}
const MOTH_DUST_FLAME := 15.0   ## Moth Dust costs light, not Essence ...
const MOTH_DUST_FLOOR := 50.0   ## ... and he won't sell it at this much flame or less
const MOTH_DUST_MAX := 2        ## times one die can be dusted


static func merchant_die_price(id: String) -> int:
	var extra := 0
	for f in DICE[id]["faces"]:
		extra += face_levels(f) - 1
	return MERCHANT_DIE_PRICE[mini(extra, 2)]


const LONG_ROAD_GAIN := 2.0   ## Oath of the Long Road: max flame +this at each dawn ...
const LONG_ROAD_CAP := 20.0   ## ... up to this much in all
const FONT_DICE := ["ash"]   ## dice only an Oath from the Four Fonts gives
const MIST_OATHS := ["mothers_veil", "lingering_mist", "endless_fog"]
const SWAMP_DICE := ["bog", "will_o_wisp", "bone"]
## Chapel dice (CHAPEL_DICE): only offered at dawn after a Sunken Chapel night.
const CHAPEL_DICE := ["votive", "reliquary", "pilgrim"]

## A "+" face ("torch+") acts as its base face but adds two levels at once;
## a "++" face adds three (a level-3 defense in one die).
static func base_face(f: String) -> String:
	return f.rstrip("+")
static func face_levels(f: String) -> int:
	return 1 + f.length() - f.rstrip("+").length()
## How many faces of a kind a die has, "+" faces included.
static func face_count(faces: Array, f: String) -> int:
	var n := 0
	for x in faces:
		if base_face(x) == f:
			n += 1
	return n

## Oaths: passives sworn for the rest of the run.
## "face_mods" upgrade a die face: {face: {stat: amount}}. Numbers add to a
## defense's stats; special keys (group_damage, heal, heal_chance) are read
## where that face acts. See Run.face_mod().
const OATHS := {
	"shifting_embers": {
		"rarity": "uncommon",
		"name": "Oath of Shifting Embers",
		"icon": "shift",
		"short": "Move one defense after each wave.",
		"desc": "After each wave, before the next one starts, you may move one defense to another empty tile.\n\nThe move costs 2 flame. Tap a defense to lift it, then tap a glowing tile.",
	},
	"hearth_bound": {
		"rarity": "rare",
		"name": "Hearth-Bound",
		"icon": "hearth",
		"short": "Kindle heals +4 more, but dawn heals 10 less.",
		"desc": "Char is bound to the campfire.\n\nEach Kindle die put on the fire heals 4 more flame (12 instead of 8), but dawn heals 10 less (10 instead of 20).\n\nPays off when you put plenty of Kindle dice on the fire.",
	},
	"bright_beacon": {
		"needs": ["guide"],
		"rarity": "common",
		"name": "Oath of the Bright Beacon",
		"icon": "beacon",
		"short": "Guide Light also gives the rest of its patch +1 damage.",
		"desc": "Guide Lights burn brighter.\n\nOther defenses on a Guide Light's ashy patch deal +1 damage, on top of the longer reach.",
		"face_mods": {"guide": {"group_damage": 1.0}},
	},
	"roaring_forge": {
		"needs": ["bellows"],
		"rarity": "common",
		"name": "Oath of the Roaring Forge",
		"icon": "forge",
		"short": "Each Bellows also makes Char attack 6% faster.",
		"desc": "The bellows fan the campfire too.\n\nFor each Bellows on the board, Char attacks 6% faster (up to 4 Bellows, +24%), on top of the faster attacks on its patch.",
	},
	"smouldering_wake": {
		"needs": ["brazier"],
		"rarity": "uncommon",
		"name": "Oath of the Ember Wake",
		"icon": "wake",
		"short": "A banished spirit passes its burn on.",
		"desc": "Embers find new fuel.\n\nWhen a smouldering spirit is banished, its burn jumps to the nearest spirit close by, fresh and at full strength. A burn jumps at most 3 times.",
	},
	"healing_ash": {
		"needs": ["ashes", "cinder"],
		"rarity": "common",
		"name": "Oath of the Healing Ash",
		"icon": "ash_heal",
		"short": "Unused Ashes may heal 3 flame.",
		"desc": "Even cold ashes hold a little warmth.\n\nWhen a wave starts, each Ashes die you rolled has a 50% chance to heal 3 flame.",
		"face_mods": {"ashes": {"heal": 3.0, "heal_chance": 0.5}},
	},
	"healthy_nights": {
		"rarity": "uncommon",
		"name": "Oath of Healthy Nights",
		"icon": "heart",
		"short": "Kindle and Pine Logs heal more as nights pass.",
		"desc": "The fire grows stronger the longer it burns.\n\nKindle and Pine Logs put on the fire heal +1 flame for every two nights passed (at least +1, at most +4).",
	},
	"ash_buckets": {
		"needs": ["ashes", "cinder"],
		"rarity": "common",
		"name": "Oath of Ash Buckets",
		"icon": "ash_heal",
		"short": "Each Ashes left when a wave starts heals 1.",
		"desc": "Sweep the ashes back into the fire.\n\nWhen a wave starts, each Ashes die still showing heals 1 flame.",
	},
	"banked_fire": {
		"needs": ["ashes", "cinder"],
		"rarity": "rare",
		"name": "Oath of the Banked Fire",
		"icon": "hearth",
		"short": "Each Ashes left gives +6% damage for the wave.",
		"desc": "Ash smothers the coals, and they burn hotter beneath.\n\nWhen a wave starts, each Ashes die still showing gives every defense and Char +6% damage for that wave (up to +30%).",
	},
	## Merchant Oaths (merchant_only): sold only by the merchant.
	"long_road": {
		"rarity": "common",
		"name": "Oath of the Long Road",
		"merchant_only": true,
		"icon": "heart",
		"short": "Max flame +2 at each dawn (up to +20).",
		"desc": "Every mile walked hardens the flame.\n\nAt each dawn, the fire's maximum flame rises by 2, up to +20.",
	},
	"fine_wares": {
		"rarity": "rare",
		"name": "Oath of Fine Wares",
		"merchant_only": true,
		"icon": "smith",
		"short": "Every \"+\" face works one level higher.",
		"desc": "Only the best goods, polished and true.\n\nEvery \"+\" face works one level higher: a Torch+ places a level-3 Torch, and a \"+\" on a defense already built adds three levels (still capped at level 3). Faces already at \"++\" gain nothing more on defenses.",
	},
	"simplicity": {
		"rarity": "common",
		"name": "Oath of Simplicity",
		"icon": "kindle",
		"short": "Dawn heals +3 per leg; Char fires 5% faster.",
		"desc": "Keep it simple: tend the fire, watch the dark.\n\nDawn heals +3 flame on leg 1, +6 on leg 2 and +9 on leg 3, and Char fires 5% faster.",
	},
	"warm_coals": {
		"rarity": "common",
		"name": "Oath of Warm Coals",
		"icon": "hearth",
		"short": "Ember Drops heal 7 instead of 5.",
		"desc": "The coals the spirits leave burn warmer.\n\nEach Ember Drop you tap heals 7 flame instead of 5.",
	},
	"sturdy_stones": {
		"needs": ["wall"],
		"rarity": "common",
		"name": "Oath of Sturdy Stones",
		"icon": "wall",
		"short": "Ember Walls have 25% more HP.",
		"desc": "Char lays the stones deep and tight.\n\nEmber Walls have 25% more HP (50 / 94 / 150).",
	},
	"gambler": {
		"rarity": "unique",
		"name": "Oath of the Gambler",
		"icon": "gambler",
		"short": "Unlimited rerolls; each extra one adds a spirit.",
		"desc": "Char pushes every ember into the pot.\n\nRerolls are unlimited. Every reroll after the first in a wave adds one more Wisp to that wave, and Kindles that came from a reroll heal 50% less.",
	},
	"sixth_face": {
		"rarity": "unique",
		"name": "Oath of the Sixth Face",
		"icon": "shift",
		"short": "Once per wave, choose a die's face.",
		"desc": "The dice answer to Char now.\n\nOnce per wave, pick one of your dice and choose which of its faces it shows (the Choose button by Roll).",
	},
	"urgency": {
		"rarity": "unique",
		"name": "Oath of Urgency",
		"icon": "hourglass",
		"short": "Char and defenses fire 25% faster; half the spirits are 30% faster.",
		"desc": "No time to waste. No time to rest.\n\nChar and every defense that attacks (Torches, Mortars, Steam Vents) fire 25% faster, and Char deals 10% more damage. But half the spirits move 30% faster.",
	},
	"dedication": {
		"rarity": "rare",
		"name": "Oath of Dedication",
		"icon": "devotion",
		"short": "Your most shared face gets +10% per die that has it.",
		"desc": "Char commits to one craft.\n\nThe face found on the most of tonight's dice gets +10% for each die that has it: damage (Torch, Mortar), slow (Steam Vent), healing (Kindle, Pine Log), HP (Ember Wall), reach (Guide Light), haste (Bellows) or burn (Ember Brazier). Ashes don't count; ties go to the earlier die.",
	},
	## Unique, found only at the bottom of the Old Ember Mine (mine_only: never
	## offered at dawn or in the woods' cache).
	"heart_of_the_mine": {
		"rarity": "unique",
		"mine_only": true,
		"name": "Oath of the Heart of the Mine",
		"icon": "mine_heart",
		"short": "Overflow heals raise max flame (up to +30); each Ashes showing heals 2.",
		"desc": "A heart of living ember, dug from the deep rock.\n\nHealing past max flame isn't wasted: half the overflow raises max flame (up to +30 this run). When a wave starts, each Ashes die still showing heals 2 flame.",
	},
	"immortals": {
		"rarity": "unique",
		"name": "Oath of the Immortals",
		"icon": "rune",
		"short": "Char's kills have a 33% chance to heal 5.",
		"desc": "What Char burns away feeds his flame.\n\nEach spirit Char banishes himself has a 33% chance to heal 5 flame.",
	},
	"crossfire": {
		"needs": ["mortar"],
		"rarity": "uncommon",
		"name": "Oath of Crossfire",
		"icon": "mortar",
		"short": "Mortars +1 damage; their hits scorch spirits for Torches.",
		"desc": "Lob them in, then pick them off.\n\nCinder Mortars deal +1 damage. Spirits hit by a Mortar are scorched for 2s, and Torches deal 30% more damage to scorched spirits.",
	},
	"gathered_flame": {
		"needs": ["torchbearer"],
		"rarity": "rare",
		"name": "Oath of the Gathered Flame",
		"icon": "flare",
		"short": "Torches deal +1 damage per Torchbearer Die you own.",
		"desc": "Every flame you carry feeds the others.\n\nEach Torch deals +1 damage for every Torchbearer Die in your bag (up to +3 with 3 copies).",
	},
	"decimation": {
		"needs": ["mortar"],
		"name": "Oath of Decimation",
		"rarity": "uncommon",
		"icon": "mortar",
		"short": "Mortars reach closer: -10% minimum range per Steam Vent level.",
		"desc": "Vents hold the spirits close; the Mortars learn to drop shells right on them.\n\nEach Cinder Mortar's minimum range shrinks 10% for every Steam Vent level on the map (up to 50%).",
	},
	"forest_friend": {
		"name": "Oath of the Forest Friend",
		"rarity": "rare",
		"icon": "leaf",
		"short": "A dryad wanders the trails, slowing and stinging spirits.",
		"desc": "A dryad joins the camp and wanders the trails all night.\n\nWhen she touches a spirit, vines wrap it: 2 damage and 30% slower for 2s. Each spirit can be touched once every 1.5s.",
	},
	"dawn_offerings": {
		"name": "Oath of Dawn Offerings",
		"rarity": "uncommon",
		"icon": "sunrise",
		"short": "Once each dawn, pay 5 flame and 3 Essence to reroll the offerings.",
		"desc": "The sunrise can be bargained with.\n\nOnce each dawn, you may spend 5 flame and 3 Essence to reroll the dice and Oaths still on offer.",
	},
	"steady_hands": {
		"name": "Oath of Steady Hands",
		"rarity": "uncommon",
		"icon": "hand",
		"short": "Rerolls never land on Ashes.",
		"desc": "Char's hands are steady now; nothing slips into the ashes.\n\nWhen you reroll, dice never land on an Ashes face. The first roll each wave is unchanged.",
	},
	"night_watch": {
		"name": "Oath of the Night Watch",
		"rarity": "uncommon",
		"icon": "night_watch",
		"short": "Char and defenses deal +15% damage in wave 3.",
		"desc": "Char keeps the last watch of the night, when the dark presses closest.\n\nIn wave 3 of each night, Char and every defense deal +15% damage. Stacks with the Banked Fire.",
	},
	"dry_kindling": {
		"needs": ["spark"],
		"name": "Oath of Dry Kindling",
		"rarity": "uncommon",
		"icon": "dry_kindling",
		"short": "Each Pine Log on Char raises every Spark's cap by 3% (up to +9%).",
		"desc": "Sparks catch on the logs.\n\nEach Pine Log put on Char this wave raises every Spark's cap by 3%, up to +9% (three logs), so a Spark can reach +24%.",
	},
	"warmth": {
		"needs": ["mend"],
		"name": "Oath of Warmth",
		"rarity": "common",
		"icon": "mend",
		"unlock": "mender",
		"short": "Each night starts with +3 flame per die you own with Ember Mend.",
		"desc": "The mended fire keeps a little warmth through the day.\n\nAt the start of each night, the fire heals 3 for each die you own with an Ember Mend face. Unlocked with the Mender's Die.",
	},
	"ashen_rampart": {
		"needs": ["ward"],
		"name": "Oath of the Ashen Rampart",
		"rarity": "rare",
		"icon": "wall",
		"short": "When an Ash Ward pulses, Ember Walls mend and new ones rise on bare trails.",
		"desc": "When the fire falters, the walls rise.\n\nWhen an Ash Ward pulses, every Ember Wall is mended to full, and a level-1 Ember Wall rises across each trail that has none, about 200 from the fire. Unlocked by buying the Watchman's Die.",
	},
	"ash_clouds": {
		"needs": ["ashes", "cinder"],
		"name": "Oath of Ash Clouds",
		"rarity": "uncommon",
		"icon": "ash_cloud",
		"short": "Unused Ashes slow the first spirits of a wave.",
		"desc": "Char scatters the dead ash into a choking cloud.\n\nFor each Ashes face left unused on your dice when a wave begins, one of the first spirits to enter moves 50% slower for the rest of the wave. Bosses are unaffected.",
	},
	"scalding_steam": {
		"needs": ["vent"],
		"name": "Oath of Scalding Steam",
		"rarity": "common",
		"icon": "vent",
		"short": "Spirits slowed by a Steam Vent take 25% more damage.",
		"desc": "The steam scalds as well as slows.\n\nSpirits inside a Steam Vent's cloud take 25% more damage from everything.",
	},
	"giant_slayer": {
		"name": "Oath of the Giant-Slayer",
		"rarity": "uncommon",
		"icon": "giant_slayer",
		"short": "Char and defenses deal +20% damage to elites.",
		"desc": "The bigger they are, the harder Char swings.\n\nChar and every defense deal +20% damage to elite spirits, like the Charged Wisp.",
	},
	"smoke_signals": {
		"needs": ["bellows", "guide"],
		"name": "Oath of Smoke Signals",
		"rarity": "common",
		"icon": "bellows",
		"short": "Bellows and Guide Lights puff a ring of smoke every 3s: small damage and a mild slow.",
		"desc": "The supports send up smoke.\n\nEvery 3s, each Bellows and Guide Light puffs a ring of smoke: 2 / 3 / 4 damage (by level) to spirits close by, and 20% slower for 1.5s.",
	},
	"first_light": {
		"name": "Oath of First Light",
		"rarity": "common",
		"icon": "kindle",
		"short": "In wave 1 of each night, Char and every defense deal +15% damage.",
		"desc": "Char meets the dark at full strength.\n\nIn wave 1 of each night, Char and every defense deal +15% damage. Stacks with the Night Watch and the Banked Fire.",
	},
	"masterwork": {
		"name": "Oath of Masterwork",
		"rarity": "rare",
		"icon": "giant_slayer",
		"short": "Anything at level 3 is 15% stronger: defenses, Char, and the fire's heals.",
		"desc": "Char takes pride in finished work.\n\nEvery level-3 defense gets +15% to its main stat (damage, slow, reach, haste, burn or Wall HP). While Char is at Kindle level 3, he deals +15% damage and every heal on the fire is 15% bigger.",
	},
	"deep_burns": {
		"needs": ["brazier"],
		"name": "Oath of Deep Burns",
		"rarity": "common",
		"icon": "brazier",
		"short": "Brazier burns last 50% longer.",
		"desc": "The embers sink in and keep burning.\n\nSpirits set smouldering by a Brazier burn 50% longer (4.5s instead of 3s).",
	},
	"plentiful_dawn": {
		"name": "Oath of the Plentiful Dawn",
		"rarity": "common",
		"icon": "kindle",
		"short": "Skips give +6 flame, and may earn a free reroll of that row next dawn.",
		"desc": "The sunrise rewards patience.\n\nSkipping a dawn offering gives +6 flame instead of +4, and that row has a 33% chance to come with a free Reroll button at the next dawn.",
	},
	## Mist Oaths (MIST_OATHS, mist_only): only offered after banishing Moira.
	"mothers_veil": {
		"name": "Oath of the Mother's Veil",
		"rarity": "uncommon",
		"mist_only": true,
		"icon": "vent",
		"short": "The first spirit near the fire each wave brings a mist: all spirits 25% slower for 3s.",
		"desc": "Moira's veil still hangs about the camp.\n\nThe first time each wave a spirit comes within 150 of the fire, mist rolls in: every spirit is 25% slower for 3s (stacks with other slows).",
	},
	"lingering_mist": {
		"name": "Oath of the Lingering Mist",
		"rarity": "rare",
		"mist_only": true,
		"icon": "vent",
		"short": "Steam Vent slows cling on for 2s after a spirit leaves the cloud.",
		"desc": "The steam clings like a damp shroud.\n\nA spirit that leaves a Steam Vent's cloud stays slowed by it for 2s more.",
	},
	"endless_fog": {
		"name": "Oath of the Endless Fog",
		"rarity": "unique",
		"mist_only": true,
		"icon": "vent",
		"short": "Steam Vent clouds 40% wider; Torches 15% less range.",
		"desc": "The fog never lifts now. It hides the spirits, and the camp.\n\nEvery Steam Vent's cloud reaches 40% farther. Every Torch's range is 15% shorter.",
	},
	## The Crossroads Scarecrow's own Oath (scarecrow_only): only from its bargain.
	"hollow_watcher": {
		"name": "Oath of the Hollow Watcher",
		"rarity": "unique",
		"scarecrow_only": true,
		"icon": "scarecrow",
		"short": "Spirits near the fire flee in terror, once each, but come back 10% faster.",
		"desc": "Something hollow stands watch over the camp now, and the spirits have seen it.\n\nThe first time each spirit comes into the fire's inner light, it turns and flees back up its trail for 1.5 seconds. Bosses only flinch.\n\nWhat it saw stays with it: once it turns back, it comes on 10% faster.",
	},
	## Font Oaths (FONT_OATHS, font_only): sworn only at the Four Fonts in the Forest.
	"ember_crown": {
		"name": "Oath of the Ember Crown",
		"rarity": "unique",
		"font_only": true,
		"icon": "flare",
		"short": "The first spirit to reach the fire each wave deals half.",
		"desc": "Cinderhal's crown sits on Char's fire now, and it does not yield easily.\n\nThe first spirit to reach the fire each wave deals 50% less damage.",
	},
	"practiced_eye": {
		"name": "Oath of the Practiced Eye",
		"rarity": "unique",
		"font_only": true,
		"icon": "hand",
		"short": "Char's reach grows +8% each wave of the night (up to +24%).",
		"desc": "Horace learns from every wound. So does Char.\n\nChar's reach is 8% longer in wave 1, 16% in wave 2 and 24% in wave 3. It resets each night.",
	},
	"red_altar": {
		"name": "Oath of the Red Altar",
		"rarity": "unique",
		"font_only": true,
		"icon": "altar",
		"short": "Each wave a red altar rises on a trail: while it stands, hits on the fire −15%.",
		"desc": "Robert's altars shielded a god. This one shields Char.\n\nWhen each wave starts, a small red altar rises across a random trail. Spirits stop to break it, like a weak Ember Wall. While it stands, spirits that reach the fire deal 15% less damage. Once it's broken, they deal 5% more until the wave ends.",
	},
	"ash_queen": {
		"name": "Oath of the Ash Queen",
		"rarity": "unique",
		"font_only": true,
		"icon": "ash_cloud",
		"short": "Adds an Ash Die. Char +13% damage per Ashes or Cinder Spitter (max 3).",
		"desc": "Every flake still burns. Every one remembers.\n\nAn Ash Die joins your bag (2 Ashes, 2 Cinder Spitters, an Ash Ward and a Pine Log). When a wave starts, each unplaced die showing Ashes or a Cinder Spitter, and each Cinder Spitter on the board, gives Char +13% damage for that wave (up to 3, +39%).",
	},
}
## Oaths that only reach the Dawn Offerings once unlocked (Defs.UNLOCKS).
const LOCKED_OATHS := ["dawn_offerings", "steady_hands", "ash_clouds", "gambler", "warmth", "ashen_rampart"]
## Dice that only reach the Dawn Offerings once unlocked (Defs.UNLOCKS).
const LOCKED_DICE := ["crazy", "mender", "stalwart", "tinderbox", "scorched"]
## Single dice sold in the Caravan's Dice tab: only offered at dawn once bought.
const SHOP_DICE := {
	"hearth": {"cost": 50, "desc": "A little of everything, and a Spark to speed it up."},
	"ember_pit": {"cost": 40, "desc": "Torches with a Pine Log to stretch them, and a Cinder Spitter for the close ones."},
	"soot": {"cost": 40, "desc": "Leave the Ashes showing for the Ash Oaths; the Wards catch you if it goes wrong."},
	"watchman": {"cost": 70, "desc": "Hold the line. Walls and steam stall them; a Ward for the bad moments.", "unlocks": "ashen_rampart"},
}

## Starting kits (unlock "starting_kits", from surviving night 1): before a
## run, pick one of KIT_CHOICES random kits, or keep the Default
## (STARTING_DICE Ember Dice). A kit may hold dice the player hasn't unlocked
## yet, as a taste of them. A kit with "unlock" (a UNLOCKS id) is only offered
## once that's earned; one with "cost" is bought with Essence in the Caravan's
## Dice tab (its Kits section shows once Starting Kits is unlocked). Each kit fills the
## LOADOUT_SIZE starting slots.
const KIT_CHOICES := 3
const KITS := {
	## Example kit: Mender's Die is locked until 200 flame healed.
	"hearthkeeper": {"name": "Hearthkeeper's Kit", "dice": ["mender", "healing", "ember"],
		"desc": "Keep the fire alive and let the night come to you."},
	## Walls and Vents stall spirits for the Torches; low on Kindle, so little healing.
	"stalwart": {"name": "Stalwart Kit", "dice": ["stalwart", "stalwart", "torch"],
		"desc": "Hold the line. Walls and steam keep them where the Torches can reach."},
	## Char-centred: as much Kindle as Default plus Pine Logs and Torch+, but few
	## Vents and two Ashes faces.
	"bonfire": {"name": "Bonfire Kit", "dice": ["stoking", "blazing", "ember"],
		"desc": "Stoke the fire high. Char burns bright and the Torches burn hot."},
	## Safe and steady: Default's Kindle, half its Torches, more Vents and Ash Wards.
	"warding": {"name": "Warding Set", "dice": ["ember", "steam", "ward"],
		"desc": "Slow them down and weather the night. Hard to break, slow to kill."},
	## Tile groups: stack Torches round a Bellows so the whole group fires faster.
	"forge": {"name": "Forge Kit", "dice": ["forge", "torch", "ember"],
		"desc": "Build a hot spot. Torches round a Bellows burn faster together."},
	## Unlockable (hidden): one swamp die and one chapel die. Mire holds spirits
	## by the Votive Candles, which heal the fire as they fall.
	"wayfarer": {"name": "Wayfarer's Set", "dice": ["bog", "votive", "ember"], "unlock": "wayfarers_set",
		"desc": "Hold them in the mud by the candles, and mend as they fall."},
	## Bought (60 Essence): Braziers set Torch-hit spirits smouldering.
	"ember_kit": {"name": "Ember Kit", "dice": ["fire_support", "torch", "ember"], "cost": 60,
		"desc": "Set them smouldering. Braziers make every Torch hit burn."},
	## Bought (100 Essence), the expert kit: Walls hold packs where the Mortars
	## land, but no Torches, little Kindle and lots of Ashes. Weak up close.
	"siege": {"name": "Siege Kit", "dice": ["ashen_mortar", "mason", "ward"], "cost": 100, "icon": "mortar",
		"desc": "For experienced keepers. Walls hold them out where the Mortars fall; little guards the fire up close."},
	## Unlockable: the riskiest kit. Little Kindle, lots of Ashes, big Torch rolls.
	"gambler": {"name": "Gambler's Set", "dice": ["crazy", "ember", "ashen_torch"], "unlock": "gamblers_set",
		"desc": "Roll the bones. A little of everything, and a lot of luck."},
}
const DAWN_REROLL_FLAME := 5.0   ## Oath of Dawn Offerings: reroll cost
const DAWN_REROLL_ESSENCE := 3

## Unlockables shown in the main menu's Unlocks list, grouped by "type"
## (oath, die, misc; listed in that order). Each counts a Profile stat up to
## "goal"; "ref" is the Oath or die id it unlocks. "hidden" ones stay off the
## list until earned (the route and everything that comes with it).
const UNLOCK_TYPES := [["oath", "Oaths"], ["die", "Dice"], ["misc", "Misc"], ["outfit", "Outfits"], ["route", "Routes"], ["member", "Caravan"]]
const UNLOCKS := {
	"dawn_offerings": {"type": "oath", "ref": "dawn_offerings", "stat": "dawn_skips", "goal": 10,
		"hint": "Skip 10 Dawn Offerings."},
	"crazy": {"type": "die", "ref": "crazy", "stat": "nights_won", "goal": 1,
		"hint": "Survive night 1."},
	"stalwart": {"type": "die", "ref": "stalwart", "stat": "stalwart_feats", "goal": 1,
		"hint": "Have 3 Ember Walls up in one night, or raise a Steam Vent to level 3."},
	"steady_hands": {"type": "oath", "ref": "steady_hands", "stat": "night_2_won", "goal": 1,
		"hint": "Survive night 2."},
	"ash_clouds": {"type": "oath", "ref": "ash_clouds", "stat": "ashes_rolled", "goal": 50,
		"hint": "Roll 50 Ashes."},
	"mender": {"type": "die", "ref": "mender", "stat": "flame_healed", "goal": 200,
		"hint": "Heal 200 flame across all runs."},
	"scorched": {"type": "die", "ref": "scorched", "stat": "ash_faces_rolled", "goal": 75,
		"hint": "Roll 75 Ashes or Cinder Spitters."},
	"tinderbox": {"type": "die", "ref": "tinderbox", "stat": "big_banish_waves", "goal": 1,
		"hint": "Banish 15 spirits in one wave."},
	"gambler": {"type": "oath", "ref": "gambler", "stat": "big_reroll_waves", "goal": 1,
		"hint": "Reroll 3 or more times in one wave."},
	"swamp": {"type": "route", "ref": "swamp", "stat": "routes_chosen", "goal": 10,
		"hint": "Choose 10 routes. Appears from night 5.", "hidden": true},
	"chapel": {"type": "route", "ref": "chapel", "stat": "night_11_won", "goal": 1,
		"hint": "Reach night 12. Appears from night 9.", "hidden": true},
	"paolo": {"type": "member", "ref": "priest", "stat": "chapel_nights_won", "goal": 1,
		"hint": "Survive a night in the Sunken Chapel.", "hidden": true},
	"mina": {"type": "member", "ref": "mystic", "stat": "swamp_nights_won", "goal": 1,
		"hint": "Survive a night at the Swamp Turnpike.", "hidden": true},
	"starting_kits": {"type": "misc", "ref": "starting_kits", "stat": "nights_won", "goal": 1,
		"hint": "Survive night 1."},
	"gamblers_set": {"type": "misc", "ref": "gamblers_set", "stat": "crazy_pair_nights", "goal": 1,
		"hint": "Survive a night with 2 Crazy Dice in your loadout."},
	"wayfarers_set": {"type": "misc", "ref": "wayfarers_set", "stat": "wayfarer_nights", "goal": 1,
		"hint": "Survive a night at the Swamp Turnpike and one at the Sunken Chapel.", "hidden": true},
	"history": {"type": "misc", "ref": "history", "stat": "runs_won", "goal": 1,
		"hint": "Finish a run.", "hidden": true},
	"heavy_support": {"type": "misc", "ref": "heavy_support", "stat": "night_3_won", "goal": 1,
		"hint": "Survive night 3."},
	"warden_helm": {"type": "outfit", "ref": "helm", "stat": "night_4_won", "goal": 1,
		"hint": "Survive night 4."},
	"sage_robes": {"type": "outfit", "ref": "robes", "stat": "night_8_won", "goal": 1,
		"hint": "Survive night 8."},
	"seraph_wings": {"type": "outfit", "ref": "angel", "stat": "night_12_won", "goal": 1,
		"hint": "Survive night 12 and finish a run."},
	"mist_veil": {"type": "outfit", "ref": "mist", "stat": "moira_banished", "goal": 1,
		"hint": "Banish Moira, the Mist Mother."},
}

## Caravan members: hired once with Essence (kept in Profile.members), then up
## to CARAVAN_SEATS of them ride along on a run (Run.riders, picked before
## night 1). "icon" is an Icons kind; "role" is the short tag on the card.
## Their abilities are wired up member by member (blueprint: Caravan).
const CARAVAN_SEATS := 2
const TINKER_PARTS := 3  ## Terry, the Tinker: Ashes rolled per free reroll
const LAMP_SHOTS := 8       ## Leopold, the Lamplighter: shots per ring
const LAMP_EVERY := 4.0     ## seconds between rings
const LAMP_DAMAGE := 1.0    ## each shot's damage, as a share of Char's
const LAMP_RANGE := 0.75    ## reach, as a share of the farthest trail start
const LAMP_TURN := PI / 8.0 ## the ring turns this much each volley
const SMITH_FACES := ["torch", "vent", "mortar", "wall", "cinder"]   ## Simon, the Smith: faces he can forge a "+" onto
const HOUND_SCARES := 1   ## Hella, the Caravan Hound: Wisps she scares off each wave
const PRIEST_RITES := 0.3   ## Paolo, the Priest: Last Rites relight Char to this share of max flame
const COOK_HEAL := 5.0   ## Carson, the Cook: his own heal at each dawn
const MYSTIC_REACH := 250.0   ## Mina, the Swamp Mystic: her node is at most this far from the fire
const MYSTIC_TRAIL := 90.0    ## ... and this close to a trail
## The "Fezziwig Adjustment" line on each member's card (shown once he's hired).
const FLIER_ADJUST := {
	"cook": "+8 flame at each dawn.",
	"tinker": "A free reroll every 2 parts.",
	"cat": "Also points to the next-busiest lane, when one stands out.",
	"hound": "Scares off 2 Wisps each wave.",
	"lamplighter": "A ring every 3 seconds.",
	"smith": "Forges 2 faces.",
	"priest": "Relights Char to 45%.",
	"mystic": "Her vent works at level 2.",
}
## Fezziwig, the Friendly Flier: a light boost to Char, and a bigger one to
## whoever rides beside him.
const FLIER_DAMAGE := 0.07       ## Char's damage
const FLIER_RANGE := 0.07        ## Char's range
const FLIER_MYSTIC_LEVEL := 2    ## Mina: her vent works at this level
const FLIER_COOK_HEAL := 8.0     ## Carson's dawn broth
const FLIER_TINKER_PARTS := 2    ## Terry: parts per free reroll
const FLIER_HOUND_SCARES := 2    ## Hella: Wisps scared off each wave
const FLIER_LAMP_EVERY := 3.0    ## Leopold: seconds between rings
const FLIER_SMITH_FACES := 2     ## Simon: faces forged
const FLIER_PRIEST_RITES := 0.45 ## Paolo: Last Rites relight to this share
## Caravan bonds: two riders who share a tag get its bonus (Fezziwig has none).
## Tags show on every card; a bond's bonus reads "???" until it first fires.
const TAGS := {
	"hearth": {"name": "Hearth", "color": Color("#ffb05a"), "bonus": "+3 flame at each dawn."},
	"work": {"name": "Work", "color": Color("#d8c08a"), "bonus": "Up to 1 unused reroll carries into the next wave (then it's gone)."},
	"forge": {"name": "Forge", "color": Color("#e0805a"), "bonus": "+1 reroll each wave."},
	"watch": {"name": "Watch", "color": Color("#b8c8ff"), "bonus": "The first Wisp each wave moves 30% slower for 3 seconds."},
	"wild": {"name": "Wild", "color": Color("#8fcf6a"), "bonus": "Each wave, a Bramble Patch sprouts on an empty node by a trail and pricks spirits passing by."},
	"spirit": {"name": "Spirit", "color": Color("#c8a8f0"), "bonus": "+5% damage to bosses."},
}
const MEMBER_TAGS := {
	"cook": ["hearth", "work"], "smith": ["hearth", "forge"], "hound": ["watch", "wild"],
	"priest": ["hearth", "spirit"], "tinker": ["forge", "work"], "lamplighter": ["watch", "work"],
	"mystic": ["spirit", "wild"], "cat": ["watch", "spirit"],
}
const BOND_HEARTH := 3.0      ## Hearth: flame at each dawn
const BOND_WORK_CARRY := 1    ## Work: unused rerolls carried into the next wave
const BOND_FORGE := 1         ## Forge: rerolls each wave
const BOND_WATCH_SLOW := 0.3  ## Watch: the first Wisp of each wave ...
const BOND_WATCH_TIME := 3.0  ## ... for this long
const BOND_SPIRIT := 1.05     ## Spirit: damage to bosses
const BRAMBLE_R := 62.0       ## Wild: the Bramble Patch's reach
const BRAMBLE_TRAIL := 50.0   ## ... on a node at most this far from a trail
const BRAMBLE_DMG := 1.0      ## ... damage per prick
const BRAMBLE_EVERY := 0.5    ## ... seconds between pricks
const CARAVAN := {
	"cook": {"name": "Carson, the Cook", "role": "Sustain", "icon": "cook", "cost": 30,
		"desc": "Serves a hot broth at each dawn: +5 flame."},
	"tinker": {"name": "Terry, the Tinker", "role": "Dice", "icon": "tinker", "cost": 40,
		"desc": "Keeps a part from every Ashes you roll. Every 3 parts make a free reroll next wave."},
	"cat": {"name": "Carl, the Caravan Cat", "role": "Information", "icon": "cat", "cost": 50,
		"desc": "His ears point to the lane the most Wisps will come down each wave."},
	"hound": {"name": "Hella, the Caravan Hound", "role": "Defense", "icon": "hound", "cost": 70,
		"desc": "Scares off the first Wisp to reach the fire each wave, back to the start of a random lane. Bosses ignore her."},
	"lamplighter": {"name": "Leopold, the Lamplighter", "role": "Synergy", "icon": "guide", "cost": 90,
		"desc": "A Lit Lamp beside Char fires a ring of 8 white shots every few seconds."},
	"smith": {"name": "Simon, the Smith", "role": "Power", "icon": "smith", "cost": 120,
		"desc": "Forges one random face on one of your dice into its \"+\" version for the run."},
	## Hidden until his unlock (survive a night in the Sunken Chapel), then for hire.
	"priest": {"name": "Paolo, the Priest", "role": "Rescue", "icon": "censer", "cost": 120, "unlock": "paolo",
		"desc": "Last Rites: once per run, when Char's flame would go out, Paolo relights it to 30%."},
	"flier": {"name": "Fezziwig, the Friendly Flier", "role": "Support", "icon": "moth", "cost": 100,
		"desc": "Good Cheer: Char deals +7% damage with +7% range, and whoever rides beside Fezziwig does their job better."},
	## Hidden until her unlock (survive a night at the Swamp Turnpike), then for hire.
	"mystic": {"name": "Mina, the Swamp Mystic", "role": "Control", "icon": "mystic", "cost": 120, "unlock": "mina",
		"desc": "Sits by a node near the fire and breathes swamp mist over it: it works as a Steam Vent all night, and you can still build on it."},
}

## Char's outfits (Caravan > Wardrobe). "swap" recolours the Char SVGs
## (old hex -> new hex, all at once); "bolt" is [core, outer] of his flame bolts.
const FLAME_HEX := ["#fff3c4", "#fffbe8", "#ffd27a", "#ffb238", "#ffa64a", "#ff9a3c", "#ff7a2a", "#ff6a1f", "#d8341c"]
const ARMOR_HEX := ["#857f8f", "#5e5967", "#4a4752", "#2f2d34", "#222027", "#151319"]
const OutfitArt := preload("res://scripts/game/art/outfit_art.gd")
const OUTFITS := {
	"ember": {"name": "Ember Knight", "cost": 0, "desc": "Char as the fire first made him.",
		"flame": [], "armor": [], "bolt": ["#fff3c4", "#ffb238"]},
	"crimson": {"name": "Crimson Knight", "cost": 60, "desc": "A redder, angrier flame over burnished armor.",
		"flame": ["#ffd8b8", "#ffeadc", "#ffa07a", "#ff6a3a", "#ff5a36", "#ff5030", "#e8341e", "#e02a1a", "#a8101a"],
		"armor": ["#aaa3b4", "#827c8c", "#6c6676", "#4d4a55", "#3a3740", "#26242b"],
		"bolt": ["#ffd8b8", "#ff5a36"]},
	"azure": {"name": "Azure Knight", "cost": 90, "desc": "A cold blue flame in blackened armor.",
		"flame": ["#e4f4ff", "#f4fbff", "#a8e0ff", "#6cc8ff", "#58b8ff", "#4aa8ff", "#2f80f0", "#2a76e8", "#1a4fc0"],
		"armor": ["#5c5766", "#3e3a46", "#302e36", "#1b1a20", "#121116", "#08070a"],
		"bolt": ["#e4f4ff", "#58b8ff"]},
	"verdant": {"name": "Verdant Knight", "cost": 110, "desc": "A green woodfire flame in moss-dark bronze, a tattered leather cloth, a satchel and a vine wound round one arm.",
		"flame": ["#effff0", "#f8fff8", "#b8f5a8", "#7ee070", "#6ad860", "#5ccc52", "#38a83a", "#2f9c34", "#17682a"],
		"armor": ["#a39a78", "#7c7458", "#655e46", "#47412f", "#332e21", "#211d14"],
		"swap": {'<g class=""><clipPath id="clothClip">': '<g class="" display="none"><clipPath id="clothClip">',
			'stroke="url(#fBrass)" stroke-width="3"/><line x1="100" y1="189" x2="100" y2="199" stroke="#c9a24a"': 'stroke="none" stroke-width="3"/><line x1="100" y1="189" x2="100" y2="199" stroke="none"'},
		"bolt": ["#effff0", "#6ad860"]},
	"silver": {"name": "Silver Knight", "cost": 140, "desc": "A white-hot flame in polished silver.",
		"flame": ["#ffffff", "#ffffff", "#ffffff", "#f2f4ff", "#e8ecff", "#dfe6ff", "#c4cce8", "#c0c8e8", "#98a0c0"],
		"armor": ["#f6f8fb", "#dde2e9", "#b8bec8", "#9aa1ad", "#6a707c", "#4c515c"],
		"bolt": ["#ffffff", "#dfe6ff"]},
	"helm": {"name": "Pyre Warden", "cost": 160, "unlock": "warden_helm",
		"desc": "A great helm in dark iron, trimmed gold and red. Fire pours from the eye slits.",
		"flame": [], "armor": ["#5c5766", "#3e3a46", "#302e36", "#1b1a20", "#121116", "#08070a"],
		"swap": {"#eaa868": "#ffe08a", "#b5652b": "#d4a530", "#5e2c10": "#7a5a1e", "#f4efe6": "#2a2428",
			'fill="url(#flameO)"': 'fill="none"', 'fill="url(#flameM)"': 'fill="none"'},
		"bolt": ["#fff3c4", "#ff7a2a"]},
	"robes": {"name": "Hearth Sage", "cost": 160, "unlock": "sage_robes",
		"desc": "White robes with a gold key hem, a blue mantle and a laurel wreath.",
		"flame": [], "armor": ["#f0c987", "#c8924a", "#b07e3c", "#8a5a26", "#5e3a16", "#3a220c"],
		"swap": {}, "bolt": ["#fffbe8", "#ffd27a"]},
	"mist": {"name": "Mistwalker", "cost": 180, "unlock": "mist_veil",
		"desc": "A pale ghost-flame, a flowing cloak of mist-grey wool, and a little Mist Wisp for company.",
		"flame": ["#ffffff", "#f6f8ff", "#dfe4f8", "#c4cdf0", "#b4bfea", "#a6b2e4", "#8290cc", "#7886c4", "#4c5690"],
		"armor": ["#d4dbe8", "#a9b3c6", "#8c96aa", "#66708a", "#4c5570", "#343b52"],
		"swap": {'<g class=""><clipPath id="clothClip">': '<g class="" display="none"><clipPath id="clothClip">',
			'stroke="url(#fBrass)" stroke-width="3"/><line x1="100" y1="189" x2="100" y2="199" stroke="#c9a24a"': 'stroke="none" stroke-width="3"/><line x1="100" y1="189" x2="100" y2="199" stroke="none"'},
		"bolt": ["#ffffff", "#b4bfea"]},
	"angel": {"name": "Seraph Knight", "cost": 220, "unlock": "seraph_wings", "wide": true,
		"desc": "Gleaming armor and white wings whose feathers burn at the tips.",
		"flame": [], "armor": ["#ffffff", "#e8ecf2", "#cdd3dc", "#aab1bd", "#7c8390", "#5a606c"],
		"swap": {"#eaa868": "#fff0b0", "#b5652b": "#e0b040", "#5e2c10": "#8a6420", "#c8262b": "#e0b040"},
		"bolt": ["#fffbe8", "#ffc14a"]},
}


## Char's SVG with an outfit's colours swapped in.
## rigged: leave out parts char_unit.gd draws and moves itself (the wings).
static func outfit_svg(svg: String, id: String, rigged := false) -> String:
	var o: Dictionary = OUTFITS.get(id, OUTFITS["ember"])
	var pairs := []
	for k in o.get("swap", {}):
		pairs.append([k, o["swap"][k]])
	for i in o["flame"].size():
		pairs.append([FLAME_HEX[i], o["flame"][i]])
	for i in o["armor"].size():
		pairs.append([ARMOR_HEX[i], o["armor"][i]])
	for i in pairs.size():
		svg = svg.replace(pairs[i][0], "@%d@" % i)
	for i in pairs.size():
		svg = svg.replace("@%d@" % i, pairs[i][1])
	var back: String = (OutfitArt.RIGGED if rigged and OutfitArt.RIGGED.has(id) else OutfitArt.UNDERLAYS).get(id, "")
	if back != "":
		var at := svg.find("</defs>") + 7
		svg = svg.substr(0, at) + back + svg.substr(at)
	if o.get("wide", false):   # 60 more each side, for wings; still centred on x = 100
		svg = svg.replace('width="160" height="252" viewBox="20 0 160 252"', 'width="280" height="252" viewBox="-40 0 280 252"')
	var extra: String = (OutfitArt.RIGGED_OVER if rigged and OutfitArt.RIGGED_OVER.has(id) else OutfitArt.OVERLAYS).get(id, "")
	if extra != "":
		var at := svg.rfind("</svg>")
		svg = svg.substr(0, at) + extra + svg.substr(at)
	return svg


## Whether an outfit can be bought yet (some wait on a Milestone).
static func outfit_open(id: String, unlocked: Array) -> bool:
	return not OUTFITS[id].has("unlock") or OUTFITS[id]["unlock"] in unlocked

const GATHERED_FLAME_DIE := "torch"   ## the die Gathered Flame counts
const HEALTHY_NIGHTS_MAX := 4.0  ## Oath of Healthy Nights: cap on the bonus heal
const ASH_BUCKET_HEAL := 1.0     ## Oath of Ash Buckets: flame per unused Ashes
const BANKED_PER_ASH := 0.06     ## Oath of the Banked Fire: + damage per unused Ashes
const BANKED_CAP := 0.30
const NIGHT_WATCH := 0.15   ## Oath of the Night Watch: + damage in wave 3
const OATH_UNFIT_WEIGHT := 0.5   ## offer weight of an Oath whose faces you don't own
const DEEP_BURN := 1.5     ## Oath of Deep Burns: Brazier burn duration ×
const FIRST_LIGHT := 0.15   ## Oath of First Light: + damage in wave 1
const MASTERWORK := 0.15    ## Oath of Masterwork: level-3 defenses, Char at Kindle 3, and fire heals then
const SIMPLICITY_DAWN := 3.0     ## Oath of Simplicity: + dawn heal per leg number
const SIMPLICITY_RATE := 1.05    ## ... and Char's fire rate
## Ember Wall, levels 1..3: hp, and burn damage per second to spirits held at it.
const WALL := [{"hp": 40.0, "burn": 2.0}, {"hp": 75.0, "burn": 3.0}, {"hp": 120.0, "burn": 4.5}]
const WALL_BLOCK := 22.0         ## spirits stop this close to a wall
const WALL_CHEW := 0.5           ## wall hp lost per second = spirit damage x this
const WALL_MIN_R := 130.0        ## walls go on trails between these distances from the fire
const WALL_MAX_R := 460.0
const WALL_GAP := 60.0           ## min distance between walls
## Mire (a trail face like the Wall): a mud patch of radius "r"; spirits that
## wade through it are slowed by "slow" for "t" seconds. Lasts the night.
const MIRE := [
	{"r": 42.0, "slow": 0.4, "t": 2.5},
	{"r": 50.0, "slow": 0.48, "t": 3.0},
	{"r": 58.0, "slow": 0.55, "t": 3.5},
]
const LURE_GAP := 40.0   ## Wisp Lantern: a spirit this far behind makes the one ahead slow
const WARM_COALS_BONUS := 2.0    ## Oath of Warm Coals: + Ember Drop heal
const STURDY_WALL := 1.25        ## Oath of Sturdy Stones: Ember Wall hp x
const IMMORTAL_CHANCE := 0.33    ## Oath of the Immortals: chance a Char kill heals
const IMMORTAL_HEAL := 5.0
const CROSSFIRE_MORTAR := 1.0    ## Oath of Crossfire: + Mortar damage
const CROSSFIRE_SCORCH := 2.0    ## ... seconds a Mortar hit scorches a spirit
const CROSSFIRE_TORCH := 1.3     ## ... Torch damage x vs scorched spirits
const PINE_HEAL := 3.0           ## Pine Log: flame healed
const PINE_TORCH_RANGE := 0.10   ## Pine Log: + Torch range per log this wave (stacks)
## Forest Friend's dryad (scripts/game/battle/dryad.gd).
const DRYAD_SPEED := 40.0       ## world units/s (a Wisp is 48)
const DRYAD_REACH := 30.0       ## touch distance
const DRYAD_DAMAGE := 2.0
const DRYAD_SLOW := 0.3
const DRYAD_SLOW_TIME := 2.0
const DRYAD_TOUCH_CD := 1.5     ## per spirit
const DECIMATION_PER_VENT := 0.10   ## Mortar min range cut per Steam Vent level
const DECIMATION_CAP := 0.5         ## at most this much of the min range is cut
const SHIFT_COST := 2.0

## Lull rewards: picked just before wave 3 of every night (not the fog ambush).
## Each lull offers LULL_QUICK quick-use rewards (tonight only) and 1 permanent
## one (rest of the run). Permanent rewards stack up to PERK_CAP picks each
## (PERK_CAPS overrides that for the strongest).
const LULL_QUICK := 2
const PERK_CAP := 3
const PERK_CAPS := {"steady_hand": 1, "deep_embers": 2, "hearthstones": 2}


static func perk_cap(id: String) -> int:
	return int(PERK_CAPS.get(id, PERK_CAP))
const LULL_HEAL := 15.0          ## Second Wind
const LULL_REROLLS := 2          ## Spare Luck
const STOKE_RATE := 1.25         ## Stoke: defenses fire this much faster
const DEEP_EMBERS_FLAME := 10.0  ## Deep Embers: +max flame, and heals the same
const HEARTHSTONE_HEAL := 5.0    ## Hearthstones: + dawn heal per pick
## Hone: what one pick adds to a defense kind's stats. Add new damage faces here.
const HONE := {
	"torch": {"damage": 1.0},
	"mortar": {"damage": 1.0},
	"vent": {"slow": 0.1},
}
const WARD_AT := 0.5       ## Ash Ward pulses when the fire falls to this share of max flame
const WARD_SLOW := 0.5     ## multiplies with other slows
const WARD_TIME := 3.0
const WARD_EXTRA := 1.5    ## seconds per extra Ash Ward on the fire that wave
const URGENCY_RATE := 1.25     ## Oath of Urgency: Char and firing defenses
const URGENCY_DAMAGE := 1.1    ## ...Char damage
const URGENCY_SHARE := 0.5     ## ...share of spirits sped up
const URGENCY_SPEED := 1.3
const ASH_CLOUD_SLOW := 0.5
const DEDICATION_PER_DIE := 0.10   ## Oath of Dedication
const COMEBACK_AT := 0.3    ## below this share of max flame...
const COMEBACK_RATE := 1.3  ## ...Char fires this much faster
const MIN_SPEED := 0.2     ## spirits never drop below this share of their speed
const SLOW_CAP := 0.5   ## no defense slows spirits more than this (honed Vents)
const QUICK_REWARDS := {
	"second_wind": {"name": "Second Wind", "desc": "Heal 15 flame now."},
	"spare_luck": {"name": "Spare Luck", "desc": "+2 rerolls for wave 3."},
	"stoke": {"name": "Stoke", "desc": "Your defenses fire 25% faster in wave 3."},
	"adjustment": {"name": "Adjustment", "desc": "Move one defense to another open tile, for free."},
	"heavy_support": {"name": "Heavy Support Fire", "icon": "mortar",
		"desc": "Wave 3: Char lobs mortar shots. +50% damage, a blast and double range, but slower shots."},
}
## Misc unlocks that aren't Quick Rewards: what the Unlocks list shows for them.
const MISC_UNLOCKS := {
	"starting_kits": {"name": "Starting Kits", "icon": "hearth",
		"desc": "Before a run, pick one of three starting dice sets, or keep the Default."},
	"gamblers_set": {"name": "Gambler's Set", "icon": "gambler",
		"desc": "A starting kit: Crazy Die, Ember Die, Ashen Torch Die."},
	"wayfarers_set": {"name": "Wayfarer's Set", "icon": "votive",
		"desc": "A starting kit: Bog Die, Votive Die, Ember Die."},
	"history": {"name": "History", "icon": "hearth",
		"desc": "A History page on the main menu: your last runs, your bests and a bestiary."},
}

## History (main menu, unlocked by finishing a run): how many runs are kept
## one by one (older ones only live on in the lifetime totals).
const HISTORY_RUNS := 10
## The Enemies tab of the bestiary, in order: what each spirit does and a line
## of lore. An entry fills in once that spirit has been banished.
const BESTIARY := {
	"wisp": {"name": "Wisp", "where": "Every camp",
		"does": "Drifts down a trail and gnaws at the fire.",
		"lore": "Cold and curious, they come for any light left burning.",
		"lore2": "Some say each one was a candle someone forgot to blow out."},
	"mist_wisp": {"name": "Mist Wisp", "where": "Every camp",
		"does": "Quick. While it is near, its chill slows Char's attacks.",
		"lore": "Where it passes, breath fogs and fingers stiffen.",
		"lore2": "Old drovers wrap their lanterns in wool when the mist comes in."},
	"mud_wisp": {"name": "Mud Wisp", "where": "Swamp Turnpike",
		"does": "Slow. May drag itself back out of the mud once, slower still. Pays Essence.",
		"lore": "The swamp keeps what it takes, and gives it back worse.",
		"lore2": "Ferrymen won't cross the Turnpike after dark. They've seen what climbs out."},
	"bellringer": {"name": "Bellringer", "where": "Sunken Chapel",
		"does": "Tolls every few seconds, hastening the spirits around it. Pays Essence.",
		"lore": "Once it called the faithful to prayer. Now it calls the dark.",
		"lore2": "Its bell has no clapper. Nobody knows what it strikes."},
	"trickster_wisp": {"name": "Trickster Wisp", "where": "From night 2, on lanes with a gate",
		"does": "Weak. Stops at each gate it reaches and flips it. Tap the gate to flip it back.",
		"lore": "It laughs at locks, and louder at the people who build them.",
		"lore2": "Carters swear the bells on its hat ring a beat before the latch lifts."},
	"gnawing_wisp": {"name": "Gnawing Wisp", "where": "From leg 2",
		"does": "Chews the first defense it passes close to; it can't fire meanwhile. Tap the defense to Shoo it (3 flame).",
		"lore": "It can't reach the fire, so it eats what guards it.",
		"lore2": "Smiths find its tooth marks in iron by morning, still warm."},
	"glitchy_wisp": {"name": "Glitchy Wisp", "where": "Leg 3",
		"does": "Slow, but hits the fire hard. Stops to shimmer twice. Tap it to send it one lane clockwise.",
		"lore": "It flickers like something that was never meant to be here.",
		"lore2": "Look too long and the night itself seems to skip a beat."},
	"scarecrow": {"name": "The Crossroads Scarecrow", "where": "Comes down off its post if you take its coat", "elite": true,
		"does": "Elite. Never rushes the fire: it stalks in, plants itself at the edge of the light, and while it stands there every defense near it fires 30% slower. Then it lurches closer. +1 Essence when banished.",
		"lore": "It was put up to keep the crows off. Nobody remembers who put it up, or what it was really keeping in.",
		"lore2": "Farmers say it only ever moves when you blink."},
	"charged_wisp": {"name": "Charged Wisp", "where": "Wave 3", "elite": true,
		"does": "Tough. Zaps the fire from range until it is banished.",
		"lore": "It hums like a storm that hasn't decided where to land.",
		"lore2": "It only comes late in the night, when the fire is tired."},
	"sun_ray": {"name": "Midnight Sun Ray", "where": "Called up by Helio",
		"does": "Tiny and very fast.",
		"lore": "A splinter of a sun that should not rise.",
		"lore2": "They burn out by dawn, and Helio never mourns them."},
	"crown_guard": {"name": "Crown Guard", "where": "Walks with Cinderhal",
		"does": "Circles the Ember King, and marches on the fire when his Coronation starts.",
		"lore": "Sworn to a king of cinders, they never leave his side.",
		"lore2": "Each guard was a courtier who swore an oath too binding to break."},
	"phantom_wisp": {"name": "Phantom Wisp", "where": "Raised by Frederick",
		"does": "Races through the Phantom's fog.",
		"lore": "Half there, half memory, all hunger.",
		"lore2": "Frederick's wisps remember being people. They just can't remember who."},
	"ash_wisp": {"name": "Ash Wisp", "where": "Shed by Ana",
		"does": "Small and quick. Scatters onto the lanes beside the Queen of Ash.",
		"lore": "Grey flakes that forgot to stop burning.",
		"lore2": "Ana does not command them. They simply fall from her, the way ash falls from any fire."},
}
## Bestiary milestones: banish this many of one spirit for bronze, silver and
## gold (the entry's frame takes the colour; silver reveals a second line of lore).
const BESTIARY_TIERS := [10, 100, 500]
const BOSS_TIERS := [2, 5, 10]
const TIER_NAMES := ["Bronze", "Silver", "Gold"]
const TIER_COLORS := [Color("#c07a43"), Color("#c9d1dc"), Color("#ffcf4a")]
## Bestiary rewards: Essence for the first banish of each entry, and for
## filling a whole tab.
const FIRST_BANISH_ESSENCE := 5
const FIRST_BOSS_ESSENCE := 20
const ENEMIES_DONE_ESSENCE := 50
const BOSSES_DONE_ESSENCE := 100
## Bosses' second line of lore (revealed at silver).
const BOSS_LORE2 := {
	"dark_wisp": "He isn't cruel. He simply doesn't understand why anyone would want the light.",
	"helio": "Every summer solstice, the shadows on the old road point the wrong way.",
	"sierra": "Her dives are always aimed at the brightest thing she can see.",
	"phantom": "Frederick was a lamplighter. He still walks his old route.",
	"lantern_thief": "His coat clinks when he runs. Dozens of stolen flames, all still lit.",
	"boris": "The buckler was a church door once. He didn't ask.",
	"ember_king": "His crown is made of the embers of every camp he snuffed out.",
	"horace": "He keeps a ledger of every blow he's taken, in a hand nobody can read.",
	"robert": "He was worshipped once, for a little while. He has never forgiven anyone for stopping.",
	"sheldon": "He has never missed. He has also never stayed awake for a seventh shot.",
	"monty": "Miners say the ground hums before he breaks it. They say it with dirt still in their teeth.",
	"moira": "She lost her little ones to the fog long ago. Now she walks it, and gathers up every one she finds.",
	"ana": "She was the hearth of a great hall once. When it burned, she stayed to mourn it, and became what was left.",
}
## The Bosses tab: a line of lore each (what they do comes from their "brief").
const BOSS_LORE := {
	"dark_wisp": "Where Carl drifts, even fire forgets how to shine.",
	"helio": "A sun that rises at midnight, and burns all the same.",
	"sierra": "She catches the last light of day and keeps it for herself.",
	"phantom": "He never reaches the fire. He doesn't need to.",
	"lantern_thief": "Every lamp on the old road is missing. He knows where they went.",
	"boris": "Behind the buckler, something big and very patient.",
	"ember_king": "Cinderhal was a fire once, too. He wants his crown back.",
	"horace": "He learns from every wound. Never hit him the same way twice.",
	"robert": "His altars still remember his name. Break them, and he bleeds.",
	"sheldon": "Far out on the road, a crossbow creaks, and somebody yawns.",
	"monty": "He doesn't knock. He comes up through the floor.",
	"ana": "Every flake that falls from her still burns. Every one remembers.",
	"moira": "Travellers who hear her weeping are told never to answer. Most of them answer anyway.",
}
## Heavy Support Fire (unlockable lull reward): Char's wave-3 shots become mortar lobs.
const LOCKED_QUICK := ["heavy_support"]
const HEAVY_DAMAGE := 1.5
const HEAVY_RATE := 0.6
const HEAVY_RANGE := 2.0
const HEAVY_SPLASH := 50.0
const PERKS := {
	"hone": {"name": "Hone", "desc": "%s: %s for the rest of the run."},
	"steady_hand": {"name": "Steady Hand", "desc": "+1 reroll every wave for the rest of the run. Once per run."},
	"deep_embers": {"name": "Deep Embers", "desc": "+10 max flame, and heal 10. Up to twice per run."},
	"hearthstones": {"name": "Hearthstones", "desc": "Dawn heals 5 more for the rest of the run. Up to twice per run."},
}


## Text for a Hone pick on one defense kind, e.g. "+1 damage".
static func hone_text(kind: String) -> String:
	var parts := []
	for stat in HONE[kind]:
		var v: float = HONE[kind][stat]
		parts.append("+%d%% slow" % roundi(v * 100) if stat == "slow" else "+%s %s" % [str(v).trim_suffix(".0"), stat])
	return ", ".join(parts)


## One lull's offer: LULL_QUICK quick rewards + 1 permanent, as
## {"type": "quick"|"perk", "id": ..., "kind": defense kind for Hone}.
## quick_ok filters quick ids (Adjustment needs a defense and an open tile);
## hone_kinds are the defense kinds on the board that Hone can still improve.
static func lull_offer(rng: RandomNumberGenerator, perks: Dictionary, quick_ok: Array, hone_kinds: Array) -> Array:
	var quick := quick_ok.duplicate()
	var out := []
	while out.size() < LULL_QUICK and not quick.is_empty():
		out.append({"type": "quick", "id": quick.pop_at(rng.randi() % quick.size())})
	var perm := []
	for id in PERKS:
		if id == "hone":
			for k in hone_kinds:
				if int(perks.get("hone_" + k, 0)) < PERK_CAP:
					perm.append({"type": "perk", "id": "hone", "kind": k})
		elif int(perks.get(id, 0)) < perk_cap(id):
			perm.append({"type": "perk", "id": id})
	if not perm.is_empty():
		out.append(perm[rng.randi() % perm.size()])
	return out
const HEARTH_KINDLE_BONUS := 4.0
const HEARTH_DAWN_PENALTY := 10.0



const MAX_DIE_COPIES := 3   ## a die kind leaves the offerings once owned this many times


## Up to three different Dawn Offerings: {"type": "die"|"oath", "id": ...}.
## Dice owned MAX_DIE_COPIES times and Oaths already sworn are left out.
## Dawn: two dice and two Oaths are offered; the player takes one of each, or
## skips either for SKIP_FLAME flame.
const DAWN_DICE := 2
const DAWN_OATHS := 2
const SKIP_FLAME := 4.0
const PLENTY_SKIP_FLAME := 6.0   ## Oath of the Plentiful Dawn: flame per skip
const PLENTY_REROLL_CHANCE := 0.33   ## ...chance a skipped row gets a free reroll next dawn
## Oath rarity. Weights are used from the third dawn on; the first dawn offers
## Commons only, the second Commons and Uncommons. A Unique can still slip into
## those early dawns with UNIQUE_EARLY_CHANCE, for the odd god run.
const RARITY := {
	"common": {"name": "Common", "color": Color("#ffffff"), "weight": 55},
	"uncommon": {"name": "Uncommon", "color": Color("#8fd17f"), "weight": 28},
	"rare": {"name": "Rare", "color": Color("#7fb2ff"), "weight": 14},
	"unique": {"name": "Unique", "color": Color("#ff7ad9"), "weight": 3},
}
const RARITY_ORDER := ["common", "uncommon", "rare", "unique"]
const UNIQUE_EARLY_CHANCE := 0.02

## Faces the Scarecrow's coat can stitch onto a die: the base faces of every
## die kind the player could be offered at dawn, never Ashes or Cinder.
static func stitch_faces() -> Array:
	var out := []
	for id in DICE:
		if not id in SWAMP_DICE and not id in CHAPEL_DICE and not id in MIST_DICE and not id in FONT_DICE and not id in MERCHANT_ONLY_DICE \
				and (not id in LOCKED_DICE or Profile.is_unlocked(id)) and (not SHOP_DICE.has(id) or id in Profile.dice_bought):
			for f in DICE[id]["faces"]:
				var b := base_face(f)
				if not b in out and not b in ASH_FACES:
					out.append(b)
	return out

## Up to DAWN_DICE die kinds, leaving out any owned MAX_DIE_COPIES times.
static func dawn_dice(rng: RandomNumberGenerator, dice_owned: Array, n: int = DAWN_DICE) -> Array:
	var kinds := []   # dusted and charred dice count as their kind, a fused one as both of its
	for x in dice_owned:
		kinds.append(str(x).get_slice("~", 0))
		if Run.fused.has(x):
			kinds.append(Run.fused[x]["other"])
	dice_owned = kinds
	var pool := []
	for id in DICE:
		if dice_owned.count(id) < MAX_DIE_COPIES and not id in SWAMP_DICE and not id in CHAPEL_DICE and not id in MIST_DICE and not id in FONT_DICE and not id in MERCHANT_ONLY_DICE and (not id in LOCKED_DICE or Profile.is_unlocked(id)) and (not SHOP_DICE.has(id) or id in Profile.dice_bought):
			pool.append(id)
	var out := []
	while out.size() < n and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out

## Dawn after a Swamp Turnpike night: one swamp die (SWAMP_DICE) and one from
## the normal pool.
static func swamp_dawn_dice(rng: RandomNumberGenerator, dice_owned: Array, own: Array = SWAMP_DICE) -> Array:
	var bog := own.filter(func(id): return Run.copies(id) < MAX_DIE_COPIES)
	var out := []
	if not bog.is_empty():
		out.append(bog[rng.randi() % bog.size()])
	var rest := dawn_dice(rng, dice_owned)
	if not rest.is_empty():
		out.append(rest[0])
	return out

## Up to DAWN_OATHS unsworn Oaths, each slot rolling a rarity for the dawn
## after night `night_idx` (0-based). If no Oath of the rolled rarity is left,
## the next rarity down is tried, then any.
static func dawn_oaths(rng: RandomNumberGenerator, oaths_owned: Array, night_idx: int) -> Array:
	var left := []
	for id in OATHS:
		if not id in oaths_owned and not OATHS[id].get("mine_only", false) and not OATHS[id].get("mist_only", false) and not OATHS[id].get("font_only", false) and not OATHS[id].get("scarecrow_only", false) and not OATHS[id].get("merchant_only", false) and (not id in LOCKED_OATHS or Profile.is_unlocked(OATHS[id].get("unlock", id))):
			left.append(id)
	var have := owned_faces()
	var out := []
	while out.size() < DAWN_OATHS and not left.is_empty():
		var tier := oath_rarity_roll(rng, night_idx)
		var pick := ""
		for k in range(RARITY_ORDER.find(tier), -1, -1):
			var of_tier := left.filter(func(id): return OATHS[id].get("rarity", "common") == RARITY_ORDER[k])
			if not of_tier.is_empty():
				pick = _weighted_oath(rng, of_tier, have)
				break
		if pick == "":
			pick = left[rng.randi() % left.size()]
		left.erase(pick)
		out.append(pick)
	return out

## The Crossroads Scarecrow's bargain: max flame given up for good (share of
## max flame, by leg: permanent costs weigh less late), for one Oath of the two
## it offers: a random unsworn Rare one, or its own Hollow Watcher.
const SCARECROW_PRICE := [0.08, 0.08, 0.06]
const SCARECROW_COAT := [4, 6, 8]     ## Take Its Coat: Essence in its pockets, by leg
const STITCH_FACES := 2               ## ... and a die with this many faces stitched over
const SCARECROW_ESSENCE := 1          ## extra Essence for banishing it
const SCARECROW_BURN_COST := 0.06     ## Burn It: share of max flame Char spends setting it alight ...
const SCARECROW_BURN_FEWER := 2       ## ... and tonight every wave brings this many fewer plain Wisps (+1 gate, if the map forks)
const WATCHER_R := 200.0      ## Hollow Watcher: a spirit first this close to the fire (world) ...
const WATCHER_FEAR := 1.5     ## ... flees back up its trail this long (s) ...
const WATCHER_FLINCH := 0.4   ## ... (a boss only this long) ...
const WATCHER_FLEE := 0.7     ## ... at this share of its speed,
const WATCHER_RAGE := 0.1     ## ... then comes on this much faster for good

## A random unsworn Rare Oath for the Scarecrow's bargain ("" if none is left),
## Oaths that fit no owned face weighted down as at dawn.
static func scarecrow_rare(rng: RandomNumberGenerator, oaths_owned: Array) -> String:
	var left := []
	for id in OATHS:
		var o: Dictionary = OATHS[id]
		if o.get("rarity", "common") == "rare" and not id in oaths_owned and not o.get("mine_only", false) and not o.get("mist_only", false) \
				and not o.get("font_only", false) and not o.get("merchant_only", false) and not o.get("scarecrow_only", false) \
				and (not id in LOCKED_OATHS or Profile.is_unlocked(o.get("unlock", id))):
			left.append(id)
	return "" if left.is_empty() else _weighted_oath(rng, left, owned_faces())

## Faces (base kinds) and die kinds on the dice owned this run.
static func owned_faces() -> Dictionary:
	var have := {}
	for k in Run.pool:
		have[Run.die_base(k)] = true
		for f in Run.die_faces(k):
			have[base_face(f)] = true
	return have

## An Oath whose "needs" (faces or die kinds, any one will do) the player
## doesn't own is OATH_UNFIT_WEIGHT as likely to be offered.
static func _weighted_oath(rng: RandomNumberGenerator, ids: Array, have: Dictionary) -> String:
	var ws := []
	var tot := 0.0
	for id in ids:
		var w := 1.0
		var needs: Array = OATHS[id].get("needs", [])
		if not needs.is_empty() and not needs.any(func(n): return have.has(n)):
			w = OATH_UNFIT_WEIGHT
		ws.append(w)
		tot += w
	var r := rng.randf() * tot
	for i in ids.size():
		r -= ws[i]
		if r <= 0.0:
			return ids[i]
	return ids[-1]

## Up to `count` unsworn Oaths of Uncommon rarity or better, weighted by rarity
## (Lights in the Trees' cache).
static func woods_oaths(rng: RandomNumberGenerator, oaths_owned: Array, count: int) -> Array:
	var left := []
	for id in OATHS:
		if not id in oaths_owned and not OATHS[id].get("mine_only", false) and not OATHS[id].get("mist_only", false) and not OATHS[id].get("font_only", false) and not OATHS[id].get("scarecrow_only", false) and not OATHS[id].get("merchant_only", false) and OATHS[id].get("rarity", "common") != "common" and (not id in LOCKED_OATHS or Profile.is_unlocked(OATHS[id].get("unlock", id))):
			left.append(id)
	var out := []
	while out.size() < count and not left.is_empty():
		var total := 0.0
		for id in left:
			total += RARITY[OATHS[id].get("rarity", "uncommon")]["weight"]
		var roll := rng.randf() * total
		var pick: String = left[0]
		for id in left:
			roll -= RARITY[OATHS[id].get("rarity", "uncommon")]["weight"]
			if roll <= 0.0:
				pick = id
				break
		left.erase(pick)
		out.append(pick)
	return out


static func oath_rarity_roll(rng: RandomNumberGenerator, night_idx: int) -> String:
	if night_idx < 2:
		if rng.randf() < UNIQUE_EARLY_CHANCE:
			return "unique"
		if night_idx == 0:
			return "common"
		var w0: int = RARITY["common"]["weight"] + RARITY["uncommon"]["weight"]
		return "common" if rng.randi() % w0 < RARITY["common"]["weight"] else "uncommon"
	var total := 0
	for r in RARITY_ORDER:
		total += RARITY[r]["weight"]
	var roll := rng.randi() % total
	for r in RARITY_ORDER:
		roll -= RARITY[r]["weight"]
		if roll < 0:
			return r
	return "common"

const REROLLS_PER_WAVE := 1
const MAX_REROLLS := 4        ## rerolls a wave starts with, at most (Tinker's free rerolls and Spare Luck add on top)
const FIRE_HEAL_FALLOFF := 0.1   ## each Kindle/Pine heal on the fire after the first in a wave heals 10% less...
const FIRE_HEAL_FLOOR := 0.6     ## ...down to this share
const DAWN_HEAL_MAX := 30.0      ## dawn heal (before the boss bonus and the Cook) never exceeds this
const MAX_LEVEL := 3

## Name, colour and tooltip for each die face.
const FACE_INFO := {
	"kindle": {"name": "Kindle Char", "color": Color("#fff0b0"),
		"desc": "Place on the fire: Char hits harder and heals a little."},
	"torch": {"name": "Torch", "color": Color("#ff9a3c"),
		"desc": "A small flame on a post. Shoots embers like a weak Char."},
	"vent": {"name": "Steam Vent", "color": Color("#9fd6d0"),
		"desc": "A brass boiler that puffs steam: slows nearby spirits and scalds them a little."},
	"cinder": {"name": "Cinder Spitter", "color": Color("#c9a08a"),
		"desc": "A heap of hot ash on a post. Spits 3 small embers at once at spirits close by, each leaving a short burn. Left unplaced, it counts as Ashes."},
	"mortar": {"name": "Cinder Mortar", "color": Color("#e0603a"),
		"desc": "Lobs a cinder at the spirit farthest back on its trail. Slow, splashes, can't hit up close."},
	"guide": {"name": "Guide Light", "color": Color("#ffe9a8"),
		"desc": "A lantern on a pole. Every other defense on its ashy patch reaches farther (Mortars fire closer in too). Doesn't stack."},
	"bellows": {"name": "Bellows", "color": Color("#d9a06a"),
		"desc": "A leather bellows on a frame. Every other defense on its patch attacks faster. Doesn't stack."},
	"brazier": {"name": "Ember Brazier", "color": Color("#ff7a3a"),
		"desc": "An iron bowl of hot coals. Hits from every other defense on its patch leave spirits smouldering. Doesn't stack."},
	"mire": {"name": "Mire", "color": Color("#8a6a3e"),
		"desc": "Spread across a trail like a Wall: spirits wading through it move 40% slower for a few seconds. Lasts the night."},
	"lure": {"name": "Wisp Lantern", "color": Color("#bfe8d8"),
		"desc": "A swamp orb caught in a lantern. Spirits in its light that lead their trail slow down, so the ones behind bunch up on them."},
	"wall": {"name": "Ember Wall", "color": Color("#d9743a"),
		"desc": "Build across a trail: spirits stop and burn through it, scorched by its embers."},
	"pine": {"name": "Pine Log", "color": Color("#c98a4a"),
		"desc": "Place on the fire: heals 3 flame, and every Torch reaches 10% farther this wave."},
	"votive": {"name": "Votive Candles", "color": Color("#ffd98a"),
		"desc": "A stand of chapel candles. Each spirit banished in their glow mends the fire a little (1 / 1.5 / 2 flame). Doesn't stack."},
	"reliquary": {"name": "Reliquary", "color": Color("#e8c66a"),
		"desc": "Place on the fire: a blessed box that soaks up the first 8 / 12 / 16 damage the fire takes this wave."},
	"mend": {"name": "Ember Mend", "color": Color("#ff7a5c"),
		"desc": "Place on the fire: heals 10 flame. Char's level doesn't change."},
	"ward": {"name": "Ash Ward", "color": Color("#b9a8d8"),
		"desc": "Place on the fire. When the fire falls to half flame this wave, it pulses: every spirit 50% slower for 3s (+1.5s per extra Ward)."},
	"spark": {"name": "Spark", "color": Color("#ffe066"),
		"desc": "Place on the fire: rerolls one of your unused dice (Ashes first, attacks last). This wave, Char and every defense that fires attack 1% faster per spirit banished, up to +15%. Sparks stack."},
	"ashes": {"name": "Ashes", "color": Color("#8a8078"),
		"desc": "Cold ashes. Does nothing: reroll it or leave it."},
}

# ------------------------------------------------------------ defenses
## A defense is built by dropping a die on a tile; another die with the same
## face on it levels it up (max MAX_LEVEL). One entry per face, with stats for
## levels 1..3, e.g.
##   "lantern": [{"range": 235.0, "damage": 10.0, "rate": 1.0}, {...}, {...}],
## range is in world units, rate is attacks per second. Tiles sit between the
## trails: a spirit gets no closer than ~146 to an inner tile and ~180 to an
## outer one, so a range must clear that to hit anything. The behaviour and
## drawing for each kind live in scripts/game/battle/defense.gd.
const DEFENSES := {
	## A weak Char: well under half its damage.
	"torch": [
		{"range": 220.0, "damage": 3.0, "rate": 0.85},
		{"range": 235.0, "damage": 4.5, "rate": 0.95},
		{"range": 250.0, "damage": 7.0, "rate": 1.0},
	],
	## Weak support: a steam puff that scalds everything near it.
	## "slow" is applied by the battle to spirits in range.
	"vent": [
		{"range": 185.0, "damage": 2.0, "rate": 0.5, "slow": 0.2},
		{"range": 195.0, "damage": 3.0, "rate": 0.55, "slow": 0.27},
		{"range": 205.0, "damage": 4.0, "rate": 0.6, "slow": 0.33},
	],
	## Slow artillery: aims at the spirit farthest back on its trail between
	## "min" and "range", and splashes everything within "splash" of the hit.
	## Cinder Spitter: short range; spits CINDER_SHOTS small embers at the lead
	## spirit and those nearest it, each leaving a short burn ("burn_dps", "burn_t").
	## Counts as Ashes while unplaced (Defs.is_ash). "cinder+" / "cinder++" faces
	## (from upgrade effects) place it at level 2 / 3, like any other face.
	"cinder": [
		{"range": 185.0, "damage": 1.1, "rate": 0.6, "burn_dps": 0.8, "burn_t": 1.5},
		{"range": 195.0, "damage": 1.7, "rate": 0.65, "burn_dps": 1.1, "burn_t": 1.5},
		{"range": 205.0, "damage": 2.4, "rate": 0.7, "burn_dps": 1.5, "burn_t": 1.5},
	],
	"mortar": [
		{"range": 380.0, "min": 200.0, "damage": 5.0, "rate": 0.36, "splash": 45.0},
		{"range": 400.0, "min": 200.0, "damage": 7.0, "rate": 0.4, "splash": 50.0},
		{"range": 420.0, "min": 200.0, "damage": 10.0, "rate": 0.44, "splash": 55.0},
	],
	## No attack. Defenses on the other tiles of its group get their
	## range multiplied by "boost" and any "min" range by "min_mult". Several
	## Guide Lights don't stack: the best one counts.
	"guide": [
		{"range": 0.0, "boost": 1.15, "min_mult": 0.75},
		{"range": 0.0, "boost": 1.2, "min_mult": 0.7},
		{"range": 0.0, "boost": 1.25, "min_mult": 0.65},
	],
	## No attack. Defenses on the other tiles of its group attack "haste"
	## times as often. Several Bellows don't stack: the best one counts.
	## No attack. Hits from defenses on the other tiles of its group set
	## spirits smouldering: "burn_dps" damage a second for "burn_t" seconds
	## (a fresh hit restarts it; the strongest burn counts).
	"brazier": [
		{"range": 0.0, "burn_dps": 1.5, "burn_t": 3.0},
		{"range": 0.0, "burn_dps": 2.25, "burn_t": 3.0},
		{"range": 0.0, "burn_dps": 3.0, "burn_t": 3.0},
	],
	## Wisp Lantern: spirits in range with another spirit in range behind them on
	## their trail (over LURE_GAP back) are slowed by "lure", so packs close up.
	## Votive Candles: spirits banished within "range" heal the fire by "heal".
	"votive": [
		{"range": 150.0, "heal": 1.0},
		{"range": 165.0, "heal": 1.5},
		{"range": 180.0, "heal": 2.0},
	],
	"lure": [
		{"range": 210.0, "lure": 0.3},
		{"range": 225.0, "lure": 0.4},
		{"range": 240.0, "lure": 0.5},
	],
	"bellows": [
		{"range": 0.0, "haste": 1.15},
		{"range": 0.0, "haste": 1.2},
		{"range": 0.0, "haste": 1.25},
	],
}
## Guide Light boosts every other defense in its group: three neighbouring
## tiles on one ashy patch (board.tile_group).

## Char by kindle level 0..3. Kept weak on purpose: with no defenses or
## upgrades, a run should usually fail by night 4 or 5.
const CHAR_STATS := [
	{"range": 175.0, "damage": 6.0, "rate": 1.1},
	{"range": 190.0, "damage": 8.0, "rate": 1.25},
	{"range": 200.0, "damage": 10.0, "rate": 1.4},
	{"range": 215.0, "damage": 12.0, "rate": 1.55},
]
const KINDLE_HEAL := 8.0
const MEND_HEAL := 10.0          ## Ember Mend: a plain heal on the fire
const GAMBLER_KINDLE := 0.5      ## Oath of the Gambler: rerolled Kindles heal this much
const GAMBLER_BORED := 10        ## Oath of the Gambler: Char gets bored every N rerolls in a row
const GAMBLER_BORED_LINES := ["*yawn*", "Any day now...", "Just pick one.", "I could be napping.", "Still rolling?"]

# ------------------------------------------------------------ spirits
## The base spirit. Most normal spirits will be built off the Wisp's numbers.
const SPIRITS := {
	"wisp": {"hp": 16.0, "speed": 48.0, "damage": 8.0, "size": 1.0, "color": Color("#d6ecff")},
	## Techy flanker: a hazy blue Wisp whose chill slows Char's attacks while it is near.
	"mist_wisp": {"hp": 16.0, "speed": 56.0, "damage": 7.0, "size": 0.85, "color": Color("#8fb8ff"),
		"chill_range": 120.0, "chill": 0.3},
	## Swamp Turnpike only: a slow Wisp in a muddy brown aura, a faint skull in its
	## light. When banished it may haul itself back up out of the mud (revive_chance),
	## lie still for revive_time, then go on at revive_hp of its health and
	## revive_speed of its pace. Each one banished pays MUD_ESSENCE.
	"mud_wisp": {"hp": 20.0, "speed": 38.0, "damage": 8.0, "size": 1.0, "color": Color("#d9cdb4"),
		"glow": Color("#8a5a2c"), "revive_chance": 0.25, "revive_time": 1.2, "revive_hp": 0.5, "revive_speed": 0.7},
	## Sunken Chapel only: a pale bronze Wisp with a little bell hanging under it.
	## Every ring_every seconds it tolls: other spirits within ring_range are
	## hastened by haste for haste_time. Banish it first.
	"bellringer": {"hp": 28.0, "speed": 40.0, "damage": 8.0, "size": 1.05, "color": Color("#f0e2b6"),
		"glow": Color("#c99a3a"), "ring_every": 3.5, "ring_range": 120.0, "haste": 0.35, "haste_time": 2.5},
	## From leg 2 on, anywhere: a charcoal Wisp with a mouth of ember-orange teeth.
	## The first time it passes a defense within gnaw_reach of the trail it stops and
	## chews it for gnaw_time: the defense can't fire. Once per life. Tap the chewed
	## defense to Shoo it (GNAW_SHOO_COST flame): the defense relights at once and the
	## Wisp is knocked GNAW_KNOCK back down the trail.
	"gnawing_wisp": {"hp": 20.0, "speed": 44.0, "damage": 6.0, "size": 1.0, "color": Color("#7a6880"),
		"glow": Color("#ff7a2a"), "gnaw_reach": 100.0, "gnaw_time": 3.0},
	## Leg 3, maps with 2+ lanes, not boss waves: a neon yellow-green Wisp with a white
	## heart, shedding square pixels in a faint pixel-grid aura. Slow, but hits the fire
	## hard. It stops to shimmer (glitch) for shimmer_time at each share of its trail in
	## shimmer_at. Tap it to hop it one lane clockwise (keeps its distance to the fire).
	"glitchy_wisp": {"hp": 24.0, "speed": 32.0, "damage": 20.0, "size": 1.0, "color": Color("#d8ff3a"),
		"glow": Color("#39ff8a"), "shimmer_at": [0.35, 0.65], "shimmer_time": 0.8},
	## From night 2 on, anywhere with a gate: a pink Wisp in a jester's hat. It only
	## walks lanes that have a gate; at each gate it reaches it stops for
	## trick_pause and flips the gate, then goes the new way. Tap the gate to flip it back.
	"trickster_wisp": {"hp": 12.0, "speed": 50.0, "damage": 6.0, "size": 0.9, "color": Color("#ff6fbf"),
		"glow": Color("#4fe3d2"), "trick_pause": 0.4},
	## Elite ("elite": true; the Giant-Slayer hits these harder), wave 3 only: a yellow Wisp in red crackle. Stops short of the fire and
	## zaps it every zap_every seconds until banished. zap_range is from the fire's
	## centre, kept under Char's shortest reach so he can always hit it.
	"charged_wisp": {"elite": true, "hp": 40.0, "speed": 38.0, "damage": 3.0, "size": 1.2, "color": Color("#ffe36b"),
		"zap_range": 80.0, "zap_every": 2.0},
	## Elite, the Crossroads Scarecrow (wave 3 of a night you took its coat): hops
	## in on its post, never diving. At each stalk_r (distance from the fire) it
	## plants itself for plant_time, and every defense within dread_range fires
	## `dread` slower; then it lurches on (lurch_mult x speed for lurch_time).
	"scarecrow": {"elite": true, "hp": 90.0, "speed": 24.0, "damage": 18.0, "size": 1.5, "color": Color("#6b5a3e"),
		"stalk_r": [270.0, 200.0, 135.0], "plant_time": 3.2, "lurch_mult": 2.8, "lurch_time": 0.8,
		"dread_range": 170.0, "dread": 0.3},
	## Boss: Carl, the Dark Wisp. A big, slow black Wisp with a lavender glow.
	## Light defenses (LIGHT_DEFENSES) inside his dim_range fire dim slower. He
	## bobs, and the dimming circle bobs with him (dim_bob world units, back and forth).
	"dark_wisp": {"name": "Carl, the Dark Wisp", "boss": true,
		"hint": ["Darkness gathers around him. Your lights may not burn as bright near him.", "Slow, but tough."],
		"brief": ["Torches and Mortars inside his dark circle fire 40% slower.", "His circle bobs with him, so defenses at its edge flicker in and out.", "Slow and tough. Reaching the fire costs 40 flame."],
		"blurb": "dims Torches and Mortars near him: they fire slower", "arrive_sfx": "dark_arrive", "hp": 220.0, "speed": 22.0, "damage": 40.0,
		"size": 2.6, "color": Color("#16121f"), "bar_color": Color("#9b7fe8"), "dim_range": 170.0, "dim": 0.4, "dim_bob": 26.0},
	## Boss: the Lantern Thief. A small, quick gold Wisp in a bandit's mask. Every
	## dash_every seconds he dashes (dash_mult × speed for dash_time). While dashing
	## he snuffs every defense within snuff_range: it can't fire for snuff_time.
	"lantern_thief": {"name": "The Lantern Thief", "boss": true, "hp": 150.0, "speed": 60.0, "damage": 30.0,
		"size": 1.6, "color": Color("#f2c14e"), "dash_every": 3.0, "dash_time": 1.0, "dash_mult": 2.4,
		"snuff_range": 190.0, "snuff_time": 3.0,
		"hint": ["He moves in sudden bursts. Defenses he passes may go dark for a moment.", "Quick, but fragile."],
		"brief": ["Every 3 seconds he dashes. Any defense near him mid-dash is snuffed out for 3 seconds.", "Quick and fragile. Reaching the fire costs 30 flame."],
		"blurb": "dashes past your defenses and snuffs them out for a few seconds", "arrive_sfx": "thief_arrive"},
	## Boss: Helio, the Midnight Sun. A large, furious yellow Wisp in an orange glow.
	## At each summon_at share of his trail he stops for summon_pause s and calls up
	## 1-2 Midnight Sun Rays. Within burn_range of the fire he holds still, the camp
	## glares bright, and the fire loses burn_dps a second (no hits) until he's banished.
	"helio": {"name": "Helio, the Midnight Sun", "boss": true, "hp": 240.0, "speed": 26.0, "damage": 0.0,
		"size": 2.8, "color": Color("#ffd23a"), "summon_at": [0.25, 0.5, 0.72], "summon_pause": 1.4,
		"burn_range": 110.0, "burn_dps": 4.0,
		"hint": ["He doesn't come alone: watch for small, fast followers.", "Don't let him linger near the fire."],
		"brief": ["Three times on his way in he stops to call up 1–2 fast Sun Rays.", "Close to the fire he holds still and sears it: 4 flame a second until he's banished."],
		"blurb": "calls up Midnight Sun Rays, then sears the fire from close by", "arrive_sfx": "helio_arrive"},
	## Boss: Sierra, the Sun-catcher. A rainbow Wisp with a pulsing rainbow glow,
	## cheerful eyes and no mouth. She moves in fits: go_time s at full speed, then
	## stop_time s still, at random. At hover_at from the fire she hovers for
	## hover_time s (glow brightening, a rising chime), then dives at dive_mult ×
	## speed and hits the fire for `damage`. Banish her during the hover: no dive.
	"sierra": {"name": "Sierra, the Sun-catcher", "boss": true, "hp": 200.0, "speed": 46.0, "damage": 45.0,
		"size": 2.6, "color": Color("#ff8fd0"), "bar_color": Color("#ff9be0"),
		"go_time": [0.6, 1.6], "stop_time": [0.4, 1.2], "hover_at": 120.0, "hover_time": 3.0, "dive_mult": 4.0,
		"hint": ["Hard to pin down on her way in.", "Near the fire she gathers herself for something big. Strike before she does."],
		"brief": ["She moves in fits and starts.", "120 from the fire she hovers for 3 seconds, then dives for 45 flame.", "Banish her during the hover and she never dives."],
		"blurb": "flits down her trail in fits and starts, then hovers by the fire and dives on it", "arrive_sfx": "sierra_arrive"},
	## Boss: Boris, the Beast. A deep red Wisp with green swirls in a green aura,
	## angry eyes under an iron Gjermundbu helmet, and a buckler orbiting him.
	## Any direct hit except Char's bolts has block_chance to clang off the buckler.
	## Every shield_every s he raises it in front for shield_time s (Shield Wall):
	## it blocks every such hit, and he moves shield_slow x as fast until he lowers it.
	## Lingering damage (Vent steam, burning, Ember Walls, the dryad) gets through.
	## Boss (leg 1): Sheldon, the Sleepy Sniper. A slate-blue Wisp with a soft bronze
	## core in a chainmail coif, tired eyes looking out of it, and a heavy crossbow.
	## He keeps to his lane and stops at its farthest point still within snipe_reach
	## of a tile (so every board can reach him, but only from its outer tiles). There
	## he dozes, then every snipe_every seconds he wakes, aims for aim_time (a red
	## line to the fire) and looses a bolt for `damage` flame. After snipe_shots bolts
	## he falls asleep for good and fades away: the night still counts, but the
	## boss's Essence bonus is lost.
	"sheldon": {"name": "Sheldon, the Sleepy Sniper", "boss": true, "hp": 160.0, "speed": 22.0, "damage": 8.0,
		"size": 2.4, "color": Color("#5f7186"), "bar_color": Color("#c98a3a"),
		"snipe_reach": 200.0, "snipe_every": 5.0, "aim_time": 1.5, "snipe_shots": 6, "doze_fade": 2.5,
		"hint": ["He doesn't come close. He doesn't need to.", "Can your defenses reach the far end of a trail?"],
		"brief": ["He stops far out on his trail, just inside reach of its outer tiles, and shoots the fire for 8 every 5 seconds.", "After 6 bolts he dozes off and drifts away: you keep the night, but lose the boss's Essence."],
		"blurb": "snipes the fire from far out on his trail, then dozes off", "arrive_sfx": "sheldon_arrive"},
	## Monty: plods in like any boss, stops just inside reach of the outer tiles,
	## lingers, then digs under his trail. Buried, nothing touches him (burns he
	## already has keep ticking). He surfaces 200 from the fire (a Mortar's
	## closest shot), or early at an Ember Wall, a Mire or a gate on his way;
	## a gate he takes as set, then flips it behind him.
	"monty": {"name": "Monty, the Mole", "boss": true, "hp": 190.0, "speed": 22.0, "damage": 40.0,
		"size": 2.4, "color": Color("#937a58"), "bar_color": Color("#c9a46a"),
		"dig_reach": 200.0, "dig_pause": 2.0, "dig_speed": 30.0, "surface_r": 200.0, "up_speed": 16.0,
		"hint": ["He won't stay above ground for long.", "Where will he come up? Ember Walls, Mire and gates might decide."],
		"brief": ["Just inside reach of the outer tiles he digs under his trail. Buried, nothing can touch him.", "He surfaces 200 from the fire, right at a Mortar's closest shot, or early at an Ember Wall, Mire or gate in his way.", "A gate sends him its way, then he flips it behind him. Reaching the fire costs 40 flame."],
		"blurb": "tunnels under his trail and surfaces close to the fire", "arrive_sfx": "monty_arrive"},
	"boris": {"name": "Boris, the Beast", "boss": true, "hp": 230.0, "speed": 18.0, "damage": 40.0,
		"size": 2.4, "color": Color("#b8282a"), "bar_color": Color("#4fd06a"),
		"block_chance": 0.05, "shield_every": 6.0, "shield_time": 1.5, "shield_slow": 0.5,
		"hint": ["A shield guards him, and at times nothing aimed gets past it.", "Not everything that hurts is aimed."],
		"brief": ["Shield Wall: every 6 seconds he raises his buckler and blocks every shot for 1.5 seconds.", "Char's bolts, Vent steam, burning, Ember Walls and the dryad always get through."],
		"blurb": "raises his buckler to block every shot, though Char's bolts always get through", "arrive_sfx": "boris_arrive"},
	## Final boss: Cinderhal, the Ember King. A huge charcoal Wisp streaked with molten
	## gold, in an embroidered crimson mantle trimmed with ermine and a tall gold crown
	## set with embers. In prep a royal carpet marks his trail, ending at a gold dais
	## dais_at from the fire (path distance); he never turns off at forks. He walks in
	## with `guards` Crown Guards circling him. On the dais he halts for his Coronation
	## (crown_time s) and his guards march on down the trail to the fire. Deal
	## crown_break x his max hp during it and the crown shatters: he's Crownless for
	## good (crownless_speed x as fast, takes crownless_hurt x damage). Let it finish and
	## he heals crown_heal x max hp and a fresh guard forms round him.
	"ember_king": {"name": "Cinderhal, the Ember King", "boss": true, "hp": 280.0, "speed": 16.0, "damage": 50.0,
		"size": 3.0, "color": Color("#2a1f1c"), "bar_color": Color("#ffc94a"),
		"guards": 4, "minion": "crown_guard", "summon_sfx": "chime", "dais_at": 260.0,
		"crown_time": 5.0, "crown_break": 0.15, "crown_heal": 0.3,
		"crownless_speed": 1.6, "crownless_hurt": 1.25,
		"hint": ["Follow the carpet. He means to be crowned at its end.", "Strike hard while the ceremony is under way."],
		"brief": ["The crimson carpet is his road. On the gold dais he stops for a 5-second Coronation.", "Deal 15% of his health during it to shatter his crown. If you don't, he heals and new guards form.", "When the Coronation starts, his guards march on to the fire."],
		"blurb": "lays a royal carpet down his road and crowns himself on its dais while his guards march on", "arrive_sfx": "king_arrive"},
	## Final boss: Horace, the Skilled. A gold Wisp with a deep orange swirl turning
	## round his face, a silver and red aura and steady, determined eyes; a faint
	## bronze star hangs behind him. In prep, bronze stars on the trails mark where
	## he leaps to the nearest point of a nearby trail (1-2 leaps, at `leaps` shares of
	## the shortest trail from the fire, leap_time s in the air); he never turns off at forks.
	## Studied: whichever damage source has hurt him most so far, he takes
	## `studied` x less from (shown under him).
	"horace": {"name": "Horace, the Skilled", "boss": true, "hp": 230.0, "speed": 20.0, "damage": 45.0,
		"size": 2.4, "color": Color("#e9b437"), "bar_color": Color("#d8dcea"),
		"leaps": [[0.5], [0.66, 0.36]], "leap_time": 0.8, "studied": 0.25,
		"hint": ["Follow the bronze stars: he won't stay on one trail.", "He learns from whatever hurts him most."],
		"brief": ["The bronze line is his road. At each star he leaps to where the dashed arc lands.", "Studied: he takes 25% less from whatever has hurt him most so far (named under him). Mix your defenses."],
		"blurb": "leaps between trails at his bronze stars, and shrugs off whatever has hurt him most", "arrive_sfx": "horace_arrive"},
	## Final boss: Robert, the Red God. A deep crimson Wisp with a pulsing molten-gold
	## core, a great turning gold aureole behind him, a floating gold ring over his
	## head, two short horns of flame, blazing white eyes, and red embers falling off
	## him. Red Altars: from wave 2 of his night, `altars` altars (red_altar) stand
	## beside the trails, sealed (unharmed, untargeted) until his wave. While any stand he is
	## Exalted: he takes exalt x less for each standing altar's share. With all of
	## them broken he is a Fallen God and takes fallen x damage.
	"robert": {"name": "Robert, the Red God", "boss": true, "hp": 260.0, "speed": 18.0, "damage": 50.0,
		"size": 2.9, "color": Color("#a3121c"), "bar_color": Color("#e8423a"),
		"altars": 3, "altar_share": 0.18, "exalt": 0.5, "fallen": 1.15,
		"hint": ["Red Altars rise the wave before he comes, sealed until he arrives. His worshippers' stones guard him.", "Break them, and a god can bleed."],
		"brief": ["Three Red Altars rise beside the trails in wave 2 of his night, sealed until his wave: build near them.", "While any stand he is Exalted: up to 50% less damage, a third less protection per altar broken.", "Break all three and he becomes a Fallen God: he takes 15% more damage. Defenses only fire at altars when no spirit is in reach."],
		"blurb": "is shielded by his Red Altars: break them, from the wave before, to bring him down", "arrive_sfx": "robert_arrive"},
	## Ana, Queen of Ash: art only so far (not in a boss pool yet).
	## Moira: a sub-boss, met only through the Weeping in the Mist road event.
	"moira": {"name": "Moira, the Mist Mother", "boss": true, "sub_boss": true, "hp": 160.0, "speed": 24.0, "damage": 30.0,
		"size": 2.3, "color": Color("#a9c4ee"), "bar_color": Color("#cfe0ff"), "chill_range": 160.0, "chill": 0.3,
		"hint": ["Someone is weeping in the fog.", "Where she passes, the mist stays."],
		"brief": ["A sub-boss, met in the mist before the night.",
			"Where she passes, her fog settles and stays until she is banished: defenses inside it lose 30% of their range.",
			"Like a Mist Wisp, she chills Char's attacks when she is near. Spread your defenses along her trail, or banish her before the fog spreads."],
		"blurb": "leaves her fog on the tiles she passes", "arrive_sfx": "moira_arrive"},
	"ana": {"name": "Ana, Queen of Ash", "boss": true, "hp": 280.0, "speed": 16.0, "damage": 50.0,
		"size": 2.8, "color": Color("#8f8a84"), "bar_color": Color("#d9d2c8"),
		"hint": ["She never walks alone for long.", "Ash scatters. Be ready for many."],
		"shed_at": [0.75, 0.5, 0.25, 0.0], "shed_pause": 1.0, "minion": "ash_wisp", "shed_sfx": "ana_shed",
		"brief": ["Very slow and very tough.",
			"Each time she loses a quarter of her flame, and when she falls, she sheds 3 Ash Wisps: one on her lane and one on each lane beside it.",
			"Splash, Vents and Braziers sweep up the ash. Guard the lanes beside hers."],
		"blurb": "sheds Ash Wisps onto nearby lanes as she burns down", "arrive_sfx": "ana_arrive"},
	## Robert's altar: a crimson-and-gold statue of him on a stone plinth. Doesn't move;
	## defenses fire on it only when no spirit is in reach.
	"red_altar": {"hp": 46.8, "speed": 0.0, "damage": 0.0, "size": 1.0, "color": Color("#c0303a")},
	## The Ember King's guard: a small pale-gold Wisp in a steel kettle helm with a
	## little spear. Circles him at orbit_r until his Coronation, then marches to the fire.
	"crown_guard": {"hp": 16.0, "speed": 58.0, "damage": 8.0, "size": 0.8, "color": Color("#ffe6a0"), "orbit_r": 48.0},
	## Helio's minion: a small, quick, furious yellow Wisp. Light hits only.
	"sun_ray": {"hp": 8.0, "speed": 88.0, "damage": 3.0, "size": 0.65, "color": Color("#ffe14d")},
	## Boss: Frederick, the Phantom. A hazy pale-blue ghost about a Charged Wisp's size,
	## a faint skull inside him, no mouth, pale blue and lavender streams curling round
	## him, and a wide fog cloud that drifts with him. He stops halt_at from the fire
	## (past Char's reach, inside the inner tiles' Torches): a phantom bolt hits the fire for `damage` every bolt_every s, a
	## Phantom Wisp rises every summon_every s, and he fades (decay × max hp a second)
	## so he falls on his own. His Phantom Wisps move fog_boost × faster inside fog_range.
	"phantom": {"name": "Frederick, the Phantom", "boss": true, "hp": 180.0, "speed": 24.0, "damage": 4.0,
		"size": 1.3, "color": Color("#bcd6ff"), "bar_color": Color("#a99cf0"), "halt_at": 280.0,
		"bolt_every": 4.0, "summon_every": 5.0, "decay": 0.03, "fog_range": 150.0, "fog_boost": 1.6,
		"minion": "phantom_wisp", "zap_sfx": "phantom_bolt", "summon_sfx": "phantom_summon",
		"hint": ["He haunts the middle of his trail, beyond Char's reach.", "Defenses that cover the middle of a trail will matter."],
		"brief": ["He stops 280 from the fire, out of Char's reach, and bolts it every 4 seconds.", "He raises Phantom Wisps, which race through his fog.", "Once stopped, he slowly fades away on his own."],
		"blurb": "haunts the middle of a trail, bolting the fire and raising Phantom Wisps", "arrive_sfx": "phantom_arrive"},
	## Frederick's minion: a small, weak, see-through copy of him. Speeds up in his fog.
	"ash_wisp": {"hp": 10.0, "speed": 46.0, "damage": 4.0, "size": 0.7, "color": Color("#8f877e")},
	"phantom_wisp": {"hp": 10.0, "speed": 50.0, "damage": 3.0, "size": 0.7, "color": Color("#c4d2ff")},
}

# ------------------------------------------------------------ bosses
## Boss pools, one per leg: each leg's boss on wave 3 of its last night is
## drawn from its own pool at the start of a run (Run.bosses). Each pool will
## hold three; leg 3 holds the final bosses.
const BOSS_POOLS := [
	["dark_wisp", "helio", "sierra", "sheldon"],   # leg 1: the basics
	["phantom", "lantern_thief", "boris", "monty"],   # leg 2
	["ember_king", "horace", "robert", "ana"],   # leg 3: the final bosses
]


## One boss per leg from that leg's pool. A pool with nothing in it yet (leg 3
## until its finals exist) borrows a boss from the earlier pools that this run
## hasn't met.
static func roll_bosses(rng: RandomNumberGenerator) -> Array:
	var out := []
	for leg in LEGS:
		var pool: Array = BOSS_POOLS[leg].duplicate() if leg < BOSS_POOLS.size() else []
		if pool.is_empty():
			for p in BOSS_POOLS:
				for id in p:
					if id not in out:
						pool.append(id)
		out.append(pool[rng.randi() % pool.size()])
	return out
## Horace's Studied: how each damage source is named under him.
const STUDIED_NAMES := {"torch": "Torches", "mortar": "Mortars", "vent": "Vents", "char": "Char",
	"lamp": "Lamps", "wall": "Ember Walls", "dryad": "the Dryad", "burn": "Burning"}
## The Last Night (every final boss). Dread: while he lives, Char's reach is
## FINAL_DREAD x. Last Stand: the first time he drops below LAST_STAND_AT of his
## health he roars, and every other spirit is LAST_STAND_HASTE faster for LAST_STAND_TIME s.
const FINAL_DREAD := 0.95
const LAST_STAND_AT := 0.25
const LAST_STAND_HASTE := 0.2
const LAST_STAND_TIME := 3.0
const BOSS_PEAK := 1.35          ## a boss wave holds this many times the health of the wave before it
const BOSS_SHARE := 0.55         ## the boss's share of that health; the escort gets the rest
const BOSS_HP_AVG := 200.0       ## average boss base hp: a boss above it is sturdier than the share, below it lighter
const BOSS_DAWN_HEAL := 30.0     ## extra dawn heal after beating a leg's boss
## Light-based defenses: a Dark Wisp dims these (they fire slower near him).
const LIGHT_DEFENSES := ["torch", "mortar"]
## Faces that boost the rest of their tile group instead of attacking.
const SUPPORT_FACES := ["guide", "bellows", "brazier"]
const WAKE_RANGE := 140.0   ## Oath of the Ember Wake: how far a burn jumps
const FORGE_CHAR_RATE := 0.06   ## Oath of the Roaring Forge: Char's rate per Bellows
const FORGE_MAX_BELLOWS := 4    ## ...counting at most this many (+24%)
const WAKE_MAX_JUMPS := 3       ## Oath of the Ember Wake: jumps per burn chain


## Dev Corner: this (night, wave) is forced to be a boss wave (-1: none).
static var dev_boss_at := Vector2i(-1, -1)

## Is this the boss wave? Wave 3 of each leg's 4th night (0-based night/wave).
static func is_boss_wave(night: int, wave: int) -> bool:
	if dev_boss_at == Vector2i(night, wave):
		return true
	return night_in_leg(night) == NIGHTS_PER_LEG - 1 and wave == WAVES_PER_NIGHT - 1

## Ember Drop: a banished spirit may leave a coal; tap it to heal.
const EMBER_DROP_CHANCE := 0.12
const EMBER_HEAL := 5.0
const EMBER_MAX_PER_WAVE := 5   ## so big late waves can't snowball the healing
const EMBER_LIFE := 4.0   ## seconds before it fades away

const NIGHTS := 12  ## the Long Road: 3 legs of 4 nights
const LEGS := 3
const NIGHTS_PER_LEG := 4


## Which leg (0-based) a 0-based night is in, and its place in that leg.
## A road event's flame cost or heal: `frac` of max flame, whole (event
## amounts keep in step with a grown max flame).
static func share(frac: float) -> float:
	return roundf(Run.max_flame * frac)


static func leg_of(night: int) -> int:
	return mini(night / NIGHTS_PER_LEG, LEGS - 1)


static func night_in_leg(night: int) -> int:
	return night - leg_of(night) * NIGHTS_PER_LEG


## Finishing a leg (surviving its 4th night) gives +1 dice slot for the rest
## of the run and puts this die in the bag, so there's always one to fill it.
const LEG_REWARD_DIE := "ember"


## Dice slots on a 0-based night: LOADOUT_SIZE, +1 per leg finished (3, 4, 5).
## Autoplay (a focused player): the attack face the run owns most of, which
## it builds around.
static func ap_focus() -> String:
	var n := {}
	for id in Run.pool:
		for f in Run.die_faces(id):
			var b := base_face(f)
			if b != "ashes" and not b in FIRE_FACES and not b in SUPPORT_FACES:
				n[b] = n.get(b, 0) + 1
	var best := "torch"
	for k in n:
		if n[k] > n.get(best, 0):
			best = k
	return best


## Autoplay: how good a die is for a focused build: its focus faces count
## most, other attack and fire faces a little, upgrades a bit more.
static func ap_die_value(id: String) -> float:
	var focus := ap_focus()
	var v := 0.0
	for f in Run.die_faces(id):
		var b := base_face(f)
		if b == "ashes":
			continue
		var w := 1.5 if b == focus else (0.5 if b in FIRE_FACES else (0.2 if b in SUPPORT_FACES else 0.4))
		v += w * (1.0 + 0.6 * (f.length() - b.length()))
	return v


## Autoplay: an Oath that names the focus face suits the build.
static func ap_oath_value(id: String) -> float:
	var o: Dictionary = OATHS[id]
	var text: String = (str(o.get("short", "")) + " " + str(o.get("desc", ""))).to_lower()
	var name: String = FACE_INFO.get(ap_focus(), {}).get("name", ap_focus())
	var v := float(RARITY_ORDER.find(o.get("rarity", "common")))
	if name.to_lower() in text or ap_focus() in text:
		v += 3.0
	return v


static func dice_slots(night: int) -> int:
	return LOADOUT_SIZE + leg_of(night)


## Is this 0-based night the last of its leg (but not of the run)?
static func ends_leg(night: int) -> bool:
	return night_in_leg(night) == NIGHTS_PER_LEG - 1 and night < NIGHTS - 1
const WAVES_PER_NIGHT := 3
const MAX_FLAME := 100.0
const DAWN_HEAL := 20.0

# ------------------------------------------------------------ essence
## Essence is kept between runs (Profile). At the end of a night survived:
## 1 per ESSENCE_PER_FLAME flame left, plus the leg's number (leg 1 gives +1
## a night, leg 3 gives +3). Beating a leg's boss adds ESSENCE_PER_BOSS x the
## leg's number. A lost night gives the leg's number. Never less than 1.
## A full 12-night run earns roughly 80, close to the old 7-night pace per night.
const ESSENCE_PER_FLAME := 20.0
const ESSENCE_PER_BOSS := 5


static func essence_for_night(flame: float, night_idx: int, boss_bonus := true) -> int:
	var leg := leg_of(night_idx) + 1
	var boss := ESSENCE_PER_BOSS * leg if boss_bonus and night_in_leg(night_idx) == NIGHTS_PER_LEG - 1 else 0
	return maxi(1, floori(flame / ESSENCE_PER_FLAME) + leg + boss)


static func essence_for_lost_night(night_idx: int) -> int:
	return leg_of(night_idx) + 1

# ------------------------------------------------------------ map stops
## "hook": the name of the stop's modifier, shown in bold wherever its text appears,
## in "hook_color", which says what it does: gold for luck on the road (more events),
## green for a boost to your defenses, a dimmed Essence blue for less Essence,
## Ember Mend's coral for healing, dice-teal for a reroll, violet for a toll:
## tougher spirits paid back in double Essence.
const STOPS := {
	"road": {"name": "Old Road", "desc": "A plain night on the road. Well Travelled: road events are more likely on the way.",
		"hook": "Well Travelled", "hook_color": "#f2c14e", "event_chance": 0.45, "pool": "road", "wild": 0.5},
	## Forest Edge: Old Road's pair, offered from night 1 like it.
	"forest": {"name": "Forest Edge", "desc": "Camp where the road meets an old wood. Magical Edge: road events are a little more likely, the Four Fonts and the Font-Keeper turn up more often, and a night with no road event pays +3 Essence at dawn.",
		"hook": "Magical Edge", "hook_color": "#c9a47e", "event_chance": 0.38, "pool": "road", "wild": 0.3,
		"fonts_weight": 2.0, "quiet_essence": 3},
	"hill": {"name": "Hillside Clearing", "desc": "Camp on a hilltop. 3 trails spiral round the stagecoach. High Ground: Char and the defenses near the fire reach 5% farther.",
		"hook": "High Ground", "hook_color": "#9fd876", "pool": "heights"},
	"cliff": {"name": "Cliff Edge", "desc": "A sheer drop behind camp. 2-3 trails, front and sides. Barren Ledge: half Essence.",
		"hook": "Barren Ledge", "hook_color": "#a3bce0", "essence": 0.5, "pool": "heights"},
	"lake": {"name": "Quiet Lakeside", "desc": "Camp by a calm lake. Spirits drift across the water; mist rises. Still Water: +7 flame at dawn.",
		"hook": "Still Water", "hook_color": "#ff7a5c", "mist_bonus": 0.15, "dawn_heal": 7.0, "pool": "river"},
	"swamp": {"name": "Swamp Turnpike", "desc": "A causeway through the bog. 3-4 trails wade murky pools under dead trees. Bog Toll: tougher spirits and Mud Wisps, for double Essence.",
		"hook": "Bog Toll", "hook_color": "#b48cff", "icon": "swamp", "unlock": "swamp", "min_night": 4, "pool": "cursed"},
	"chapel": {"name": "Sunken Chapel", "desc": "A ruined chapel half sunk in the earth. 3-5 aisles between broken pews and a shattered altar. Tithe: tougher spirits and Bellringers, for double Essence and a stronger dawn heal.",
		"hook": "Tithe", "hook_color": "#b48cff", "icon": "altar", "unlock": "chapel", "min_night": 8, "pool": "cursed"},
	"town": {"name": "Abandoned Town", "desc": "A deserted town. 4-5 cobbled streets turn hard corners into the square round camp. Gates already hang at its crossroads, and spirits stop to read the signposts there. Scavenging: a free reroll of the dawn dice.",
		"hook": "Scavenging", "hook_color": "#6fd6c8", "min_night": 2, "pool": "river"},
}
## Quiet Lakeside: a lake fills one side, its near shore this far from the fire.
## Spirits crossing the water drift slower. 2-3 land trails + 1 water crossing.
const LAKE_SHORE := 235.0
const LAKE_RX := 380.0
const LAKE_RY := 330.0
const LAKE_WATER_SPEED := 0.6
const LAKE_FOUR_LANE_CHANCE := 0.5
## Swamp Turnpike: murky pools (trails wade through, no tiles), dead trees,
## faint drifting orbs. Offered from night 5 once unlocked; spirits are
## tougher, but the night pays double Essence (and +1 per Mud Wisp banished).
const RELIQUARY := [8.0, 12.0, 16.0]   ## fire damage a Reliquary soaks up, by level
const PINE_PLUS_HEAL := 0.5      ## Pine Log+: heals this much more per extra level
const CHAPEL_HP := 1.2          ## Sunken Chapel: spirits a bit tougher than the swamp's
const CHAPEL_ESSENCE := 2        ## dawn Essence multiplier at the chapel
const BELL_ESSENCE := 2          ## Essence for each Bellringer banished
const CHAPEL_DAWN_HEAL := 8.0    ## extra dawn heal after a chapel night
const SWAMP_HP := 1.15
const SWAMP_ESSENCE := 2
const CHAPEL_BELL_CHANCE := 0.15   ## share of plain Wisps that come as Bellringers
const CHAPEL_BELL_MAX := 2          ## at most this many in one wave
const SWAMP_MUD_CHANCE := 0.35   ## share of plain Wisps that come as Mud Wisps
const GNAW_CHANCE := 0.12        ## share of plain Wisps that come as Gnawing Wisps (leg 2 on)
const GNAW_MAX := 2              ## at most this many in one wave
const GNAW_FROM_NIGHT := 4       ## first night (0-based): leg 2
const GNAW_SHOO_COST := 3.0      ## flame to Shoo a Gnawing Wisp off a defense
const GNAW_KNOCK := 40.0         ## how far a Shoo knocks it back down the trail
const TRICK_CHANCE := 0.10       ## share of plain Wisps that come as Trickster Wisps (night 2 on)
const TRICK_MAX := 2             ## at most this many in one wave
const TRICK_FROM_NIGHT := 1      ## first night (0-based): leg 1, night 2
const GLITCH_CHANCE := 0.08      ## share of plain Wisps that come as Glitchy Wisps (leg 3, not boss waves)
const GLITCH_MAX := 1            ## at most this many in one wave
const GLITCH_FROM_NIGHT := 8     ## first night (0-based): leg 3
const GLITCH_TAP_CD := 1.0       ## seconds between lane hops (no double-tap skipping)
const GLITCH_TAP_R := 42.0       ## tap radius around its body (screen units at view scale 1)
const MUD_ESSENCE := 1           ## Essence for each Mud Wisp banished
const SWAMP_POOLS_MIN := 1
const SWAMP_POOLS_MAX := 3
const SWAMP_ORBS := 5
## Abandoned Town: streets on a square grid, ending in a cobbled courtyard
## this far (half-width) round the fire. 1-2 alleys cut across between
## streets, each with a gate already hung and a signpost every spirit stops
## at for TOWN_SIGN_PAUSE seconds: a crossroads to build a kill zone round.
const TOWN_COURT := 125.0
const TOWN_ALLEYS_MIN := 1
const TOWN_ALLEYS_MAX := 2
const TOWN_SIGN_PAUSE := 1.2
## Hillside Clearing (High Ground): Char, and defenses this close to the fire, reach farther.
const HILL_REACH := 0.05
const HILL_REACH_R := 150.0
const STOP_CHOICES_MIN := 2   ## camps offered each night, drawn from STOPS
const STOP_CHOICES_MAX := 3
## Cliff Edge: the drop runs behind the stagecoach. Its edge sits this far
## behind the fire (world y) and bends away toward the sides.
const CLIFF_EDGE_Y := -175.0
const CLIFF_BEND := 0.0009
const CLIFF_THREE_LANE_CHANCE := 0.6

static func cliff_edge_y(x: float) -> float:
	return CLIFF_EDGE_Y - CLIFF_BEND * x * x
## Hillside Clearing: each trail wraps this far round the camp (degrees), and
## spirits run faster down the long spirals.
const HILL_WRAP_MIN := 200.0
const HILL_WRAP_MAX := 270.0
const HILL_SPEED := 1.6

## Forks and Char's gates. Each battle map gets FORKS_MIN..MAX one-way forks;
## a spirit at an ungated fork goes either way at random. Gates come two to a
## loadout slot; tapping one in a wave switches it, then it needs GATE_COOLDOWN.
const FORKS_MIN := 1
const FORKS_MAX := 3
## Tiles sit in two rows with a clear ring between them where the forks cross.
const FORK_RADIUS := 258.0    ## road forks leave their trail this far out ...
const MERGE_RADIUS := 222.0   ## ... and join the next trail here (between the tile rows)
const GATES_FREE := 1       ## every night Char has this many gates to cobble
const GATES_PER_SLOT := 1   ## ... plus this many for a traded die slot
## World area hidden behind the stagecoach art; no fork may run through it.
const COACH_ZONE := Rect2(-130.0, -330.0, 290.0, 300.0)
const GATE_COOLDOWN := 4.0


# ------------------------------------------------------------ road events
## From night 2 on, after the player picks a stop: EVENT_CHANCE that a road
## event happens, then one is picked at random from the pool (Fog Cloud is
## repeatable; Ember Shrine, Abandoned Stagecoach and Burned Wagon happen once
## per run). Each night that passes with no road event adds EVENT_PITY to the
## next night's chance, until one comes (Run.quiet_nights), so the road is
## never quiet for long: about 4.1 events a full run, the longest quiet
## stretch about 4 nights.
const EVENT_CHANCE := 0.3
const EVENT_PITY := 0.03
## Which road event: EVENT_SHARED_SHARE of the time from the shared pool (any
## stop), else from the stop's own pair pool (STOPS "pool"); if one side has
## nothing left, the other. A stop's "wild" is the chance its pair pool is
## swapped for every pair pool at once (Old Road: Well Travelled; Forest Edge:
## Magical Edge, which also weighs Fonts and the Font-Keeper by "fonts_weight"
## and pays "quiet_essence" at dawn after a night with no road event). Pools hold
## event ids (once-per-run ones drop out once seen; Fonts and the Font-Keeper
## sit in two pools but still happen once a run).
const EVENT_SHARED := ["fog", "weep"]
const EVENT_POOLS := {
	"road": ["fonts", "keeper"],                    ## Old Road, Forest Edge
	"heights": ["mine", "shrine", "woods"],         ## Hillside Clearing, Cliff Edge
	"river": ["ferry", "coach", "wagon", "widow"],  ## Quiet Lakeside, Abandoned Town
	"cursed": ["fonts", "keeper", "shrine", "scarecrow"],   ## Swamp Turnpike, Sunken Chapel
}
const EVENT_SHARED_SHARE := 0.3   ## with FOG_WEIGHT / MIST_WEIGHT: Moira in ~16% of full runs

## Fog Cloud (repeatable). Follow the Wheel Tracks: +1 gate tonight (on a map
## with no forks, TRACKS_HEAL of max flame instead), and TRACKS_WRECK_CHANCE that the
## tracks end at a wreck not yet seen (the Abandoned Stagecoach or the Burned
## Wagon, even odds), whose event follows. Light the Lamp: pay LAMP_COST of max
## flame for an extra die slot in wave 3 tonight, holding a LAMP_DIE. Call into
## the Fog: CALL_GIFT_CHANCE that a lost spirit heals CALL_HEAL of max flame and offers a
## CALL_DIE (yours to refuse), else a Mist Wisp ambush paying CALL_ESSENCE + the
## leg's number x CALL_ESSENCE_LEG Essence.
const TRACKS_HEAL := 0.06
const TRACKS_WRECK_CHANCE := 0.4
const LAMP_COST := 0.1
const LAMP_DIE := "steam"
const CALL_GIFT_CHANCE := 0.5
const CALL_HEAL := 0.08
const CALL_DIE := "ashen_vent"
const CALL_ESSENCE := 3
const CALL_ESSENCE_LEG := 2


## Friendly events: a connected pair, once per run each, either order. Neither
## needs the other: whichever comes second can check partner_met() and read what
## the first left in Run.friend_flags. FRIENDLY_LIVE lists the ones that can
## show up.
const FRIENDLY_LIVE := ["fonts", "keeper"]
## Fog Cloud's draw weight (Moira needs it first). Retune with MIST_WEIGHT
## whenever the event pool changes, to keep Moira at ~15% of runs:
## current pool 1.0 / 3.25; Fonts 1.25 / 3.75; Fonts + Font-Keeper 1.5 / 4.25;
## + Burned Wagon 1.75 / 4.75; with EVENT_PITY 0.1 (more events, so Moira's
## condition is met more often) and the Forge Widow, 1.75 / 2.5 keeps her
## at about 17% of full runs. Since the pair pools (Fog and Moira alone in
## EVENT_SHARED), these weigh only against each other: tune EVENT_SHARED_SHARE.
const FOG_WEIGHT := 1.75

## Four Fonts in the Forest (friendly, pairs with the Font-Keeper): one font per final
## boss. Offer FONT_COST of max flame at one: that boss leaves the final pool for the
## run (if it was the one waiting, another is drawn), you swear its Oath
## (font_only, never offered elsewhere), and the other three fonts crumble.
const FONT_COST := 0.06
const KEEPER_HEAL := 0.06        ## The Font-Keeper: Rest at the Tree heals this share of max flame (and +1 reroll every wave tonight)
const KEEPER_LATE_COST := 0.1  ## ... walked past the Fonts: offering through her costs this share of max flame
## Each font's name: a vague hint at its final boss, never his or her name.
const FONT_NAMES := {"ember_king": "Font of the Gilded Crown", "horace": "Font of the Turning Star",
	"robert": "Font of the Red Halo", "ana": "Font of Falling Ash"}
const FONT_OATHS := {"ember_king": "ember_crown", "horace": "practiced_eye", "robert": "red_altar", "ana": "ash_queen"}
const CROWN_SOAK := 0.5      ## Ember Crown: the first spirit to reach the fire each wave deals this share
const PRACTICED_REACH := 0.08   ## Practiced Eye: Char's reach +this per wave of the night (wave 1 +8%, 2 +16%, 3 +24%)
const ALTAR_STANDING := 0.85  ## Red Altar: while this wave's altar stands, spirits deal this much to the fire
const ALTAR_FALLEN := 1.05    ## ... once it's broken, this much (till the wave ends)
const ALTAR_WALL_HP := 0.5    ## ... its hp, as a share of a level-1 Ember Wall's
const ASH_QUEEN := 0.13      ## Ash Queen: Char damage per Ashes die showing when a wave starts
const ASH_QUEEN_MAX := 3     ## ... counting at most this many
const ASH_QUEEN_DIE := "ash" ## ... and swearing it adds this die to the bag

## The Merchant: not a road event. He always waits on the road right after
## night 6 (after that night's road event, if any). At that visit, a
## MERCHANT_SECOND_CHANCE roll books a second, smaller visit on a later night.
const MERCHANT_NIGHT := 6             ## Run.night (0-based) of the guaranteed visit: right after night 6
const MERCHANT_SECOND_CHANCE := 0.25


## Ember Shrine: at most once per run.
const SHRINE_OFFER_COST := 0.15   ## Kneel and Offer: share of max flame paid
const SHRINE_REROLLS := 1         ## ...for this many extra rerolls every wave, rest of run
const SHRINE_TAKE_HEAL := 0.2    ## Take the Embers: share of max flame gained
const SHRINE_CURSE_HP := 1.25     ## ...but tonight's spirits have this much HP

## Abandoned Stagecoach: at most once per run. Searching it turns up one random
## die (from the dawn pool); taking it means its lost passengers follow you:
## every wave tonight brings this many extra Wisps.
const COACH_HAUNT_SPIRITS := 2

## The Burned Wagon: at most once per run. Pick 1 of WAGON_DICE dice from the
## normal pool (never one you have MAX_DIE_COPIES of), each with one random
## non-Ashes face cracked to a Cinder face. Pulling it from the embers burns
## Char's hands: tonight he deals WAGON_BURN of his damage. Or leave them and
## salvage WAGON_SALVAGE Essence.
const WAGON_DICE := 3
const WAGON_BURN := 0.75
const WAGON_SALVAGE := 3

## The Forge Widow: at most once per run, and only while the bag holds more
## dice than tonight's slots (fusing leaves one fewer). She welds two plain
## dice of different kinds into one: for each pair of opposite faces (1-6,
## 2-5, 3-4) you choose which die gives it, then one face of the result that
## isn't Ashes cracks into a Cinder Spitter (your pick). The fused die is its
## own bag entry and counts toward the 3-copy rule for both kinds.
const WIDOW_PAIRS := [[0, 5], [1, 4], [2, 3]]

## The Ferryman's Toll (repeatable): pay FERRY_FLAME of max flame, trade a die for a random
## one "the river took", or ford the river (soaked dice: no rerolls in wave 1,
## at most FERRY_SOAKED_W2 in wave 2). Paying in flame, FERRY_BLESS_CHANCE that
## he blesses the night: Char starts it at Kindle level 1 (the other ways, never).
const FERRY_FLAME := 0.12
const FERRY_SOAKED_W2 := 1
const FERRY_BLESS_CHANCE := 0.5

## Lights in the Trees (repeatable). Follow them deep: WOODS_DEEP_CHANCE to find
## a cache (swear 1 of WOODS_OATHS Oaths, Uncommon or better, on top of the
## usual dawn pick), else lost: no Oath pick at the next dawn. Trade with the
## lights: give up one of up to WOODS_TRADE_SHOWN sworn Oaths for 1 of
## WOODS_TRADE_OFFER a rarity higher. Bottle a light: the first hit on the fire
## tonight does nothing. A cache of oaths you all know holds WOODS_CACHE of max flame.
const WOODS_DEEP_CHANCE := 0.5
const WOODS_OATHS := 2
const WOODS_TRADE_SHOWN := 3
const WOODS_TRADE_OFFER := 2
const WOODS_CACHE := 0.15

## Up to `count` unsworn Oaths one rarity above `old_id`'s (Lights in the
## Trees' trade), fitting the dice owned more often. Empty for a Unique Oath or
## one tied to a place (mine, mist, fonts, merchant).
static func woods_trade_offer(rng: RandomNumberGenerator, oaths_owned: Array, old_id: String, count: int) -> Array:
	if not _woods_plain(old_id):
		return []
	var r: int = RARITY_ORDER.find(OATHS[old_id].get("rarity", "uncommon"))
	if r < 0 or r >= RARITY_ORDER.size() - 1:
		return []
	var left := []
	for id in OATHS:
		if not id in oaths_owned and _woods_plain(id) and OATHS[id].get("rarity", "uncommon") == RARITY_ORDER[r + 1] and (not id in LOCKED_OATHS or Profile.is_unlocked(OATHS[id].get("unlock", id))):
			left.append(id)
	var have := owned_faces()
	var out := []
	while out.size() < count and not left.is_empty():
		var pick := _weighted_oath(rng, left, have)
		left.erase(pick)
		out.append(pick)
	return out

## Sworn Oaths the lights would trade (one rarity up is on offer).
static func woods_tradeable(oaths_owned: Array) -> Array:
	return oaths_owned.filter(func(id): return not woods_trade_offer(RandomNumberGenerator.new(), oaths_owned, id, 1).is_empty())

static func _woods_plain(id: String) -> bool:
	var o: Dictionary = OATHS.get(id, {})
	return not o.is_empty() and not o.get("mine_only", false) and not o.get("mist_only", false) and not o.get("font_only", false) and not o.get("scarecrow_only", false) and not o.get("merchant_only", false)

## The Old Ember Mine (repeatable, push your luck). Each dig is safe with
## MINE_SAFE[n] (n = digs so far) and adds MINE_GAIN + n * MINE_GAIN_STEP flame
## to the pile; leave any time to bank the pile. A cave-in loses the pile and
## MINE_CAVE_IN of max flame on top.
const MINE_SAFE := [0.7, 0.6, 0.5, 0.4, 0.3]
const MINE_GAIN := 8.0
const MINE_GAIN_STEP := 2.0
const MINE_CAVE_IN := 0.1

## A Weeping in the Mist (once per run, legs 2-3, not boss nights or the final night, only once
## the Fog Cloud has come): seek Moira out for a two-wave fight before the night
## (Mist Wisps, then Moira and an escort), or hurry past and every spirit
## tonight is MIST_HURRY faster. Drawn MIST_WEIGHT times as often as others.
const MIST_WEIGHT := 2.5  ## with FOG_WEIGHT: ~17% of full runs meet Moira
const MIST_HURRY := 1.1
const MIST_HEAL := 25.0          ## after the fight, before the night
const MIST_OFFER := 2            ## Mist dice and Mist Oaths offered after the fight
const MOIRA_FOG_R := 140.0       ## each patch of fog she leaves
const MOIRA_FOG_STEP := 90.0     ## she leaves one every this far along her trail
const MOIRA_FOG_RANGE := 0.3     ## defenses inside her fog lose this share of range
const VEIL_R := 150.0            ## Mother's Veil: a spirit this close to the fire ...
const VEIL_SLOW := 0.25          ## ... slows every spirit this much ...
const VEIL_TIME := 3.0           ## ... for this long (once a wave)
const LINGER_TIME := 2.0         ## Lingering Mist: Vent slows cling on this long
const FOG_VENT_RANGE := 1.4      ## Endless Fog: Steam Vent reach
const FOG_TORCH_RANGE := 0.85    ## ... and Torch reach


## Moira's fight, wave 1: half a Fog Cloud ambush, so the fight is two waves
## that together weigh about what the ambush plus a boss wave would.
static func moira_wave1(night: int) -> Array:
	var out := []
	for i in ceili((3 + night * 2) / 2.0):
		out.append("mist_wisp")
	return out


## Moira's fight, wave 2: Moira and a few Mist Wisps.
static func moira_spirits(night: int) -> Array:
	var out := ["moira"]
	for i in 2 + night / 2:
		out.append("mist_wisp")
	return out


## After banishing Moira: up to `n` Mist dice (unowned copies left) or Oaths (unsworn).
static func mist_offer(rng: RandomNumberGenerator, kind: String, n: int = MIST_OFFER) -> Array:
	var pool: Array = MIST_DICE.filter(func(id): return Run.copies(id) < MAX_DIE_COPIES) if kind == "die" \
		else MIST_OATHS.filter(func(id): return not id in Run.oaths)
	var out := []
	while out.size() < n and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out
## Reaching the bottom (all 5 digs safe, ~2.5%) also swears this Unique Oath,
## found nowhere else. Until it exists in OATHS, the bottom just pays the pile.
const MINE_OATH := "heart_of_the_mine"
const MINE_OVERFLOW := 0.5       ## Heart of the Mine: share of overflow healing that raises max flame
const MINE_MAX_BONUS := 30.0     ## ...up to this much over the run
const MINE_ASH_HEAL := 2.0       ## ...and each Ashes showing at wave start heals this


## Call into the Fog: Essence for beating its Mist Wisp ambush.
static func fog_call_essence(night: int) -> int:
	return CALL_ESSENCE + CALL_ESSENCE_LEG * (leg_of(night) + 1)


## The Fog Cloud ambush: one wave of Mist Wisps, as many as the night's first wave.
static func ambush_spirits(night: int) -> Array:
	var out := []
	for i in 3 + night * 2:
		out.append("mist_wisp")
	return out


# ------------------------------------------------------------ wave modifiers
## From night 2 on, each wave has MOD_CHANCE to roll one of these (equal odds).
## Shown in the prep phase so the player can plan for it.
const MOD_CHANCE := 0.1
const WAVE_MODS := {
	"angry": {"name": "Angry", "desc": "The spirits move 20% faster."},
	"hearty": {"name": "Hearty", "desc": "Half the spirits have +50% HP (the bigger ones)."},
	"swarmy": {"name": "Swarmy", "desc": "Most spirits rush down the glowing trail."},
}
const ANGRY_SPEED := 1.2
const HEARTY_HP := 1.5
const HEARTY_SHARE := 0.5
const SWARM_SHARE := 0.75      ## this share of spirits take the swarm trail
const SWARM_GAP := 0.6         ## their spawn gap is multiplied by this


## A wave modifier id, or "" for none. night is 0-based.
static func roll_wave_mod(night: int, rng: RandomNumberGenerator) -> String:
	if night == 0 or rng.randf() >= MOD_CHANCE:
		return ""
	return WAVE_MODS.keys()[rng.randi() % WAVE_MODS.size()]


## ---- Difficulty: one ramp, two formulas ----------------------------------
## 1. level(night, wave): where a wave sits on the ramp. Each night is
##    WAVES_PER_NIGHT levels up and each wave WAVE_STEP more, so a night
##    opens a little below the last one's wave 3 (Char rebuilds the board
##    each night); each new leg steps back LEG_BACK levels, and a boss night's
##    waves 1-2 climb only BOSS_NIGHT_CALM a level each (the boss is the peak).
## 2. threat(night, wave) = (1 + THREAT_RAMP * level)^2, 1.0 on night 1 wave 1.
##    It is split between health (threat^HP_SHARE) and spirit count (the rest),
##    and Charged Wisps and the spawn gap follow from it. Nothing else ramps.
const THREAT_RAMP := 0.063
const LEG_BACK := 6.0
const WAVE_STEP := 2.0        ## levels per wave inside a night (above 1.5 = a dip at each night start)
const BOSS_NIGHT_CALM := 0.4
const HP_SHARE := 0.35        ## share of threat growth that goes into spirit health
const BASE_SPIRITS := 5.0     ## night 1 wave 1, before build scaling
const CHARGED_EVERY := 1.6    ## wave 3 gets a Charged Wisp per this much threat
const CHARGED_COST := 1.5     ## Wisps a Charged Wisp stands in for (its extra health)

## night and wave are 0-based.
static func level(night: int, wave: int) -> float:
	if night_in_leg(night) == NIGHTS_PER_LEG - 1 and wave < WAVES_PER_NIGHT - 1:
		return level(night - 1, WAVES_PER_NIGHT - 1) + BOSS_NIGHT_CALM * (wave + 1)
	return float(night * WAVES_PER_NIGHT) + WAVE_STEP * wave - LEG_BACK * leg_of(night)


static func threat(night: int, wave: int) -> float:
	return pow(1.0 + THREAT_RAMP * level(night, wave), 2.0)


## Charged Wisps in a regular wave 3.
static func charged_count(night: int, wave: int) -> int:
	if wave != WAVES_PER_NIGHT - 1 or is_boss_wave(night, wave):
		return 0
	return floori(threat(night, wave) / CHARGED_EVERY)


## Build scaling, against snowballing: more spirits and spirit health per
## dice slot beyond the first 3 and per Oath sworn this run.
const SLOT_COUNT_SCALE := 0.10   ## +10% spirits per extra dice slot
const SLOT_HP_SCALE := 0.05      ## +5% spirit health per extra dice slot
const OATH_COUNT_SCALE := 0.02   ## +2% spirits per Oath sworn
const OATH_HP_SCALE := 0.01      ## +1% spirit health per Oath sworn

static func build_scale(night: int, oaths: int) -> float:
	return 1.0 + SLOT_COUNT_SCALE * (dice_slots(night) - LOADOUT_SIZE) + OATH_COUNT_SCALE * oaths


static func build_hp_scale(night: int, oaths: int) -> float:
	return 1.0 + SLOT_HP_SCALE * (dice_slots(night) - LOADOUT_SIZE) + OATH_HP_SCALE * oaths


## Spawn list for one wave: Array of spirit kinds. night/wave are 0-based.
static func wave_spirits(night: int, wave: int, stop: String, rng: RandomNumberGenerator, boss_id := "dark_wisp", oaths := 0) -> Array:
	var charged := charged_count(night, wave)
	var count := maxi(1, roundi(BASE_SPIRITS * pow(threat(night, wave), 1.0 - HP_SHARE) * build_scale(night, oaths) - CHARGED_COST * charged))
	# Mist Wisps slip into night 1 from wave 2, thicker at misty stops (the lake).
	var mist_chance := 0.15 + 0.05 * level(night, 0) / WAVES_PER_NIGHT
	if night == 0:
		mist_chance = [0.0, 0.1, 0.2][wave]
	if night > 0 or wave > 0:   # some stops (the lake) breed more Mist Wisps
		mist_chance += STOPS.get(stop, {}).get("mist_bonus", 0.0)
	var boss := is_boss_wave(night, wave)
	if boss:   # the escort fills what the boss leaves of the budget; the boss comes a third of the way in
		count = maxi(2, roundi((1.0 - BOSS_SHARE) * boss_wave_health(night, oaths)
			/ (SPIRITS["wisp"]["hp"] * pow(threat(night, wave), HP_SHARE) * build_hp_scale(night, oaths))))
	var out := []
	for i in count:
		out.append("mist_wisp" if rng.randf() < mist_chance else "wisp")
	if stop == "swamp":   # the bog's own: Mud Wisps take some of the plain Wisps' places
		for i in out.size():
			if out[i] == "wisp" and rng.randf() < SWAMP_MUD_CHANCE:
				out[i] = "mud_wisp"
	if stop == "chapel":   # the chapel's own: a Bellringer or two among the Wisps
		var bells := 0
		for i in out.size():
			if bells < CHAPEL_BELL_MAX and out[i] == "wisp" and rng.randf() < CHAPEL_BELL_CHANCE:
				out[i] = "bellringer"
				bells += 1
	if night >= GNAW_FROM_NIGHT and not (boss and boss_id == "dark_wisp"):
		# Gnawing Wisps take a plain Wisp's place now and then (never in Carl's wave).
		var gnaws := 0
		for i in out.size():
			if gnaws < GNAW_MAX and out[i] == "wisp" and rng.randf() < GNAW_CHANCE:
				out[i] = "gnawing_wisp"
				gnaws += 1
	if night >= GLITCH_FROM_NIGHT and not boss:
		# Glitchy Wisps (a one-lane map turns them back into Wisps when they spawn).
		var glitches := 0
		for i in out.size():
			if glitches < GLITCH_MAX and out[i] == "wisp" and rng.randf() < GLITCH_CHANCE:
				out[i] = "glitchy_wisp"
				glitches += 1
	if night >= TRICK_FROM_NIGHT and has_forks(stop):
		# Trickster Wisps: only where there are forks to gate (no gate built: they come as Wisps).
		var tricks := 0
		for i in out.size():
			if tricks < TRICK_MAX and out[i] == "wisp" and rng.randf() < TRICK_CHANCE:
				out[i] = "trickster_wisp"
				tricks += 1
	if boss:
		out.insert(count / 3, boss_id)
		return out
	# Charged Wisps take spots in the back half of wave 3, so they come late.
	if wave == WAVES_PER_NIGHT - 1:
		var free := range(count / 2, count)
		for j in mini(charged, free.size()):
			var at: int = free.pop_at(rng.randi() % free.size())
			out[at] = "charged_wisp"
	return out


## Seconds between spawns (before the battle's ±20% jitter): SPAWN_GAP for
## BASE_SPIRITS spirits, shrinking as the wave grows (by SPAWN_GAP_EXP), so
## bigger waves come faster. Night 1: about 1.15 / 1.15 / 1.09.
const SPAWN_GAP := 1.15
const SPAWN_GAP_EXP := 0.3
const SPAWN_GAP_MIN := 0.55

static func spawn_gap(night: int, wave: int, oaths := 0) -> float:
	var count := BASE_SPIRITS * pow(threat(night, wave), 1.0 - HP_SHARE) * build_scale(night, oaths)
	return maxf(SPAWN_GAP_MIN, SPAWN_GAP * pow(BASE_SPIRITS / count, SPAWN_GAP_EXP))

## Does this stop's map get forks (and so gates)? Set "forks": false on a stop to drop them.
static func has_forks(stop: String) -> bool:
	return STOPS.get(stop, {}).get("forks", true)


## Total health of a regular wave (plain Wisps, before stop effects).
static func wave_health(night: int, wave: int, oaths := 0) -> float:
	return BASE_SPIRITS * SPIRITS["wisp"]["hp"] * threat(night, wave) * build_scale(night, oaths) * build_hp_scale(night, oaths)


## A boss wave's whole budget: BOSS_PEAK times the wave before it, so every leg's boss is the same step up.
static func boss_wave_health(night: int, oaths := 0) -> float:
	return BOSS_PEAK * wave_health(night, WAVES_PER_NIGHT - 2, oaths)


## Health multiplier for a boss's base hp. Same for every boss, so each keeps
## its own toughness relative to BOSS_HP_AVG.
static func boss_hp_scale(night: int, stop: String, oaths := 0) -> float:
	return BOSS_SHARE * boss_wave_health(night, oaths) / BOSS_HP_AVG * stop_hp(stop)


static func stop_hp(stop: String) -> float:
	if stop == "swamp":
		return SWAMP_HP
	if stop == "chapel":
		return CHAPEL_HP
	return 1.0


static func spirit_hp_scale(night: int, stop: String, oaths := 0, wave := 0) -> float:
	return pow(threat(night, wave), HP_SHARE) * build_hp_scale(night, oaths) * stop_hp(stop)

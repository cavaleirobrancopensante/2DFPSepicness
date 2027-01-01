class_name Data
## Every thing, weapon, creature, recipe and building of the game, in tables.

const ITEMS := {
	"wood": ["Wood", "Logs for building and for the fire."],
	"stone": ["Stone", "Good for walls and for a forge."],
	"ore": ["Iron Ore", "Smelt it at a forge."],
	"fibre": ["Rope Fibre", "Torn from bushes. It ties everything together."],
	"cloth": ["Cloth", "For bandages and bedrolls."],
	"cog": ["Brass Cog", "Torn out of a clockwork soldier."],
	"bread": ["Bread", "Fills the belly."],
	"berries": ["Berries", "A little food, a little water."],
	"raw_meat": ["Raw Meat", "Cook it on a campfire first, unless you are desperate."],
	"cooked_meat": ["Roast Meat", "A proper meal. It mends you too."],
	"waterskin": ["Waterskin", "A long drink. Fill an empty belt at any well."],
	"apple": ["Apple", "From the farm."],
	"bandage": ["Bandage", "Stops the bleeding: 30 health."],
	"medicine": ["Medicine", "The surgeon's best: 75 health."],
	"keg": ["Powder Keg", "Light it, throw it, run."],
	"lead": ["Lead Balls", "To roll into cartridges, or to feed the blunderbuss."],
	"packet": ["Cartridge", "Powder and ball in paper, for the musket."],
	"bolts": ["Iron Bolts", "For the Ratchet Repeater."],
	"hide": ["Brood Hide", "Tough as boards. It makes armour."],
	"claw": ["Brood Claw", "Sharp enough for a trap."],
	"ingot": ["Iron Ingot", "Smelted at the forge."],
	"egg": ["Brood Egg", "It is warm. Something moves inside."],
	"torch": ["Torch", "Light for the night. The Brood sees it as well."],
	"map": ["Chart", "The coast of the lost island."],
	"hatchet": ["Hatchet", "Fells trees. Fells other things as well."],
	"pickaxe": ["Pickaxe", "Breaks stone and ore."],
	"sabre": ["Sabre", "A horseman's blade. It lunges."],
	"musket": ["Musket", "One ball, one kill. It goes clean through."],
	"blunder": ["Blunderbuss", "Ten balls and a prayer."],
	"repeater": ["Ratchet Repeater", "The Clockwork's own gun, turned against it. Every bolt bursts."],
}
const STACK := {"hatchet": 1, "pickaxe": 1, "sabre": 1, "musket": 1, "blunder": 1, "repeater": 1, "map": 1,
	"packet": 60, "lead": 60, "bolts": 200, "wood": 50, "stone": 50, "waterskin": 5, "torch": 5, "keg": 10}

## eat: food, water, health
const EAT := {
	"bread": [30, 0, 0], "berries": [8, 8, 0], "raw_meat": [14, 0, -8], "cooked_meat": [45, 0, 12],
	"waterskin": [0, 55, 0], "apple": [14, 12, 2], "bandage": [0, 0, 30], "medicine": [0, 0, 75], "egg": [26, 10, -4],
}

## kind, damage, seconds between uses, reach or spread; for guns also magazine, seconds to reload, ammunition
const WEAPONS := {
	"hatchet": {"kind": "melee", "dmg": 30.0, "rate": 0.42, "reach": 2.7, "tree": 34.0, "rock": 8.0},
	"pickaxe": {"kind": "melee", "dmg": 26.0, "rate": 0.48, "reach": 2.7, "tree": 10.0, "rock": 36.0},
	"sabre": {"kind": "melee", "dmg": 58.0, "rate": 0.36, "reach": 3.1, "tree": 6.0, "rock": 4.0, "lunge": 9.0, "arc": true},
	"musket": {"kind": "gun", "dmg": 150.0, "rate": 0.35, "spread": 0.004, "mag": 1, "reload": 1.35, "ammo": "packet", "pellets": 1, "pierce": 3, "kick": 0.05},
	"blunder": {"kind": "gun", "dmg": 19.0, "rate": 0.4, "spread": 0.085, "mag": 1, "reload": 1.15, "ammo": "lead", "pellets": 11, "pierce": 1, "kick": 0.085, "range": 32.0},
	"repeater": {"kind": "gun", "dmg": 34.0, "rate": 0.105, "spread": 0.018, "mag": 30, "reload": 1.5, "ammo": "bolts", "pellets": 1, "pierce": 1, "kick": 0.016, "burst": 1.5, "auto": true},
	"keg": {"kind": "throw", "dmg": 190.0, "rate": 0.7, "burst": 5.5},
	"torch": {"kind": "melee", "dmg": 16.0, "rate": 0.5, "reach": 2.4, "tree": 2.0, "rock": 2.0},
}

## h: height of a sprite's first frame in metres.  px: that frame's height in pixels (see tools/cut_sprites.py)
const FOES := {
	"raptor": {"name": "Raptor", "side": "brood", "hp": 55.0, "h": 1.75, "px": 120, "r": 0.5, "speed": 6.6, "dmg": 9.0, "reach": 2.1, "wind": 0.28, "rest": 0.55, "xp": 10, "leap": 9.0,
		"drop": {"raw_meat": [0.6, 1, 1], "hide": [0.3, 1, 1], "claw": [0.35, 1, 1]}},
	"spitter": {"name": "Spitter", "side": "brood", "hp": 70.0, "h": 2.0, "px": 128, "r": 0.5, "speed": 3.9, "dmg": 13.0, "reach": 24.0, "keep": 11.0, "wind": 0.5, "rest": 1.5, "xp": 15, "shot": "acid",
		"drop": {"raw_meat": [0.5, 1, 1], "hide": [0.35, 1, 1]}},
	"brute": {"name": "Brute", "side": "brood", "hp": 420.0, "h": 2.5, "px": 128, "r": 1.0, "speed": 3.4, "dmg": 30.0, "reach": 3.2, "wind": 0.55, "rest": 1.0, "xp": 45, "charge": 13.0, "heavy": true,
		"drop": {"raw_meat": [1.0, 2, 4], "hide": [1.0, 1, 3], "claw": [0.6, 1, 2]}},
	"skywing": {"name": "Skywing", "side": "brood", "hp": 42.0, "h": 1.7, "px": 110, "r": 0.6, "speed": 9.0, "dmg": 11.0, "reach": 2.3, "wind": 0.1, "rest": 1.6, "xp": 14, "fly": 5.5,
		"drop": {"raw_meat": [0.5, 1, 1], "claw": [0.4, 1, 1]}},
	"tyrant": {"name": "The Tyrant", "side": "brood", "hp": 4200.0, "h": 6.4, "px": 220, "r": 1.9, "speed": 4.6, "dmg": 42.0, "reach": 5.6, "wind": 0.6, "rest": 0.9, "xp": 600, "charge": 15.0, "heavy": true, "boss": true,
		"drop": {"raw_meat": [1.0, 8, 10], "hide": [1.0, 6, 8], "claw": [1.0, 4, 6], "medicine": [1.0, 2, 2]}},
	"clock": {"name": "Clock Soldier", "side": "clock", "hp": 130.0, "h": 2.15, "px": 112, "r": 0.6, "speed": 3.5, "dmg": 16.0, "reach": 2.5, "wind": 0.4, "rest": 0.6, "xp": 22, "metal": true,
		"drop": {"cog": [0.85, 1, 2], "bolts": [0.7, 6, 14]}},
	"gearknight": {"name": "Gearknight", "side": "clock", "hp": 640.0, "h": 2.9, "px": 144, "r": 0.9, "speed": 2.7, "dmg": 34.0, "reach": 3.4, "wind": 0.6, "rest": 0.8, "xp": 80, "heavy": true, "metal": true,
		"drop": {"cog": [1.0, 3, 5], "ingot": [1.0, 2, 3], "bolts": [1.0, 15, 30]}},
	"rebel": {"name": "Rebel", "side": "rebel", "hp": 80.0, "h": 1.95, "px": 124, "r": 0.45, "speed": 3.6, "dmg": 17.0, "reach": 34.0, "keep": 14.0, "wind": 0.75, "rest": 2.3, "xp": 20, "shot": "ball",
		"drop": {"packet": [0.8, 2, 6], "lead": [0.5, 3, 8], "bread": [0.3, 1, 1], "cloth": [0.3, 1, 1]}},
}

## what, how many, what it costs, where (hand, workbench, forge, campfire)
const RECIPES := [
	["bandage", 1, {"cloth": 1}, "hand"],
	["torch", 1, {"wood": 2, "fibre": 1}, "hand"],
	["cloth", 1, {"fibre": 3}, "hand"],
	["hatchet", 1, {"wood": 4, "stone": 3, "fibre": 2}, "hand"],
	["pickaxe", 1, {"wood": 4, "stone": 5, "fibre": 2}, "hand"],
	["cooked_meat", 1, {"raw_meat": 1}, "campfire"],
	["medicine", 1, {"berries": 4, "bandage": 1}, "campfire"],
	["packet", 6, {"lead": 4, "cloth": 1}, "workbench"],
	["keg", 2, {"wood": 4, "fibre": 2, "lead": 4}, "workbench"],
	["armour", 1, {"hide": 4, "fibre": 3}, "workbench"],
	["ingot", 1, {"ore": 2, "wood": 1}, "forge"],
	["lead", 8, {"ore": 1}, "forge"],
	["bolts", 30, {"ingot": 1}, "forge"],
	["sabre", 1, {"ingot": 4, "hide": 1}, "forge"],
	["blunder", 1, {"ingot": 4, "wood": 6, "cog": 1}, "forge"],
	["repeater", 1, {"ingot": 5, "cog": 8, "hide": 2}, "forge"],
]

## size in metres, texture (or sprite), cost, strength
const BUILDS := {
	"floor": {"name": "Floor", "tex": "floor", "cost": {"wood": 4}, "hp": 260.0},
	"wall": {"name": "Plank Wall", "tex": "planks", "cost": {"wood": 5}, "hp": 260.0},
	"doorway": {"name": "Door", "tex": "planks", "cost": {"wood": 7}, "hp": 260.0},
	"palisade": {"name": "Palisade", "tex": "palisade", "cost": {"wood": 8}, "hp": 480.0},
	"stone_wall": {"name": "Stone Wall", "tex": "stone", "cost": {"stone": 10}, "hp": 950.0},
	"stairs": {"name": "Stairs", "tex": "planks", "cost": {"wood": 6}, "hp": 260.0},
	"spikes": {"name": "Claw Trap", "tex": "palisade", "cost": {"wood": 4, "claw": 2}, "hp": 220.0},
	"campfire": {"name": "Campfire", "sprite": "campfire", "h": 1.0, "cost": {"wood": 5, "stone": 4}, "hp": 90.0},
	"workbench": {"name": "Workbench", "sprite": "workbench", "h": 1.25, "cost": {"wood": 12, "stone": 4}, "hp": 200.0},
	"forge": {"name": "Forge", "sprite": "forge", "h": 2.3, "cost": {"stone": 20, "wood": 6}, "hp": 400.0},
	"chest": {"name": "Chest", "sprite": "chest", "h": 0.95, "cost": {"wood": 10, "fibre": 2}, "hp": 200.0},
	"bedroll": {"name": "Bedroll", "sprite": "bedroll", "h": 0.7, "cost": {"cloth": 3, "fibre": 2}, "hp": 60.0},
}

const SKILLS := {
	"gunner": ["Marksman", "+10% damage with every gun"],
	"blade": ["Swordsman", "+15% damage with every blade and tool"],
	"body": ["Hardy", "+15 health"],
	"wind": ["Tireless", "+20 breath, and hunger comes slower"],
	"hands": ["Woodsman", "+25% from every tree, bush and rock"],
	"drill": ["Drilled", "Reloads 10% faster"],
}


static func stack(id: String) -> int:
	return STACK.get(id, 20)


static var icons := {}


static func icon(id: String) -> Texture2D:
	if id == "armour": id = "hide"
	if not icons.has(id): icons[id] = load("res://assets/icons/%s.png" % id)
	return icons[id]

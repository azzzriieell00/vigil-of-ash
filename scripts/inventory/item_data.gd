class_name ItemData
extends Resource
## Anything that can sit in the inventory.

enum Category { WEAPON, ARMOR, CONSUMABLE, UPGRADE, KEY, LORE }
enum ArmorSlot { NONE, HEAD, CHEST, HANDS, LEGS, RING }

@export var id: StringName = &"item"
@export var display_name: String = "Item"
@export_multiline var description: String = ""
@export var category: Category = Category.CONSUMABLE
@export_range(0, 4) var rarity: int = 0
@export var max_stack: int = 1
@export var icon_color: Color = Color(0.8, 0.7, 0.5)
@export_group("Weapon")
@export var weapon: WeaponData
@export_group("Armor")
@export var armor_slot: ArmorSlot = ArmorSlot.NONE
@export var defense_physical: float = 0.0
@export var absorb_physical: float = 0.0
@export var absorb_fire: float = 0.0
@export var poise: float = 0.0
## Appearance slot this piece shows on the character (set_ashen, set_vigil, helm_visor, helm_greathelm).
@export var visual: StringName = &""
@export var weight: float = 0.0
@export_group("Consumable")
@export var heal_amount: float = 0.0
@export var embers_value: int = 0

const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Relic", "Legendary"]
const RARITY_COLORS := [Color(0.8, 0.78, 0.74), Color(0.55, 0.8, 0.55), Color(0.45, 0.65, 0.95), Color(0.85, 0.55, 0.95), Color(1.0, 0.72, 0.3)]


func rarity_name() -> String:
	return RARITY_NAMES[clampi(rarity, 0, 4)]


func rarity_color() -> Color:
	return RARITY_COLORS[clampi(rarity, 0, 4)]

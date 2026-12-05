extends Node

const ITEMS = {
	"water_bottle": {"name": "Water Bottle", "desc": "Clean water. +30 hydration.", "stack": 3, "use": {"hydration": 30}},
	"canned_food": {"name": "Canned Food", "desc": "Cold but filling. +25 hunger.", "stack": 3, "use": {"hunger": 25}},
	"dried_meat": {"name": "Dried Meat", "desc": "Salty jerky. +15 hunger, -5 hydration.", "stack": 3, "use": {"hunger": 15, "hydration": -5}},
	"bandage": {"name": "Bandage", "desc": "Patches you up. +15 health.", "stack": 3, "use": {"health": 15}},
	"coffee": {"name": "Old Coffee", "desc": "Bitter, but it works. Removes 3 hours of tiredness and gives +20 stamina.", "stack": 2, "use": {"hours_awake": -3, "stamina": 20}},
	"gold_ring": {"name": "Gold Ring", "desc": "Shiny. Traders like it. Can't be used.", "stack": 3, "use": {}},
	"camp_kit": {"name": "Camp Kit", "desc": "A rolled-up tent. Press C to set it up, and C near it to pack it. Can't be used from the backpack.", "stack": 1, "use": {}},
	"firewood": {"name": "Firewood", "desc": "Dry wood. Press F at your camp to light a fire that burns for 8 hours.", "stack": 5, "use": {}},
}

const BONUS = {
	"structure": [["bandage", 0.15], ["dried_meat", 0.25], ["coffee", 0.10], ["firewood", 0.35], ["camp_kit", 0.05]],
	"body": [["bandage", 0.20], ["gold_ring", 0.15], ["firewood", 0.10]],
	"crate": [["bandage", 0.25], ["coffee", 0.10], ["dried_meat", 0.20], ["firewood", 0.20]],
	"cache": [["gold_ring", 0.40], ["bandage", 0.30], ["camp_kit", 0.15]],
}

func _count_from(amount, per):
	var x = amount / per
	var n = int(floor(x))
	if randf() < x - n:
		n += 1
	return n

func roll_loot(loot, kind):
	var out = []
	if loot.has("hydration"):
		var n = _count_from(float(loot["hydration"]), 30.0)
		if n > 0:
			out.append({"id": "water_bottle", "count": n})
	if loot.has("hunger"):
		var n2 = _count_from(float(loot["hunger"]), 25.0)
		if n2 > 0:
			out.append({"id": "canned_food", "count": n2})
	for b in BONUS.get(kind, []):
		if randf() < b[1]:
			out.append({"id": b[0], "count": 1})
	return out

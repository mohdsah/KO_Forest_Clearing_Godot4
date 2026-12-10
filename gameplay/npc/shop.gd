class_name Shop
extends RefCounted
## V5: buy/sell rules for the test vendor. Pure logic on an InventoryManager,
## so it can be tested without UI. Gold never goes negative and nothing is
## taken unless the whole transaction succeeds.

const Db = preload("res://characters/equipment/item_database.gd")


## "ok", "unknown", "bad_qty", "not_for_sale", "no_gold", "inventory_full".
static func buy(inv: Node, item_id: String, qty := 1) -> String:
	var it: Resource = Db.get_item(item_id)
	if it == null:
		return "unknown"
	if qty < 1 or qty > maxi(1, it.max_stack) * 30:
		return "bad_qty"
	if it.buy_price <= 0:
		return "not_for_sale"
	var cost: int = it.buy_price * qty
	if not inv.call(&"can_afford", cost):
		return "no_gold"
	if not inv.call(&"can_add", item_id, qty):
		return "inventory_full"
	if not inv.call(&"spend_gold", cost):
		return "no_gold"
	inv.call(&"add_item", item_id, qty)
	return "ok"


## Sells `qty` (-1 = whole stack) from inventory slot `index`.
## Returns {"result": "ok"|"empty"|"not_sellable"|"bad_qty", "gold": int}.
static func sell(inv: Node, index: int, qty := -1) -> Dictionary:
	var e: Dictionary = inv.call(&"get_slot", index)
	if e.is_empty():
		return {"result": "empty", "gold": 0}
	var it: Resource = Db.get_item(e["id"])
	if it == null or it.sell_price <= 0:
		return {"result": "not_sellable", "gold": 0}
	if qty < 0:
		qty = int(e["qty"])
	if qty < 1 or qty > int(e["qty"]):
		return {"result": "bad_qty", "gold": 0}
	var got: int = inv.call(&"remove_at", index, qty)
	var value: int = it.sell_price * got
	inv.call(&"add_gold", value)
	return {"result": "ok", "gold": value}


static func message(result: String) -> String:
	return {"no_gold": "Not enough gold", "inventory_full": "Inventory full", "not_sellable": "The merchant won't buy that",
		"not_for_sale": "Not for sale", "unknown": "Unknown item", "bad_qty": "Invalid quantity", "empty": "Select an item first"}.get(result, "")

class_name VendorNPC
extends "res://gameplay/npc/npc.gd"
## V5 merchant, now a V6 NPC with merchant data (Merchant Aldric). Kept as its
## own class so V5 code and tests (vendor_name, stock, on_player_pick ->
## "open"/"walking", open_for, in_range, shop_requested) work unchanged.
## A click opens the shop directly (V5 behaviour) unless he has quest business.

const DEFAULT_DATA = preload("res://gameplay/npc/data/merchant_aldric.tres")


func _init() -> void:
	if data == null:
		data = DEFAULT_DATA

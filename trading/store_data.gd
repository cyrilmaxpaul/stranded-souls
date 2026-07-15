class_name StoreData
extends Resource
## A store's purchasable stock. `stock` maps item_id -> buy cost (in credits).
## Selling uses the item's own ItemData.trade_value, so it isn't listed here.

@export var store_name: String = "Trading Post"
## item_id -> buy cost in credits.
@export var stock: Dictionary = {}

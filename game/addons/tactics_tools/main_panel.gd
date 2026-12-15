@tool
extends TabContainer
## Hosts the Tactics tools as tabs.

const MapEditor := preload("res://addons/tactics_tools/map_editor.gd")
const DataEditor := preload("res://addons/tactics_tools/data_editor.gd")
const BalancePanel := preload("res://addons/tactics_tools/balance_panel.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var map_editor: Control = MapEditor.new()
	map_editor.name = "Map Editor"
	add_child(map_editor)
	var data_editor: Control = DataEditor.new()
	data_editor.name = "Game Data"
	add_child(data_editor)
	var balance: Control = BalancePanel.new()
	balance.name = "Balance Lab"
	add_child(balance)
	data_editor.data_saved.connect(map_editor.reload_data)
	data_editor.data_saved.connect(balance.reload_data)

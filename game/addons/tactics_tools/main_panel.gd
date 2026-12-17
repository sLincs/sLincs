@tool
extends TabContainer
## Hosts the Tactics tools as tabs.

const MapEditor := preload("res://addons/tactics_tools/map_editor.gd")
const DataEditor := preload("res://addons/tactics_tools/data_editor.gd")
const BalancePanel := preload("res://addons/tactics_tools/balance_panel.gd")
const SquirePreview := preload("res://addons/tactics_tools/squire_preview.gd")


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
	var squires: Control = SquirePreview.new()
	squires.name = "Squires"
	add_child(squires)
	if not Engine.is_editor_hint():
		return
	for arg in OS.get_cmdline_user_args():
		if arg == "--squires":
			current_tab = squires.get_index()
		elif arg.begins_with("--map-editor="):
			var stem := arg.trim_prefix("--map-editor=")
			if not map_editor.open_map(stem):
				push_warning("No battle map named %s" % stem)
				return
			current_tab = map_editor.get_index()
		else:
			continue
		await get_tree().process_frame
		EditorInterface.set_main_screen_editor("Tactics")
		await get_tree().process_frame
		if map_editor.is_visible_in_tree():
			print("Tactics / Map Editor — %s" % map_editor.path)
		return

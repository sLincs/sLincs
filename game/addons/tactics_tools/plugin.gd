@tool
extends EditorPlugin
## Adds the "Tactics" main screen (next to 2D / 3D / Script / AssetLib).

const MainPanel := preload("res://addons/tactics_tools/main_panel.gd")

var panel: Control


func _enter_tree() -> void:
	panel = MainPanel.new()
	panel.name = "TacticsTools"
	EditorInterface.get_editor_main_screen().add_child(panel)
	_make_visible(false)


func _exit_tree() -> void:
	if is_instance_valid(panel):
		panel.queue_free()


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if is_instance_valid(panel):
		panel.visible = visible


func _get_plugin_name() -> String:
	return "Tactics"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("GridMap", "EditorIcons")

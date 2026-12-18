@tool
extends VBoxContainer
## Balance Lab: pick attacker, defender and ability; see damage for every height
## difference and facing, and how many hits a KO takes. Uses the real Combat rules.

const SIDES: PackedStringArray = ["front", "side", "back"]

var db: GameData
var _attacker := OptionButton.new()
var _defender := OptionButton.new()
var _ability := OptionButton.new()
var _grid := GridContainer.new()
var _summary := Label.new()


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HFlowContainer.new()
	add_child(row)
	for pair in [["Attacker", _attacker], ["Defender", _defender], ["Ability", _ability]]:
		var l := Label.new()
		l.text = pair[0]
		row.add_child(l)
		row.add_child(pair[1])
	var swap := Button.new()
	swap.text = "Swap"
	swap.pressed.connect(_swap)
	row.add_child(swap)
	_attacker.item_selected.connect(func(_i: int) -> void: _fill_abilities())
	_defender.item_selected.connect(func(_i: int) -> void: _recalc())
	_ability.item_selected.connect(func(_i: int) -> void: _recalc())
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_summary)
	_grid.columns = 1 + SIDES.size()
	_grid.add_theme_constant_override("h_separation", 28)
	add_child(_grid)
	var note := Label.new()
	note.text = "Formula lives in src/core/combat.gd. Change data in the Game Data tab, Save, and this updates."
	note.modulate = Color(1, 1, 1, 0.6)
	add_child(note)
	reload_data()


func reload_data() -> void:
	db = GameData.load_all()
	var keep_a := _selected_id(_attacker)
	var keep_d := _selected_id(_defender)
	for ob in [_attacker, _defender]:
		ob.clear()
		for id in db.table("units"):
			var rec: Dictionary = db.table("units")[id]
			ob.add_item("%s (%s)" % [rec.get("name", id), rec.get("team", "?")])
			ob.set_item_metadata(ob.item_count - 1, id)
	_select_id(_attacker, keep_a, 0)
	_select_id(_defender, keep_d, _first_enemy_index())
	_fill_abilities()


func _first_enemy_index() -> int:
	for i in _defender.item_count:
		if db.get_record("units", _defender.get_item_metadata(i)).get("team") == "enemy":
			return i
	return 0


func _selected_id(ob: OptionButton) -> String:
	return str(ob.get_selected_metadata()) if ob.selected >= 0 else ""


func _select_id(ob: OptionButton, id: String, fallback: int) -> void:
	for i in ob.item_count:
		if ob.get_item_metadata(i) == id:
			ob.select(i)
			return
	if ob.item_count > 0:
		ob.select(clampi(fallback, 0, ob.item_count - 1))


func _swap() -> void:
	var a := _selected_id(_attacker)
	_select_id(_attacker, _selected_id(_defender), 0)
	_select_id(_defender, a, 0)
	_fill_abilities()


func _fill_abilities() -> void:
	var keep := _selected_id(_ability)
	_ability.clear()
	if _attacker.selected < 0:
		return
	var a := BattleUnit.from_data(db, _selected_id(_attacker))
	for ab in a.abilities:
		_ability.add_item(str(db.get_record("abilities", ab).get("name", ab)))
		_ability.set_item_metadata(_ability.item_count - 1, ab)
	_select_id(_ability, keep, 0)
	_recalc()


func _recalc() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	if _attacker.selected < 0 or _defender.selected < 0 or _ability.selected < 0:
		_summary.text = "Add units and abilities in the Game Data tab."
		return
	var a := BattleUnit.from_data(db, _selected_id(_attacker))
	var d := BattleUnit.from_data(db, _selected_id(_defender))
	var ability := db.get_record("abilities", _selected_id(_ability))
	var kind := Combat.effect_kind(d, ability)
	_summary.text = "%s  Lv%d  ATK %d  MAG %d  SPD %d   →   %s  Lv%d  HP %d  DEF %d  RES %d  SPD %d\n%s: %s, power %.2f, range %d-%d, %d MP.   Speed ratio %.2f (attacker turns per defender turn)." % [
		a.display_name, a.level, a.atk, a.mag, a.spd, d.display_name, d.level, d.max_hp, d.def, d.res, d.spd,
		ability.get("name", "?"), kind, float(ability.get("power", 1.0)),
		int(ability.get("min_range", 1)), int(ability.get("range", 1)), int(ability.get("mp_cost", 0)),
		float(a.spd) / float(d.spd)]
	_cell("Height diff", true)
	for s in SIDES:
		_cell(s.capitalize(), true)
	for dh in range(3, -4, -1):
		_cell("%+d" % dh, true)
		for s in SIDES:
			var amount := Combat.compute(a, d, ability, dh, s)
			if kind == "heal":
				_cell("heals %d" % amount)
			elif kind == "revive":
				_cell("revives with %d HP" % amount)
			else:
				_cell("%d   (%d hits)" % [amount, ceili(float(d.max_hp) / amount)])


func _cell(text: String, header: bool = false) -> void:
	var l := Label.new()
	l.text = text
	if header:
		l.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	_grid.add_child(l)

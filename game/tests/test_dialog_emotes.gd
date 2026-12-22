extends TestCase
## Dialogue emotes: every mood a battle file can name acts out its own face and motion.

const Emotes := preload("res://src/battle/dialog_emotes.gd")
const Portrait := preload("res://src/battle/dialog_portrait.gd")
const Model := preload("res://src/battle/models/battle_model.gd")


func test_every_dialogue_mood_has_an_emote_and_each_looks_different() -> void:
	check_eq(PackedStringArray(Emotes.EMOTES.keys()), BattleState.MOODS, "same moods in the same order")
	var seen := {}
	for mood: String in BattleState.MOODS:
		var looks := []
		for t in [0.0, 0.2, 0.7, 1.6, 3.1]:
			var state := Emotes.sample(mood, t)
			for key: String in Emotes.FACE:
				check(is_finite(state[key]) and absf(state[key]) <= 2.0, "%s %s" % [mood, key])
			check(state.head.length() < 45.0 and state.body.length() < 25.0, "%s stays in frame" % mood)
			looks.append(var_to_str(state))
		var key := "|".join(looks)
		check(not seen.has(key), "%s moves like %s" % [mood, seen.get(key, "")])
		seen[key] = mood


func test_emotes_animate_and_settle_into_their_mood() -> void:
	var laugh := Emotes.sample("laugh", 0.3)
	check(laugh.smile == 1.0 and laugh.lid == 1.0, "eyes closed in a smile")
	check(laugh.head != Emotes.sample("laugh", 0.45).head, "laughter keeps moving")
	var jolt := Emotes.sample("surprised", 0.2)
	var settled := Emotes.sample("surprised", 2.0)
	check(jolt.head.x < settled.head.x - 5.0, "surprise throws the head back first")
	check(jolt.wide > settled.wide and settled.wide > 0.5)
	check(Emotes.sample("angry", 1.0).brow_tilt < -0.5 and Emotes.sample("sad", 1.0).brow_tilt > 0.5)
	check(Emotes.sample("nod", 0.2).head.x != Emotes.sample("nod", 0.5).head.x)
	check(Emotes.sample("shake", 0.2).head.y != Emotes.sample("shake", 0.5).head.y)
	check(Emotes.sample("shrug", 0.4).shrug > 2.0, "shoulders up")
	check_eq(Emotes.sample("no_such_mood", 1.0), Emotes.sample("neutral", 1.0), "unknown moods act neutral")
	var calm := Emotes.sample("laugh", 0.5, 0.6)
	check(absf(calm.rise) < absf(laugh.rise) + 0.6, "quieter while the player reads")
	check(Emotes.blink("shocked").x == 0.0 and Emotes.blink("nervous").x > 2.0, "staring and fidgeting")


func test_each_spoken_word_gets_an_accent_in_the_moods_style() -> void:
	check(Emotes.beat("neutral", 1, "t") != Vector3.ZERO)
	check(Emotes.beat("angry", 1, "t").x > 0.0, "angry words jab down")
	check(Emotes.beat("shake", 1, "t").y != 0.0 and Emotes.beat("shake", 1, "t").x < 2.0, "a shaken head")
	check(Emotes.beat("joy", 1, "t").x < 0.0, "joyful words bounce up")
	check(Emotes.beat("neutral", 2, "?").x < 0.0 and Emotes.beat("neutral", 2, "?").z > 0.0, "questions lift and tilt")
	check(Emotes.beat("shout", 2, "!").x > 0.0, "an angry exclamation jabs")
	check(Emotes.beat("weak", 1, "t").length() < Emotes.beat("excited", 1, "t").length(), "the weak barely move")


func test_a_portrait_plays_its_mood_and_eases_between_lines() -> void:
	var db := GameData.load_all()
	var parts := Model.outfit(db, CharacterArt.load_manifest(), BattleUnit.from_data(db, "imani"), {})
	var face := Portrait.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(face)
	face.set_speaker(parts, "scared", "Wait!")
	check_eq(face._enamel.get_shader_parameter("pupil"), -0.6, "pinpoint pupils")
	var shoulders: Vector3 = face._bust.get_node("ArmL").position
	check(shoulders.y > face._rest.ArmL.y + 1.0, "shoulders drawn up")
	var pose := face._head.transform
	face._process(0.25)
	check(face._head.transform != pose, "the recoil moves the head")
	face.set_speaker(parts, "joy", "Phew.")
	check_eq(face._enamel.get_shader_parameter("pupil"), -0.6, "the same speaker eases out of the last face")
	face._process(0.5)
	check_eq(face._enamel.get_shader_parameter("pupil"), 0.0)
	check_eq(face._enamel.get_shader_parameter("smile"), 0.75)
	face.show_still(parts, "weak")
	check_eq(face._mood, "weak")
	check(not face.is_processing())
	face.free()


func test_battle_files_accept_every_mood() -> void:
	var db := GameData.load_all()
	for mood: String in BattleState.MOODS:
		var data := {"map": "training_grounds", "events": [{"on": "start", "do": [{"say": "pip", "text": "Hi.", "mood": mood}]}]}
		var errors := "\n".join(BattleState.validate_battle(db, data))
		check(not "say mood" in errors, "%s: %s" % [mood, errors])

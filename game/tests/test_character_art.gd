extends TestCase

const GEAR := ["practice_sword", "cloth_tunic", "leather_cap", "leather_gloves", "leather_boots"]


func test_gear_picks_the_walk() -> void:
	var art := CharacterArt.load_manifest()
	var lincs := PackedStringArray(["grandfathers_sword", "cloth_tunic", "leather_cap", "leather_gloves", "leather_boots"])
	check_eq(art.walk("lincs", art.outfit_index("lincs", lincs)).resource_path.get_file(), "01-lincs-level-1.tres")
	lincs.remove_at(0)  # the goblin took the sword
	check_eq(art.walk("lincs", art.outfit_index("lincs", lincs)).resource_path.get_file(), "01-lincs-level-1-unarmed.tres")
	check_eq(art.outfit_index("lincs", PackedStringArray()), 0, "nothing worn: the uniform")
	check_eq(art.outfit_index("imani", PackedStringArray(GEAR)), 1)
	check_eq(art.outfit_index("imani", PackedStringArray(GEAR.slice(1))), 0, "never draws a sword she doesn't carry")
	check_eq(art.outfit_index("odran", PackedStringArray()), 0, "a single look is kept whatever is worn")
	check_eq(art.outfit_index("rhen", PackedStringArray(GEAR)), -1, "no art")
	check(art.walk("rhen", 0) == null)


func test_every_battle_unit_with_art_has_a_walk_and_faces() -> void:
	var art := CharacterArt.load_manifest()
	var db := GameData.load_all()
	for unit_id in ["lincs", "imani", "pip", "lys", "odran", "goblin"]:
		check(art.has_art(unit_id), unit_id)
		var worn := PackedStringArray(db.get_record("units", unit_id).get("equipment", []))
		var outfit := art.outfit_index(unit_id, worn)
		var drawn: Array = art.outfits[art.characters[unit_id].outfits[outfit]].duplicate()
		drawn.sort()
		var sorted := Array(worn)
		sorted.sort()
		check_eq(drawn, sorted, unit_id + " is drawn in exactly the gear it starts with")
		check(art.walk(unit_id, outfit) != null, unit_id)
		for mood in CharacterArt.FACE_MOODS:
			var bubble := art.face(unit_id, outfit, mood) as AtlasTexture
			check(bubble != null, "%s %s" % [unit_id, mood])
			check_eq(bubble.region.size, Vector2(160, 180))
	check(art.face("pip", 0, "joy").region != art.face("pip", 1, "joy").region, "the uniform has its own faces")
	check_eq(art.face("pip", 1, "sulk").region, art.face("pip", 1, "neutral").region, "unknown moods look neutral")
	check_eq(art.face("pip", 1, "laugh").region, art.face("pip", 1, "joy").region, "a laugh borrows the joyful face")
	check_eq(art.face("pip", 1, "scared").region, art.face("pip", 1, "worry").region)
	for mood in BattleState.MOODS:
		check(CharacterArt.face_mood(mood) in CharacterArt.FACE_MOODS, mood)
	for mood in CharacterArt.JOYFUL + CharacterArt.TROUBLED:
		check(mood in BattleState.MOODS, "%s is a dialogue mood" % mood)


func test_a_kept_leather_cap_stays_in_the_portrait() -> void:
	var art := CharacterArt.load_manifest()
	var db := GameData.load_all()
	var worn := PackedStringArray(["practice_sword", "leather_cap", "bronze_armor", "leather_gloves", "leather_boots"])
	var look := art.dressed(db, "imani", "squire", worn)
	check_eq(look.outfit, 0, "without the tunic the walk starts from the uniform")
	check(look.layers.has("leather_cap") and look.layers.has("armor"), str(look.layers))
	check_eq(look.face_outfit, 1, "the portrait keeps the cap")
	worn[1] = "bronze_helm"
	check_eq(art.dressed(db, "imani", "squire", worn).face_outfit, 0, "a generic helm goes over the uncapped face")
	check_eq(art.dressed(db, "imani", "squire", PackedStringArray(GEAR)).face_outfit, 1, "the original outfit is unchanged")


func test_lincs_shows_his_hair_in_dialogue_and_keeps_the_map_avatar() -> void:
	var art := CharacterArt.load_manifest()
	var db := GameData.load_all()
	var hero := BattleUnit.from_data(db, "lincs")
	var look := art.dressed(db, hero.data_id, hero.job, hero.equipment)
	for mood: String in CharacterArt.FACE_MOODS:
		var plain := art.face("lincs", 0, mood).get_image().get_data()
		check(art.dressed_face(look, mood).get_image().get_data() == plain, mood)
		check(art.face("lincs", 1, mood).get_image().get_data() == plain, "direct bubble preview")
	var portrait := art.dressed_face(look, "neutral", "portraits", true)
	check(portrait.get_image().get_data() == art.face("lincs", 0, "neutral", "portraits").get_image().get_data())
	var map_face := art.dressed_face(look, "neutral", "portraits")
	check(map_face.get_image().get_data() == art.face("lincs", 1, "neutral", "portraits").get_image().get_data())
	check(map_face.get_image().get_data() != portrait.get_image().get_data())
	check_eq(look.frames, art.walk("lincs", 1))
	var imani := art.dressed(db, "imani", "squire", PackedStringArray(GEAR), false)
	check(art.dressed_face(imani).get_image().get_data() != art.face("imani", 0).get_image().get_data())


func test_lincs_bubbles_keep_armor_but_omit_the_helm_even_in_a_complete_set() -> void:
	var art := CharacterArt.load_manifest()
	var db := GameData.load_all()
	var glory := PackedStringArray(db.get_record("equipment_sets", "lincs_glory").pieces)
	for worn: PackedStringArray in [PackedStringArray(["bronze_helm", "bronze_armor"]), glory]:
		var look := art.dressed(db, "lincs", "squire", worn, false)
		var bubble := art.dressed_face(look, "joy").get_image()
		var plain := art.face("lincs", 0, "joy").get_image()
		var hair := Rect2i(0, 0, 160, 96)
		var shoulders := Rect2i(0, 120, 160, 40)
		check(bubble.get_region(hair).get_data() == plain.get_region(hair).get_data())
		check(bubble.get_region(shoulders).get_data() != plain.get_region(shoulders).get_data())
		var menu := art.dressed_face(look, "joy", "portraits").get_image()
		var pause := art.dressed_face(look, "joy", "portraits", true).get_image()
		check(menu.get_region(hair).get_data() != pause.get_region(hair).get_data())
		check(menu.get_region(shoulders).get_data() == pause.get_region(shoulders).get_data())

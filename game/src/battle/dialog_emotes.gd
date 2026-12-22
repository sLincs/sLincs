extends RefCounted
## Dialogue emotes for the 3D portrait, in the spirit of classic chat-head animation. Each mood
## holds a face, a pose, looping motion, an opening move, a speaking style for its words and how
## the speaker blinks and breathes. BattleState.MOODS lists the same names.
##
## Face, the enamel shader controls (0 leaves the face as modelled):
##   lid        upper lids lowered, 0 open to 1 at the eye line
##   smile      lower lids pushed up into an arch; with lid 1 the eyes close in a smile
##   squeeze    screwed shut in a chevron toward the nose
##   wide       -1 narrowed to 1 wide open
##   pupil      -1 pinpoint to 1 large
##   gaze       Vector2: x toward the listener (the speaker's left), y up, each -1 to 1
##   brow_lift  -1 lowered to 1 raised
##   brow_tilt  1 inner ends up (worry, sorrow) to -1 inner ends down (anger)
##   brow_skew  1 raises the left brow and lowers the right
##   wink       1 shuts the left eye, -1 the right. Blinks are the portrait's own.
## Pose, in degrees: head = (pitch, + chin down; yaw, + toward the listener; roll), body = (lean,
## + forward; turn; roll). rise lifts the whole bust and shrug the shoulders, in centimetres.
##
## Each emote may set: face, head, body, shrug; loops = [[kind, amount, rate in Hz], ...];
## intro = [kind, amount], played once at the start of the line; beat = [style, scale], the
## accent on each spoken word; blink = [rate, length], each relative to a calm 1;
## breath = [depth, rate], also relative to 1.

const FACE: PackedStringArray = ["lid", "smile", "squeeze", "wide", "pupil", "brow_lift", "brow_tilt", "brow_skew", "wink"]

const EMOTES := {
	# Everyday talk
	"neutral": {"loops": [["sway", 1.5, 0.22]]},
	"calm": {
		"face": {"lid": 0.28, "smile": 0.15}, "head": Vector3(2, 0, 3),
		"loops": [["sway", 2.5, 0.15]], "beat": ["sway", 0.6], "blink": [0.7, 1.3], "breath": [1.2, 0.7],
	},
	"serious": {
		"face": {"brow_lift": -0.3, "brow_tilt": -0.2, "lid": 0.1}, "head": Vector3(3, 0, 0),
		"beat": ["jab", 0.7], "blink": [0.6, 1.0],
	},
	"determined": {
		"face": {"brow_tilt": -0.5, "brow_lift": -0.15}, "head": Vector3(5, 3, 0), "body": Vector3(3, 0, 0),
		"loops": [["sway", 0.8, 0.2]], "intro": ["thrust", 0.5], "beat": ["jab", 1.1],
	},
	"confident": {
		"face": {"smile": 0.3, "brow_lift": 0.15}, "head": Vector3(-6, 4, -3), "body": Vector3(-2, 0, 0),
		"loops": [["sway", 1.5, 0.2]], "intro": ["nod", 1.0],
	},
	"proud": {
		"face": {"lid": 0.42, "smile": 0.2, "brow_lift": 0.25}, "head": Vector3(-12, -10, 4), "body": Vector3(-3, 0, 0),
		"loops": [["sway", 1.2, 0.15]], "beat": ["nod", 0.5], "blink": [0.6, 1.4],
	},
	"smug": {
		"face": {"brow_skew": 0.65, "lid": 0.4, "smile": 0.35}, "head": Vector3(-5, -6, -7),
		"loops": [["tilt", 2.0, 0.3]], "beat": ["nod", 0.6],
	},
	"thinking": {
		"face": {"gaze": Vector2(0.75, 0.9), "brow_skew": 0.45, "lid": 0.15}, "head": Vector3(-6, 10, 8),
		"loops": [["nod", 1.5, 0.5], ["wander", 0.15, 0.3]], "beat": ["nod", 0.5], "blink": [0.6, 1.0],
	},
	"curious": {
		"face": {"wide": 0.3, "pupil": 0.25, "brow_lift": 0.45}, "head": Vector3(2, 6, -12), "body": Vector3(4, 0, 0),
		"loops": [["tilt", 3.0, 0.35]], "beat": ["bounce", 0.6],
	},
	# Happy
	"joy": {
		"face": {"smile": 0.75, "brow_lift": 0.35}, "head": Vector3(-4, 4, 6),
		"loops": [["sway", 2.5, 0.35]], "beat": ["bounce", 1.0], "breath": [1.0, 1.2],
	},
	"laugh": {
		"face": {"smile": 1.0, "lid": 1.0, "brow_lift": 0.45, "brow_tilt": 0.2}, "head": Vector3(-12, 4, 5), "body": Vector3(-3, 0, 0),
		"loops": [["bob", 1.0, 4.2], ["nod", 4.0, 4.2], ["jostle", 0.6, 4.2]], "intro": ["toss", 1.0],
		"beat": ["bounce", 0.4], "blink": [0.0, 1.0],
	},
	"excited": {
		"face": {"wide": 0.5, "pupil": 0.3, "brow_lift": 0.7, "smile": 0.35}, "head": Vector3(-5, 4, 0), "body": Vector3(3, 0, 0),
		"loops": [["bob", 0.9, 2.6], ["tilt", 3.0, 1.3]], "beat": ["bounce", 1.3], "breath": [1.2, 1.8],
	},
	"cheer": {
		"face": {"smile": 1.0, "lid": 0.85, "brow_lift": 0.6}, "head": Vector3(-16, 0, 0), "body": Vector3(-4, 0, 0), "shrug": 1.5,
		"loops": [["bob", 1.2, 2.0], ["tilt", 3.0, 1.0]], "intro": ["toss", 1.2], "beat": ["bounce", 1.2], "blink": [0.0, 1.0],
	},
	"relieved": {
		"face": {"brow_tilt": 0.45, "brow_lift": 0.15, "lid": 0.35, "smile": 0.3}, "head": Vector3(5, 0, 4), "shrug": -1.0,
		"loops": [["sway", 1.5, 0.18]], "intro": ["drop", 1.0], "beat": ["sway", 0.6], "breath": [1.6, 0.6],
	},
	"warm": {
		"face": {"smile": 0.5, "lid": 0.22, "brow_tilt": 0.25}, "head": Vector3(2, 6, 10),
		"loops": [["sway", 2.0, 0.2]], "beat": ["sway", 0.7],
	},
	"wink": {
		"face": {"smile": 0.35, "brow_skew": -0.3}, "head": Vector3(-3, 6, 9),
		"loops": [["wink", 1.0, 0.22]], "intro": ["wink", 1.0], "beat": ["bounce", 0.7],
	},
	"taunt": {
		"face": {"lid": 0.3, "smile": 0.5, "brow_skew": -0.4}, "head": Vector3(-6, -4, 0),
		"loops": [["tilt", 7.0, 1.6], ["bob", 0.4, 3.2]], "beat": ["bounce", 1.0],
	},
	"cackle": {
		"face": {"lid": 0.5, "smile": 0.7, "brow_tilt": -0.55}, "head": Vector3(8, 0, 4), "body": Vector3(6, 0, 0), "shrug": 1.4,
		"loops": [["bob", 0.6, 5.0], ["jostle", 0.7, 5.0], ["tilt", 2.0, 0.7]], "beat": ["bounce", 0.5], "blink": [0.3, 1.0],
	},
	"evil_laugh": {
		"face": {"lid": 0.55, "smile": 0.8, "brow_tilt": -0.8, "brow_lift": -0.2}, "head": Vector3(-18, 0, 0), "body": Vector3(-4, 0, 0),
		"loops": [["bob", 0.9, 3.0], ["nod", 3.0, 3.0], ["jostle", 0.5, 3.0]], "intro": ["toss", 1.0],
		"beat": ["jab", 0.4], "blink": [0.0, 1.0],
	},
	# Sorrow and strain
	"worry": {
		"face": {"brow_tilt": 0.75, "brow_lift": 0.25, "wide": 0.1}, "head": Vector3(6, -4, -3),
		"loops": [["glance", 0.65, 0.45], ["nod", 1.0, 0.9]], "beat": ["nod", 0.7], "blink": [1.6, 1.0],
	},
	"sad": {
		"face": {"brow_tilt": 0.9, "brow_lift": 0.1, "lid": 0.38, "gaze": Vector2(0, -0.9)}, "head": Vector3(13, -4, -4), "shrug": -1.2,
		"loops": [["sway", 1.5, 0.12]], "beat": ["sway", 0.5], "blink": [0.6, 1.6], "breath": [1.3, 0.6],
	},
	"cry": {
		"face": {"squeeze": 1.0, "brow_tilt": 1.0, "brow_lift": 0.3}, "head": Vector3(14, -4, -6), "shrug": 0.8,
		"loops": [["sob", 1.0, 1.3]], "beat": ["tremble", 0.7], "blink": [0.0, 1.0],
	},
	"pleading": {
		"face": {"wide": 0.35, "pupil": 0.55, "brow_tilt": 0.9, "brow_lift": 0.45, "gaze": Vector2(0.3, 0.4)},
		"head": Vector3(-5, 6, 10), "body": Vector3(5, 0, 0),
		"loops": [["nod", 2.0, 2.2]], "beat": ["nod", 0.9], "blink": [1.2, 1.0],
	},
	"embarrassed": {
		"face": {"brow_tilt": 0.5, "smile": 0.25, "gaze": Vector2(-0.7, -0.6)}, "head": Vector3(9, -16, 6), "shrug": 0.9,
		"loops": [["peek", 1.0, 0.3]], "beat": ["sway", 0.5], "blink": [1.8, 1.0],
	},
	"ashamed": {
		"face": {"brow_tilt": 0.6, "lid": 0.45, "gaze": Vector2(-0.3, -1.0)}, "head": Vector3(18, -8, -3), "shrug": -0.6,
		"loops": [["sway", 0.8, 0.1]], "beat": ["sway", 0.3], "blink": [0.7, 1.4],
	},
	"nervous": {
		"face": {"brow_tilt": 0.5, "brow_lift": 0.15, "smile": 0.2, "wide": 0.15}, "head": Vector3(3, 0, 0), "shrug": 0.7,
		"loops": [["glance", 0.7, 0.9], ["tremble", 0.5, 1.0], ["tilt", 1.5, 1.1]], "beat": ["tremble", 0.7],
		"blink": [2.6, 1.0], "breath": [0.8, 1.9],
	},
	"scared": {
		"face": {"wide": 0.75, "pupil": -0.6, "brow_tilt": 0.9, "brow_lift": 0.7}, "head": Vector3(-2, -6, 0), "body": Vector3(-5, 0, 0), "shrug": 1.6,
		"loops": [["tremble", 1.0, 1.0], ["glance", 0.7, 1.1]], "intro": ["recoil", 1.0], "beat": ["tremble", 0.8],
		"blink": [0.5, 1.0], "breath": [1.0, 2.2],
	},
	"pain": {
		"face": {"squeeze": 0.9, "brow_tilt": 0.6, "brow_lift": -0.3}, "head": Vector3(10, -6, 10), "shrug": 1.0,
		"loops": [["tremble", 0.7, 1.0], ["sob", 0.4, 0.8]], "intro": ["flinch", 1.0], "beat": ["jab", 0.5],
		"blink": [0.0, 1.0], "breath": [1.2, 2.0],
	},
	"exhausted": {
		"face": {"lid": 0.55, "brow_tilt": 0.4, "gaze": Vector2(0, -0.4)}, "head": Vector3(10, -2, -5), "shrug": -0.8,
		"loops": [["sway", 1.5, 0.15]], "beat": ["sway", 0.4], "blink": [0.6, 2.0], "breath": [2.6, 0.65],
	},
	"weak": {
		"face": {"lid": 0.68, "brow_tilt": 0.5, "gaze": Vector2(0, -0.6)}, "head": Vector3(16, -3, -6), "shrug": -1.0,
		"loops": [["droop", 4.0, 0.14], ["tremble", 0.3, 1.0]], "beat": ["sway", 0.25], "blink": [0.4, 3.0], "breath": [0.7, 0.55],
	},
	"sleepy": {
		"face": {"lid": 0.62, "brow_lift": 0.1}, "head": Vector3(5, 0, 4),
		"loops": [["droop", 9.0, 0.17]], "beat": ["sway", 0.3], "blink": [0.4, 3.0], "breath": [1.3, 0.6],
	},
	"sigh": {
		"face": {"lid": 0.45, "brow_tilt": 0.35, "gaze": Vector2(0, -0.3)}, "head": Vector3(7, -3, 3), "shrug": -1.0,
		"loops": [["sway", 1.0, 0.15]], "intro": ["drop", 1.2], "beat": ["sway", 0.5], "breath": [1.5, 0.55],
	},
	# Anger
	"annoyed": {
		"face": {"lid": 0.38, "brow_lift": -0.25, "brow_skew": 0.25}, "head": Vector3(0, -5, -5),
		"loops": [["shake", 1.5, 1.1]], "intro": ["roll", 1.0], "beat": ["shake", 0.6], "blink": [0.8, 1.0],
	},
	"angry": {
		"face": {"brow_tilt": -0.8, "brow_lift": -0.45, "lid": 0.12}, "head": Vector3(7, 2, 0), "body": Vector3(3, 0, 0),
		"loops": [["pulse", 2.0, 0.9]], "intro": ["thrust", 0.5], "beat": ["jab", 1.2], "blink": [0.6, 1.0], "breath": [1.5, 1.3],
	},
	"furious": {
		"face": {"brow_tilt": -1.0, "brow_lift": -0.6, "wide": 0.15, "pupil": -0.45}, "head": Vector3(6, 0, 0), "body": Vector3(5, 0, 0), "shrug": 1.3,
		"loops": [["tremble", 0.9, 1.0], ["shake", 2.5, 2.2]], "intro": ["thrust", 1.0], "beat": ["jab", 1.6],
		"blink": [0.3, 1.0], "breath": [2.0, 1.7],
	},
	"menace": {
		"face": {"brow_tilt": -0.7, "brow_lift": -0.4, "lid": 0.3, "gaze": Vector2(0.2, 0.9)}, "head": Vector3(13, 4, -3), "body": Vector3(3, 0, 0),
		"loops": [["lean", 2.0, 0.2]], "beat": ["nod", 0.35], "blink": [0.25, 1.0],
	},
	"disgust": {
		"face": {"lid": 0.4, "brow_skew": -0.55, "brow_lift": -0.2, "gaze": Vector2(0.5, 0)}, "head": Vector3(-6, -15, -5), "body": Vector3(-4, -4, 0),
		"intro": ["recoil", 0.5], "beat": ["shake", 0.5],
	},
	"shout": {
		"face": {"brow_tilt": -0.4, "brow_lift": -0.1, "wide": 0.25}, "head": Vector3(-5, 2, 0), "body": Vector3(5, 0, 0),
		"intro": ["thrust", 1.0], "beat": ["jab", 1.5], "breath": [1.6, 1.1],
	},
	# Surprise and puzzlement
	"surprised": {
		"face": {"wide": 0.7, "pupil": -0.3, "brow_lift": 0.9}, "head": Vector3(-5, 0, 0),
		"intro": ["jolt", 1.0], "beat": ["bounce", 0.7],
	},
	"shocked": {
		"face": {"wide": 1.0, "pupil": -0.8, "brow_lift": 1.0, "brow_tilt": 0.3}, "head": Vector3(-7, 0, 0), "body": Vector3(-5, 0, 0), "shrug": 1.0,
		"loops": [["tremble", 0.4, 1.0]], "intro": ["jolt", 1.5], "beat": ["tremble", 0.4], "blink": [0.0, 1.0],
	},
	"confused": {
		"face": {"brow_skew": 0.6, "brow_lift": 0.2, "gaze": Vector2(0.4, 0.5)}, "head": Vector3(0, 4, 0),
		"loops": [["tilt", 10.0, 0.33], ["wander", 0.4, 0.25]], "beat": ["nod", 0.6], "blink": [0.8, 1.0],
	},
	"skeptical": {
		"face": {"brow_skew": 0.85, "gaze": Vector2(0.45, 0)}, "head": Vector3(-4, 12, 8), "body": Vector3(-3, 0, 0),
		"loops": [["nod", 1.2, 0.4]], "beat": ["nod", 0.5],
	},
	"dizzy": {
		"face": {"lid": 0.4, "brow_tilt": 0.4}, "loops": [["circle", 7.0, 0.6], ["wander", 0.9, 0.6]], "beat": ["sway", 0.3],
	},
	# Gestures
	"nod": {"face": {"smile": 0.15, "brow_lift": 0.15}, "loops": [["nod", 10.0, 1.5]], "beat": ["nod", 0.5]},
	"shake": {"face": {"brow_tilt": -0.2, "brow_lift": -0.2, "lid": 0.2}, "loops": [["shake", 13.0, 1.5]], "beat": ["shake", 0.5]},
	"shrug": {"face": {"brow_lift": 0.6, "brow_skew": 0.3, "lid": 0.15}, "loops": [["shrug", 2.6, 0.6]], "beat": ["nod", 0.6]},
	"whisper": {
		"face": {"lid": 0.2, "brow_lift": 0.15, "gaze": Vector2(0.6, 0)}, "head": Vector3(7, 14, 0), "body": Vector3(7, 6, 0),
		"loops": [["glance", 0.6, 0.35]], "beat": ["nod", 0.35], "breath": [0.6, 1.0],
	},
	"bow": {"face": {"lid": 0.3}, "loops": [["sway", 1.0, 0.2]], "intro": ["bow", 1.0], "beat": ["nod", 0.6]},
	"look_around": {"face": {"brow_lift": 0.25, "wide": 0.15}, "loops": [["look", 24.0, 0.22]], "beat": ["nod", 0.5]},
}


## The pose and face of `mood` at `time` seconds into its line. `energy` scales the looping
## motion: 1 while the line is spoken, less while the player reads it.
static func sample(mood: String, time: float, energy := 1.0) -> Dictionary:
	var emote: Dictionary = EMOTES.get(mood, EMOTES.neutral)
	var out := blank()
	var face: Dictionary = emote.get("face", {})
	for key: String in face:
		out[key] = face[key]
	out.head = emote.get("head", Vector3.ZERO)
	out.body = emote.get("body", Vector3.ZERO)
	out.shrug = float(emote.get("shrug", 0.0))
	var move := blank()
	for loop: Array in emote.get("loops", []):
		_loop(move, str(loop[0]), float(loop[1]), float(loop[2]), time)
	for key: String in move:
		out[key] += move[key] * energy
	var intro: Array = emote.get("intro", [])
	if not intro.is_empty():
		_intro(out, str(intro[0]), float(intro[1]), time)
	return out


static func blank() -> Dictionary:
	var state := {"head": Vector3.ZERO, "body": Vector3.ZERO, "rise": 0.0, "shrug": 0.0, "gaze": Vector2.ZERO}
	for key in FACE:
		state[key] = 0.0
	return state


static func blend(from: Dictionary, to: Dictionary, weight: float) -> Dictionary:
	var state := {}
	for key: String in to:
		state[key] = lerp(from.get(key, to[key]), to[key], weight)
	return state


## The head accent, in degrees, on the `word`th word of a line in `mood`. `end` is the word's
## last character, so a question lifts and tilts the head and an exclamation lifts it.
static func beat(mood: String, word: int, end: String) -> Vector3:
	var style: Array = EMOTES.get(mood, EMOTES.neutral).get("beat", ["nod", 1.0])
	var odd := word % 2 == 1
	var accent := Vector3.ZERO
	match str(style[0]):
		"nod":
			accent = Vector3(8.0 if odd else -5.0, sin(word * 1.7) * 9.0, cos(word * 1.2) * 4.0)
		"jab":
			accent = Vector3(9.0 if odd else 4.0, sin(word * 2.3) * 3.0, 0.0)
		"bounce":
			accent = Vector3(-6.0 if odd else -1.0, sin(word * 1.3) * 5.0, 7.0 if odd else -7.0)
		"sway":
			accent = Vector3(2.0, sin(word * 0.9) * 4.0, 6.0 if odd else -6.0)
		"shake":
			accent = Vector3(1.0, 9.0 if odd else -9.0, 0.0)
		"tremble":
			accent = Vector3(sin(word * 7.1), sin(word * 4.3), sin(word * 5.7)) * 3.0
	if end == "?":
		accent = Vector3(-10.0, accent.y, 7.0)
	elif end == "!":
		accent.x = 12.0 if style[0] == "jab" else -10.0
	return accent * float(style[1])


## Blink rate and length, relative to a calm speaker's 1.
static func blink(mood: String) -> Vector2:
	var b: Array = EMOTES.get(mood, EMOTES.neutral).get("blink", [1.0, 1.0])
	return Vector2(b[0], b[1])


## Breath depth and rate, relative to 1.
static func breath(mood: String) -> Vector2:
	var b: Array = EMOTES.get(mood, EMOTES.neutral).get("breath", [1.0, 1.0])
	return Vector2(b[0], b[1])


static func _loop(out: Dictionary, kind: String, amount: float, rate: float, time: float) -> void:
	var wave := TAU * rate * time
	var phase := fposmod(rate * time, 1.0)
	match kind:
		"sway":  # an easy shift of weight
			out.head += Vector3(0.0, 0.5 * sin(wave * 0.5 + 1.0), sin(wave)) * amount
			out.body.z += 0.3 * amount * sin(wave - 0.6)
		"nod":
			out.head.x += amount * sin(wave)
		"shake":
			out.head.y += amount * sin(wave)
		"tilt":
			out.head.z += amount * sin(wave)
		"lean":
			out.body.x += amount * sin(wave)
		"bob":  # bouncing up on every beat, chin lifting
			var hop := absf(sin(wave * 0.5))
			out.rise += amount * hop
			out.head.x -= 2.0 * amount * hop
		"jostle":  # shoulders shaking with laughter
			out.shrug += amount * absf(sin(wave * 0.5))
		"tremble":  # fear, rage or pain, too fast to read as a gesture
			out.head += Vector3(sin(time * 47.0) + sin(time * 31.0 + 1.3), sin(time * 41.0 + 2.1) + sin(time * 29.0), sin(time * 37.0 + 0.7)) * 0.5 * amount
		"sob":  # a catch of breath each cycle
			var gulp := pow(maxf(0.0, sin(wave)), 6.0)
			out.head.x -= 5.0 * amount * gulp
			out.shrug += 1.6 * amount * gulp
			out.rise += 0.8 * amount * gulp
		"circle":  # dazed: the head rolls round
			out.head += Vector3(sin(wave), 0.0, cos(wave)) * amount
			out.body.z += 0.3 * amount * cos(wave)
		"droop":  # nodding off: sink slowly, snap awake
			var sink := pow(phase / 0.8, 2.0) if phase < 0.8 else 1.0 - smoothstep(0.8, 0.9, phase)
			out.head.x += amount * sink
			out.lid += 0.35 * sink
		"glance":  # eyes dart to one side and back, the head following late
			out.gaze.x += amount * clampf(sin(wave) * 3.0, -1.0, 1.0)
			out.head.y += 6.0 * amount * clampf(sin(wave - 0.8) * 2.0, -1.0, 1.0)
		"peek":  # stealing a look at the listener, then away again
			var look := smoothstep(0.0, 0.08, phase) * (1.0 - smoothstep(0.28, 0.4, phase))
			out.gaze.x += 1.3 * amount * look
			out.head.y += 7.0 * amount * look
		"look":  # slow searching turns, the eyes leading
			out.head.y += amount * sin(wave)
			out.gaze.x += 0.7 * clampf(cos(wave) * 2.0, -1.0, 1.0)
		"wander":  # gaze drifting while thinking or dazed
			out.gaze += Vector2(sin(wave), 0.6 * sin(wave * 1.7 + 0.9)) * amount
		"pulse":  # sharp downward jabs
			out.head.x += amount * pow(maxf(0.0, sin(wave)), 4.0)
		"shrug":
			var lift := smoothstep(0.0, 0.2, phase) * (1.0 - smoothstep(0.5, 0.8, phase))
			out.shrug += amount * lift
			out.head.z += 3.0 * amount * lift
			out.brow_lift += 0.25 * lift
		"wink":
			out.wink += smoothstep(0.0, 0.03, phase) * (1.0 - smoothstep(0.09, 0.12, phase)) * amount


static func _intro(out: Dictionary, kind: String, amount: float, time: float) -> void:
	match kind:
		"jolt":  # snapping back in surprise
			var e := _envelope(time, 0.08, 0.15, 0.6) * amount
			out.head.x -= 14.0 * e
			out.body.x -= 5.0 * e
			out.rise += 1.5 * e
			out.wide += 0.4 * e
		"recoil":  # shrinking away
			var e := _envelope(time, 0.12, 0.3, 0.9) * amount
			out.head += Vector3(-6.0, -14.0, 0.0) * e
			out.body.x -= 7.0 * e
			out.shrug += 1.5 * e
		"drop":  # a long breath out: sink, then settle
			var e := _envelope(time, 0.35, 0.25, 1.0) * amount
			out.head.x += 14.0 * e
			out.shrug -= 1.5 * e
			out.rise -= 1.2 * e
			out.lid += 0.4 * e
		"toss":  # head thrown back
			var e := _envelope(time, 0.15, 0.2, 0.8) * amount
			out.head.x -= 15.0 * e
			out.body.x -= 4.0 * e
		"thrust":  # leaning into the line
			var e := _envelope(time, 0.12, 0.15, 0.7) * amount
			out.head.x += 6.0 * e
			out.body.x += 6.0 * e
		"bow":
			var e := _envelope(time, 0.4, 0.4, 0.8) * amount
			out.head.x += 22.0 * e
			out.body.x += 9.0 * e
			out.lid += 0.5 * e
		"flinch":  # a jerk away from the hurt
			var e := _envelope(time, 0.06, 0.1, 0.5) * amount
			out.head += Vector3(-5.0, -12.0, -8.0) * e
			out.squeeze += 0.25 * e
		"roll":  # eyes rolled up and across
			var turn := clampf(time / 0.9, 0.0, 1.0)
			var e := sin(PI * turn) * amount
			out.gaze += Vector2(-cos(PI * turn), 1.0) * e
			out.head.x -= 6.0 * e
		"nod":  # one firm nod
			out.head.x += 10.0 * _envelope(time, 0.12, 0.05, 0.35) * amount
		"wink":
			var e := _envelope(time, 0.08, 0.35, 0.2) * amount
			out.wink += e
			out.head.z += 4.0 * e


static func _envelope(time: float, attack: float, hold: float, release: float) -> float:
	return smoothstep(0.0, attack, time) * (1.0 - smoothstep(attack + hold, attack + hold + release, time))

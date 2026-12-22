extends RefCounted
## Rigs without hips. Translate only the torso so the exported joint tracks
## include the hover and dive while the unit's selection ring stays grounded.

static func pose(kind: String, joints: Dictionary, time: float, stride: float, walking: bool, strike: float, rest: float) -> void:
	var body: Node3D = joints.Torso
	var head: Node3D = joints.Head
	var breath := sin(time*2.8)
	var step := sin(stride)
	body.rotation = Vector3(0.32*strike, 0, 0)
	head.rotation = Vector3(-0.18 + 0.05*breath, 0, 0)
	match kind:
		"big_parrot", "bat":
			var bird := kind == "big_parrot"
			var phase := stride if walking else time*2.8*(2 if bird else 5)
			var beat := sin(phase)
			body.position.y = rest - 4*beat - 8*strike
			body.rotation.x += 0.3 if walking else 0.05*breath
			head.rotation.x -= 0.22 if walking else -0.17*strike
			for s: int in [-1, 1]:
				var side := "L" if s > 0 else "R"
				var wing: Node3D = joints["Wing"+side]
				var tip: Node3D = joints["Tip"+side]
				var flex := sin(phase-0.9)
				if bird:
					wing.rotation = Vector3(0.11*beat - (0.1 if walking else 0.62), s*(0.24+0.14*breath), s*(0.28+0.55*beat))
					tip.rotation.z = s*(0.43*flex - (0.18 if walking else 0.76))
					joints["Foot"+side].rotation.x = 0.6 if walking else 0.1*beat - 0.8*strike
				else:
					wing.rotation = Vector3(0.12*beat, s*0.22, s*0.36*beat)
					# Hinge about the inside finger to keep both panels stitched together.
					tip.basis = Basis(Vector3(-11*s, -78, 0).normalized(), s*(0.34*flex - 0.22))
			if bird:
				joints.Tail.rotation = Vector3(0.14+0.11*beat, 0.12*breath, 0)
		"ghost":
			body.position.y = rest + 5*breath + 2*step
			body.rotation.z = 0.09*breath
			joints.ArmL.rotation.x = -0.32 + 0.17*breath - 0.13*step - 0.61*strike
			joints.ArmR.rotation.x = -0.32 - 0.17*breath + 0.13*step - 0.61*strike
		"fire_bomb", "water_bomb":
			body.position.y = rest + 4*breath + 3*step
			body.rotation.z = 0.11*step + 0.06*breath
			body.rotation.x += 0.19 if walking else 0.0
			joints.Crown.rotation.z = 0.14*sin(time*8.4) + 0.12*step
			var fan := 0.17*breath + 0.32*step - 0.8*strike
			joints.FinL.rotation = Vector3(0, 0, fan)
			joints.FinR.rotation = Vector3(0, 0, -fan)
		"rock_crab":
			body.position.y = rest + breath + 2*absf(step)
			for s: int in [-1, 1]:
				var side := "L" if s > 0 else "R"
				joints["Claw"+side].rotation.y = -s*(0.12*breath + 0.59*strike)
				joints["Pincer"+side].rotation.x = -0.16 + 0.15*breath + 0.52*strike
				for i in 4:
					var swing := s*step*(1 if i%2 else -1)
					joints["Leg"+side+str(i)].rotation = Vector3(-0.34*swing, -0.11*step, s*0.18*maxf(0, swing))
		"earthworm", "water_creature":
			body.rotation.z = 0.1*breath + 0.15*step
			body.rotation.x += 0.09*step
			head.rotation.z = -0.7*body.rotation.z
			joints.Coil.rotation.y = 0.13*breath + 0.31*step

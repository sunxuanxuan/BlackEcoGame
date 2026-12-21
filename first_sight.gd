extends Node2D

# The waterline is 146 px below the top of this 940 x 430 fragment.
# The lamp emerges before the faces, and the eye is below the original tide.
const Ink = preload("res://mural_ink.gd")
const COAL := 0.065
const LIME := 0.87
var water_edge := PackedVector2Array()
var wash := ShaderMaterial.new()

func _ready() -> void:
	z_index = -2
	wash.shader = preload("res://first_sight.gdshader")
	material = wash
	wash.set_shader_parameter("origin",global_position)
	hide()

func expose(edge: PackedVector2Array, torch: Vector2, power: float, drawdown: float, clock: float) -> void:
	if water_edge != edge:
		water_edge = edge
		wash.set_shader_parameter("surface",edge)
	wash.set_shader_parameter("torch",Vector3(torch.x,torch.y,power))
	wash.set_shader_parameter("drain",drawdown)
	wash.set_shader_parameter("clock",clock)

func _draw() -> void:
	# Limewashed tunnel, scratched strokes converging on the breach.
	Ink.fill(self,0.60,[0,316,17,187,46,162,56,96,112,66,180,57,224,23,
		368,9,406,27,529,4,640,18,687,44,787,36,855,94,867,126,919,168,
		905,216,941,273,912,364,868,409,682,421,654,397,581,424,270,429,
		196,400,132,419,36,388])
	for i in 7:
		var x := 77 + i*61
		Ink.fill(self,0.41,[x,189-i*10,x+65,106-i*8,x+104,92-i*8,x+70,114-i*8])
	Ink.fill(self,0.29,[13,355,125,346,221,371,332,353,457,356,540,405,236,393,83,375])
	# The second socket is missing along with most of the far wall.
	Ink.fill(self,0.085,[445,379,498,319,477,296,519,251,486,235,550,194,
		530,161,613,106,667,118,730,83,768,111,805,87,833,136,895,162,
		882,234,913,281,880,368,827,397,738,382,693,406,621,373,546,401])
	_eye()
	_worker(Vector2(123,358),0.80,-0.22,0)
	_worker(Vector2(225,366),0.91,-0.09,1)
	_worker(Vector2(337,362),1.0,0,2)
	# Same bail, cap and flame as the two paintings above.
	Ink.lantern(self,Vector2(432,193),0.52)
	# Abandoned helmet and pick lying in the silt.
	draw_set_transform(Vector2(420,356),0.24,Vector2(0.84,0.84))
	_helmet()
	draw_set_transform(Vector2.ZERO)
	Ink.fill(self,COAL,[75,389,197,365,199,371,82,397])
	Ink.fill(self,COAL,[169,334,194,358,205,382,205,398,182,364])
	Ink.fracture(self,Vector2.ZERO,[Vector3(301,16,9),Vector3(286,52,5),Vector3(306,84,6),
		Vector3(267,110,4),Vector3(283,153,7),Vector3(255,188,3),Vector3(270,220,0.3)])
	Ink.fracture(self,Vector2.ZERO,[Vector3(283,153,3),Vector3(241,137,2),Vector3(210,151,0.3)])
	Ink.fracture(self,Vector2.ZERO,[Vector3(511,410,10),Vector3(470,371,6),
		Vector3(481,316,7),Vector3(448,296,5),Vector3(461,270,0.3)])
	Ink.fracture(self,Vector2.ZERO,[Vector3(758,41,7),Vector3(734,76,3),Vector3(752,115,8),
		Vector3(704,143,2),Vector3(697,177,0.4)])
	Ink.fracture(self,Vector2.ZERO,[Vector3(903,239,9),Vector3(858,216,8),
		Vector3(837,241,6),Vector3(776,225,5),Vector3(759,248,3),Vector3(718,256,0.3)])
	_silt()

func _eye() -> void:
	# A static print, with a tapered, unpainted pupil and no catchlight.
	draw_set_transform(Vector2(654,247),-0.16)
	Ink.fill(self,0.32,[-170,-9,-119,-52,-24,-80,78,-67,157,-36,61,-56,-37,-61])
	Ink.fill(self,0.37,[-138,17,-65,64,23,70,137,26,24,81,-78,71])
	Ink.fill(self,0.26,[-120,55,-54,87,39,88,-57,97])
	for i in range(-68,69):
		var x := i*2.0
		var h := 52.0 * (1.0 - pow(absf(x)/138.0,1.54))
		var slit := 17.0 * sqrt(maxf(0,1.0-pow(x/18.0,2)))
		var short := h*(1.0-slit/17.0)
		var shade := 0.60+0.12*sin(i*7.31)+0.10*cos(i*1.12)
		var pigment := Color(shade,shade,shade)
		for side in [-1,1]:
			var loss := 0.28*smoothstep(0.60,1.0,sin(i*0.25+side))
			var end := Vector2(x-side*8,side*(h+3.8*sin(i*2.1)-short*loss))
			var start := Vector2(x,side*(h-short))
			draw_line(start,end,pigment,2.6,true)
	Ink.fill(self,0.81,[-154,3,-87,-43,-16,-53,-88,-36])
	Ink.fill(self,0.64,[25,55,97,26,153,-4,101,35])
	Ink.fill(self,0.21,[78,-40,98,-33,76,-19,85,-14,63,7,68,-14,60,-24])
	Ink.fill(self,0.19,[-105,16,-82,10,-87,24,-69,38,-87,30])
	Ink.fill(self,0.31,[20,40,31,17,32,33,48,52,28,54])
	draw_set_transform(Vector2.ZERO)

func _helmet() -> void:
	Ink.fill(self,COAL,[-28,0,-23,-7,-19,-20,-8,-27,7,-26,20,-17,23,-6,33,-2,33,3,-28,4])
	Ink.fill(self,LIME,[-24,-4,-7,-8,28,-4])
	Ink.fill(self,0.68,[-16,-11,-12,-21,-5,-23,-10,-18])

func _worker(foot: Vector2, size: float, tilt: float, pose: int) -> void:
	draw_set_transform(foot,tilt,Vector2.ONE*size)
	# Split stance, coat, profile turned up toward the lamp.
	Ink.fill(self,COAL,[-26,-80,19,-78,39,-11,52,-4,50,1,17,0,-6,-52,-25,-7,
		-12,-2,-14,3,-53,2,-41,-32])
	Ink.fill(self,COAL,[-30,-58,-37,-109,-23,-143,-12,-151,-14,-179,18,-182,
		24,-164,18,-163,15,-149,5,-149,4,-139,22,-120,20,-74,28,-65])
	Ink.fill(self,0.43,[-31,-113,-21,-139,-10,-142,-20,-130])
	Ink.fill(self,LIME,[-11,-145,4,-137,13,-121,-5,-139])
	Ink.fill(self,0.53,[-16,-60,-6,-74,8,-70,-3,-69])
	match pose:
		0: # Stumbling back, one arm flung out behind.
			Ink.fill(self,COAL,[-18,-136,-59,-107,-85,-55,-72,-53,-46,-93,-11,-107])
			Ink.fill(self,COAL,[7,-130,37,-94,75,-116,79,-107,39,-75,16,-82])
		1: # Forearm shielding the face.
			Ink.fill(self,COAL,[-18,-127,48,-121,32,-181,25,-197,36,-199,47,-181,
				71,-105,56,-96,-18,-106])
			Ink.fill(self,LIME,[37,-172,51,-121,46,-127])
		2: # One miner holds the lantern high by its ring.
			Ink.fill(self,COAL,[-12,-136,45,-160,84,-205,98,-207,105,-196,98,-186,
				89,-185,57,-145,8,-114])
			Ink.fill(self,0.76,[9,-141,46,-162,82,-201,50,-155])
			Ink.fill(self,COAL,[-27,-132,-52,-87,-37,-48,-28,-52,-33,-86,-14,-113])
	draw_set_transform(foot+Vector2(0,-179*size).rotated(tilt),tilt-0.12,Vector2.ONE*size)
	_helmet()
	draw_set_transform(Vector2.ZERO)

func _silt() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 415
	for i in 140:
		var p := Vector2(rng.randf_range(52,888),rng.randf_range(361,421))
		var w := rng.randf_range(3,22)
		draw_set_transform(p,rng.randf_range(-0.32,0.32),Vector2(w,w))
		draw_colored_polygon(PackedVector2Array([Vector2(-1,0),Vector2(-0.4,-0.47),
			Vector2(0.55,-0.32),Vector2(1,0.17)]),Color(0.17,0.17,0.17,0.7))
	draw_set_transform(Vector2.ZERO)

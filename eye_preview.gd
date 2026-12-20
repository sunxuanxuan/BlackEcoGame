# Independent art study. Run with --script eye_preview.gd.
extends SceneTree

func _initialize() -> void:
	open.call_deferred()

func open() -> void:
	change_scene_to_file("res://second.tscn")
	await scene_changed
	var mine = current_scene
	var cart = mine.machinery.cart
	mine.checkpoint = cart.track(285,false) + Vector2.UP * 3
	mine.reset()
	mine.blackout.get_parent().hide()
	for child in mine.get_children():
		if child.get_script() == preload("res://pause_menu.gd"):
			child.set_process_input(false)
	for i in 28:
		await physics_frame
	paused = true
	mine.camera.position = cart.gate + Vector2(-400,-402)
	mine.camera.force_update_scroll()
	var overlay := CanvasLayer.new()
	overlay.layer = 8
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	mine.add_child(overlay)
	var study := Study.new()
	study.spot = cart.gate + Vector2(-130,-600)
	study.target = mine.miner.position
	study.view = mine.get_canvas_transform()
	overlay.add_child(study)
	root.title = "Black Echo  ·  黑暗中的注视  /  A   B   C"
	if "--capture" in OS.get_cmdline_user_args():
		study.set_process(false)
		for i in 3:
			study.choose(i)
			for tick in 105:
				study.step(1.0 / 60.0)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/be-study-%d.png" % i)
		quit()

class Study extends Node2D:
	const Eyes = preload("res://watcher_eyes.gd")
	const TITLES := ["A    岩 缝","B    残 环","C    兽 瞳"]
	const PAPER := Color(0.88,0.87,0.83)
	var eyes := Eyes.new()
	var spot: Vector2
	var target: Vector2
	var view: Transform2D
	var variant := 2
	var elapsed := 0.0
	var labels: Array[Label] = []
	var rng := RandomNumberGenerator.new()

	func _ready() -> void:
		for i in 3:
			labels.append(label(TITLES[i],Vector2(360+600*i,901),32))
		var hint := label("点击下方图样或按 A / B / C 切换矿道中的眼睛     ·     空格重播",Vector2(960,1012),23)
		hint.modulate.a = 0.56
		choose(variant)

	func label(content: String, center: Vector2, size: int) -> Label:
		var line := Label.new()
		line.text = content
		line.add_theme_font_size_override("font_size",size)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.size = Vector2(1040,60)
		line.position = center - line.size * 0.5
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(line)
		return line

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_A,KEY_B,KEY_C: choose(event.keycode - KEY_A)
				KEY_SPACE: choose(variant)
				KEY_ESCAPE: get_tree().quit()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if event.position.y > 625:
				choose(clampi(floori((event.position.x-60)/600),0,2))

	func choose(index: int) -> void:
		variant = index
		for i in 3:
			labels[i].modulate.a = 0.95 if i == index else 0.63
		elapsed = 0
		eyes.begin(spot,1.12,4,Eyes.Encounter.CRASH,spot + Vector2(130,600))
		queue_redraw()

	func _process(delta: float) -> void:
		step(delta)

	func step(delta: float) -> void:
		elapsed += delta
		if elapsed >= 5.6:
			choose(variant)
		eyes.advance(delta)
		eyes.observe(target)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0,620,1920,460),Color(0.013,0.013,0.013))
		draw_line(Vector2(90,622),Vector2(1830,622),Color(0.14,0.14,0.14),1.4)
		for i in 3:
			var center := Vector2(360+i*600,766)
			if variant == i:
				draw_colored_polygon([center+Vector2(-66,174),center+Vector2(12,172),
					center+Vector2(66,174),center+Vector2(-26,175)],Color(0.58,0.58,0.56))
			pair(i,center,3.55)
		pair(variant,view*spot,eyes.size_scale*view.get_scale().x)

	func pair(style: int, center: Vector2, zoom: float) -> void:
		if style == 2:
			eyes.draw_feral(self,center,zoom)
			return
		var opening := eyes.openness() * (1.0-eyes.blink_shut()) * (1.0-0.18*eyes.tension)
		if opening < 0.025:
			return
		var lift := 1.3*sin(eyes.life*1.38) + 3.0*(1.0-opening)
		for side in [-1,1]:
			# Lock the paper grain to each eye as the eyelids and gaze move.
			rng.seed = 1371 + side*213
			var origin := Vector2(side*30,lift-side*0.72)+eyes.look*Vector2(2,0.9)
			draw_set_transform(center+origin*zoom, -0.025, Vector2(side,1)*zoom)
			var aim := eyes.look * Vector2(side,1)
			var aperture: float = opening * (0.93 if side == 1 else 1.0)
			match style:
				0: fissure(aperture,aim)
				1: rings(aperture,aim)
		draw_set_transform(Vector2.ZERO)

	# Tapered, broken strokes. Keep a few dry slivers beyond the main mark.
	func stroke(a: Vector2,b: Vector2,width: float,ink: float) -> void:
		var n := (b-a).orthogonal().normalized()*width
		draw_colored_polygon([a,a.lerp(b,0.34)+n*0.55,b,a.lerp(b,0.55)-n*0.45],Color(PAPER,ink))

	func fissure(h: float, aim: Vector2) -> void:
		var pupil := aim.x*8.8 - 1.8
		var opacity := smoothstep(0.0,0.30,h)
		# A thin fault in the rock, interrupted by a moving patch of black.
		for i in 55:
			var x := rng.randf_range(-23,25)
			var arch := maxf(0.0,1.0-absf(x/25.0))
			var y := -0.052*x - h*arch*3.7 + rng.randf_range(-0.4,0.4)
			var lower := y+h*arch*rng.randf_range(4.0,7.5)
			var shine := smoothstep(3.0,6.0,absf(x-pupil))
			stroke(Vector2(x-1.4,lower),Vector2(x+2.8,y),1.35,opacity*shine*rng.randf_range(0.14,0.58))
		stroke(Vector2(-25,1),Vector2(-3,-h*3.8),1.42,0.68*opacity)
		stroke(Vector2(-7,-h*3.4),Vector2(28,-1.5),1.12,0.72*opacity)
		stroke(Vector2(13,-2.4),Vector2(34,-5.8),0.68,0.39*opacity)
		stroke(Vector2(-19,1),Vector2(-4,h*3.6),0.69,0.39*opacity)
		stroke(Vector2(3,3*h),Vector2(20,-0.5),0.85,0.5*opacity)
		stroke(Vector2(pupil-1.8,0.8),Vector2(pupil+0.7,-0.6),1.3*h,0.80*opacity)

	func rings(h: float, aim: Vector2) -> void:
		var iris := Vector2(aim.x*6-1,aim.y*1.7)
		var opacity := smoothstep(0.0,0.32,h)
		for i in 3:
			var radius: float = [8.3,10.3,6.95][i]
			var arc: Vector2 = [Vector2(-0.62,4.18),Vector2(0.25,2.48),Vector2(1.4,3.68)][i]
			for j in 32:
				var a := lerpf(arc.x,arc.y,j/32.0)
				var p := iris+Vector2.from_angle(a)*(radius+rng.randf_range(-0.36,0.36))
				var q := iris+Vector2.from_angle(a+(arc.y-arc.x)*0.064)*radius
				var strength := (0.88 if i==0 else 0.36)*rng.randf_range(0.52,1.0)
				stroke(p*Vector2(1,h),q*Vector2(1,h),1.95 if i==0 else 1.03,strength*opacity)
		var glint := (iris+Vector2(-2,-2.6))*Vector2(1,h)
		stroke(glint-Vector2(0.9,-1),glint+Vector2(2.1,-1),1.85*h,0.88*opacity)
		stroke(Vector2(-19,-1),Vector2(-1,-11*h),1.05,0.32*opacity)
		stroke(Vector2(-9,-8*h),Vector2(17,-9*h),1.2,0.42*opacity)
		stroke(Vector2(11,-8*h),Vector2(20,-6*h),0.62,0.33*opacity)

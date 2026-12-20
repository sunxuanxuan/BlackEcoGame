extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func shot(label: String) -> void:
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/be-"+label+".png")

func check_landing(mine,deck,at: Vector2,label: String) -> void:
	mine.checkpoint = at
	mine.reset()
	await frames(12)
	var gallery = mine.machinery
	deck.fall = 0.90
	gallery.place(deck)
	await frames(5)
	await shot(label+"-fall")
	for i in 30:
		if deck.down():
			break
		await physics_frame
	assert(deck.down() and deck.landing < 0.1)
	var seated: Transform2D = deck.plank.transform
	await frames(roundi(deck.settle_time*120*0.35))
	var lift: float = deck.end.y-deck.draw_tip(gallery.elapsed).y
	assert(lift > 8 and lift < 21 and deck.plank.transform == seated)
	await shot(label+"-bounce")
	await frames(roundi(deck.settle_time*120*0.5))
	var second: float = deck.end.y-deck.draw_tip(gallery.elapsed).y
	assert(second > 0 and second < lift*0.25)
	await frames(12)
	assert(deck.motion()==0 and deck.draw_tip(gallery.elapsed).distance_to(deck.end)<0.01)
	assert(deck.plank.transform == seated and deck.plank.collision_layer == 1)
	await shot(label+"-seated")
	mine.reset()
	assert(deck.landing==1 and deck.motion()==0)

func run() -> void:
	change_scene_to_file("res://second.tscn")
	await scene_changed
	var mine = current_scene
	var gallery = mine.machinery
	var t = mine.miner.throwing
	assert(t.echo_style==2, "The default must match preview 3 (charcoal)")
	var cart = gallery.cart
	var tub: Vector2 = cart.start-Vector2(0,98)
	mine.checkpoint = cart.start+Vector2(216,50)
	mine.reset()
	await frames(160)
	# Keep the torch and camera fixed for comparison on a slope.
	mine.miner.set_physics_process(false)
	mine.miner.facing = -1
	mine.miner.turn = -1
	mine.camera.position.x = mine.miner.position.x-205
	await frames(4)
	assert(gallery.glow(tub)==0 and gallery.light(cart.brake)>0.6 and gallery.patina(cart.brake)<0.13)
	await shot("cart-idle")
	# A free-air pulse has no artificial cut at the horizontal axis.
	var air: Vector2 = cart.start+Vector2(350,-137)
	var open = t.ripple(air,1.0)
	for limit in open.limits:
		assert(limit>open.reach)
	var outer: float = 0.39/t.DURATION
	var inner: float = (0.39-t.SPACING)/t.DURATION
	assert(t.ring_alpha(1,outer,0)<t.ring_alpha(1,inner,1))
	assert(t.ring_radius(open.reach,outer)>t.ring_radius(open.reach,inner))
	# A solid wall between the source and the cart prevents a false reveal.
	var source: Vector2 = cart.start-Vector2(80,98)
	var barrier = gallery.slab(cart.start-Vector2(40,188),cart.start-Vector2(40,36),9)
	await frames(2)
	gallery.flash(source,null)
	assert(gallery.signals_in_air[-1].limits[0]<40)
	if DisplayServer.get_name()!="headless":
		assert(gallery.signals_in_air[-1].front.material.get_shader_parameter("style")==2)
	await frames(65)
	assert(gallery.glow(tub)==0)
	barrier.queue_free()
	await frames(180)
	gallery.flash(source,null)
	await frames(15)
	assert(gallery.glow(tub)==0)
	await frames(39)
	assert(gallery.glow(tub)>0)
	await frames(230)
	var center: Vector2 = cart.point-Vector2(32,117)
	assert(gallery.contact(center-Vector2(6,0),center,{}))
	await frames(45)
	assert(gallery.glow(tub)>0.7 and gallery.glow(cart.brake)==0 and gallery.glow(cart.lever)==0)
	await shot("cart-echo")
	await frames(231)
	assert(gallery.glow(tub)==0 and gallery.signals_in_air.is_empty())
	await shot("cart-fade")
	mine.miner.set_physics_process(true)
	mine.checkpoint = Vector2(12980,795)
	mine.reset()
	await frames(48)
	await shot("timber-idle")
	var hit = t.cast_ray(Vector2(12980,683),Vector2(12845,471),3)
	assert(gallery.contact(Vector2(12980,683),hit.position,hit))
	await frames(44)
	await shot("timber-echo")
	await check_landing(mine,gallery.ramp,Vector2(12980,795),"ramp")
	await check_landing(mine,gallery.bridge,Vector2(14370,650),"bridge")
	print("Deck landing checks passed")
	print("Echo checks passed")
	mine.queue_free()
	for i in 24:
		OS.delay_msec(10)
		await process_frame
	quit()

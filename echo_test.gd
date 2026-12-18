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

func run() -> void:
	change_scene_to_file("res://second.tscn")
	await scene_changed
	var mine = current_scene
	var gallery = mine.machinery
	var t = mine.miner.throwing
	assert(t.echo_style==2, "The default must match preview 3 (charcoal)")
	var cart = gallery.carts[0]
	var tub: Vector2 = cart.start-Vector2(0,98)
	mine.checkpoint = Vector2(16416,550)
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
	var air := Vector2(16550,363)
	var open = t.ripple(air,1.0)
	for limit in open.limits:
		assert(limit>open.reach)
	var outer: float = 0.39/t.DURATION
	var inner: float = (0.39-t.SPACING)/t.DURATION
	assert(t.ring_alpha(1,outer,0)<t.ring_alpha(1,inner,1))
	assert(t.ring_radius(open.reach,outer)>t.ring_radius(open.reach,inner))
	# A solid wall between the source and the cart prevents a false reveal.
	var source := Vector2(16120,402)
	var barrier = gallery.slab(Vector2(16160,312),Vector2(16160,464),9)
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
	print("Echo checks passed")
	mine.queue_free()
	for i in 24:
		OS.delay_msec(10)
		await process_frame
	quit()

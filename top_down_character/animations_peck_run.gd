# Helper script to create peck and run animations
# Call this from duck.gd _ready() to add animations dynamically

extends Node

static func create_peck_animation() -> Animation:
	"""Create a peck animation - head bobs down quickly"""
	var anim = Animation.new()
	anim.resource_name = "peck"
	anim.length = 0.6  # Quick peck motion
	anim.loop_mode = Animation.LOOP_NONE
	
	# Head height - quick down and up motion
	var head_track = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(head_track, NodePath("Rig/NeckPositionCopy/HeadHeightOffset:position:y"))
	anim.track_insert_key(head_track, 0.0, -160.0)  # Start position
	anim.track_insert_key(head_track, 0.2, -220.0)  # Peck down
	anim.track_insert_key(head_track, 0.4, -200.0)  # Slight recovery
	anim.track_insert_key(head_track, 0.6, -160.0)  # Back to start
	
	# Body follows slightly
	var body_track = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(body_track, NodePath("Rig/BodyAnchor:position:y"))
	anim.track_insert_key(body_track, 0.0, -100.0)  # Start position
	anim.track_insert_key(body_track, 0.2, -130.0)  # Lean down
	anim.track_insert_key(body_track, 0.4, -120.0)  # Slight recovery
	anim.track_insert_key(body_track, 0.6, -100.0)  # Back to start
	
	return anim

static func create_run_animation() -> Animation:
	"""Create a run animation - faster waddle with bigger strides"""
	var anim = Animation.new()
	anim.resource_name = "run"
	anim.length = 0.8  # Faster than normal walk
	anim.loop_mode = Animation.LOOP_LINEAR
	
	# Body bounce - more exaggerated
	var body_track = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(body_track, NodePath("Rig/BodyAnchor:position:y"))
	anim.track_insert_key(body_track, 0.0, -100.0)
	anim.track_insert_key(body_track, 0.2, -70.0)  # Higher bounce
	anim.track_insert_key(body_track, 0.4, -100.0)
	anim.track_insert_key(body_track, 0.6, -70.0)  # Higher bounce
	anim.track_insert_key(body_track, 0.8, -100.0)
	
	# Head follows
	var head_track = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(head_track, NodePath("Rig/NeckPositionCopy/HeadHeightOffset:position:y"))
	anim.track_insert_key(head_track, 0.0, -160.0)
	anim.track_insert_key(head_track, 0.2, -130.0)  # Higher bounce
	anim.track_insert_key(head_track, 0.4, -160.0)
	anim.track_insert_key(head_track, 0.6, -130.0)  # Higher bounce
	anim.track_insert_key(head_track, 0.8, -160.0)
	
	# Left foot - faster kicks
	var foot_l_track = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(foot_l_track, NodePath("Rig/FootAnchorL/FootL:position:y"))
	anim.track_insert_key(foot_l_track, 0.0, 0.0)
	anim.track_insert_key(foot_l_track, 0.1, -80.0)  # Bigger kick
	anim.track_insert_key(foot_l_track, 0.2, 0.0)
	anim.track_insert_key(foot_l_track, 0.4, 0.0)
	anim.track_insert_key(foot_l_track, 0.5, -80.0)  # Bigger kick
	anim.track_insert_key(foot_l_track, 0.6, 0.0)
	anim.track_insert_key(foot_l_track, 0.8, 0.0)
	
	# Right foot - faster kicks (offset)
	var foot_r_track = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(foot_r_track, NodePath("Rig/FootAnchorR/FootR:position:y"))
	anim.track_insert_key(foot_r_track, 0.0, 0.0)
	anim.track_insert_key(foot_r_track, 0.3, -80.0)  # Bigger kick (offset)
	anim.track_insert_key(foot_r_track, 0.4, 0.0)
	anim.track_insert_key(foot_r_track, 0.7, -80.0)  # Bigger kick (offset)
	anim.track_insert_key(foot_r_track, 0.8, 0.0)
	
	return anim


extends CharacterBody3D

# Patch 6.36 — Phase 1 GTA On-Foot Character Controller
# Loads res://assets/custom_characters/male_hero/scene.gltf (Male Character PS1-Style)
# with automatic height normalization (~1.78m), day/night lit PS1 material conversion,
# and procedural 33-bone Skeleton3D animation (Idle / Walk / Sprint / Jump).
# Intentionally kept without class_name so pck_patch hot-loads cleanly via preload().

signal knocked_down(impact_kmh: float)

const MODEL_PATH := "res://assets/custom_characters/male_hero/scene.gltf"
const TARGET_HEIGHT_M: float = 1.78
const WALK_SPEED: float = 4.2
const SPRINT_SPEED: float = 7.4
const JUMP_VELOCITY: float = 5.15
const GRAVITY: float = 21.5
const TURN_SPEED: float = 11.0
const INACTIVE_POS := Vector3(9000.0, 0.0, 9000.0)
const KNOCKDOWN_DOWN_SEC: float = 1.25
const KNOCKDOWN_GETUP_SEC: float = 0.55
const KNOCKDOWN_IFRAME_SEC: float = 1.60

var is_on_foot: bool = false
var move_input: Vector2 = Vector2.ZERO # x = right(+)/left(-), y = back(+)/forward(-)
var camera_yaw: float = 0.0
var sprint_held: bool = false
var jump_requested: bool = false

var _fallback_car: Node3D = null
var _visual_pivot: Node3D
var _model_root: Node3D
var _shadow_mesh: MeshInstance3D
var _ray_shadow: RayCast3D
var _skeleton: Skeleton3D = null

var _bone_ids: Dictionary = {}
var _bone_rest_rots: Dictionary = {}
var _anim_phase: float = 0.0
var _idle_phase: float = 0.0
var _speed_blend: float = 0.0
var _air_blend: float = 0.0
var _was_on_floor: bool = true
var _coyote_timer: float = 0.0
var _jump_buf_timer: float = 0.0
var _land_timer: float = 0.0
var _jump_leg_sign: float = 1.0
var _kd_phase: int = 0 # 0=normal, 1=fallen on road, 2=getting up
var _kd_timer: float = 0.0
var _kd_fall_sign: float = 1.0 # +1=fall backward onto back, -1=fall forward
var _iframe_timer: float = 0.0
var _facing_yaw: float = 0.0
var _has_built: bool = false


func _ready() -> void:
	_ensure_built()
	exit_on_foot()


func setup(target_car: Node3D) -> void:
	_fallback_car = target_car
	_ensure_built()
	exit_on_foot()


func _ensure_built() -> void:
	if _has_built:
		return
	_has_built = true

	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25

	# Capsule collider (~1.76m tall, 0.36m radius)
	var col := CollisionShape3D.new()
	col.name = "BodyCollider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.76
	col.shape = cap
	col.position = Vector3(0.0, 0.88, 0.0)
	add_child(col)

	# Soft ground contact shadow disc
	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "GroundShadow"
	var sh_plane := PlaneMesh.new()
	sh_plane.size = Vector2(0.95, 0.95)
	_shadow_mesh.mesh = sh_plane
	_shadow_mesh.position = Vector3(0.0, 0.04, 0.0)
	_shadow_mesh.material_override = _create_shadow_material()
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

	# Downward raycast so contact shadow stays glued to the road during jumps
	_ray_shadow = RayCast3D.new()
	_ray_shadow.name = "ShadowRay"
	_ray_shadow.position = Vector3(0.0, 0.45, 0.0)
	_ray_shadow.target_position = Vector3(0.0, -6.0, 0.0)
	_ray_shadow.collision_mask = 1
	_ray_shadow.enabled = false
	_ray_shadow.exclude_parent = true
	add_child(_ray_shadow)

	_visual_pivot = Node3D.new()
	_visual_pivot.name = "VisualPivot"
	add_child(_visual_pivot)

	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	_visual_pivot.add_child(_model_root)

	_load_character_model()


func _create_shadow_material() -> StandardMaterial3D:
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var nx: float = (float(x) / float(sz - 1)) * 2.0 - 1.0
			var ny: float = (float(y) / float(sz - 1)) * 2.0 - 1.0
			var d: float = sqrt(nx * nx + ny * ny)
			var alpha: float = clampf(1.0 - smoothstep(0.15, 0.95, d), 0.0, 1.0) * 0.62
			img.set_pixel(x, y, Color(0.01, 0.01, 0.02, alpha))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _load_character_model() -> void:
	var loaded_ok: bool = false
	if ResourceLoader.exists(MODEL_PATH):
		var res: Resource = ResourceLoader.load(MODEL_PATH)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				var n3: Node3D = inst as Node3D
				_model_root.add_child(n3)
				_convert_materials_to_lit_ps1(n3)
				_skeleton = _find_skeleton(n3)
				_normalize_model_scale_and_ground(n3)
				# Model toes face +Z in glTF; rotate PI so character faces -Z (Godot forward)
				_model_root.rotation.y = PI
				if _skeleton != null:
					_cache_skeleton_bones()
				loaded_ok = true

	if not loaded_ok:
		_build_procedural_fallback()


func _convert_materials_to_lit_ps1(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			var surf_cnt: int = mi.mesh.get_surface_count()
			for s_idx: int in range(surf_cnt):
				var src_mat: Material = mi.get_active_material(s_idx)
				if src_mat is StandardMaterial3D:
					var dup_mat: StandardMaterial3D = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
					dup_mat.roughness = 0.86
					dup_mat.metallic = 0.04
					dup_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					mi.set_surface_override_material(s_idx, dup_mat)
	for ch: Node in node.get_children():
		_convert_materials_to_lit_ps1(ch)


func _collect_aabb_bounds(node: Node, root_inv: Transform3D, bounds: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = mi.get_aabb()
			if aabb.size.length_squared() > 0.0001:
				var rel_xf: Transform3D = root_inv * mi.global_transform
				var corners: Array[Vector3] = [
					aabb.position,
					aabb.position + Vector3(aabb.size.x, 0.0, 0.0),
					aabb.position + Vector3(0.0, aabb.size.y, 0.0),
					aabb.position + Vector3(0.0, 0.0, aabb.size.z),
					aabb.position + Vector3(aabb.size.x, aabb.size.y, 0.0),
					aabb.position + Vector3(aabb.size.x, 0.0, aabb.size.z),
					aabb.position + Vector3(0.0, aabb.size.y, aabb.size.z),
					aabb.position + aabb.size
				]
				for c: Vector3 in corners:
					var pt: Vector3 = rel_xf * c
					if not bool(bounds["valid"]):
						bounds["min_y"] = pt.y
						bounds["max_y"] = pt.y
						bounds["valid"] = true
					else:
						bounds["min_y"] = minf(float(bounds["min_y"]), pt.y)
						bounds["max_y"] = maxf(float(bounds["max_y"]), pt.y)
	for ch: Node in node.get_children():
		_collect_aabb_bounds(ch, root_inv, bounds)


func _collect_skeleton_bounds(skel: Skeleton3D, root_inv: Transform3D, bounds: Dictionary) -> void:
	if skel == null:
		return
	var bone_cnt: int = skel.get_bone_count()
	if bone_cnt <= 0:
		return
	var skel_rel: Transform3D = root_inv * skel.global_transform
	for b_idx: int in range(bone_cnt):
		var bone_rest: Transform3D = skel.get_bone_global_rest(b_idx)
		var pt: Vector3 = skel_rel * bone_rest.origin
		if not bool(bounds["valid"]):
			bounds["min_y"] = pt.y
			bounds["max_y"] = pt.y
			bounds["valid"] = true
		else:
			bounds["min_y"] = minf(float(bounds["min_y"]), pt.y)
			bounds["max_y"] = maxf(float(bounds["max_y"]), pt.y)


func _normalize_model_scale_and_ground(inst: Node3D) -> void:
	var bounds: Dictionary = {"valid": false, "min_y": 0.0, "max_y": 1.9}
	var root_inv: Transform3D = _model_root.global_transform.affine_inverse()

	# Hotfix 6.36b: For skinned glTF rigs, measure true post-skinning height from Skeleton3D rest bones
	# (MeshInstance3D.get_aabb() reads unskinned raw cm vertices ~191.0 before inverseBindMatrices!)
	if _skeleton != null and _skeleton.get_bone_count() > 0:
		_collect_skeleton_bounds(_skeleton, root_inv, bounds)
	else:
		_collect_aabb_bounds(inst, root_inv, bounds)

	if bool(bounds["valid"]):
		var min_y: float = float(bounds["min_y"])
		var max_y: float = float(bounds["max_y"])
		var raw_h: float = max_y - min_y
		if raw_h > 0.05:
			var sc: float = clampf(TARGET_HEIGHT_M / raw_h, 0.005, 50.0)
			inst.scale = inst.scale * sc
			inst.position.y -= min_y * sc
			return
	# Safe fallback scale if bounds were unavailable
	inst.scale = Vector3(0.935, 0.935, 0.935)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(ch)
		if found != null:
			return found
	return null


func _find_bone_by_patterns(patterns: Array[String]) -> int:
	if _skeleton == null:
		return -1
	var cnt: int = _skeleton.get_bone_count()
	for pat: String in patterns:
		var pat_l: String = pat.to_lower()
		for idx: int in range(cnt):
			var bname: String = _skeleton.get_bone_name(idx).to_lower()
			if bname == pat_l or pat_l in bname:
				return idx
	return -1


func _cache_skeleton_bones() -> void:
	_bone_ids.clear()
	_bone_rest_rots.clear()
	if _skeleton == null:
		return

	var lookup: Dictionary = {
		"pelvis": ["pelvis_01", "pelvis", "hips"],
		"spine": ["spine_02", "spine"],
		"chest": ["chest_03", "chest"],
		"head": ["head_05", "head"],
		"arm_l": ["upper_arm_left_07", "upper_arm_left", "upperarm.l"],
		"forearm_l": ["forearm_left_08", "forearm_left", "forearm.l"],
		"arm_r": ["upper_arm_right_014", "upper_arm_right", "upperarm.r"],
		"forearm_r": ["forearm_right_015", "forearm_right", "forearm.r"],
		"thigh_l": ["thigh_left_020", "thigh_left", "thigh.l"],
		"shin_l": ["shin.l_021", "shin.l", "shin_left"],
		"thigh_r": ["thigh_right_023", "thigh_right", "thigh.r"],
		"shin_r": ["shin.r_024", "shin.r", "shin_right"]
	}

	for key_var: Variant in lookup.keys():
		var k: String = str(key_var)
		var raw_arr: Array = lookup[key_var]
		var pats: Array[String] = []
		for p_var: Variant in raw_arr:
			pats.append(str(p_var))
		var b_idx: int = _find_bone_by_patterns(pats)
		if b_idx >= 0:
			_bone_ids[k] = b_idx
			_bone_rest_rots[k] = _skeleton.get_bone_rest(b_idx).basis.get_rotation_quaternion()


func _build_procedural_fallback() -> void:
	# Compact low-poly humanoid fallback if scene.gltf is unavailable
	var torso_mat := StandardMaterial3D.new()
	torso_mat.albedo_color = Color(0.16, 0.44, 0.78)
	torso_mat.roughness = 0.80
	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.16, 0.19, 0.24)
	pants_mat.roughness = 0.88
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.68, 0.54)
	skin_mat.roughness = 0.82

	var legs := MeshInstance3D.new()
	var leg_box := BoxMesh.new()
	leg_box.size = Vector3(0.42, 0.86, 0.24)
	legs.mesh = leg_box
	legs.position = Vector3(0.0, 0.43, 0.0)
	legs.material_override = pants_mat
	_model_root.add_child(legs)

	var torso := MeshInstance3D.new()
	var t_box := BoxMesh.new()
	t_box.size = Vector3(0.48, 0.62, 0.26)
	torso.mesh = t_box
	torso.position = Vector3(0.0, 1.15, 0.0)
	torso.material_override = torso_mat
	_model_root.add_child(torso)

	var head := MeshInstance3D.new()
	var h_box := BoxMesh.new()
	h_box.size = Vector3(0.28, 0.30, 0.28)
	head.mesh = h_box
	head.position = Vector3(0.0, 1.62, 0.0)
	head.material_override = skin_mat
	_model_root.add_child(head)


func enter_on_foot(spawn_pos: Vector3, start_yaw: float) -> void:
	_ensure_built()
	is_on_foot = true
	move_input = Vector2.ZERO
	sprint_held = false
	jump_requested = false
	velocity = Vector3.ZERO
	_was_on_floor = true
	_coyote_timer = 0.0
	_jump_buf_timer = 0.0
	_land_timer = 0.0
	_kd_phase = 0
	_kd_timer = 0.0
	_iframe_timer = 0.0
	camera_yaw = start_yaw
	_facing_yaw = start_yaw
	global_position = spawn_pos
	global_rotation = Vector3(0.0, start_yaw, 0.0)
	_visual_pivot.position = Vector3.ZERO
	_visual_pivot.rotation = Vector3.ZERO
	if _ray_shadow != null:
		_ray_shadow.enabled = true
	visible = true
	collision_layer = 2
	collision_mask = 1
	set_physics_process(true)


func exit_on_foot() -> void:
	is_on_foot = false
	move_input = Vector2.ZERO
	sprint_held = false
	jump_requested = false
	velocity = Vector3.ZERO
	_kd_phase = 0
	_kd_timer = 0.0
	_iframe_timer = 0.0
	_land_timer = 0.0
	if _ray_shadow != null:
		_ray_shadow.enabled = false
	visible = false
	collision_layer = 0
	collision_mask = 0
	global_position = INACTIVE_POS
	set_physics_process(false)


func is_knocked_down() -> bool:
	return _kd_phase != 0


func trigger_knockdown(hit_dir: Vector3, impact_kmh: float) -> void:
	if not is_on_foot or _kd_phase != 0 or _iframe_timer > 0.0:
		return
	var flat_dir := Vector3(hit_dir.x, 0.0, hit_dir.z)
	if flat_dir.length_squared() < 0.01:
		flat_dir = global_transform.basis.z
	flat_dir = flat_dir.normalized()

	var char_fwd := Vector3(-sin(_facing_yaw), 0.0, -cos(_facing_yaw))
	# If hit from front (push goes backward), fall onto back (+1); if hit from behind, fall face-down (-1)
	_kd_fall_sign = -1.0 if flat_dir.dot(char_fwd) > 0.2 else 1.0
	_kd_phase = 1
	_kd_timer = KNOCKDOWN_DOWN_SEC
	_jump_buf_timer = 0.0
	jump_requested = false

	var push_spd: float = clampf(impact_kmh * 0.14, 3.6, 8.6)
	velocity = Vector3(flat_dir.x * push_spd, clampf(impact_kmh * 0.055, 2.3, 4.1), flat_dir.z * push_spd)
	emit_signal("knocked_down", impact_kmh)


func _set_bone_euler_offset(key: String, rot_euler_rad: Vector3) -> void:
	if _skeleton == null or not _bone_ids.has(key):
		return
	var b_idx: int = int(_bone_ids[key])
	var rest_q: Quaternion = _bone_rest_rots[key] as Quaternion
	var delta_q: Quaternion = Quaternion.from_euler(rot_euler_rad)
	_skeleton.set_bone_pose_rotation(b_idx, rest_q * delta_q)


func _update_grounded_shadow() -> void:
	if _shadow_mesh == null or _ray_shadow == null:
		return
	if _ray_shadow.is_colliding():
		var hit_y: float = _ray_shadow.get_collision_point().y
		var height_above: float = clampf(global_position.y - hit_y, 0.0, 4.0)
		_shadow_mesh.position = Vector3(0.0, -height_above + 0.04, 0.0)
		var sc: float = clampf(1.0 - height_above * 0.22, 0.45, 1.0)
		if _kd_phase == 1:
			_shadow_mesh.scale = Vector3(1.15, 1.0, 1.65)
		else:
			_shadow_mesh.scale = Vector3(sc, 1.0, sc)
	else:
		_shadow_mesh.position = Vector3(0.0, 0.04, 0.0)
		_shadow_mesh.scale = Vector3.ONE


func _animate_knockdown_pose(delta: float) -> void:
	var target_pitch: float = 0.0
	var target_y: float = 0.0
	var kd_w: float = 0.0

	if _kd_phase == 1:
		# Fallen flat on asphalt (local +X tilts head backward onto back; -X onto stomach)
		target_pitch = _kd_fall_sign * 1.48
		target_y = 0.16
		kd_w = 1.0
	elif _kd_phase == 2:
		# Rising smoothly back upright
		var get_up_t: float = clampf(_kd_timer / KNOCKDOWN_GETUP_SEC, 0.0, 1.0)
		target_pitch = _kd_fall_sign * 1.48 * get_up_t * get_up_t
		target_y = 0.16 * get_up_t
		kd_w = get_up_t

	var pitch_rate: float = 11.5 if _kd_phase == 1 else 7.5
	_visual_pivot.rotation.x = lerpf(_visual_pivot.rotation.x, target_pitch, clampf(delta * pitch_rate, 0.0, 1.0))
	_visual_pivot.position.y = lerpf(_visual_pivot.position.y, target_y, clampf(delta * pitch_rate, 0.0, 1.0))

	if _skeleton == null or _bone_ids.is_empty():
		return

	# Splayed arms & slightly bent knees while down, tucking knees during get-up
	var knee_bend: float = 0.48 if _kd_phase == 1 else (0.95 * kd_w)
	var hip_bend: float = -0.25 if _kd_phase == 1 else (-0.65 * kd_w)
	var arm_out: float = 0.72 * kd_w
	var arm_fwd: float = (0.28 if _kd_fall_sign > 0.0 else 0.65) * kd_w

	_set_bone_euler_offset("pelvis", Vector3(0.0, 0.0, 0.0))
	_set_bone_euler_offset("spine", Vector3(0.14 * kd_w, 0.0, 0.0))
	_set_bone_euler_offset("chest", Vector3(0.10 * kd_w, 0.0, 0.0))
	_set_bone_euler_offset("head", Vector3(0.22 * _kd_fall_sign * kd_w, 0.0, 0.0))
	_set_bone_euler_offset("thigh_l", Vector3(hip_bend, 0.0, 0.08 * kd_w))
	_set_bone_euler_offset("shin_l", Vector3(knee_bend, 0.0, 0.0))
	_set_bone_euler_offset("thigh_r", Vector3(hip_bend * 0.75, 0.0, -0.08 * kd_w))
	_set_bone_euler_offset("shin_r", Vector3(knee_bend * 0.85, 0.0, 0.0))
	_set_bone_euler_offset("arm_l", Vector3(arm_fwd, 0.0, arm_out))
	_set_bone_euler_offset("forearm_l", Vector3(0.55 * kd_w, 0.0, 0.0))
	_set_bone_euler_offset("arm_r", Vector3(arm_fwd * 0.85, 0.0, -arm_out))
	_set_bone_euler_offset("forearm_r", Vector3(0.45 * kd_w, 0.0, 0.0))


func _animate_skeleton(delta: float, horiz_speed: float, on_floor_now: bool) -> void:
	_idle_phase += delta * 2.2
	var target_blend: float = clampf(horiz_speed / SPRINT_SPEED, 0.0, 1.0)
	_speed_blend = move_toward(_speed_blend, target_blend, delta * 7.5)
	var target_air: float = 0.0 if on_floor_now else 1.0
	var air_rate: float = 16.0 if not on_floor_now else 18.0
	_air_blend = move_toward(_air_blend, target_air, delta * air_rate)

	if horiz_speed > 0.25 and on_floor_now:
		var step_rate: float = lerpf(6.8, 12.2, clampf((horiz_speed - 1.0) / (SPRINT_SPEED - 1.0), 0.0, 1.0))
		_anim_phase += delta * step_rate

	# Landing crouch recoil (0.16s smooth knee absorb on touchdown)
	var land_w: float = 0.0
	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - delta)
		var lt: float = _land_timer / 0.16
		land_w = sin(lt * PI)

	# Body bob while walking/sprinting + subtle crouch dip on landing
	var bob_amp: float = lerpf(0.0, 0.072, _speed_blend) * (1.0 - _air_blend)
	var walk_bob: float = absf(sin(_anim_phase)) * bob_amp
	_visual_pivot.position.y = lerpf(_visual_pivot.position.y, walk_bob - land_w * 0.13, clampf(delta * 20.0, 0.0, 1.0))
	_visual_pivot.rotation.x = lerpf(_visual_pivot.rotation.x, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	if _skeleton == null or _bone_ids.is_empty():
		return

	var s: float = sin(_anim_phase)
	var c: float = cos(_anim_phase)
	var move_w: float = clampf(horiz_speed / 2.2, 0.0, 1.0) * (1.0 - _air_blend)
	var stride_amp: float = lerpf(0.46, 0.86, _speed_blend) * move_w
	var arm_amp: float = lerpf(0.38, 0.82, _speed_blend) * move_w

	# 3-Phase Natural Jump Pose (Rise vs Fall)
	var rise_w: float = clampf((velocity.y + 1.2) / 5.2, 0.0, 1.0)
	var front_thigh: float = lerpf(-0.22, -0.58, rise_w)
	var back_thigh: float = lerpf(-0.14, 0.16, rise_w)
	var front_shin: float = lerpf(0.32, 0.78, rise_w)
	var back_shin: float = lerpf(0.28, 0.24, rise_w)

	var air_thigh_l: float = front_thigh if _jump_leg_sign > 0.0 else back_thigh
	var air_thigh_r: float = back_thigh if _jump_leg_sign > 0.0 else front_thigh
	var air_shin_l: float = front_shin if _jump_leg_sign > 0.0 else back_shin
	var air_shin_r: float = back_shin if _jump_leg_sign > 0.0 else front_shin

	# Arms spread outward slightly for balance (verified: left +Z = out, right -Z = out)
	var air_arm_out: float = lerpf(0.42, 0.26, rise_w)
	var air_arm_l_x: float = lerpf(0.24, 0.12 if _jump_leg_sign > 0.0 else 0.44, rise_w)
	var air_arm_r_x: float = lerpf(0.24, 0.44 if _jump_leg_sign > 0.0 else 0.12, rise_w)
	var air_forearm: float = lerpf(0.36, 0.52, rise_w)

	# Ground walk/run + landing crouch + air blend
	var g_thigh_l: float = (-s * stride_amp) - land_w * 0.34
	var g_thigh_r: float = (s * stride_amp) - land_w * 0.34
	var g_shin_l: float = maxf(0.0, s) * stride_amp * 1.12 + maxf(0.0, c) * 0.20 * move_w + land_w * 0.62
	var g_shin_r: float = maxf(0.0, -s) * stride_amp * 1.12 + maxf(0.0, -c) * 0.20 * move_w + land_w * 0.62

	var elbow_base: float = lerpf(0.14, 0.60, _speed_blend) * move_w
	var g_arm_l_x: float = (-s * arm_amp) + land_w * 0.18
	var g_arm_r_x: float = (s * arm_amp) + land_w * 0.18
	var g_forearm_l: float = elbow_base + maxf(0.0, -s) * 0.42 * move_w + land_w * 0.25
	var g_forearm_r: float = elbow_base + maxf(0.0, s) * 0.42 * move_w + land_w * 0.25

	var thigh_l_x: float = lerpf(g_thigh_l, air_thigh_l, _air_blend)
	var thigh_r_x: float = lerpf(g_thigh_r, air_thigh_r, _air_blend)
	var shin_l_x: float = lerpf(g_shin_l, air_shin_l, _air_blend)
	var shin_r_x: float = lerpf(g_shin_r, air_shin_r, _air_blend)
	var arm_l_x: float = lerpf(g_arm_l_x, air_arm_l_x, _air_blend)
	var arm_r_x: float = lerpf(g_arm_r_x, air_arm_r_x, _air_blend)
	var arm_l_z: float = lerpf(0.04 + land_w * 0.12, air_arm_out, _air_blend)
	var arm_r_z: float = lerpf(-0.04 - land_w * 0.12, -air_arm_out, _air_blend)
	var forearm_l_x: float = lerpf(g_forearm_l, air_forearm, _air_blend)
	var forearm_r_x: float = lerpf(g_forearm_r, air_forearm, _air_blend)

	# Torso forward sprint/jump/landing lean + idle breathing + hip twist
	var breath: float = sin(_idle_phase) * 0.025
	var lean_x: float = lerpf(0.0, 0.18, _speed_blend) * move_w + land_w * 0.16 + _air_blend * lerpf(0.05, 0.14, rise_w)
	var twist_y: float = s * 0.09 * move_w

	_set_bone_euler_offset("pelvis", Vector3(lean_x * 0.35, -twist_y * 0.7, 0.0))
	_set_bone_euler_offset("spine", Vector3(lean_x * 0.45 + breath, twist_y * 0.8, 0.0))
	_set_bone_euler_offset("chest", Vector3(lean_x * 0.35 + breath, twist_y, 0.0))
	_set_bone_euler_offset("head", Vector3(-lean_x * 0.48, -twist_y * 0.6, 0.0))
	_set_bone_euler_offset("thigh_l", Vector3(thigh_l_x, 0.0, 0.0))
	_set_bone_euler_offset("shin_l", Vector3(shin_l_x, 0.0, 0.0))
	_set_bone_euler_offset("thigh_r", Vector3(thigh_r_x, 0.0, 0.0))
	_set_bone_euler_offset("shin_r", Vector3(shin_r_x, 0.0, 0.0))
	_set_bone_euler_offset("arm_l", Vector3(arm_l_x, 0.0, arm_l_z))
	_set_bone_euler_offset("forearm_l", Vector3(forearm_l_x, 0.0, 0.0))
	_set_bone_euler_offset("arm_r", Vector3(arm_r_x, 0.0, arm_r_z))
	_set_bone_euler_offset("forearm_r", Vector3(forearm_r_x, 0.0, 0.0))


func _physics_process(delta: float) -> void:
	if not is_on_foot:
		return

	_iframe_timer = maxf(0.0, _iframe_timer - delta)

	# Ocean / fall-out-of-world safety return beside parked car
	if global_position.y < -4.0:
		velocity = Vector3.ZERO
		_kd_phase = 0
		_kd_timer = 0.0
		if _fallback_car != null:
			global_position = _fallback_car.global_position + Vector3(0.0, 1.2, 2.5)
		else:
			global_position = WorldMapData.PLAYER_HOUSE_SPAWN + Vector3(0.0, 0.4, 0.0)
		return

	# Knockdown & Get-Up State Machine (locks player input briefly after car impact)
	if _kd_phase != 0:
		jump_requested = false
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		elif velocity.y < 0.0:
			velocity.y = -0.2
		var drag_rate: float = 11.5 if is_on_floor() else 2.5
		velocity.x = move_toward(velocity.x, 0.0, drag_rate * delta)
		velocity.z = move_toward(velocity.z, 0.0, drag_rate * delta)
		move_and_slide()
		global_position.x = clampf(global_position.x, WorldMapData.DRIVE_MIN_X + 2.0, WorldMapData.DRIVE_MAX_X - 2.0)
		global_position.z = clampf(global_position.z, WorldMapData.DRIVE_MIN_Z + 2.0, WorldMapData.DRIVE_MAX_Z - 2.0)

		_kd_timer -= delta
		if _kd_phase == 1 and _kd_timer <= 0.0:
			_kd_phase = 2
			_kd_timer = KNOCKDOWN_GETUP_SEC
		elif _kd_phase == 2 and _kd_timer <= 0.0:
			_kd_phase = 0
			_iframe_timer = KNOCKDOWN_IFRAME_SEC
			_visual_pivot.rotation.x = 0.0
			_visual_pivot.position.y = 0.0

		_animate_knockdown_pose(delta)
		_update_grounded_shadow()
		return

	var on_floor_now: bool = is_on_floor()
	if on_floor_now:
		if not _was_on_floor:
			_land_timer = 0.16
		_coyote_timer = 0.08
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	_was_on_floor = on_floor_now

	if jump_requested:
		_jump_buf_timer = 0.10
		jump_requested = false
	else:
		_jump_buf_timer = maxf(0.0, _jump_buf_timer - delta)

	if _jump_buf_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = JUMP_VELOCITY
		_jump_buf_timer = 0.0
		_coyote_timer = 0.0
		_land_timer = 0.0
		_jump_leg_sign = -_jump_leg_sign
		on_floor_now = false
	elif not on_floor_now:
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.2

	# Convert 2D joystick input into world-space movement relative to camera_yaw
	var in_len: float = move_input.length()
	var target_vx: float = 0.0
	var target_vz: float = 0.0
	if in_len > 0.02:
		var clamped_in: Vector2 = move_input / maxf(in_len, 1.0)
		var cam_basis: Basis = Basis(Vector3.UP, camera_yaw)
		var cam_fwd: Vector3 = -cam_basis.z
		var cam_right: Vector3 = cam_basis.x
		var move_dir: Vector3 = (cam_right * clamped_in.x) - (cam_fwd * clamped_in.y)
		move_dir.y = 0.0
		if move_dir.length_squared() > 0.0004:
			var dir_norm: Vector3 = move_dir.normalized()
			var max_spd: float = SPRINT_SPEED if sprint_held else WALK_SPEED
			var eff_spd: float = max_spd * minf(in_len, 1.0)
			target_vx = dir_norm.x * eff_spd
			target_vz = dir_norm.z * eff_spd
			var desired_yaw: float = atan2(-dir_norm.x, -dir_norm.z)
			_facing_yaw = lerp_angle(_facing_yaw, desired_yaw, clampf(delta * TURN_SPEED, 0.0, 1.0))
			global_rotation = Vector3(0.0, _facing_yaw, 0.0)

	var accel_rate: float = 28.0 if on_floor_now else 8.5
	velocity.x = move_toward(velocity.x, target_vx, accel_rate * delta)
	velocity.z = move_toward(velocity.z, target_vz, accel_rate * delta)

	move_and_slide()

	# Keep character safely inside island drivable boundaries
	global_position.x = clampf(global_position.x, WorldMapData.DRIVE_MIN_X + 2.0, WorldMapData.DRIVE_MAX_X - 2.0)
	global_position.z = clampf(global_position.z, WorldMapData.DRIVE_MIN_Z + 2.0, WorldMapData.DRIVE_MAX_Z - 2.0)

	var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
	_animate_skeleton(delta, horiz_spd, is_on_floor())
	_update_grounded_shadow()

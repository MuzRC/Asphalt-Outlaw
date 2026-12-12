extends CharacterBody3D

# Patch 6.36 — Phase 1 GTA On-Foot Character Controller
# Loads res://assets/custom_characters/male_hero/scene.gltf (Male Character PS1-Style)
# with automatic height normalization (~1.78m), day/night lit PS1 material conversion,
# and procedural 33-bone Skeleton3D animation (Idle / Walk / Sprint / Jump).
# Intentionally kept without class_name so pck_patch hot-loads cleanly via preload().

const MODEL_PATH := "res://assets/custom_characters/male_hero/scene.gltf"
const TARGET_HEIGHT_M: float = 1.78
const WALK_SPEED: float = 4.2
const SPRINT_SPEED: float = 7.4
const JUMP_VELOCITY: float = 6.2
const GRAVITY: float = 18.5
const TURN_SPEED: float = 11.0
const INACTIVE_POS := Vector3(9000.0, 0.0, 9000.0)

var is_on_foot: bool = false
var move_input: Vector2 = Vector2.ZERO # x = right(+)/left(-), y = back(+)/forward(-)
var camera_yaw: float = 0.0
var sprint_held: bool = false
var jump_requested: bool = false

var _fallback_car: Node3D = null
var _visual_pivot: Node3D
var _model_root: Node3D
var _shadow_mesh: MeshInstance3D
var _skeleton: Skeleton3D = null

var _bone_ids: Dictionary = {}
var _bone_rest_rots: Dictionary = {}
var _anim_phase: float = 0.0
var _idle_phase: float = 0.0
var _speed_blend: float = 0.0
var _air_blend: float = 0.0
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
	camera_yaw = start_yaw
	_facing_yaw = start_yaw
	global_position = spawn_pos
	global_rotation = Vector3(0.0, start_yaw, 0.0)
	_visual_pivot.position = Vector3.ZERO
	_visual_pivot.rotation = Vector3.ZERO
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
	visible = false
	collision_layer = 0
	collision_mask = 0
	global_position = INACTIVE_POS
	set_physics_process(false)


func _set_bone_euler_offset(key: String, rot_euler_rad: Vector3) -> void:
	if _skeleton == null or not _bone_ids.has(key):
		return
	var b_idx: int = int(_bone_ids[key])
	var rest_q: Quaternion = _bone_rest_rots[key] as Quaternion
	var delta_q: Quaternion = Quaternion.from_euler(rot_euler_rad)
	_skeleton.set_bone_pose_rotation(b_idx, rest_q * delta_q)


func _animate_skeleton(delta: float, horiz_speed: float, on_floor_now: bool) -> void:
	_idle_phase += delta * 2.2
	var target_blend: float = clampf(horiz_speed / SPRINT_SPEED, 0.0, 1.0)
	_speed_blend = move_toward(_speed_blend, target_blend, delta * 7.0)
	var target_air: float = 0.0 if on_floor_now else 1.0
	_air_blend = move_toward(_air_blend, target_air, delta * 9.0)

	if horiz_speed > 0.25 and on_floor_now:
		var step_rate: float = lerpf(6.8, 12.2, clampf((horiz_speed - 1.0) / (SPRINT_SPEED - 1.0), 0.0, 1.0))
		_anim_phase += delta * step_rate

	# Subtle body bob while walking/sprinting
	var bob_amp: float = lerpf(0.0, 0.075, _speed_blend) * (1.0 - _air_blend)
	_visual_pivot.position.y = absf(sin(_anim_phase)) * bob_amp

	if _skeleton == null or _bone_ids.is_empty():
		return

	var s: float = sin(_anim_phase)
	var c: float = cos(_anim_phase)
	var move_w: float = clampf(horiz_speed / 2.2, 0.0, 1.0) * (1.0 - _air_blend)
	var stride_amp: float = lerpf(0.46, 0.88, _speed_blend) * move_w
	var arm_amp: float = lerpf(0.38, 0.84, _speed_blend) * move_w

	# Legs: verified bone local +X rotates backward, -X rotates forward; shin +X bends knee back
	var thigh_l_x: float = (-s * stride_amp) + (-0.52 * _air_blend)
	var thigh_r_x: float = (s * stride_amp) + (-0.28 * _air_blend)
	var shin_l_x: float = (maxf(0.0, s) * stride_amp * 1.15 + maxf(0.0, c) * 0.22 * move_w) + (0.72 * _air_blend)
	var shin_r_x: float = (maxf(0.0, -s) * stride_amp * 1.15 + maxf(0.0, -c) * 0.22 * move_w) + (0.48 * _air_blend)

	# Arms: verified local +X rotates arm forward; opposite phase to legs; forearm +X bends elbow forward
	var arm_l_x: float = (-s * arm_amp) + (0.48 * _air_blend)
	var arm_r_x: float = (s * arm_amp) + (0.48 * _air_blend)
	var elbow_base: float = lerpf(0.14, 0.62, _speed_blend) * move_w
	var forearm_l_x: float = elbow_base + maxf(0.0, -s) * 0.45 * move_w + (0.55 * _air_blend)
	var forearm_r_x: float = elbow_base + maxf(0.0, s) * 0.45 * move_w + (0.55 * _air_blend)

	# Torso forward sprint lean + idle breathing + hip twist
	var breath: float = sin(_idle_phase) * 0.025
	var lean_x: float = lerpf(0.0, 0.18, _speed_blend) * move_w
	var twist_y: float = s * 0.09 * move_w

	_set_bone_euler_offset("pelvis", Vector3(lean_x * 0.35, -twist_y * 0.7, 0.0))
	_set_bone_euler_offset("spine", Vector3(lean_x * 0.45 + breath, twist_y * 0.8, 0.0))
	_set_bone_euler_offset("chest", Vector3(lean_x * 0.35 + breath, twist_y, 0.0))
	_set_bone_euler_offset("head", Vector3(-lean_x * 0.50, -twist_y * 0.6, 0.0))
	_set_bone_euler_offset("thigh_l", Vector3(thigh_l_x, 0.0, 0.0))
	_set_bone_euler_offset("shin_l", Vector3(shin_l_x, 0.0, 0.0))
	_set_bone_euler_offset("thigh_r", Vector3(thigh_r_x, 0.0, 0.0))
	_set_bone_euler_offset("shin_r", Vector3(shin_r_x, 0.0, 0.0))
	_set_bone_euler_offset("arm_l", Vector3(arm_l_x, 0.0, 0.04))
	_set_bone_euler_offset("forearm_l", Vector3(forearm_l_x, 0.0, 0.0))
	_set_bone_euler_offset("arm_r", Vector3(arm_r_x, 0.0, -0.04))
	_set_bone_euler_offset("forearm_r", Vector3(forearm_r_x, 0.0, 0.0))


func _physics_process(delta: float) -> void:
	if not is_on_foot:
		return

	# Ocean / fall-out-of-world safety return beside parked car
	if global_position.y < -4.0:
		velocity = Vector3.ZERO
		if _fallback_car != null:
			global_position = _fallback_car.global_position + Vector3(0.0, 1.2, 2.5)
		else:
			global_position = WorldMapData.PLAYER_HOUSE_SPAWN + Vector3(0.0, 0.4, 0.0)
		return

	var on_floor_now: bool = is_on_floor()
	if not on_floor_now:
		velocity.y -= GRAVITY * delta
	else:
		if jump_requested:
			velocity.y = JUMP_VELOCITY
			on_floor_now = false
		elif velocity.y < 0.0:
			velocity.y = -0.2
	jump_requested = false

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

	var accel_rate: float = 28.0 if on_floor_now else 10.0
	velocity.x = move_toward(velocity.x, target_vx, accel_rate * delta)
	velocity.z = move_toward(velocity.z, target_vz, accel_rate * delta)

	move_and_slide()

	# Keep character safely inside island drivable boundaries
	global_position.x = clampf(global_position.x, WorldMapData.DRIVE_MIN_X + 2.0, WorldMapData.DRIVE_MAX_X - 2.0)
	global_position.z = clampf(global_position.z, WorldMapData.DRIVE_MIN_Z + 2.0, WorldMapData.DRIVE_MAX_Z - 2.0)

	var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
	_animate_skeleton(delta, horiz_spd, is_on_floor())

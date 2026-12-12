extends Node3D
class_name PedestrianAI

signal hit_by_player(impact_speed_kmh: float, hit_pos: Vector3)

enum PedState { WALK, PANIC_RUN, LAUNCHED, DOWNED }

const INACTIVE_PARK_POS := Vector3(9000.0, 0.0, 9000.0)
const GRAVITY := 24.0

var player_car: CarPhysics
var is_active: bool = false
var state: int = PedState.WALK

var _seg_a: Vector2 = Vector2.ZERO
var _seg_b: Vector2 = Vector2.ZERO
var _seg_dir: Vector2 = Vector2(0.0, -1.0)
var _seg_len: float = 20.0
var _away_dir: Vector2 = Vector2.ZERO
var _ground_y: float = 0.03
var _walk_forward: bool = true
var _walk_speed: float = 1.75
var _panic_speed: float = 5.4
var _current_yaw: float = 0.0
var _anim_t: float = 0.0
var _panic_timer: float = 0.0
var _down_timer: float = 0.0
var _hit_cooldown: float = 0.0
var _launch_vel: Vector3 = Vector3.ZERO
var _tumble_axis: Vector3 = Vector3.RIGHT
var _tumble_speed: float = 0.0
var _dodge_dir: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()

var _body_root: Node3D
var _shadow_mesh: MeshInstance3D

# Fallback blocky limbs (only used if 3D model fails to load)
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D

# 3D PS1 Skeleton animation data
var _use_3d_model: bool = false
var _skeleton: Skeleton3D
var _b_hips: int = -1
var _b_spine: int = -1
var _b_chest: int = -1
var _b_head: int = -1
var _b_arm_l: int = -1
var _b_forearm_l: int = -1
var _b_arm_r: int = -1
var _b_forearm_r: int = -1
var _b_leg_l: int = -1
var _b_knee_l: int = -1
var _b_leg_r: int = -1
var _b_knee_r: int = -1

var _mapped_bones: Array[int] = []
var _rest_rots: Dictionary = {}
var _pitch_axes: Dictionary = {}
var _roll_axes: Dictionary = {}
var _yaw_axes: Dictionary = {}


func setup(
	target_player: CarPhysics,
	shared_shadow_mat: StandardMaterial3D,
	shirt_col: Color,
	pants_col: Color,
	skin_col: Color,
	seed_id: int,
	model_scene: PackedScene = null,
	target_height: float = 1.70,
	variant_idx: int = 0
) -> void:
	player_car = target_player
	_rng.seed = 6100 + seed_id

	# Grounded oval contact shadow (sits slightly above sidewalk surface)
	_shadow_mesh = MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(0.85, 0.85)
	_shadow_mesh.mesh = splane
	_shadow_mesh.material_override = shared_shadow_mat
	_shadow_mesh.position = Vector3(0.0, 0.018, 0.0)
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

	_body_root = Node3D.new()
	add_child(_body_root)

	if model_scene != null and _build_3d_character(model_scene, target_height, variant_idx):
		_use_3d_model = true
	else:
		_use_3d_model = false
		_build_blocky_character(shirt_col, pants_col, skin_col)

	deactivate()


func _collect_skeletons(node: Node, out_list: Array[Skeleton3D]) -> void:
	if node is Skeleton3D:
		out_list.append(node as Skeleton3D)
	for child: Node in node.get_children():
		_collect_skeletons(child, out_list)


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)


func _is_ancestor_of_node(possible_ancestor: Node, target: Node) -> bool:
	var cur: Node = target
	while cur != null:
		if cur == possible_ancestor:
			return true
		cur = cur.get_parent()
	return false


func _get_transform_relative_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _build_3d_character(model_scene: PackedScene, target_height: float, variant_idx: int) -> bool:
	var inst: Node = model_scene.instantiate()
	if inst == null or not (inst is Node3D):
		if inst != null:
			inst.queue_free()
		return false

	var model_holder := Node3D.new()
	model_holder.name = "ModelHolder"
	# Sketchfab glTF models face +Z; rotate PI so character faces -Z (movement forward)
	model_holder.rotation.y = PI
	_body_root.add_child(model_holder)

	var model_root: Node3D = inst as Node3D
	model_holder.add_child(model_root)

	# Find all skeletons (handles multi-rig glTF like Cop with 3 uniforms in 1 file)
	var skeletons: Array[Skeleton3D] = []
	_collect_skeletons(model_root, skeletons)
	if skeletons.is_empty():
		model_holder.queue_free()
		return false

	var chosen_idx: int = variant_idx % skeletons.size()
	_skeleton = skeletons[chosen_idx]

	# Strip unused rig branches when multiple characters exist in one glTF (e.g., Cop 3-in-1)
	if skeletons.size() > 1:
		var branches_to_remove: Array[Node] = []
		for i: int in range(skeletons.size()):
			if i == chosen_idx:
				continue
			var other_skel: Node = skeletons[i]
			var branch: Node = other_skel
			var par: Node = branch.get_parent()
			while par != null and par != model_root and not _is_ancestor_of_node(par, _skeleton):
				branch = par
				par = branch.get_parent()
			if not branches_to_remove.has(branch):
				branches_to_remove.append(branch)
		for b: Node in branches_to_remove:
			if b.get_parent() != null:
				b.get_parent().remove_child(b)
			b.queue_free()

	# Convert KHR_materials_unlit -> lit (day/night lighting) while keeping PS1 Nearest pixel filter
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)
	for mi: MeshInstance3D in meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh == null:
			continue
		var surf_cnt: int = mi.mesh.get_surface_count()
		for s: int in range(surf_cnt):
			var src_mat: Material = mi.get_active_material(s)
			if src_mat is BaseMaterial3D:
				var dup_mat: BaseMaterial3D = (src_mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				dup_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				dup_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				dup_mat.roughness = 0.88
				dup_mat.metallic = 0.0
				dup_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(s, dup_mat)

	# Map bones dynamically across vinrax PSX rigs (Secretary, Scientist, Cop)
	_map_skeleton_bones()

	# Normalize height using Skeleton3D rest bones (prevents 0.01/100 glTF "ant scale" bug)
	var skel_xf: Transform3D = _get_transform_relative_to(_skeleton, model_root)
	var bone_cnt: int = _skeleton.get_bone_count()
	var min_y: float = 999999.0
	var max_y: float = -999999.0
	var sum_x: float = 0.0
	var sum_z: float = 0.0
	var valid_cnt: int = 0

	for i: int in range(bone_cnt):
		var pt: Vector3 = skel_xf * _skeleton.get_bone_global_rest(i).origin
		if pt.y < min_y:
			min_y = pt.y
		if pt.y > max_y:
			max_y = pt.y
		sum_x += pt.x
		sum_z += pt.z
		valid_cnt += 1

	var raw_h: float = max_y - min_y
	if raw_h < 0.001 or valid_cnt == 0:
		model_holder.queue_free()
		_skeleton = null
		return false

	var scale_f: float = target_height / raw_h
	model_root.scale = Vector3(scale_f, scale_f, scale_f)

	var center_x: float = sum_x / float(valid_cnt)
	var center_z: float = sum_z / float(valid_cnt)
	if _b_hips >= 0:
		var hip_pt: Vector3 = skel_xf * _skeleton.get_bone_global_rest(_b_hips).origin
		center_x = hip_pt.x
		center_z = hip_pt.z

	model_root.position = Vector3(-center_x * scale_f, -min_y * scale_f, -center_z * scale_f)

	# Precompute character-space rotation axes in _body_root space (character faces -Z, +X right, +Y up)
	var skel_to_char_basis: Basis = _get_transform_relative_to(_skeleton, _body_root).basis.orthonormalized()
	var candidate_bones: Array[int] = [
		_b_hips, _b_spine, _b_chest, _b_head,
		_b_arm_l, _b_forearm_l, _b_arm_r, _b_forearm_r,
		_b_leg_l, _b_knee_l, _b_leg_r, _b_knee_r
	]
	_mapped_bones.clear()
	for idx: int in candidate_bones:
		if idx < 0:
			continue
		if not _mapped_bones.has(idx):
			_mapped_bones.append(idx)
		var rest_q: Quaternion = _skeleton.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
		_rest_rots[idx] = rest_q
		var bone_char_basis: Basis = skel_to_char_basis * _skeleton.get_bone_global_rest(idx).basis.orthonormalized()
		var inv_b: Basis = bone_char_basis.inverse()
		_pitch_axes[idx] = (inv_b * Vector3.RIGHT).normalized()
		_roll_axes[idx] = (inv_b * Vector3.FORWARD).normalized()
		_yaw_axes[idx] = (inv_b * Vector3.UP).normalized()

	return true


func _map_skeleton_bones() -> void:
	_b_hips = -1
	_b_spine = -1
	_b_chest = -1
	_b_head = -1
	_b_arm_l = -1
	_b_forearm_l = -1
	_b_arm_r = -1
	_b_forearm_r = -1
	_b_leg_l = -1
	_b_knee_l = -1
	_b_leg_r = -1
	_b_knee_r = -1

	if _skeleton == null:
		return

	var bone_cnt: int = _skeleton.get_bone_count()
	for i: int in range(bone_cnt):
		var bn: String = _skeleton.get_bone_name(i).to_lower()
		if bn.contains("end") or bn.contains("finger") or bn.contains("thumb") or bn.contains("toe"):
			continue

		if _b_hips < 0 and (bn.contains("hips") or bn.contains("pelvis")):
			_b_hips = i
			continue
		if _b_spine < 0 and bn.contains("spine"):
			_b_spine = i
			continue
		if _b_chest < 0 and bn.contains("chest"):
			_b_chest = i
			continue
		if _b_head < 0 and bn.contains("head"):
			_b_head = i
			continue

		var is_left: bool = (
			bn.contains("left")
			or bn.contains("_l_")
			or bn.contains(".l_")
			or bn.ends_with("_l")
			or bn.ends_with(".l")
		)
		var is_right: bool = (
			bn.contains("right")
			or bn.contains("_r_")
			or bn.contains(".r_")
			or bn.ends_with("_r")
			or bn.ends_with(".r")
		)
		if not is_left and not is_right:
			continue

		var is_forearm: bool = bn.contains("forearm") or bn.contains("elbow") or bn.contains("lower_arm") or bn.contains("lowerarm")
		var is_upper_arm: bool = (not is_forearm) and (bn.contains("upper_arm") or bn.contains("upperarm") or bn.contains("arm"))
		var is_knee: bool = bn.contains("calf") or bn.contains("knee") or bn.contains("shin") or bn.contains("lower_leg") or bn.contains("lowerleg")
		var is_upper_leg: bool = (not is_knee) and (bn.contains("thigh") or bn.contains("leg"))

		if is_left:
			if _b_arm_l < 0 and is_upper_arm:
				_b_arm_l = i
			elif _b_forearm_l < 0 and is_forearm:
				_b_forearm_l = i
			elif _b_leg_l < 0 and is_upper_leg:
				_b_leg_l = i
			elif _b_knee_l < 0 and is_knee:
				_b_knee_l = i
		elif is_right:
			if _b_arm_r < 0 and is_upper_arm:
				_b_arm_r = i
			elif _b_forearm_r < 0 and is_forearm:
				_b_forearm_r = i
			elif _b_leg_r < 0 and is_upper_leg:
				_b_leg_r = i
			elif _b_knee_r < 0 and is_knee:
				_b_knee_r = i


func _set_bone_angles(idx: int, pitch: float, roll: float = 0.0, yaw: float = 0.0) -> void:
	if idx < 0 or _skeleton == null or not _rest_rots.has(idx):
		return
	var q: Quaternion = _rest_rots[idx] as Quaternion
	if absf(pitch) > 0.0001:
		var pa: Vector3 = _pitch_axes[idx] as Vector3
		q = q * Quaternion(pa, pitch)
	if absf(roll) > 0.0001:
		var ra: Vector3 = _roll_axes[idx] as Vector3
		q = q * Quaternion(ra, roll)
	if absf(yaw) > 0.0001:
		var ya: Vector3 = _yaw_axes[idx] as Vector3
		q = q * Quaternion(ya, yaw)
	_skeleton.set_bone_pose_rotation(idx, q)


func _reset_skeleton_pose() -> void:
	if _skeleton == null:
		return
	for idx: int in _mapped_bones:
		var q: Quaternion = _rest_rots[idx] as Quaternion
		_skeleton.set_bone_pose_rotation(idx, q)


func _make_mat(col: Color, rough: float = 0.82) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _build_blocky_character(shirt_col: Color, pants_col: Color, skin_col: Color) -> void:
	var shirt_mat: StandardMaterial3D = _make_mat(shirt_col, 0.78)
	var pants_mat: StandardMaterial3D = _make_mat(pants_col, 0.86)
	var skin_mat: StandardMaterial3D = _make_mat(skin_col, 0.75)
	var hair_mat: StandardMaterial3D = _make_mat(Color(0.11, 0.10, 0.10), 0.90)

	var torso := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(0.46, 0.56, 0.26)
	torso.mesh = tbox
	torso.position = Vector3(0.0, 1.00, 0.0)
	torso.material_override = shirt_mat
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(torso)

	var head := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.32, 0.32, 0.32)
	head.mesh = hbox
	head.position = Vector3(0.0, 1.48, 0.0)
	head.material_override = skin_mat
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(head)

	var hair := MeshInstance3D.new()
	var cap_box := BoxMesh.new()
	cap_box.size = Vector3(0.34, 0.11, 0.34)
	hair.mesh = cap_box
	hair.position = Vector3(0.0, 1.62, 0.0)
	hair.material_override = hair_mat
	hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(hair)

	_arm_l = _create_limb(Vector3(-0.32, 1.24, 0.0), Vector3(0.15, 0.50, 0.15), -0.23, shirt_mat)
	_arm_r = _create_limb(Vector3(0.32, 1.24, 0.0), Vector3(0.15, 0.50, 0.15), -0.23, shirt_mat)
	_leg_l = _create_limb(Vector3(-0.13, 0.72, 0.0), Vector3(0.18, 0.70, 0.18), -0.35, pants_mat)
	_leg_r = _create_limb(Vector3(0.13, 0.72, 0.0), Vector3(0.18, 0.70, 0.18), -0.35, pants_mat)


func _create_limb(pivot_pos: Vector3, box_dim: Vector3, mesh_y_off: float, mat: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	_body_root.add_child(pivot)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_dim
	mi.mesh = bm
	mi.position = Vector3(0.0, mesh_y_off, 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	return pivot


func spawn_on_sidewalk(seg_a: Vector2, seg_b: Vector2, t_pos: float, forward_dir: bool, ground_y: float = 0.03, away_dir: Vector2 = Vector2.ZERO) -> void:
	_seg_a = seg_a
	_seg_b = seg_b
	var seg_vec: Vector2 = _seg_b - _seg_a
	_seg_len = maxf(seg_vec.length(), 1.0)
	_seg_dir = seg_vec / _seg_len
	_away_dir = away_dir.normalized() if away_dir.length_squared() > 0.01 else Vector2.ZERO
	_ground_y = ground_y
	_walk_forward = forward_dir
	_walk_speed = _rng.randf_range(1.45, 2.25)
	_panic_speed = _rng.randf_range(5.0, 6.2)
	state = PedState.WALK
	_panic_timer = 0.0
	_down_timer = 0.0
	_hit_cooldown = 0.0
	_anim_t = _rng.randf_range(0.0, TAU)

	var p2: Vector2 = _seg_a.lerp(_seg_b, clampf(t_pos, 0.05, 0.95))
	var dir: Vector2 = _seg_dir if _walk_forward else -_seg_dir
	_current_yaw = atan2(-dir.x, -dir.y)

	global_position = Vector3(p2.x, _ground_y, p2.y)
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
	_reset_pose()

	is_active = true
	visible = true
	set_physics_process(true)


func deactivate() -> void:
	is_active = false
	visible = false
	global_position = INACTIVE_PARK_POS
	set_physics_process(false)


func _reset_pose() -> void:
	_body_root.position = Vector3.ZERO
	_body_root.rotation = Vector3.ZERO
	if _use_3d_model:
		_reset_skeleton_pose()
	else:
		if _arm_l != null:
			_arm_l.rotation = Vector3.ZERO
		if _arm_r != null:
			_arm_r.rotation = Vector3.ZERO
		if _leg_l != null:
			_leg_l.rotation = Vector3.ZERO
		if _leg_r != null:
			_leg_r.rotation = Vector3.ZERO
	_shadow_mesh.position = Vector3(0.0, 0.018, 0.0)
	_shadow_mesh.visible = true


func _nearest_sidewalk_point(pos2d: Vector2) -> Vector2:
	var along: float = clampf((pos2d - _seg_a).dot(_seg_dir), 0.6, maxf(_seg_len - 0.6, 0.6))
	return _seg_a + _seg_dir * along


func _clamp_to_sidewalk(pos2d: Vector2) -> Vector2:
	var rel: Vector2 = pos2d - _seg_a
	var along: float = clampf(rel.dot(_seg_dir), 0.6, maxf(_seg_len - 0.6, 0.6))
	var base_pt: Vector2 = _seg_a + _seg_dir * along
	var lat_vec: Vector2 = pos2d - base_pt

	if _away_dir.length_squared() > 0.1:
		var lat_away: float = clampf(lat_vec.dot(_away_dir), -0.50, 1.10)
		return base_pt + _away_dir * lat_away

	var side_axis := Vector2(-_seg_dir.y, _seg_dir.x)
	var lat_off: float = clampf(lat_vec.dot(side_axis), -0.95, 0.95)
	return base_pt + side_axis * lat_off


func _pick_safe_panic_dir(to_ped: Vector2) -> Vector2:
	var along_sign: float = 1.0 if to_ped.dot(_seg_dir) >= 0.0 else -1.0
	var cur2 := Vector2(global_position.x, global_position.z)
	var along_pos: float = (cur2 - _seg_a).dot(_seg_dir)
	if along_sign > 0.0 and along_pos > _seg_len - 3.0:
		along_sign = -1.0
	elif along_sign < 0.0 and along_pos < 3.0:
		along_sign = 1.0

	var dir: Vector2 = _seg_dir * along_sign
	if _away_dir.length_squared() > 0.1:
		dir = (dir * 0.85 + _away_dir * 0.45).normalized()
	return dir


func _trigger_hit_knockback(car_vel: Vector3, car_pos: Vector3, car_spd_kmh: float) -> void:
	state = PedState.LAUNCHED
	_hit_cooldown = 2.6
	_down_timer = 3.2

	var push: Vector3 = global_position - car_pos
	push.y = 0.0
	if push.length_squared() < 0.01:
		push = Vector3(1.0, 0.0, 0.0)
	else:
		push = push.normalized()

	var vel_flat := Vector3(car_vel.x, 0.0, car_vel.z)
	var launch_horiz: Vector3 = (vel_flat * 0.65) + push * clampf(4.5 + car_spd_kmh * 0.14, 5.0, 16.0)
	var up_pop: float = clampf(4.2 + car_spd_kmh * 0.09, 4.5, 11.5)
	_launch_vel = Vector3(launch_horiz.x, up_pop, launch_horiz.z)

	_tumble_axis = Vector3(-push.z, 0.25, push.x).normalized()
	_tumble_speed = clampf(5.5 + car_spd_kmh * 0.12, 6.0, 15.0)

	# Flail limbs on impact (+pitch swings downward limbs forward/up; -pitch bends knees back)
	if _use_3d_model:
		_set_bone_angles(_b_arm_l, 2.0, 0.35)
		_set_bone_angles(_b_arm_r, 2.0, -0.35)
		_set_bone_angles(_b_forearm_l, 0.45)
		_set_bone_angles(_b_forearm_r, 0.45)
		_set_bone_angles(_b_leg_l, 0.55)
		_set_bone_angles(_b_leg_r, -0.55)
		_set_bone_angles(_b_knee_l, -0.55)
		_set_bone_angles(_b_knee_r, -0.55)
	else:
		_arm_l.rotation.x = -2.2
		_arm_r.rotation.x = -2.2
		_leg_l.rotation.x = 0.6
		_leg_r.rotation.x = -0.6

	emit_signal("hit_by_player", car_spd_kmh, global_position)


func _update_procedural_anim(delta: float, is_sprinting: bool) -> void:
	var anim_rate: float = 12.5 if is_sprinting else 5.8
	var swing_amp: float = 0.80 if is_sprinting else 0.45
	_anim_t += delta * anim_rate
	var sw: float = sin(_anim_t) * swing_amp

	if _use_3d_model:
		# Right-hand rule around +X (model faces -Z):
		# +pitch swings downward limbs FORWARD (-Z); -pitch bends knees BACKWARD (+Z).
		_set_bone_angles(_b_leg_l, sw)
		_set_bone_angles(_b_leg_r, -sw)
		var knee_l_bend: float = maxf(0.0, -sin(_anim_t)) * (0.95 if is_sprinting else 0.45)
		var knee_r_bend: float = maxf(0.0, sin(_anim_t)) * (0.95 if is_sprinting else 0.45)
		_set_bone_angles(_b_knee_l, -knee_l_bend)
		_set_bone_angles(_b_knee_r, -knee_r_bend)

		# Torso slight forward lean (-pitch tilts +Y forward toward -Z)
		var lean: float = -0.16 if is_sprinting else -0.04
		_set_bone_angles(_b_spine, lean, 0.0, sw * 0.14)
		_set_bone_angles(_b_chest, lean * 0.5, 0.0, sw * 0.10)

		if is_sprinting:
			# Panic sprint: arms tucked in and pumping forward with bent elbows
			_set_bone_angles(_b_arm_l, 0.45 - sw * 0.75, -0.18)
			_set_bone_angles(_b_arm_r, 0.45 + sw * 0.75, 0.18)
			_set_bone_angles(_b_forearm_l, 1.05)
			_set_bone_angles(_b_forearm_r, 1.05)
			_body_root.position.y = absf(sin(_anim_t)) * 0.09
		else:
			# Calm walk: natural A-pose relax + opposite arm swing
			_set_bone_angles(_b_arm_l, -sw * 0.65, -0.22)
			_set_bone_angles(_b_arm_r, sw * 0.65, 0.22)
			_set_bone_angles(_b_forearm_l, 0.22 + maxf(0.0, -sw) * 0.35)
			_set_bone_angles(_b_forearm_r, 0.22 + maxf(0.0, sw) * 0.35)
			_body_root.position.y = absf(sin(_anim_t)) * 0.035
	else:
		_leg_l.rotation.x = sw
		_leg_r.rotation.x = -sw
		if is_sprinting:
			_arm_l.rotation.x = -1.9 + sw * 0.45
			_arm_r.rotation.x = -1.9 - sw * 0.45
			_body_root.position.y = absf(sin(_anim_t)) * 0.10
		else:
			_arm_l.rotation.x = -sw * 0.75
			_arm_r.rotation.x = sw * 0.75
			_body_root.position.y = absf(sin(_anim_t)) * 0.04


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)

	# --- State 1: Arcade Knockback Flight ---
	if state == PedState.LAUNCHED:
		_launch_vel.y -= GRAVITY * delta
		var next_p: Vector3 = global_position + _launch_vel * delta
		_body_root.rotate(_tumble_axis, _tumble_speed * delta)

		var land_y: float = _ground_y + 0.15
		if next_p.y <= land_y and _launch_vel.y < 0.0:
			next_p.y = land_y
			_launch_vel *= 0.35
			if absf(_launch_vel.y) < 2.2:
				state = PedState.DOWNED
				_body_root.rotation = Vector3(PI * 0.5, 0.0, 0.0)
				_body_root.position = Vector3(0.0, 0.18, 0.0)
			else:
				_launch_vel.y = absf(_launch_vel.y) * 0.45

		next_p.x = clampf(next_p.x, WorldMapData.DRIVE_MIN_X, WorldMapData.DRIVE_MAX_X)
		next_p.z = clampf(next_p.z, WorldMapData.DRIVE_MIN_Z, WorldMapData.DRIVE_MAX_Z)
		global_position = next_p
		_shadow_mesh.global_position = Vector3(next_p.x, _ground_y + 0.018, next_p.z)
		return

	# --- State 2: Lying Down Briefly -> Stand Up & Retreat to Sidewalk ---
	if state == PedState.DOWNED:
		_down_timer -= delta
		if _down_timer <= 0.0:
			global_position.y = _ground_y
			_reset_pose()
			state = PedState.PANIC_RUN
			_panic_timer = 3.2
			var cur2_down := Vector2(global_position.x, global_position.z)
			var back_pt: Vector2 = _nearest_sidewalk_point(cur2_down)
			var to_walk: Vector2 = back_pt - cur2_down
			if to_walk.length_squared() > 2.25:
				_dodge_dir = to_walk.normalized()
			elif player_car != null:
				var away := Vector2(global_position.x - player_car.global_position.x, global_position.z - player_car.global_position.z)
				_dodge_dir = _pick_safe_panic_dir(away)
			else:
				_dodge_dir = _seg_dir
		return

	# --- Collision & Danger Check Against PlayerCar (Ultra-lightweight math check) ---
	if player_car != null and _hit_cooldown <= 0.0:
		var cp: Vector3 = player_car.global_position
		if absf(cp.y - global_position.y) < 2.2:
			var rel_world: Vector3 = global_position - cp
			var rel_xz_sq: float = rel_world.x * rel_world.x + rel_world.z * rel_world.z

			if rel_xz_sq < 9.0:
				var local_x: float = rel_world.dot(player_car.global_transform.basis.x)
				var local_z: float = rel_world.dot(player_car.global_transform.basis.z)
				if absf(local_x) < 1.28 and absf(local_z) < 2.38:
					var hit_spd: float = maxf(player_car.speed_kmh, player_car.linear_velocity.length() * 3.6)
					if hit_spd > 6.5:
						_trigger_hit_knockback(player_car.linear_velocity, cp, hit_spd)
						return

			if rel_xz_sq < 64.0 and player_car.speed_kmh > 24.0:
				var car_vel_xz := Vector2(player_car.linear_velocity.x, player_car.linear_velocity.z)
				var to_ped := Vector2(rel_world.x, rel_world.z)
				var heading_at_ped: bool = false
				if car_vel_xz.length_squared() > 1.0 and to_ped.length_squared() > 0.25:
					heading_at_ped = car_vel_xz.normalized().dot(to_ped.normalized()) > 0.55
				if (heading_at_ped and rel_xz_sq < 49.0) or (player_car.is_drifting and rel_xz_sq < 56.0) or rel_xz_sq < 20.25:
					state = PedState.PANIC_RUN
					_panic_timer = 2.4
					_dodge_dir = _pick_safe_panic_dir(to_ped)

	# --- State 3 & 4: Sidewalk-Constrained Panic Run or Calm Patrol ---
	var cur2 := Vector2(global_position.x, global_position.z)
	var nearest_sw: Vector2 = _nearest_sidewalk_point(cur2)
	var off_sidewalk_sq: float = cur2.distance_squared_to(nearest_sw)
	var move_dir := Vector2.ZERO
	var move_spd: float = _walk_speed

	if off_sidewalk_sq > 2.56:
		move_dir = (nearest_sw - cur2).normalized()
		move_spd = _panic_speed
	elif state == PedState.PANIC_RUN:
		_panic_timer -= delta
		move_dir = _dodge_dir
		move_spd = _panic_speed
		var along_now: float = (cur2 - _seg_a).dot(_seg_dir)
		if along_now <= 1.0 and move_dir.dot(_seg_dir) < 0.0:
			_dodge_dir = _seg_dir
			move_dir = _dodge_dir
		elif along_now >= _seg_len - 1.0 and move_dir.dot(_seg_dir) > 0.0:
			_dodge_dir = -_seg_dir
			move_dir = _dodge_dir
		if _panic_timer <= 0.0:
			state = PedState.WALK
	else:
		var target_pt: Vector2 = _seg_b if _walk_forward else _seg_a
		var diff: Vector2 = target_pt - cur2
		if diff.length_squared() < 4.0:
			_walk_forward = not _walk_forward
			target_pt = _seg_b if _walk_forward else _seg_a
			diff = target_pt - cur2
		move_dir = diff.normalized() if diff.length_squared() > 0.01 else Vector2(0.0, -1.0)
		move_spd = _walk_speed

	var next_2d := Vector2(
		clampf(cur2.x + move_dir.x * move_spd * delta, WorldMapData.DRIVE_MIN_X, WorldMapData.DRIVE_MAX_X),
		clampf(cur2.y + move_dir.y * move_spd * delta, WorldMapData.DRIVE_MIN_Z, WorldMapData.DRIVE_MAX_Z)
	)
	if off_sidewalk_sq <= 2.56:
		next_2d = _clamp_to_sidewalk(next_2d)

	var target_yaw: float = atan2(-move_dir.x, -move_dir.y)
	_current_yaw = lerp_angle(_current_yaw, target_yaw, clampf(delta * 9.0, 0.0, 1.0))

	var surf_y: float = _ground_y if off_sidewalk_sq <= 2.56 else 0.03
	global_position = Vector3(next_2d.x, surf_y, next_2d.y)
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
	_shadow_mesh.position = Vector3(0.0, 0.018, 0.0)

	var is_sprinting: bool = (state == PedState.PANIC_RUN) or (off_sidewalk_sq > 2.56)
	_update_procedural_anim(delta, is_sprinting)

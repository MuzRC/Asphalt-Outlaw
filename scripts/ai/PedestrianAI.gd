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
Fallback blocky limbs
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
PS1 3D Skeleton Animation
var _use_skeleton: bool = false
var _skel: Skeleton3D = null
var _b_hips: int = -1
var _b_spine: int = -1
var _b_arm_l: int = -1
var _b_arm_r: int = -1
var _b_forearm_l: int = -1
var _b_forearm_r: int = -1
var _b_leg_l: int = -1
var _b_leg_r: int = -1
var _b_knee_l: int = -1
var _b_knee_r: int = -1
var _rest_rot: Dictionary = {}
func setup(
target_player: CarPhysics,
shared_shadow_mat: StandardMaterial3D,
shirt_col: Color,
pants_col: Color,
skin_col: Color,
seed_id: int,
model_scene: PackedScene = null,
rig_variant: int = -1,
target_height: float = 1.70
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
if model_scene != null and _build_gltf_character(model_scene, rig_variant, target_height):
_use_skeleton = true
else:
_use_skeleton = false
_build_blocky_character(shirt_col, pants_col, skin_col)
deactivate()
func _build_gltf_character(model_scene: PackedScene, rig_variant: int, target_height: float) -> bool:
var inst: Node = model_scene.instantiate()
if not (inst is Node3D):
if inst != null:
inst.queue_free()
return false
var model_root: Node3D = inst as Node3D
_body_root.add_child(model_root)
# Jika model mempunyai berbilang rig (contohnya Cop 3 variasi), simpan 1 saja
if rig_variant >= 0:
_isolate_cop_variant(model_root, rig_variant)
# Tukar bahan unlit kepada lit (siang/malam) sambil kekalkan filter piksel PS1
_convert_materials_to_lit(model_root)
# Cari Skeleton3D aktif
_skel = _find_skeleton(model_root)
if _skel == null or _skel.get_bone_count() <= 0:
model_root.queue_free()
return false
# Ukur tinggi & kedudukan kaki daripada tulang rest (elak pepijat skala semut)
var min_y: float = 99999.0
var max_y: float = -99999.0
var sum_x: float = 0.0
var sum_z: float = 0.0
var bone_cnt: int = _skel.get_bone_count()
var skel_to_body: Transform3D = _get_relative_transform(_skel, _body_root)
for bi in range(bone_cnt):
var b_rest: Transform3D = _skel.get_bone_global_rest(bi)
var p: Vector3 = skel_to_body * b_rest.origin
min_y = minf(min_y, p.y)
max_y = maxf(max_y, p.y)
sum_x += p.x
sum_z += p.z
var raw_height: float = maxf(max_y - min_y, 0.25) + 0.14
var scale_factor: float = clampf(target_height / raw_height, 0.005, 100.0)
var center_x: float = sum_x / float(bone_cnt)
var center_z: float = sum_z / float(bone_cnt)
model_root.scale = Vector3(scale_factor, scale_factor, scale_factor)
# Pusing 180 darjah supaya hadapan model sejajar dengan -Z (arah jalan PedestrianAI)
model_root.rotation.y = PI
model_root.position = Vector3(center_x * scale_factor, -min_y * scale_factor, center_z * scale_factor)
_cache_skeleton_bones()
return true
func _isolate_cop_variant(root: Node, keep_idx: int) -> void:
var keep_name: String = "metarig"
if keep_idx == 1:
keep_name = "metarig.001"
elif keep_idx == 2:
keep_name = "metarig.002"
var targets: Array[Node] = []
_collect_nodes_by_prefix(root, "metarig", targets)
if targets.size() <= 1:
return
for n: Node in targets:
if n.name != keep_name:
n.get_parent().remove_child(n)
n.queue_free()
func _collect_nodes_by_prefix(node: Node, prefix: String, out_list: Array[Node]) -> void:
if node.name.begins_with(prefix):
out_list.append(node)
return
for ch: Node in node.get_children():
_collect_nodes_by_prefix(ch, prefix, out_list)
func _get_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
var xf := Transform3D.IDENTITY
var cur: Node = node
while cur != null and cur != ancestor:
if cur is Node3D:
xf = (cur as Node3D).transform * xf
cur = cur.get_parent()
return xf

func _find_skeleton(node: Node) -> Skeleton3D:
if node is Skeleton3D:
return node as Skeleton3D
for ch: Node in node.get_children():
var found: Skeleton3D = _find_skeleton(ch)
if found != null:
return found
return null
func _convert_materials_to_lit(node: Node) -> void:
if node is MeshInstance3D:
var mi: MeshInstance3D = node as MeshInstance3D
mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
if mi.mesh != null:
var surf_cnt: int = mi.mesh.get_surface_count()
for s in range(surf_cnt):
var mat: Material = mi.get_active_material(s)
if mat is StandardMaterial3D:
var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
dup.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
dup.roughness = 0.88
dup.metallic = 0.0
dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
mi.set_surface_override_material(s, dup)
for ch: Node in node.get_children():
_convert_materials_to_lit(ch)
func _cache_skeleton_bones() -> void:
_rest_rot.clear()
_b_hips = _find_bone_matching(["hips", "pelvis"])
_b_spine = _find_bone_matching(["spine", "chest"])
_b_arm_l = _find_bone_matching(["upper_arm.l", "upper_arm_l", "leftarm", "left arm"])
_b_arm_r = _find_bone_matching(["upper_arm.r", "upper_arm_r", "rightarm", "right arm"])
_b_forearm_l = _find_bone_matching(["forearm.l", "forearm_l", "leftelbow", "left elbow"])
_b_forearm_r = _find_bone_matching(["forearm.r", "forearm_r", "rightelbow", "right elbow"])
_b_leg_l = _find_bone_matching(["thigh.l", "thigh_l", "leftleg", "left leg"])
_b_leg_r = _find_bone_matching(["thigh.r", "thigh_r", "rightleg", "right leg"])
_b_knee_l = _find_bone_matching(["shin.l", "calf_l", "leftknee", "left knee"])
_b_knee_r = _find_bone_matching(["shin.r", "calf_r", "rightknee", "right knee"])
var tracked: Array[int] = [
_b_hips, _b_spine,
_b_arm_l, _b_arm_r, _b_forearm_l, _b_forearm_r,
_b_leg_l, _b_leg_r, _b_knee_l, _b_knee_r
]
for bi: int in tracked:
if bi >= 0:
_rest_rot[bi] = _skel.get_bone_rest(bi).basis.get_rotation_quaternion()
func _find_bone_matching(keywords: Array[String]) -> int:
if _skel == null:
return -1
var cnt: int = _skel.get_bone_count()
for bi in range(cnt):
var bname: String = _skel.get_bone_name(bi).to_lower()
for kw: String in keywords:
if bname.find(kw) != -1:
return bi
return -1
func _set_bone_euler(bone_idx: int, euler_rad: Vector3) -> void:
if bone_idx < 0 or _skel == null:
return
var base_q: Quaternion = _rest_rot.get(bone_idx, Quaternion.IDENTITY)
var delta_q: Quaternion = Quaternion.from_euler(euler_rad)
_skel.set_bone_pose_rotation(bone_idx, base_q * delta_q)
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
if _use_skeleton and _skel != null:
for bi_key in _rest_rot.keys():
var bi: int = int(bi_key)
_skel.set_bone_pose_rotation(bi, _rest_rot[bi])
elif _arm_l != null:
_arm_l.rotation = Vector3.ZERO
_arm_r.rotation = Vector3.ZERO
_leg_l.rotation = Vector3.ZERO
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
# Flail limbs on impact
if _use_skeleton:
_set_bone_euler(_b_arm_l, Vector3(-1.4, 0.0, 0.4))
_set_bone_euler(_b_arm_r, Vector3(-1.4, 0.0, -0.4))
_set_bone_euler(_b_leg_l, Vector3(0.55, 0.0, 0.0))
_set_bone_euler(_b_leg_r, Vector3(-0.55, 0.0, 0.0))
elif _arm_l != null:
_arm_l.rotation.x = -2.2
_arm_r.rotation.x = -2.2
_leg_l.rotation.x = 0.6
_leg_r.rotation.x = -0.6
emit_signal("hit_by_player", car_spd_kmh, global_position)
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
# Smooth procedural walk / panic-run animation
var is_sprinting: bool = (state == PedState.PANIC_RUN) or (off_sidewalk_sq > 2.56)
var anim_rate: float = 12.5 if is_sprinting else 5.8
var swing_amp: float = 0.78 if is_sprinting else 0.42
_anim_t += delta * anim_rate
var sw: float = sin(_anim_t) * swing_amp
if _use_skeleton:
_set_bone_euler(_b_leg_l, Vector3(sw, 0.0, 0.0))
_set_bone_euler(_b_leg_r, Vector3(-sw, 0.0, 0.0))
_set_bone_euler(_b_knee_l, Vector3(maxf(0.0, -sw) * 0.65, 0.0, 0.0))
_set_bone_euler(_b_knee_r, Vector3(maxf(0.0, sw) * 0.65, 0.0, 0.0))
if is_sprinting:
_set_bone_euler(_b_arm_l, Vector3(-1.15 + sw * 0.45, 0.0, 0.15))
_set_bone_euler(_b_arm_r, Vector3(-1.15 - sw * 0.45, 0.0, -0.15))
_set_bone_euler(_b_forearm_l, Vector3(-0.75, 0.0, 0.0))
_set_bone_euler(_b_forearm_r, Vector3(-0.75, 0.0, 0.0))
_set_bone_euler(_b_spine, Vector3(0.18, sw * 0.12, 0.0))
_body_root.position.y = absf(sin(_anim_t)) * 0.08
else:
_set_bone_euler(_b_arm_l, Vector3(-sw * 0.65, 0.0, 0.08))
_set_bone_euler(_b_arm_r, Vector3(sw * 0.65, 0.0, -0.08))
_set_bone_euler(_b_forearm_l, Vector3(-0.22, 0.0, 0.0))
_set_bone_euler(_b_forearm_r, Vector3(-0.22, 0.0, 0.0))
_set_bone_euler(_b_spine, Vector3(0.04, sw * 0.08, 0.0))
_body_root.position.y = absf(sin(_anim_t)) * 0.03
elif _arm_l != null:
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

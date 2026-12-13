extends Node3D

# Phase S1a — Storyline NPC & Signature Parked Vehicle Spawner
# Reuses bundled PS1 3D character glTFs (scientist, secretary, cop, male_hero)
# + optional signature Boss/Crew vehicle from CarDatabase beside the NPC.
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const NPC_MODELS: Dictionary = {
	"vex": "res://assets/custom_characters/npcs/scientist/scene.gltf",
	"scientist": "res://assets/custom_characters/npcs/scientist/scene.gltf",
	"elena": "res://assets/custom_characters/npcs/secretary/scene.gltf",
	"secretary": "res://assets/custom_characters/npcs/secretary/scene.gltf",
	"vance": "res://assets/custom_characters/npcs/cop/scene.gltf",
	"cop": "res://assets/custom_characters/npcs/cop/scene.gltf",
	"boss": "res://assets/custom_characters/male_hero/scene.gltf",
	"crew": "res://assets/custom_characters/male_hero/scene.gltf",
	"hero": "res://assets/custom_characters/male_hero/scene.gltf"
}

const INACTIVE_POS := Vector3(9200.0, 0.0, 9200.0)

static var _char_scene_cache: Dictionary = {}
static var _car_scene_cache: Dictionary = {}

var npc_id: String = ""
var npc_role: String = "vex"
var is_spawned: bool = false
var accent_color: Color = Color(0.98, 0.78, 0.16)

var _player_car: Node3D = null
var _player_char: Node3D = null
var _base_yaw: float = 0.0
var _idle_t: float = 0.0

var _char_pivot: Node3D
var _char_holder: Node3D
var _char_skeleton: Skeleton3D = null
var _bone_spine: int = -1
var _bone_chest: int = -1
var _bone_head: int = -1
var _rest_rots: Dictionary = {}

var _parked_car_root: Node3D
var _parked_car_collider: StaticBody3D
var _parked_car_box: BoxShape3D

var _beacon_root: Node3D
var _beacon_ring: MeshInstance3D
var _beacon_beam: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _shadow_mesh: MeshInstance3D
var _has_built: bool = false


func _ready() -> void:
	_ensure_built()
	if not is_spawned:
		clear_npc()


func _ensure_built() -> void:
	if _has_built:
		return
	_has_built = true

	_shadow_mesh = MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(1.0, 1.0)
	_shadow_mesh.mesh = splane
	_shadow_mesh.position = Vector3(0.0, 0.03, 0.0)
	_shadow_mesh.material_override = _create_shadow_mat()
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

	_char_pivot = Node3D.new()
	_char_pivot.name = "CharPivot"
	add_child(_char_pivot)

	_char_holder = Node3D.new()
	_char_holder.name = "CharHolder"
	_char_pivot.add_child(_char_holder)

	_parked_car_root = Node3D.new()
	_parked_car_root.name = "ParkedCarRoot"
	_parked_car_root.visible = false
	add_child(_parked_car_root)

	_parked_car_collider = StaticBody3D.new()
	_parked_car_collider.name = "ParkedCarCollider"
	_parked_car_collider.collision_layer = 0
	_parked_car_collider.collision_mask = 0
	var cs := CollisionShape3D.new()
	_parked_car_box = BoxShape3D.new()
	_parked_car_box.size = Vector3(1.9, 1.45, 4.5)
	cs.shape = _parked_car_box
	cs.position = Vector3(0.0, 0.76, 0.0)
	_parked_car_collider.add_child(cs)
	_parked_car_root.add_child(_parked_car_collider)

	_beacon_root = Node3D.new()
	_beacon_root.name = "StoryBeacon"
	add_child(_beacon_root)

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(0.98, 0.78, 0.16, 0.56)

	_beacon_ring = MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 4.2
	rcyl.bottom_radius = 4.2
	rcyl.height = 0.22
	rcyl.radial_segments = 20
	_beacon_ring.mesh = rcyl
	_beacon_ring.position = Vector3(0.0, 0.12, 0.0)
	_beacon_ring.material_override = _ring_mat
	_beacon_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_ring)

	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_mat.albedo_color = Color(0.98, 0.78, 0.16, 0.28)

	_beacon_beam = MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.55
	bcyl.bottom_radius = 1.15
	bcyl.height = 38.0
	bcyl.radial_segments = 12
	_beacon_beam.mesh = bcyl
	_beacon_beam.position = Vector3(0.0, 19.0, 0.0)
	_beacon_beam.material_override = _beacon_mat
	_beacon_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_beam)


func _create_shadow_mat() -> StandardMaterial3D:
	var sz: int = 24
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		for x: int in range(sz):
			var nx: float = (float(x) / float(sz - 1)) * 2.0 - 1.0
			var ny: float = (float(y) / float(sz - 1)) * 2.0 - 1.0
			var d: float = sqrt(nx * nx + ny * ny)
			var alpha: float = clampf(1.0 - smoothstep(0.18, 0.95, d), 0.0, 1.0) * 0.68
			img.set_pixel(x, y, Color(0.01, 0.01, 0.02, alpha))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func set_player_refs(target_car: Node3D, target_char: Node3D) -> void:
	_player_car = target_car
	_player_char = target_char


func setup_npc(config: Dictionary, target_car: Node3D, target_char: Node3D = null) -> void:
	_ensure_built()
	_player_car = target_car
	_player_char = target_char

	npc_id = str(config.get("id", "story_npc"))
	npc_role = str(config.get("role", "vex")).to_lower()
	var world_pos: Vector3 = config.get("pos", Vector3.ZERO) as Vector3
	_base_yaw = float(config.get("yaw", 0.0))
	var acc_val: Variant = config.get("accent_color", Color(0.98, 0.78, 0.16))
	accent_color = acc_val as Color if acc_val is Color else Color(0.98, 0.78, 0.16)
	var tint_val: Variant = config.get("tint_color", Color(1.0, 1.0, 1.0))
	var tint_col: Color = tint_val as Color if tint_val is Color else Color(1.0, 1.0, 1.0)
	var variant_idx: int = int(config.get("variant_idx", 0))
	var target_h: float = float(config.get("height", 1.74))
	var parked_car_id: String = str(config.get("car_id", ""))
	var car_offset: Vector3 = config.get("car_offset", Vector3(2.9, 0.0, -0.4)) as Vector3
	var car_yaw_off: float = float(config.get("car_yaw_offset", 0.18))

	global_position = world_pos
	global_rotation = Vector3(0.0, _base_yaw, 0.0)
	_char_pivot.rotation = Vector3.ZERO

	_build_character_visual(npc_role, target_h, variant_idx, tint_col)
	_build_parked_car_visual(parked_car_id, car_offset, car_yaw_off)

	_ring_mat.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.56)
	_beacon_mat.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.28)
	_beacon_root.visible = bool(config.get("show_beacon", true))

	is_spawned = true
	visible = true
	set_process(true)


func clear_npc() -> void:
	is_spawned = false
	visible = false
	set_process(false)
	if _parked_car_collider != null:
		_parked_car_collider.collision_layer = 0
		_parked_car_collider.collision_mask = 0
	if _parked_car_root != null:
		_parked_car_root.visible = false
	global_position = INACTIVE_POS


func set_beacon_visible(vis: bool) -> void:
	if _beacon_root != null:
		_beacon_root.visible = vis


func _get_active_player_pos() -> Vector3:
	if _player_char != null and _player_char.visible:
		return _player_char.global_position
	if _player_car != null:
		return _player_car.global_position
	return INACTIVE_POS


func get_interaction_dist() -> float:
	if not is_spawned:
		return 99999.0
	var p3: Vector3 = _get_active_player_pos()
	return Vector2(p3.x, p3.z).distance_to(Vector2(global_position.x, global_position.z))


func is_player_in_interact_range(require_on_foot: bool = false) -> bool:
	if not is_spawned:
		return false
	var on_foot_now: bool = (_player_char != null and _player_char.visible)
	if require_on_foot and not on_foot_now:
		return false
	var p3: Vector3 = _get_active_player_pos()
	if absf(p3.y - global_position.y) > 4.0:
		return false
	var d: float = Vector2(p3.x, p3.z).distance_to(Vector2(global_position.x, global_position.z))
	if on_foot_now:
		return d <= 4.4
	return d <= 7.8


func _process(delta: float) -> void:
	if not is_spawned:
		return
	_idle_t += delta

	if _beacon_ring != null and _beacon_root.visible:
		var pulse: float = 1.0 + sin(_idle_t * 3.2) * 0.06
		_beacon_ring.scale = Vector3(pulse, 1.0, pulse)

	var p3: Vector3 = _get_active_player_pos()
	var to_p := Vector2(p3.x - global_position.x, p3.z - global_position.z)
	var d_sq: float = to_p.length_squared()
	if d_sq < 576.0 and d_sq > 0.25:
		var world_yaw: float = atan2(-to_p.x, -to_p.y)
		var rel_yaw: float = wrapf(world_yaw - _base_yaw, -PI, PI)
		_char_pivot.rotation.y = lerp_angle(_char_pivot.rotation.y, rel_yaw, clampf(delta * 4.5, 0.0, 1.0))
	else:
		_char_pivot.rotation.y = lerp_angle(_char_pivot.rotation.y, 0.0, clampf(delta * 2.5, 0.0, 1.0))

	if _char_skeleton != null and not _rest_rots.is_empty():
		var breath: float = sin(_idle_t * 2.1) * 0.032
		if _bone_spine >= 0 and _rest_rots.has(_bone_spine):
			var qs: Quaternion = _rest_rots[_bone_spine] as Quaternion
			_char_skeleton.set_bone_pose_rotation(_bone_spine, qs * Quaternion.from_euler(Vector3(breath, 0.0, 0.0)))
		if _bone_chest >= 0 and _rest_rots.has(_bone_chest):
			var qc: Quaternion = _rest_rots[_bone_chest] as Quaternion
			_char_skeleton.set_bone_pose_rotation(_bone_chest, qc * Quaternion.from_euler(Vector3(breath * 0.8, 0.0, 0.0)))


# ==============================================================================
# 3D CHARACTER LOADING & PS1 NORMALIZATION (REUSES BUNDLED APK ASSETS)
# ==============================================================================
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


func _is_ancestor(possible_ancestor: Node, target: Node) -> bool:
	var cur: Node = target
	while cur != null:
		if cur == possible_ancestor:
			return true
		cur = cur.get_parent()
	return false


func _get_rel_xf(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _get_cached_scene(cache: Dictionary, path: String) -> PackedScene:
	if path == "":
		return null
	if cache.has(path):
		var c: Variant = cache[path]
		if c is PackedScene:
			return c as PackedScene
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is PackedScene:
			cache[path] = res
			return res as PackedScene
	return null


func _build_character_visual(role: String, target_h: float, variant_idx: int, tint_col: Color) -> void:
	for ch: Node in _char_holder.get_children():
		_char_holder.remove_child(ch)
		ch.queue_free()
	_char_skeleton = null
	_bone_spine = -1
	_bone_chest = -1
	_bone_head = -1
	_rest_rots.clear()

	var mpath: String = str(NPC_MODELS.get(role, NPC_MODELS["vex"]))
	var packed: PackedScene = _get_cached_scene(_char_scene_cache, mpath)
	if packed == null:
		_build_fallback_humanoid(tint_col)
		return

	var inst: Node = packed.instantiate()
	if not (inst is Node3D):
		if inst != null:
			inst.queue_free()
		_build_fallback_humanoid(tint_col)
		return

	var holder := Node3D.new()
	holder.rotation.y = PI # Sketchfab glTF faces +Z; rotate PI to face -Z
	_char_holder.add_child(holder)
	var model_root: Node3D = inst as Node3D
	holder.add_child(model_root)

	var skeletons: Array[Skeleton3D] = []
	_collect_skeletons(model_root, skeletons)
	if not skeletons.is_empty():
		var chosen_idx: int = variant_idx % skeletons.size()
		_char_skeleton = skeletons[chosen_idx]

		if skeletons.size() > 1:
			var to_drop: Array[Node] = []
			for i: int in range(skeletons.size()):
				if i == chosen_idx:
					continue
				var br: Node = skeletons[i]
				var par: Node = br.get_parent()
				while par != null and par != model_root and not _is_ancestor(par, _char_skeleton):
					br = par
					par = br.get_parent()
				if not to_drop.has(br):
					to_drop.append(br)
			for b: Node in to_drop:
				if b.get_parent() != null:
					b.get_parent().remove_child(b)
				b.queue_free()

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
				dup_mat.roughness = 0.86
				dup_mat.metallic = 0.0
				dup_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				if tint_col != Color(1.0, 1.0, 1.0):
					dup_mat.albedo_color = dup_mat.albedo_color * tint_col
				mi.set_surface_override_material(s, dup_mat)

	if _char_skeleton != null and _char_skeleton.get_bone_count() > 0:
		var skel_xf: Transform3D = _get_rel_xf(_char_skeleton, model_root)
		var b_cnt: int = _char_skeleton.get_bone_count()
		var min_y: float = 999999.0
		var max_y: float = -999999.0
		var sum_x: float = 0.0
		var sum_z: float = 0.0
		for i: int in range(b_cnt):
			var pt: Vector3 = skel_xf * _char_skeleton.get_bone_global_rest(i).origin
			min_y = minf(min_y, pt.y)
			max_y = maxf(max_y, pt.y)
			sum_x += pt.x
			sum_z += pt.z
			var bname: String = _char_skeleton.get_bone_name(i).to_lower()
			if _bone_spine < 0 and "spine" in bname:
				_bone_spine = i
				_rest_rots[i] = _char_skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
			elif _bone_chest < 0 and "chest" in bname:
				_bone_chest = i
				_rest_rots[i] = _char_skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
			elif _bone_head < 0 and "head" in bname:
				_bone_head = i
				_rest_rots[i] = _char_skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()

		var raw_h: float = max_y - min_y
		if raw_h > 0.01:
			var sc: float = clampf(target_h / raw_h, 0.004, 150.0)
			model_root.scale = Vector3(sc, sc, sc)
			var cx: float = sum_x / float(b_cnt)
			var cz: float = sum_z / float(b_cnt)
			model_root.position = Vector3(-cx * sc, -min_y * sc, -cz * sc)


func _build_fallback_humanoid(tint_col: Color) -> void:
	var m_top := StandardMaterial3D.new()
	m_top.albedo_color = accent_color.lerp(tint_col, 0.35)
	var m_bot := StandardMaterial3D.new()
	m_bot.albedo_color = Color(0.14, 0.18, 0.24)
	var m_head := StandardMaterial3D.new()
	m_head.albedo_color = Color(0.84, 0.68, 0.54)

	var legs := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.42, 0.86, 0.24)
	legs.mesh = lb
	legs.position = Vector3(0.0, 0.43, 0.0)
	legs.material_override = m_bot
	_char_holder.add_child(legs)

	var torso := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.48, 0.60, 0.26)
	torso.mesh = tb
	torso.position = Vector3(0.0, 1.14, 0.0)
	torso.material_override = m_top
	_char_holder.add_child(torso)

	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.28, 0.30, 0.28)
	head.mesh = hb
	head.position = Vector3(0.0, 1.60, 0.0)
	head.material_override = m_head
	_char_holder.add_child(head)


# ==============================================================================
# OPTIONAL SIGNATURE PARKED BOSS / CREW VEHICLE BESIDE THE NPC
# ==============================================================================
func _build_parked_car_visual(car_id: String, local_offset: Vector3, yaw_offset: float) -> void:
	for ch: Node in _parked_car_root.get_children():
		if ch != _parked_car_collider:
			_parked_car_root.remove_child(ch)
			ch.queue_free()

	if car_id == "" or not CarDatabase.has_car_id(car_id):
		_parked_car_root.visible = false
		_parked_car_collider.collision_layer = 0
		_parked_car_collider.collision_mask = 0
		return

	var spec: Dictionary = CarDatabase.get_car_by_id(car_id)
	var mpath: String = str(spec.get("custom_model_path", ""))
	var packed: PackedScene = _get_cached_scene(_car_scene_cache, mpath)
	if packed == null:
		_parked_car_root.visible = false
		_parked_car_collider.collision_layer = 0
		_parked_car_collider.collision_mask = 0
		return

	var inst: Node = packed.instantiate()
	if not (inst is Node3D):
		if inst != null:
			inst.queue_free()
		_parked_car_root.visible = false
		return

	var car_pivot := Node3D.new()
	car_pivot.name = "ParkedCarMesh"
	_parked_car_root.add_child(car_pivot)

	var model_n: Node3D = inst as Node3D
	car_pivot.add_child(model_n)
	var yaw_deg: float = float(spec.get("model_yaw_deg", 0.0))
	if absf(yaw_deg) > 0.1:
		model_n.rotation.y = deg_to_rad(yaw_deg)

	var target_l: float = clampf(float(spec.get("target_length", 4.5)), 3.6, 7.6)
	var target_w: float = clampf(float(spec.get("target_width", 1.9)), 1.5, 2.5)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_n, meshes)
	var has_bounds: bool = false
	var merged := AABB()
	var steps: Array[float] = [0.0, 1.0]

	for mi: MeshInstance3D in meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh == null:
			continue
		var lb: AABB = mi.get_aabb()
		if lb.size.length_squared() < 0.0001:
			continue
		var xf: Transform3D = _get_rel_xf(mi, car_pivot)
		for cx: float in steps:
			for cy: float in steps:
				for cz: float in steps:
					var pt: Vector3 = xf * (lb.position + Vector3(lb.size.x * cx, lb.size.y * cy, lb.size.z * cz))
					if not has_bounds:
						merged = AABB(pt, Vector3.ZERO)
						has_bounds = true
					else:
						merged = merged.expand(pt)

	var raw_dims: Vector3 = merged.size
	var sc: float = 1.0
	if raw_dims.z > 0.001 and raw_dims.x > 0.001:
		sc = clampf(minf(target_l / raw_dims.z, target_w / raw_dims.x), 0.004, 150.0)
	model_n.scale = Vector3(sc, sc, sc)
	model_n.position = Vector3(
		-(merged.position.x + raw_dims.x * 0.5) * sc,
		-(merged.position.y * sc) - 0.02,
		-(merged.position.z + raw_dims.z * 0.5) * sc
	)

	var fit_w: float = clampf(raw_dims.x * sc, target_w * 0.85, target_w * 1.08) if has_bounds else target_w
	var fit_l: float = clampf(raw_dims.z * sc, target_l * 0.85, target_l * 1.08) if has_bounds else target_l
	var fit_h: float = clampf(raw_dims.y * sc, 1.20, 2.60) if has_bounds else 1.48

	var under_mat := StandardMaterial3D.new()
	under_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	under_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	under_mat.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.36)
	var under_mi := MeshInstance3D.new()
	var uplane := PlaneMesh.new()
	uplane.size = Vector2(fit_w * 1.15, fit_l * 0.96)
	under_mi.mesh = uplane
	under_mi.position = Vector3(0.0, 0.05, 0.0)
	under_mi.material_override = under_mat
	under_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parked_car_root.add_child(under_mi)

	_parked_car_box.size = Vector3(fit_w, fit_h, fit_l)
	_parked_car_root.position = local_offset
	_parked_car_root.rotation = Vector3(0.0, yaw_offset, 0.0)
	_parked_car_collider.collision_layer = 1
	_parked_car_collider.collision_mask = 1
	_parked_car_root.visible = true

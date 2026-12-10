class_name ObjectPool
extends RefCounted

var _factory: Callable
var _parent: Node
var _available: Array[Node] = []
var _active: Dictionary = {}
var _max_size: int = 64

var total_created: int = 0
var total_reused: int = 0
var peak_active: int = 0

func _init(factory: Callable, parent: Node, initial_size: int = 0, max_size: int = 64) -> void:
	_factory = factory
	_parent = parent
	_max_size = maxi(1, max_size)
	if initial_size > 0:
		prewarm(initial_size)

func prewarm(count: int) -> void:
	var target := mini(count, _max_size)
	for _i in range(target):
		var node := _create_instance()
		if node:
			_deactivate_node(node)
			_available.append(node)

func acquire() -> Node:
	if not is_instance_valid(_parent):
		return null
	var node: Node = null
	while not _available.is_empty():
		var candidate: Node = _available.pop_back()
		if is_instance_valid(candidate):
			node = candidate
			total_reused += 1
			break
	if node == null:
		node = _create_instance()
	if node == null:
		return null

	_active[node.get_instance_id()] = node
	peak_active = maxi(peak_active, _active.size())
	_activate_node(node)
	return node

func release(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var id := node.get_instance_id()
	if not _active.has(id):
		return
	_active.erase(id)
	_deactivate_node(node)
	if _available.size() < _max_size and is_instance_valid(_parent):
		_available.append(node)
	else:
		node.queue_free()

func release_all() -> void:
	var active_nodes := _active.values()
	for item in active_nodes:
		if item is Node and is_instance_valid(item):
			release(item as Node)

func clear() -> void:
	for item in _active.values():
		if item is Node and is_instance_valid(item):
			(item as Node).queue_free()
	for node in _available:
		if is_instance_valid(node):
			node.queue_free()
	_active.clear()
	_available.clear()

func get_stats() -> Dictionary:
	return {
		"active": _active.size(),
		"available": _available.size(),
		"created": total_created,
		"reused": total_reused,
		"peak_active": peak_active,
	}

func _create_instance() -> Node:
	if not is_instance_valid(_parent) or not _factory.is_valid():
		return null
	var node: Node = _factory.call()
	if not is_instance_valid(node):
		return null
	if node.get_parent() == null:
		_parent.add_child(node)
	total_created += 1
	return node

func _activate_node(node: Node) -> void:
	if node is Node3D:
		(node as Node3D).visible = true
	elif node is CanvasItem:
		(node as CanvasItem).visible = true
	node.set_process(true)
	node.set_physics_process(true)
	if node.has_method("on_pool_acquire"):
		node.on_pool_acquire()

func _deactivate_node(node: Node) -> void:
	if node.has_method("on_pool_release"):
		node.on_pool_release()
	node.set_process(false)
	node.set_physics_process(false)
	if node is Node3D:
		var n3 := node as Node3D
		n3.visible = false
		n3.position = Vector3(0.0, -200.0, 0.0)
	elif node is CanvasItem:
		(node as CanvasItem).visible = false

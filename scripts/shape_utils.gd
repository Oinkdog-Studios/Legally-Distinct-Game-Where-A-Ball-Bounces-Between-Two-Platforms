class_name ShapeUtils
extends RefCounted

static func half_size(node: Node) -> Vector2:
	if node is CollisionShape2D:
		var shape_node := node as CollisionShape2D
		var rect := shape_node.shape as RectangleShape2D
		if rect != null:
			return rect.size * 0.5 * shape_node.scale
		var circle := shape_node.shape as CircleShape2D
		if circle != null:
			return Vector2(circle.radius * shape_node.scale.x, circle.radius * shape_node.scale.y)
	return Vector2(8.0, 8.0)

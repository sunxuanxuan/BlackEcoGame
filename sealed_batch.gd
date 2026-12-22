extends RefCounted

# Preserve painter order, local transforms and per-vertex shader tags in one
# static triangle surface. Positions stay in world units even in the wide shot.
var transform := Transform2D.IDENTITY
var vertices := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func place(origin: Vector2,angle := 0.0,scale := Vector2.ONE) -> void:
	transform = Transform2D(angle,scale,0.0,origin)

func polygon(points: PackedVector2Array,color: Color) -> void:
	var base := vertices.size()
	for i in Geometry2D.triangulate_polygon(points):
		indices.append(base+i)
	vertices.append_array(transform*points)
	for p in points:
		colors.append(color)

func stroke(points: PackedVector2Array,color: Color,width: float) -> void:
	# A narrow feather on both sides keeps thin chalk lines soft at normal zoom.
	var clear := Color(color,0)
	var last := Vector2.ZERO
	var half := width*0.5
	for i in points.size():
		var p := points[i]
		var normal := p.direction_to(points[i+1]).orthogonal() if i+1<points.size() else last
		if i==0:
			last = normal
		var miter := (last+normal)/maxf(0.65,1+last.dot(normal))
		last = normal
		var base := vertices.size()
		for d in [-half-0.85,-half+0.45,half-0.45,half+0.85]:
			vertices.append(transform*(p+miter*d))
		colors.append(clear)
		colors.append(color)
		colors.append(color)
		colors.append(clear)
		if i>0:
			for j in range(base,base+3):
				indices.append(j-4)
				indices.append(j-3)
				indices.append(j)
				indices.append(j)
				indices.append(j-3)
				indices.append(j+1)

func bake() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

@tool
extends EditorScenePostImport
## musician.glb를 가져올 때 실행된다.
## 꼭짓점 색이 sRGB 값이라는 것을 표시해 어떤 렌더러에서도 같은 색으로 보이게 한다.


func _post_import(scene: Node) -> Object:
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			var material: BaseMaterial3D = mesh.surface_get_material(i) as BaseMaterial3D
			if material != null:
				material.vertex_color_use_as_albedo = true
				material.vertex_color_is_srgb = true
	return scene

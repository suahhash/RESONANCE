@tool
extends EditorScenePostImport
## musician.glb를 가져올 때 실행된다.
## 옷, 살갗, 머리카락, 구두를 resources/character의 재질로 바꿔, 질감을 인스펙터에서 조절할 수 있게 한다.

const FOLDER: String = "res://resources/character/"


func _post_import(scene: Node) -> Object:
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			var original: Material = mesh.surface_get_material(i)
			var path: String = FOLDER + original.resource_name + ".tres"
			if ResourceLoader.exists(path):
				mesh.surface_set_material(i, load(path))
			else:
				push_warning("character_import: %s 재질이 없어 모델의 기본 재질을 씁니다." % path)
	return scene

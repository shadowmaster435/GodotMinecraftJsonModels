@tool
extends EditorPlugin


func _enable_plugin() -> void:
	add_custom_type("MinecraftJsonModel", "ArrayMesh",  preload("minecraft_model.gd"), preload("minecraft_model_icon.svg"))

func _disable_plugin() -> void:
	remove_custom_type("MinecraftJsonModel")

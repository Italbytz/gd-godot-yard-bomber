"""
Headless Blender Python script for gd-godot-clanbomber.
Run via: /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender_gen_assets.py

Generates:
  - assets/models/custom_bomb.glb (compact beveled bomb sphere, brass collar, fuse & spark tip)
"""

import math
from pathlib import Path
import bpy

MODELS_DIR = Path(__file__).resolve().parent.parent / "assets" / "models"
MODELS_DIR.mkdir(parents=True, exist_ok=True)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def create_material(name: str, color: tuple, metallic: float = 0.7, roughness: float = 0.25, emission: tuple = None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission is not None and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission
            bsdf.inputs["Emission Strength"].default_value = 3.5
    return mat


def build_custom_bomb() -> None:
    clear_scene()
    mat_iron = create_material("BombIron", (0.08, 0.10, 0.16, 1.0), metallic=0.85, roughness=0.28)
    mat_brass = create_material("BombBrass", (0.85, 0.65, 0.22, 1.0), metallic=0.90, roughness=0.22)
    mat_fuse = create_material("BombFuse", (0.65, 0.52, 0.35, 1.0), metallic=0.05, roughness=0.85)
    mat_spark = create_material("BombSpark", (1.0, 0.45, 0.08, 1.0), metallic=0.0, roughness=0.2, emission=(1.0, 0.45, 0.08, 1.0))

    # Compact Bomb Sphere (radius 0.21 so it never hides players in a 1x1 cell)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.21, location=(0, 0, 0.21))
    body = bpy.context.active_object
    body.data.materials.append(mat_iron)

    # Brass Fuse Collar
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.07, depth=0.06, location=(0, 0, 0.41))
    collar = bpy.context.active_object
    collar.data.materials.append(mat_brass)

    # Angled Fuse
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.02, depth=0.13, location=(0.03, 0, 0.48), rotation=(0, math.radians(24), 0))
    fuse = bpy.context.active_object
    fuse.data.materials.append(mat_fuse)

    # Glowing Spark Tip
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.038, location=(0.06, 0, 0.54))
    spark = bpy.context.active_object
    spark.data.materials.append(mat_spark)

    bpy.ops.export_scene.gltf(
        filepath=str(MODELS_DIR / "custom_bomb.glb"),
        export_format="GLB",
        export_apply=True,
    )


if __name__ == "__main__":
    build_custom_bomb()
    print("Blender custom_bomb.glb export complete!")

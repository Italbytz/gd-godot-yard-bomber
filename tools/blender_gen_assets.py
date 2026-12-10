"""
Headless Blender Python script for gd-godot-clanbomber.
Run via: /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender_gen_assets.py

Generates:
  - assets/models/custom_bomb.glb (compact beveled bomb sphere, brass collar, fuse & spark tip)
"""

import math
import sys
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parent.parent
_PKG_ROOT = ROOT.parents[4] / "packages" / "python" / "pypi-agentic-asset-pipeline"
if _PKG_ROOT.is_dir() and str(_PKG_ROOT) not in sys.path:
    sys.path.insert(0, str(_PKG_ROOT))

from agentic_asset_pipeline.blender import clear_scene, create_material, export_glb  # noqa: E402

MODELS_DIR = ROOT / "assets" / "models"
MODELS_DIR.mkdir(parents=True, exist_ok=True)


def build_custom_bomb() -> None:
    clear_scene()
    mat_iron = create_material("BombIron", (0.08, 0.10, 0.16, 1.0), metallic=0.85, roughness=0.28)
    mat_brass = create_material("BombBrass", (0.85, 0.65, 0.22, 1.0), metallic=0.90, roughness=0.22)
    mat_fuse = create_material("BombFuse", (0.65, 0.52, 0.35, 1.0), metallic=0.05, roughness=0.85)
    mat_spark = create_material("BombSpark", (1.0, 0.45, 0.08, 1.0), metallic=0.0, roughness=0.2, emission=(1.0, 0.45, 0.08, 1.0), emission_strength=3.5)

    # Chunky Bomb Sphere (lowered to z=0.27 so it sits grounded with minimal camera parallax offset)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.32, location=(0, 0, 0.27))
    body = bpy.context.active_object
    body.data.materials.append(mat_iron)

    # Brass Fuse Collar
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.10, depth=0.08, location=(0, 0, 0.57))
    collar = bpy.context.active_object
    collar.data.materials.append(mat_brass)

    # Angled Fuse
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.028, depth=0.16, location=(0.04, 0, 0.67), rotation=(0, math.radians(24), 0))
    fuse = bpy.context.active_object
    fuse.data.materials.append(mat_fuse)

    # Glowing Spark Tip
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.052, location=(0.08, 0, 0.75))
    spark = bpy.context.active_object
    spark.data.materials.append(mat_spark)

    export_glb(MODELS_DIR / "custom_bomb.glb")


if __name__ == "__main__":
    build_custom_bomb()
    print("Blender custom_bomb.glb export complete!")

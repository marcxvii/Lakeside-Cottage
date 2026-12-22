#!/usr/bin/env python3
"""Create clean parameterized master materials for M2 renovation verbs:
- /Game/Materials/M_Reno_Solid   (Opaque: Color + Roughness)
- /Game/Materials/M_Reno_Dirt    (Translucent soft feathered stain patch: Color + Opacity)
- /Game/Materials/M_Reno_Preview (Translucent furniture placement ghost: Color + Opacity)

Run inside UE 5.9 Editor (via MCP execute_python).
"""

from __future__ import annotations

import unreal

mel = unreal.MaterialEditingLibrary
eal = unreal.EditorAssetLibrary
tools = unreal.AssetToolsHelpers.get_asset_tools()
FOLDER = "/Game/Materials"


def ensure_mat(name: str):
    if not eal.does_directory_exist(FOLDER):
        eal.make_directory(FOLDER)
    path = f"{FOLDER}/{name}"
    mat = unreal.load_asset(path)
    if mat is not None:
        mel.delete_all_material_expressions(mat)
    else:
        mat = tools.create_asset(name, FOLDER, unreal.Material, unreal.MaterialFactoryNew())
    return mat, path


def make_solid_mat():
    mat, path = ensure_mat("M_Reno_Solid")
    col = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -260, -100)
    col.set_editor_property("parameter_name", "Color")
    col.set_editor_property("default_value", unreal.LinearColor(0.55, 0.50, 0.42, 1.0))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    rough = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -260, 80)
    rough.set_editor_property("parameter_name", "Roughness")
    rough.set_editor_property("default_value", 0.72)
    mel.connect_material_property(rough, "", unreal.MaterialProperty.MP_ROUGHNESS)

    mel.recompile_material(mat)
    eal.save_asset(path)
    unreal.log(f"[RenoMats] Saved {path}")


def make_dirt_mat():
    """Translucent organic soft-edged mud/stain patch using radial falloff + simple noise breakup."""
    mat, path = ensure_mat("M_Reno_Dirt")
    mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
    mat.set_editor_property("two_sided", True)

    col = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -320, -180)
    col.set_editor_property("parameter_name", "Color")
    col.set_editor_property("default_value", unreal.LinearColor(0.14, 0.09, 0.05, 1.0))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    rough = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -320, -20)
    rough.set_editor_property("r", 0.92)
    mel.connect_material_property(rough, "", unreal.MaterialProperty.MP_ROUGHNESS)

    # Radial UV mask centered at (0.5, 0.5)
    uv = mel.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -920, 120)
    center = mel.create_material_expression(mat, unreal.MaterialExpressionConstant2Vector, -920, 240)
    center.set_editor_property("r", 0.5)
    center.set_editor_property("g", 0.5)
    dist = mel.create_material_expression(mat, unreal.MaterialExpressionDistance, -720, 160)
    mel.connect_material_expressions(uv, "", dist, "A")
    mel.connect_material_expressions(center, "", dist, "B")

    # Convert distance [0..0.48] -> [1..0]
    norm = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -560, 160)
    c_inv = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -720, 280)
    c_inv.set_editor_property("r", 2.35)
    mel.connect_material_expressions(dist, "", norm, "A")
    mel.connect_material_expressions(c_inv, "", norm, "B")

    one_minus = mel.create_material_expression(mat, unreal.MaterialExpressionOneMinus, -420, 160)
    mel.connect_material_expressions(norm, "", one_minus, "")

    # Organic breakup using world-space Noise
    wpos = mel.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -920, 400)
    noise = mel.create_material_expression(mat, unreal.MaterialExpressionNoise, -720, 400)
    noise.set_editor_property("scale", 0.085)
    noise.set_editor_property("levels", 4)
    noise.set_editor_property("output_min", 0.25)
    noise.set_editor_property("output_max", 1.15)
    mel.connect_material_expressions(wpos, "", noise, "Position")

    mul_noise = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -280, 220)
    mel.connect_material_expressions(one_minus, "", mul_noise, "A")
    mel.connect_material_expressions(noise, "", mul_noise, "B")

    sat = mel.create_material_expression(mat, unreal.MaterialExpressionSaturate, -140, 220)
    mel.connect_material_expressions(mul_noise, "", sat, "")

    # Multiply with Opacity scalar param (allows runtime dissolve & 0..0.86 soft stain opacity)
    op = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -280, 360)
    op.set_editor_property("parameter_name", "Opacity")
    op.set_editor_property("default_value", 0.84)

    final_op = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, 20, 260)
    mel.connect_material_expressions(sat, "", final_op, "A")
    mel.connect_material_expressions(op, "", final_op, "B")
    mel.connect_material_property(final_op, "", unreal.MaterialProperty.MP_OPACITY)

    mel.recompile_material(mat)
    eal.save_asset(path)
    unreal.log(f"[RenoMats] Saved {path}")


def make_preview_mat():
    mat, path = ensure_mat("M_Reno_Preview")
    mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)

    col = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -280, -120)
    col.set_editor_property("parameter_name", "Color")
    col.set_editor_property("default_value", unreal.LinearColor(0.18, 0.82, 0.42, 1.0))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)

    op = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, -280, 120)
    op.set_editor_property("parameter_name", "Opacity")
    op.set_editor_property("default_value", 0.45)
    mel.connect_material_property(op, "", unreal.MaterialProperty.MP_OPACITY)

    mel.recompile_material(mat)
    eal.save_asset(path)
    unreal.log(f"[RenoMats] Saved {path}")


def main():
    make_solid_mat()
    make_dirt_mat()
    make_preview_mat()
    unreal.log("[RenoMats] === ALL 3 RENOVATION MASTER MATERIALS CREATED ===")


if __name__ == "__main__":
    main()

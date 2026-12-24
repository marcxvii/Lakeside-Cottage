#!/usr/bin/env python3
"""Create the dedicated paintable-wall material:
- /Game/Materials/M_Reno_PaintWall
  Parameters: BaseColor (Vector), PaintColor (Vector), PaintProgress (0..1),
              PaintWorldZ (world cm height of roller contact point),
              Wetness (0..1), PaintRoughness (default 0.78), BaseRoughness (default 0.82).

The new coat spreads vertically along the wall from PaintWorldZ in world cm
(half-height = 112 cm for 2.24 m walls), with a soft feathered edge, subtle
vertical roller streaks and a brief wet-paint sheen that dries off.
M_Reno_Solid stays untouched for tools and other props.

Run inside UE 5.9 Editor Python with rendering enabled:
  UnrealEditor-Cmd.exe ... -run=pythonscript -script=Tools/build_paint_material.py -AllowCommandletRendering
"""

from __future__ import annotations

import unreal

mel = unreal.MaterialEditingLibrary
eal = unreal.EditorAssetLibrary
tools = unreal.AssetToolsHelpers.get_asset_tools()
FOLDER = "/Game/Materials"
PATH = f"{FOLDER}/M_Reno_PaintWall"
A_MAT = None


def _conn(src, src_pin, dst, dst_pin):
    node = src[0] if isinstance(src, tuple) else src
    mel.connect_material_expressions(node, src_pin, dst, dst_pin)


def _mul(a, b, x, y):
    n = mel.create_material_expression(A_MAT, unreal.MaterialExpressionMultiply, x, y)
    _conn(a, "", n, "A")
    _conn(b, "", n, "B")
    return (n, "")


def _add(a, b, x, y):
    n = mel.create_material_expression(A_MAT, unreal.MaterialExpressionAdd, x, y)
    _conn(a, "", n, "A")
    _conn(b, "", n, "B")
    return (n, "")


def _sub(a, b, x, y):
    n = mel.create_material_expression(A_MAT, unreal.MaterialExpressionSubtract, x, y)
    _conn(a, "", n, "A")
    _conn(b, "", n, "B")
    return (n, "")


def _const(val, x, y):
    n = mel.create_material_expression(A_MAT, unreal.MaterialExpressionConstant, x, y)
    n.set_editor_property("r", float(val))
    return (n, "")


def _param(name, default, x, y):
    n = mel.create_material_expression(A_MAT, unreal.MaterialExpressionScalarParameter, x, y)
    n.set_editor_property("parameter_name", name)
    n.set_editor_property("default_value", float(default))
    return (n, "")


def _vparam(name, default, x, y):
    n = mel.create_material_expression(A_MAT, unreal.MaterialExpressionVectorParameter, x, y)
    n.set_editor_property("parameter_name", name)
    n.set_editor_property("default_value", default)
    return (n, "")


def build():
    global A_MAT
    mat = eal.load_asset(PATH)
    if mat is None:
        mat = tools.create_asset("M_Reno_PaintWall", FOLDER, unreal.Material, unreal.MaterialFactoryNew())
    else:
        mel.delete_all_material_expressions(mat)
    A_MAT = mat

    base_col = _vparam("BaseColor", unreal.LinearColor(0.58, 0.56, 0.52, 1.0), -1800, -300)
    paint_col = _vparam("PaintColor", unreal.LinearColor(0.80, 0.78, 0.72, 1.0), -1800, -120)
    prog = _param("PaintProgress", 0.0, -2200, 120)
    world_z = _param("PaintWorldZ", 0.0, -2200, 260)
    wetness = _param("Wetness", 0.0, -1200, 700)
    paint_rough = _param("PaintRoughness", 0.78, -1200, 840)

    wp = mel.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -2400, -40)
    mask_z = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -2200, -40)
    mask_z.set_editor_property("r", False)
    mask_z.set_editor_property("g", False)
    mask_z.set_editor_property("b", True)
    mask_z.set_editor_property("a", False)
    _conn(wp, "", mask_z, "")

    dz = _sub((mask_z, ""), world_z, -2000, -40)
    abs_node = mel.create_material_expression(mat, unreal.MaterialExpressionAbs, -1840, -40)
    _conn(dz, "", abs_node, "")
    abs_dz = (abs_node, "")

    # Reach in world cm: -15 + 230 * progress (at 0 nothing covered; at 1 covers >=215 cm from contact point)
    reach = _sub(_mul(_const(230.0, -1840, 180), prog, -1660, 180), _const(15.0, -1840, 260), -1480, 180)
    inner = _sub(reach, _const(14.0, -1320, 260), -1260, 260)
    outer = _add(reach, _const(6.0, -1320, 360), -1260, 360)

    sm = mel.create_material_expression(mat, unreal.MaterialExpressionSmoothStep, -1060, 120)
    _conn(inner, "", sm, "Min")
    _conn(outer, "", sm, "Max")
    _conn(abs_dz, "", sm, "Value")
    one_minus = mel.create_material_expression(mat, unreal.MaterialExpressionOneMinus, -880, 120)
    _conn(sm, "", one_minus, "")
    radial_mask = (one_minus, "")

    # Fine vertical roller streaks: noise in world XY position (horizontal across wall) so streaks run vertically
    mask_y = mel.create_material_expression(mat, unreal.MaterialExpressionComponentMask, -2000, -280)
    mask_y.set_editor_property("r", True)
    mask_y.set_editor_property("g", True)
    mask_y.set_editor_property("b", False)
    mask_y.set_editor_property("a", False)
    _conn(wp, "", mask_y, "")

    noise = mel.create_material_expression(mat, unreal.MaterialExpressionNoise, -1620, -260)
    noise.set_editor_property("scale", 0.18)
    noise.set_editor_property("levels", 2)
    noise.set_editor_property("output_min", 0.94)
    noise.set_editor_property("output_max", 1.05)
    noise.set_editor_property("turbulence", False)
    _conn(mask_y, "", noise, "Position")

    noisy_paint = _mul(paint_col, noise, -1280, -180)
    lerp_col = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -680, -180)
    _conn(base_col, "", lerp_col, "A")
    _conn(noisy_paint, "", lerp_col, "B")
    _conn(radial_mask, "", lerp_col, "Alpha")
    mel.connect_material_property(lerp_col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    wet_drop = _mul(wetness, _const(0.44, -1260, 840), -1100, 840)
    wet_rough = _sub(paint_rough, wet_drop, -900, 780)
    base_rough = _param("BaseRoughness", 0.82, -1100, 980)
    rough_lerp = mel.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -680, 820)
    _conn(base_rough, "", rough_lerp, "A")
    _conn(wet_rough, "", rough_lerp, "B")
    _conn(radial_mask, "", rough_lerp, "Alpha")
    mel.connect_material_property(rough_lerp, "", unreal.MaterialProperty.MP_ROUGHNESS)

    spec = _param("Specular", 0.35, -680, 980)
    mel.connect_material_property(spec[0], spec[1], unreal.MaterialProperty.MP_SPECULAR)

    mel.recompile_material(mat)
    eal.save_asset(PATH)
    print(f"[PaintMat] Saved {PATH}")


if __name__ == "__main__":
    build()

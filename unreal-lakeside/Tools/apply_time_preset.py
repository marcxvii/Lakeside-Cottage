#!/usr/bin/env python3
"""Transient Dusk & BlueHour presets matching C++ ULakesideTimeOfDaySubsystem.

Usage inside UE 5.9 Editor Python (does NOT save level):
    APPLY_PRESET = "dusk"      # or "bluehour" / "day"
    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/apply_time_preset.py", encoding="utf-8").read())
"""

import unreal

PRESET = globals().get("APPLY_PRESET", "dusk").lower()

CONFIG = {
    "day": {
        "sun_rot": unreal.Rotator(roll=0.0, pitch=-34.0, yaw=44.0),
        "sun_int": 5.4,
        "sun_col": unreal.Color(r=255, g=242, b=224, a=255),
        "sky_int": 2.0,
        "sky_col": unreal.Color(r=218, g=232, b=255, a=255),
        "fog_den": 0.0022,
        "lamp_mul": 0.7,
    },
    "dusk": {
        "sun_rot": unreal.Rotator(roll=0.0, pitch=-8.5, yaw=22.0),
        "sun_int": 3.4,
        "sun_col": unreal.Color(r=255, g=168, b=102, a=255),
        "sky_int": 1.35,
        "sky_col": unreal.Color(r=196, g=178, b=210, a=255),
        "fog_den": 0.0038,
        "lamp_mul": 2.2,
    },
    "bluehour": {
        "sun_rot": unreal.Rotator(roll=0.0, pitch=-2.5, yaw=118.0),
        "sun_int": 0.65,
        "sun_col": unreal.Color(r=128, g=164, b=225, a=255),
        "sky_int": 0.75,
        "sky_col": unreal.Color(r=112, g=148, b=218, a=255),
        "fog_den": 0.0046,
        "lamp_mul": 3.2,
    },
}[PRESET]

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
for a in eas.get_all_level_actors():
    lbl = a.get_actor_label()
    if lbl == "Sun_Main":
        a.set_actor_rotation(CONFIG["sun_rot"], False)
        c = a.get_component_by_class(unreal.DirectionalLightComponent)
        if c:
            c.set_editor_property("intensity", CONFIG["sun_int"])
            c.set_editor_property("light_color", CONFIG["sun_col"])
    elif lbl == "SkyLight_Main":
        c = a.get_component_by_class(unreal.SkyLightComponent)
        if c:
            c.set_editor_property("intensity", CONFIG["sky_int"])
            c.set_editor_property("light_color", CONFIG["sky_col"])
            c.recapture_sky()
    elif lbl == "Fog_Main":
        c = a.get_component_by_class(unreal.ExponentialHeightFogComponent)
        if c:
            c.set_editor_property("fog_density", CONFIG["fog_den"])
    elif lbl.startswith("TrailLamp_Light_") or lbl == "PorchLight" or lbl.startswith("ShedLight_") or lbl.startswith("CABIN_Light_"):
        c = a.get_component_by_class(unreal.PointLightComponent)
        if c:
            base = 24.0 if lbl.startswith("TrailLamp_Light_") else (48.0 if lbl.startswith("ShedLight_") else 42.0)
            c.set_editor_property("intensity", base * CONFIG["lamp_mul"])
            c.set_editor_property("light_color", unreal.Color(r=255, g=178, b=102, a=255))

unreal.log(f"[LakesideTime] applied preset: {PRESET}")

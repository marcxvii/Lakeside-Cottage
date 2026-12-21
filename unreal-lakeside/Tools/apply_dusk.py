#!/usr/bin/env python3
"""Transient dusk state for Lakeside_Main captures (editor Python).

    exec(open(r"D:/Lakeside-Cottage/unreal-lakeside/Tools/apply_dusk.py", encoding="utf-8").read())

Sun low over the lake (warm), porch light up, blue-hour exposure lift.
Does NOT save: reload the level from disk afterwards to restore day.
Raises if the expected labelled actors/components are not all found.
"""

import unreal

eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
matched = set()
for a in eas.get_all_level_actors():
    label = a.get_actor_label()
    if label == "Sun_Main":
        comp = a.get_component_by_class(unreal.DirectionalLightComponent)
        if comp is None:
            continue
        a.set_actor_rotation(unreal.Rotator(roll=0, pitch=-7, yaw=-8), False)
        comp.set_editor_property("intensity", 5.0)
        comp.set_editor_property("light_color", unreal.Color(255, 150, 85, 255))
        matched.add(label)
    elif label == "PorchLight":
        comp = a.get_component_by_class(unreal.PointLightComponent)
        if comp is None:
            continue
        a.set_actor_location(unreal.Vector(-1400, 0, 380), False, False)
        comp.set_editor_property("intensity", 120.0)
        comp.set_editor_property("attenuation_radius", 900.0)
        matched.add(label)
    elif label == "SkyLight_Main":
        comp = a.get_component_by_class(unreal.SkyLightComponent)
        if comp is None:
            continue
        comp.set_editor_property("intensity", 1.6)
        matched.add(label)
    elif label == "Fog_Main":
        comp = a.get_component_by_class(unreal.ExponentialHeightFogComponent)
        if comp is None:
            continue
        comp.set_editor_property("fog_density", 0.0085)
        matched.add(label)
    elif label == "PPV_Main":
        settings = a.get_editor_property("settings")
        settings.set_editor_property("override_auto_exposure_bias", True)
        settings.set_editor_property("auto_exposure_bias", 1.9)
        a.set_editor_property("settings", settings)
        matched.add(label)

expected = {"Sun_Main", "PorchLight", "SkyLight_Main", "Fog_Main", "PPV_Main"}
missing = expected - matched
if missing:
    raise RuntimeError(f"apply_dusk incomplete, missing actors: {sorted(missing)}")
unreal.log("[LakesideUE] dusk state applied (transient, unsaved)")

"""Read only. Run in UE Python via mcp_py.py or the Python commandlet."""
import json
import os
import tempfile
from pathlib import Path

import unreal


def vec(v):
    return [v.x, v.y, v.z]


def snapshot():
    editor = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
    world = editor.get_editor_world()
    target = "/Game/Maps/Lakeside_Main"
    if os.environ.get("LAKESIDE_INSPECT_COMMANDLET") == "1":
        if not unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).load_level(target):
            raise RuntimeError("Cannot load " + target)
        world = editor.get_editor_world()
    if not world or not world.get_path_name().startswith(target + "."):
        raise RuntimeError("Expected Lakeside_Main. Open the correct map first.")
    actors = []
    for actor in unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors():
        center, half = actor.get_actor_bounds(False)
        rot = actor.get_actor_rotation()
        root_component = actor.get_editor_property("root_component")
        parent = root_component.get_attach_parent() if root_component else None
        actors.append(dict(id=actor.get_name(), label=actor.get_actor_label(),
                           kind=actor.get_class().get_name(), pivot=vec(actor.get_actor_location()),
                           rotation_deg=dict(pitch=rot.pitch, yaw=rot.yaw, roll=rot.roll),
                           scale=vec(actor.get_actor_scale3d()),
                           parent_component=parent.get_path_name() if parent else None,
                           center=vec(center), half=vec(half)))
    if not actors:
        raise RuntimeError("No actors")
    root = Path(tempfile.gettempdir()) / "Lakeside-Cottage"
    root.mkdir(exist_ok=True)
    folder = Path(tempfile.mkdtemp(prefix="scene-", dir=root))
    output = folder / "scene.json"
    output.write_text(json.dumps(dict(world=world.get_path_name(), actors=actors),
                                 ensure_ascii=False), encoding="utf8")
    print("LAKESIDE_SNAPSHOT", output)


snapshot()

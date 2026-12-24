"""Run after the M2 population pass, on Lakeside_Main with PIE stopped."""
import sys
from pathlib import Path
import unreal as u

sys.path.insert(0, str(Path(__file__).parent))
import build_lodge_and_forest as lodge

world = u.EditorLoadingAndSavingUtils.load_map('/Game/Maps/Lakeside_Main')
assert world and world.get_name() == 'Lakeside_Main'
actors = {a.get_actor_label(): a for a in lodge.eas.get_all_level_actors()}
V = u.Vector


def move(key, x, y, bottom):
    actor = actors[key]
    c, b = actor.get_actor_bounds(False)
    actor.set_actor_location(actor.get_actor_location() + V(x-c.x, y-c.y, bottom+b.z-c.z), False, True)


def material(name):
    m = u.load_asset('/Game/Materials/M_Lodge_' + name)
    assert m
    return m


def trim(name, x, y, low, high, width, depth, finish):
    lodge.box('Detail_' + name, x, y, low, high, width, depth, material(finish), collision=False)


for key, actor in actors.items():
    if key in ('Lodge_Floor','Lodge_Deck_West','Lodge_Deck_South','M1_IslandTerrain','Shed_Floor') or key.endswith('_Rug'):
        actor.set_editor_property('tags', list(set(list(actor.tags) + [u.Name('FurnitureSurface')])))
    if key.startswith(('Trail_Seg_', 'Lodge_LivDinSlat_', 'Kit_BarStool_', 'Liv_Lamp',
                       'Study_Speaker', 'Study_Mat', 'Study_RGB', 'Study_WallBar', 'Bed_Bench',
                       'Study_MousePad', 'Study_Headset', 'Study_DeskLamp', 'Study_Tower_Glow',
                       'Study_Mon_Side', 'Liv_LoungeChair', 'Kit_Fridge_Doors', 'Kit_Fridge_Handles',
                       'Detail_', 'Door_Bedroom', 'Door_Study', 'FP_WoodPile_')) or (
                       key.startswith('Din_Chair_') and not key.endswith('_1')):
        lodge.eas.destroy_actor(actor)
    elif key.startswith(('M2_', 'CABIN_Light_', 'TrailLamp_Light_', 'Study_Mon_Main')) or key in ('PorchLight','ShedLight_Main'):
        actor.set_editor_property('tags', list(set(list(actor.tags) + [u.Name(key)])))
    elif key.startswith('M1_MegaplantFern_'):
        for component in actor.get_components_by_class(u.SkeletalMeshComponent):
            component.set_cull_distance(3200)
            component.set_cast_shadow(False)
    elif key == 'M1_IslandTerrain':
        actor.static_mesh_component.set_editor_property('force_mip_streaming', True)
    elif key == 'Liv_Sofa_PH':
        actor.static_mesh_component.set_editor_property('disallow_nanite', True)
    elif key.startswith('ISM_'):
        for comp in actor.get_components_by_class(u.InstancedStaticMeshComponent):
            if key.startswith(('ISM_Grass', 'ISM_Shrub','ISM_Reeds')):
                comp.set_cull_distances(2200, 3500)
            elif key.startswith('ISM_Pine'):
                comp.set_cull_distances(10500, 15000)

# Keep the traffic lane open between the sofa and the bedroom.
actors['M2_CarrySlot_Firewood'].set_actor_location(V(-22,-528,36),False,True)
actors['M2_Carry_Firewood'].set_actor_rotation(u.Rotator(roll=0.0,pitch=0.0,yaw=0.0),False)
move('M2_Carry_Firewood', 20, 285, 36)
actors['M2_Dirt_Dining'].set_actor_location(V(-178,266,36),False,True)
actors['M2_Dirt_Living'].set_actor_location(V(-222,-217,38),False,True)
move('M2_Trash_Box1', -310, -168, 36)
move('M2_Trash_Box2', -258, -148, 36)
move('M2_Trash_Bag', -365, 26, 36)
move('M2_TrashBin_Living', -340, 215, 36)
move('Study_Tower_Deko', 340, -79, 36)
move('Study_Chair_Fab', 245, 69, 36)
c, b = actors['Study_Desk_Fab'].get_actor_bounds(False)
top = c.z+b.z
for key,x,y in [('Study_Mon_Main',368,36), ('Study_Keyboard_Fab',337,30),
                ('Study_Mouse_Deko',337,59), ('Study_Mug',350,89)]:
    move(key,x,y,top)
    o,r = actors[key].get_actor_bounds(False)
    assert abs(o.z-r.z-top)<0.1 and o.y+r.y<c.y+b.y and o.x+r.x<c.x+b.x, key

# Brushed graphite French doors, recessed seams and full-width freezer.
actors['Kit_Fridge_Body'].static_mesh_component.set_material(0,material('SteelBlack'))
for sign in (-1,1):
    trim('Cold'+str(sign),216+22.45*sign,495,107,239,44,7,'SteelBrushed')
    trim('Pull'+str(sign),216+5*sign,489,122,189,1.8,5,'SteelBlack')
trim('Drawer',216,495,42,106,89,7,'SteelBrushed')
trim('Rail',216,489,99,101,73,5,'SteelBlack')

for key,x,y,w,h,angle in [('Bedroom',60,-310,103,214.6,90),('Study',60,0,103,214.6,90),
                          ('Front',-410,-120,97,222,-90),('Back',410,495,97,222,90)]:
    label='Door_'+key
    a=actors.get(label) if key in ('Front','Back') else None
    if not a:
        a=lodge.eas.spawn_actor_from_class(u.LakesideDoorActor,V(x,y,36))
        a.set_actor_label(label)
    # Shift the bedroom hinge toward the hall to clear the bed at full swing.
    hinge_x = x - 5 if key == 'Bedroom' else x
    a.set_actor_transform(u.Transform(location=V(hinge_x,y+w/2,37)),False,True)
    a.set_editor_property('start_open',False)
    a.set_editor_property('open_yaw',angle)
    a.set_open(False,True)
    a.set_editor_property('tags',[u.Name('OakDoor')])
    panel=a.get_door_mesh()
    panel.set_static_mesh(u.load_asset('/Engine/BasicShapes/Cube'))
    panel.set_relative_location(V(0,-w/2,h/2),False,True)
    panel.set_relative_scale3d(V(.045,w/100,h/100))
    panel.set_material(0,material('Oak'))

# Verify the edited layout against actual UE world bounds, including non-centred pivots.
def check_clear(left, right):
    a, r = actors[left].get_actor_bounds(False)
    b, t = actors[right].get_actor_bounds(False)
    overlap = [getattr(r, axis) + getattr(t, axis) - abs(getattr(a, axis) - getattr(b, axis))
               for axis in ('x','y','z')]
    assert min(overlap) <= 0.5, (left, right, overlap)


for pair in [('M2_CarrySlot_Firewood','FP_Hearth'), ('M2_CarrySlot_Firewood','Liv_Sofa_PH'),
             ('M2_Carry_Firewood','Kit_Island_Base'), ('M2_Carry_Firewood','Din_Chair_E_1'),
             ('Study_Tower_Deko','Study_Desk_Fab'), ('Study_Mug','Study_Mon_Main'),
             ('Study_Keyboard_Fab','Study_Mon_Main'), ('Study_Keyboard_Fab','Study_Mouse_Deko'),
             ('M2_TrashBin_Living','Din_Chair_W_1'), ('M2_TrashBin_Living','Kit_Cab_West')]:
    check_clear(*pair)

for key, power in zip(('0','1','2','Bedroom','Study','Fireplace'),(20,17,19,14,14,6)):
    light=actors['CABIN_Light_'+key].get_component_by_class(u.PointLightComponent)
    light.set_intensity(power)
    light.set_attenuation_radius(410 if key!='Fireplace' else 220)
    if key!='Fireplace':
        light.set_light_color(u.LinearColor(1,.77,.56,1))
for key,actor in actors.items():
    if key.startswith('TrailLamp_Light_') or key=='PorchLight':
        actor.get_component_by_class(u.PointLightComponent).set_intensity(0)
settings=actors['PPV_Main'].get_editor_property('settings')
settings.set_editor_property('override_auto_exposure_bias',True)
settings.set_editor_property('auto_exposure_bias',0.15)
settings.set_editor_property('override_bloom_intensity',True)
settings.set_editor_property('bloom_intensity',0.15)
actors['PPV_Main'].set_editor_property('settings',settings)
lodge.build_island_terrain_material()
assert u.EditorLoadingAndSavingUtils.save_map(world,'/Game/Maps/Lakeside_Main')

import sys; sys.argv=['x']
src=open('scripts/fetch.py').read().split("T='asphalt_02")[0]; exec(src)
import json
T='asphalt_pit_lane cracked_concrete_wall concrete_floor_worn_001 red_brick_03 beige_wall_001 painted_concrete asphalt_track brown_mud_leaves_01'.split()
M='modular_urban_apartments_facade modular_factory_facade rollershutter_door rollershutter_window_01 rollershutter_window_02 utility_box_01 utility_box_02 modular_electric_cables concrete_road_barrier_02 water_manhole_cover trashbag plastic_crate_02 plastic_crate_03 covered_car security_light old_tyre small_lpg_tank exterior_aircon_unit cardboard_box_01 modular_street_seating street_lamp_02 metal_trash_can jacaranda_tree modular_metal_gutter'.split()
def run(a):
    try: a[0](a[1]); print('ok',a[1])
    except Exception as e: print('ERR',a[1],repr(e)[:120])
with ThreadPoolExecutor(8) as x: list(x.map(run,[(tex,i) for i in T]+[(model,i) for i in M]))

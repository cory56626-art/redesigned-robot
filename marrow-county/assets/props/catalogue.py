"""Which Poly Haven models the game uses, and how small each is made. rot is degrees about X, Y, Z in Blender's axes.
weld=False leaves a model's loose pieces loose while it's thinned: some come out mangled one way, some the other."""
def p(id, tris, px=512, **k):
    return {"id": id, "tris": tris, "px": px, **k}


PROPS = {
    # held. The shaft stands along the game's Y with the head at the top
    "hammer": p("cross_pein_hammer", 650, rot=(0, 0, 0)), "crowbar": p("crowbar_01", 450, rot=(0, 0, 0)), "bat": p("baseball_bat", 320, rot=(0, 0, 0)), "hatchet": p("hatchet", 600, scale=1.35, rot=(0, 0, 0)), "sledge": p("sledgehammer_01", 480, rot=(0, 0, 0)),
    "wrench": p("pipe_wrench", 900, rot=(0, 0, 0)), "machete": p("machete", 480, rot=(0, 0, 0)), "axe": p("wooden_axe_03", 520, rot=(0, 0, 0)), "spade": p("rusted_spade_01", 700, rot=(180, 0, 0)), "lantern": p("Lantern_01", 1300, rot=(0, 0, 0)),
    # supplies
    "can_old": p("can_rusted", 220, 256), "can_food": p("russian_food_cans_01", 320, 256), "rations": p("long_life_food", 500), "jug": p("plastic_bottle_gallon", 420, 256), "medbox": p("medical_box", 420), "tape": p("medical_tape", 260, 256, scale=2, tint=(0.62, 0.62, 0.64)),
    "jerrycan": p("metal_jerrycan_green", 520), "toolbox": p("metal_toolbox", 700, weld=False), "cassette": p("cassette_player", 500), "boombox": p("boombox", 900),
    # the house
    "cabinet": p("painted_wooden_cabinet", 700), "dresser": p("painted_wooden_cabinet_02", 700), "chair": p("painted_wooden_chair_01", 620), "chair2": p("painted_wooden_chair_02", 620), "table": p("painted_wooden_table", 420), "shelves": p("painted_wooden_shelves", 480),
    "nightstand": p("painted_wooden_nightstand", 420), "bench": p("painted_wooden_bench", 420), "sofa": p("Sofa_01", 1000), "armchair": p("ArmChair_01", 900), "rocker": p("Rockingchair_01", 1000), "daybed": p("vintage_day_bed", 900),
    "table2": p("WoodenTable_01", 520), "bookshelf": p("wooden_bookshelf_worn", 700), "drawers": p("drawer_cabinet", 900), "stove": p("electric_stove", 900, weld=False), "tv": p("Television_01", 700), "radio": p("vintage_radio_transceiver", 1200), "clock": p("vintage_grandfather_clock_01", 1000),
    "frame": p("hanging_picture_frame_01", 160, 256), "frame2": p("hanging_picture_frame_02", 160, 256), "oillamp": p("vintage_oil_lamp", 800), "microwave": p("vintage_microwave", 600), "box": p("cardboard_box_01", 420), "trashbag": p("trashbag", 420),
    "woodstove": p("barrel_stove", 1100), "metalshelf": p("steel_frame_shelves_01", 620, scale=0.1), "stool": p("painted_wooden_stool", 300), "bucket": p("wooden_bucket_01", 420), "vise": p("bench_vice_01", 700),
    # outside
    "car": p("covered_car", 1900, 1024), "tyre": p("old_tyre", 420), "ladder": p("wooden_ladder", 420, weld=False), "stump": p("tree_stump_01", 900), "rock1": p("rock_07", 480, scale=6), "rock2": p("rock_09", 420, scale=12), "barrel": p("Barrel_01", 420), "barrel2": p("barrel_03", 420),
    "crate": p("wooden_crate_01", 480), "crate2": p("wooden_crate_02", 480), "propane": p("propane_tank", 600), "generator": p("portable_generator", 1500, weld=False),
    # the town: its streets
    "streetlamp": p("street_lamp_01", 700), "streetlamp2": p("street_lamp_02", 700), "hydrant": p("fire_hydrant", 1100, only=("fire_hydrant_aged", "_aged")), "bin": p("metal_trash_can", 480), "barrier": p("concrete_road_barrier", 220), "payphone": p("korean_public_payphone_01", 800),
    "utility": p("utility_box_01", 300), "shutter": p("rollershutter_door", 320, sat=0.35, gain=0.72, only=("rollershutter_door_graffiti",)), "wetfloor": p("WetFloorSign_01", 200, 256),
    # its shops
    "register": p("CashRegister_01", 800, weld=False), "barstool": p("bar_chair_round_01", 900), "rack": p("worn_metal_rack", 560, weld=False), "display": p("wooden_display_shelves_01", 560), "roundtable": p("round_wooden_table_01", 400), "chalkboard": p("standing_chalkboard_01", 320),
    "medcabinet": p("vintage_cabinet_01", 700), "fan": p("ceiling_fan", 560), "handtruck": p("hand_truck", 620), "cart": p("industrial_storage_cart", 560), "wheelchair": p("wheelchair_01", 3200),
    # its offices and rooms
    "desk": p("metal_office_desk", 560), "desk2": p("SchoolDesk_01", 420), "chair3": p("SchoolChair_01", 420), "suitcase": p("vintage_suitcase", 420, only=("vintage_suitcase_02",)), 
    "projector": p("filmstrip_projector_8mm", 1000, weld=False), "candles": p("brass_candleholders", 700, only=("brass_candleholder_01",)), 
    # its garage
    "toolchest": p("metal_tool_chest", 1000, weld=False), "welder": p("portable_welding_cart", 1000), "oilcan": p("small_oil_can_01", 300, 256), "cement": p("cement_bag", 320),
    "boltcutters": p("bolt_cutters_01", 420),
    # the harbour
    "buoy": p("ocean_buoy", 1100, weld=False), "lifebuoy": p("lifebuoy", 480, 256), "fishbox": p("plastic_crate_02", 420, weld=False), "walllamp": p("industrial_wall_lamp", 420, 256, weld=False),
    "firepit": p("stone_fire_pit", 700), "toolcart": p("tool_cart", 900, weld=False), "gastank": p("small_lpg_tank", 420, 256),
    "boulder1": p("boulder_01", 620, scale=1.7, sat=0.5, gain=0.72), "boulder2": p("namaqualand_boulder_04", 560, scale=1.15, sat=0.35, gain=0.62), "boulder3": p("moon_rock_05", 420, scale=36, sat=0.6, tint=(0.46, 0.47, 0.49)),
}

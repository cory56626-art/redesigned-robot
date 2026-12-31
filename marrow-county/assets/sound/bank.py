"""The sound bank: which recordings and which made-up sounds go together, how far they carry, and what the captions say.

lib(): recordings from Roblox's licensed library (Pro Sound Effects). own(): made here or supplied in field/.
Loudness of library sounds isn't known until a device measures them (gains.json, from the flight recorder's survey).
"""
SOUNDS = {}


def lib(ids, vol=0.5, lo=0.94, hi=1.06, chance=None, delay=None, sec=2.0):
    return {"lib": ids, "vol": vol, "lo": lo, "hi": hi, "chance": chance, "delay": delay, "sec": sec}


def cut(spans, vol=0.5, lo=0.94, hi=1.06, chance=None, delay=None):
    """so much of a library recording and no more: (id, from, to, what to turn it up by)"""
    return {"cut": spans, "vol": vol, "lo": lo, "hi": hi, "chance": chance, "delay": delay}


def own(name, vol=1.0, lo=0.94, hi=1.06, chance=None, delay=None):
    return {"own": name, "vol": vol, "lo": lo, "hi": hi, "chance": chance, "delay": delay}


def sound(name, layers, near=5, far=120, prio=3, caption=None):
    SOUNDS[name] = {"layers": layers, "near": near, "far": far, "prio": prio, "caption": caption}


CREAK = [9125563505, 9125562923, 9125563589, 9125563842, 9125563299, 9125562963, 9125563740, 9125563162, 9125563607]
GRIT = [9118687051, 9118686201, 9118686853, 9118687058, 9118688017, 9118688024, 9118688006, 9118685799, 9118686212, 9118686859]
SPLINTER = [9120965080, 9120801590, 9120803389, 9120964951]
BONE = [9113542694, 9113542645, 9113542856, 9113542363, 9113542746, 9113542948, 9113542951, 9113542759, 9113543052, 9113543057]
FALL = [9113475819, 9113477342, 9113473249, 9113472551, 9113474578, 9113524242, 9113524237]
BOARD = [9120863177, 9120863044, 9120862871, 9120862883, 9120863042, 9120863343, 9120863173, 9120863187]
BANG = [9114129572, 9114129182, 9114129140, 9114129377, 9114129501]
RUBBLE = [9118586481, 9118586430, 9118693443]
TICKING = [9125470318, 9125470501, 9125470864, 9125470377, 9125470786, 9125470784, 9125471073, 9125470306, 9125470997]
MUMBLE = [9114628818, 9114630281, 9114628321, 9114628620, 9114628113, 9114628598, 9114629434, 9114627550, 9114629311]

# ---- feet
for k in ("Dirt", "Leaves", "Moss", "Mud", "Gravel", "Sand", "Stone", "Wood", "Carpet", "Metal", "Glass", "Water"):
    extra = {"Dirt": [lib(GRIT, 0.11, 0.85, 1.2, 0.28, sec=1)], "Leaves": [lib([9114518386, 9114518260], 0.1, 0.9, 1.25, 0.2, sec=2)], "Wood": [lib(CREAK, 0.22, 0.9, 1.15, 0.14, 0.05, sec=3)]}.get(k, [])
    sound("Step" + k, [own("Step" + k)] + extra, 4, 95, 2)
sound("Cloth", [own("Cloth", 0.8, 0.85, 1.2)], 2, 16, 1)
sound("FloorCreak", [lib(CREAK, 0.5, 0.85, 1.12, sec=3)], 5, 90, 4, "floorboard creaks")
sound("TwigSnap", [lib(BONE, 0.4, 0.6, 0.8, sec=1), own("StepLeaves", 0.6)], 5, 120, 5, "twig snaps")
sound("Thicket", [lib([9114518070, 9114518077], 0.26, 0.9, 1.1, sec=2)], 5, 100, 3)
sound("Land", [own("StepDirt", 1.6, 0.7, 0.8), lib([9114523345, 9114523358, 9114523629, 9114523161], 0.5, 0.8, 0.95, sec=1)], 5, 110, 4)

# ---- you
for k in range(4):
    sound(f"In{k}", [own(f"In{k}", 1, 0.96, 1.04)], 3, 40, 6)
    sound(f"Out{k}", [own(f"Out{k}", 1, 0.96, 1.04)], 3, 40, 6)
sound("InCold", [own("InCold", 1, 0.96, 1.04)], 3, 40, 6)
sound("OutCold", [own("OutCold", 1, 0.96, 1.04)], 3, 40, 6)
sound("Gasp", [own("Gasp", 1, 0.96, 1.04)], 4, 60, 8, "a gasp")
sound("Cough", [own("Cough", 0.9, 0.94, 1.04)], 5, 110, 8, "coughing")
sound("DryCough", [lib([9116450204, 9116449756, 9116448986, 9116450201, 9113948416, 9113948283], 0.42, 0.96, 1.06, sec=2)], 3, 60, 6)
sound("Grunt", [own("Grunt", 0.9, 0.95, 1.05)], 4, 50, 6)
sound("Pain", [own("Pain", 1, 0.94, 1.06)], 5, 80, 8, "a cry")
sound("Heart", [own("Heart", 1, 1, 1)], 2, 5, 7)
sound("Stomach", [own("Stomach", 1, 0.9, 1.1)], 3, 30, 5, "stomach growls")
sound("Chatter", [own("Chatter", 1, 0.95, 1.05)], 3, 20, 5)

# ---- the infected
sound("FreshIdle", [own("FreshIdle", 1, 0.86, 1.12)], 5, 75, 5, "wet breathing")
sound("FreshAlert", [own("FieldFreshAlert", 1, 0.9, 1.1)], 7, 190, 8, "it has noticed something")
sound("FreshChase", [own("FreshChase", 1, 0.9, 1.12)], 6, 170, 7, "snarling")
sound("FreshAttack", [own("FreshAttack", 1, 0.92, 1.1)], 6, 150, 9, "shriek")
sound("FreshHurt", [own("FreshHurt", 1, 0.9, 1.12)], 5, 110, 8)
sound("FreshDie", [own("FreshDie", 1, 0.9, 1.05)], 5, 110, 8, "last breath")
sound("ResidentIdle", [own("ResidentIdle", 1, 0.86, 1.1), lib(TICKING, 0.16, 0.6, 0.75, 0.4, sec=3)], 5, 85, 5, "stone grinding")
sound("ResidentAlert", [own("ResidentAlert", 1, 0.9, 1.08)], 7, 180, 8, "grinding rises")
sound("ResidentChase", [own("ResidentChase", 1, 0.88, 1.08)], 6, 150, 7, "grinding, closer")
sound("ResidentAttack", [own("ResidentAttack", 1, 0.9, 1.08)], 6, 150, 9, "grinding shriek")
sound("ResidentHurt", [own("ResidentHurt", 1, 0.9, 1.1)], 5, 110, 8)
sound("ResidentDie", [own("ResidentDie", 1, 0.9, 1.04), lib(RUBBLE, 0.3, 0.9, 1.05, None, 0.5, sec=4)], 5, 120, 8, "something crumbles")
sound("CrustedIdle", [own("CrustedIdle", 1, 0.9, 1.08)], 6, 95, 5, "breath in a closed skull")
sound("CrustedAlert", [own("CrustedAlert", 1, 0.93, 1.06)], 7, 190, 8, "plates grinding")
sound("CrustedChase", [own("CrustedChase", 1, 0.92, 1.08)], 6, 160, 7, "heaving breath")
sound("CrustedCharge", [own("CrustedCharge", 1.1, 0.95, 1.05)], 8, 240, 10, "BELLOW, COMING AT YOU")
sound("CrustedAttack", [own("CrustedAttack", 1, 0.93, 1.06)], 7, 170, 9, "a roar with nowhere to go")
sound("CrustedHurt", [own("CrustedHurt", 1, 0.92, 1.08)], 5, 120, 8)
sound("CrustedDie", [own("CrustedDie", 1, 0.95, 1.03), lib(RUBBLE, 0.35, 0.8, 0.95, None, 0.7, sec=4)], 6, 160, 8, "something heavy comes apart")
sound("PlateTink", [own("PlateTink", 1, 0.93, 1.08)], 6, 130, 8, "the blade skates off")
sound("PlateHit", [own("PlateHit", 1, 0.92, 1.06)], 6, 140, 8, "plate cracks")
sound("PlateBreak", [own("PlateBreak", 1, 0.94, 1.05), lib(RUBBLE, 0.3, 0.95, 1.15, None, 0.12, sec=3)], 7, 170, 9, "plate comes away")
sound("DowserIdle", [own("DowserIdle", 1, 0.92, 1.08)], 4, 45, 5, "sniffing")
sound("DowserAlert", [own("DowserAlert", 1, 0.94, 1.06)], 7, 190, 9, "it felt that")
sound("DowserAttack", [own("DowserAttack", 1, 0.94, 1.06)], 6, 150, 9, "sticks whistling")
sound("DowserHurt", [own("DowserHurt", 1, 0.92, 1.08)], 5, 110, 8)
sound("DowserDie", [own("DowserDie", 1, 0.95, 1.04)], 5, 120, 8, "sticks falling")
for k in ("Wood", "Stone", "Soft", "Metal"):
    sound("Tap" + k, [own("Tap" + k, 1, 0.95, 1.06)], 7, 60 if k == "Soft" else 120, 6, "tapping")
sound("Plant", [own("Plant", 1, 0.95, 1.05)], 7, 80, 9, "the tapping stops: it's listening")
sound("DoormanIdle", [own("DoormanIdle", 1, 0.92, 1.06)], 7, 130, 6, "something heavy settles")
sound("DoormanAlert", [own("DoormanAlert", 1, 0.94, 1.04)], 9, 240, 9, "a deep groan")
sound("DoormanAttack", [own("DoormanAttack", 1, 0.94, 1.04)], 8, 220, 9, "slab scraping")
sound("DoormanHurt", [own("DoormanHurt", 1, 0.94, 1.06)], 7, 160, 8)
sound("DoormanDie", [own("DoormanDie", 1, 0.96, 1.02), lib(RUBBLE, 0.5, 0.75, 0.9, None, 0.9, sec=4)], 8, 220, 9, "it comes down")
sound("Tick", [own("Tick", 1, 0.8, 1.25), lib(BONE, 0.14, 0.75, 1.0, 0.35, sec=1)], 4, 60, 4, "ticking")
sound("BodyFall", [lib(FALL, 0.55, 0.88, 1.05, sec=2), own("Cloth", 1.6, 0.7, 0.9)], 5, 120, 7, "a body drops")
sound("Knock", [own("KnockBig", 1, 0.96, 1.04)], 9, 260, 10, "KNOCK")

# ---- hitting things
sound("WhooshLight", [own("WhooshLight", 0.9, 0.92, 1.1)], 3, 30, 5)
sound("WhooshMid", [own("WhooshMid", 1, 0.92, 1.08)], 3, 34, 5)
sound("WhooshHeavy", [own("WhooshHeavy", 1.1, 0.94, 1.06)], 3, 40, 5)
sound("HitFlesh", [own("Flesh", 1, 0.9, 1.1), own("Spatter", 0.7, 0.85, 1.15, None, 0.02)], 5, 90, 8)
sound("HitFleshHard", [own("FleshHard", 1, 0.9, 1.05), lib(BONE, 0.45, 0.7, 0.9, None, 0.012, sec=1), own("Spatter", 0.9, 0.8, 1.1, None, 0.03)], 6, 120, 9)
sound("HitSet", [own("Chip", 1, 0.9, 1.12)], 6, 130, 8)
sound("SetCrack", [own("Crack", 1, 0.9, 1.08), lib(BONE, 0.4, 0.55, 0.75, None, 0.02, sec=1), lib(RUBBLE, 0.25, 1, 1.2, None, 0.08, sec=3)], 7, 170, 9, "plate cracks")
sound("HitWood", [own("Bash", 0.6, 1.1, 1.3), lib(BOARD, 0.25, 0.95, 1.15, None, 0.02, sec=2)], 6, 160, 7)
sound("HitStone", [own("StepStone", 2.4, 0.8, 1.0), own("Chip", 0.5, 1.1, 1.4)], 6, 140, 7)
sound("HitDirt", [own("StepDirt", 2.4, 0.7, 0.9), lib(GRIT, 0.4, 0.8, 1.0, sec=1)], 5, 90, 6)
sound("HitMetal", [own("StepMetal", 2.2, 0.9, 1.3), lib([9116653976, 9116653808, 9116650059, 9116649799], 0.35, 0.9, 1.1, sec=1)], 7, 220, 8)
sound("HitGlass", [own("StepGlass", 1.6, 0.9, 1.1), lib([9114592102, 9114591862, 9114592245, 9114592510], 0.5, 0.95, 1.05, sec=3)], 7, 210, 9, "glass breaks")
sound("HitCloth", [own("Cloth", 2.2, 0.6, 0.8), own("Flesh", 0.35, 0.8, 0.9)], 4, 50, 5)
sound("HitWater", [own("StepWater", 2, 0.7, 0.9)], 5, 90, 6)
sound("Rattle", [own("Rattle", 1, 0.9, 1.1)], 3, 40, 4)
sound("Click", [own("Click", 1, 0.95, 1.05)], 3, 24, 4)

# ---- doors, boards, nails
sound("DoorOpen", [lib([9114135682, 9114135700, 9120839599, 9120839368, 9120839364], 0.45, 0.88, 1.02, sec=3), own("Click", 0.7, 0.7, 0.8)], 5, 110, 7, "door opens")
sound("DoorSlow", [own("Groan", 0.55, 1.1, 1.3)], 4, 45, 6)
sound("DoorSlam", [own("Bash", 0.9, 0.85, 0.95), lib(BANG, 0.4, 0.9, 1.0, sec=1)], 8, 260, 9, "door slams")
sound("DoorBash", [own("Bash", 1, 0.82, 1.0), lib(BANG, 0.45, 0.85, 1.05, sec=1)], 8, 260, 9, "something hits the door")
sound("BoardBash", [own("Bash", 1, 0.95, 1.15), own("Groan", 0.6, 1.0, 1.25, 0.6, 0.05)], 8, 240, 9, "boards being hit")
sound("BoardBreak", [lib(SPLINTER, 0.6, 0.85, 1.05, sec=2), own("Bash", 0.8, 1.1, 1.3), lib(BOARD, 0.4, 0.9, 1.1, None, 0.25, sec=2)], 8, 260, 10, "a board gives way")
sound("BoardPlace", [own("StepWood", 0.8, 0.8, 0.95), own("TapWood", 0.3, 0.78, 0.96, None, 0.06)], 4, 60, 6)
sound("DoorBreak", [lib(SPLINTER, 0.7, 0.7, 0.85, sec=2), own("Bash", 1.2, 0.7, 0.8), lib(BOARD, 0.5, 0.8, 1.0, None, 0.2, sec=2), lib([9114135961, 9114135810], 0.6, 0.85, 0.95, sec=2)], 10, 340, 10, "the door comes in")
for k in range(3):
    sound(f"Nail{k}", [own(f"Nail{k}", 1, 0.97, 1.03)], 8, 330, 9)
sound("NailSqueal", [own("Squeal", 1, 0.9, 1.1)], 5, 130, 8, "a nail works loose")
sound("Groan", [own("Groan", 1, 0.9, 1.1)], 5, 110, 6)
sound("GroanBig", [own("GroanBig", 1, 0.9, 1.05)], 6, 150, 7)
sound("HandOnWood", [own("TapWood", 0.48, 0.7, 0.87)], 3, 24, 4)
sound("Drawer", [lib([9114061142, 9114061430, 9114061411, 9114061433], 0.45, 0.92, 1.06, sec=2)], 4, 60, 5)
sound("Cabinet", [lib([9113657277, 9113657156, 9113657162], 0.45, 0.92, 1.06, sec=2)], 4, 60, 5)
sound("Pickup", [own("TapSoft", 0.58, 1.02, 1.19)], 3, 20, 4)
sound("Drink", [lib([9114172109, 9114171957, 9114171955, 9114172114, 9114171855], 0.5, 0.92, 1.0, sec=2)], 3, 20, 5)
sound("Dip", [lib([9114766913, 9114766920], 0.42, 0.92, 1.08, sec=2)], 3, 24, 5)
sound("JugFill", [lib([9117644373, 9117644771], 0.42, 0.92, 1.0, sec=5)], 3, 36, 5)
sound("Eat", [lib([9114224859], 0.4, 0.95, 1.05, sec=5)], 3, 20, 5)
sound("SawStroke", [own("SawStroke", 1, 0.92, 1.06)], 5, 120, 7, "sawing")
sound("Grind", [own("Grind", 1, 0.94, 1.08)], 6, 170, 8, "a grindstone")
sound("Paper", [own("Paper", 0.79, 0.94, 1.06)], 3, 30, 6)
sound("Stamp", [own("Stamp", 1, 0.96, 1.04)], 3, 30, 7)
sound("Scab", [own("Scab", 1, 0.93, 1.07)], 6, 130, 8, "scabs breaking")
sound("TapePull", [own("TapePull", 0.32, 0.93, 1.07)], 3, 45, 6)
sound("WireTwist", [own("WireTwist", 0.9, 0.92, 1.08)], 3, 45, 6)
sound("HeadOff", [own("HeadOff", 1, 0.95, 1.05)], 4, 90, 8, "something comes loose")
sound("Tear", [lib([9113836102, 9113836270, 9113836369, 9113836182], 0.2, 0.8, 0.95, sec=1)], 3, 30, 5)
sound("Switch", [own("Click", 1, 1.1, 1.2)], 3, 20, 5)
# Guns. The shot itself is ours, so that it lands on the instant; the library's used for whatever comes after it
sound("Shot38", [own("Shot38", 1.5, 0.96, 1.04)], 26, 900, 10, "a gunshot")
sound("Shot12", [own("Shot12", 1.6, 0.96, 1.04)], 30, 900, 10, "a gunshot")
sound("ShotRifle", [own("ShotRifle", 1.6, 0.97, 1.03)], 34, 1000, 10, "a gunshot")
sound("ShotPipe", [own("ShotPipe", 1.5, 0.95, 1.06)], 27, 900, 10, "a gunshot")
sound("ShotFlare", [own("ShotFlare", 1.3, 0.96, 1.04)], 16, 420, 10, "a flare going up")
sound("ShotNail", [own("ShotNail", 1.1, 0.95, 1.06)], 6, 130, 9, "a nail gun")
sound("ShotFar", [own("ShotFar", 1.5, 0.95, 1.05)], 160, 1400, 9, "a gunshot, a long way off")
sound("TailRoom", [own("TailRoom", 1, 0.95, 1.05)], 24, 260, 9)
sound("TailWoods", [own("TailWoods", 1, 0.94, 1.06)], 60, 900, 9)
sound("TailTown", [own("TailTown", 1.1, 0.95, 1.05)], 60, 900, 9)
sound("TailOpen", [own("TailOpen", 1, 0.94, 1.06)], 60, 1000, 9)
sound("BulletWood", [own("BulletWood", 1), lib([9120962232, 9120962381, 9120962638, 9120962354, 9120962532], 0.4, 0.9, 1.05, sec=1)], 9, 220, 7)
sound("BulletMetal", [own("BulletMetal", 1, 0.88, 1.12)], 9, 260, 7)
sound("BulletDirt", [own("BulletDirt", 1), lib([9114114474, 9114114476], 0.3, 0.9, 1.05, sec=2)], 7, 160, 6)
sound("BulletStone", [own("BulletStone", 1)], 9, 240, 7)
sound("Ricochet", [lib([9113634061, 9113634065, 9113633912, 9113634194, 9113633916, 9113634070], 0.45, 0.94, 1.08, sec=2)], 10, 260, 6)
sound("CaseDrop", [own("CaseDrop", 1, 0.94, 1.08)], 3, 50, 4)
sound("CaseSoft", [own("CaseSoft", 1)], 3, 24, 3)
sound("HullDrop", [own("HullDrop", 1, 0.94, 1.08)], 3, 50, 4)
sound("HullSoft", [own("HullSoft", 1)], 3, 24, 3)
for k in ("PumpBack", "PumpOn", "BoltUp", "BoltBack", "BoltOn", "BoltDown"):
    sound(k, [own(k, 1, 0.97, 1.03)], 4, 90, 8)
for k in ("CylOpen", "CylClose", "HamBack", "RoundIn", "ShellIn", "GunStrain", "GunFree", "CasesFall"):
    sound(k, [own(k, 1, 0.96, 1.04)], 3, 50, 7)
for k in ("TipDown", "TipUp", "StripIn"):
    sound(k, [own(k, 1, 0.96, 1.04)], 3, 50, 7)
for k in ("LeverDown", "LeverUp"):
    sound(k, [own(k, 1, 0.97, 1.03)], 4, 90, 8)
for k in ("BowHaul", "BowCatch", "BowNock"):
    sound(k, [own(k, 1, 0.96, 1.05)], 3, 40, 7)
sound("BowTwang", [own("BowTwang", 1.1, 0.96, 1.05)], 5, 90, 9)
sound("CylTick", [own("CylTick", 1, 0.95, 1.06)], 2, 16, 5)
sound("RoundsPick", [own("RoundsPick", 1)], 2, 16, 5)
sound("GunUp", [own("GunUp", 1)], 2, 16, 5)
sound("GunClick", [own("GunClick", 1, 0.97, 1.03)], 4, 60, 9, "click")
sound("WatchChirp", [own("WatchChirp", 1, 0.995, 1.005)], 3, 20, 7)
sound("WatchAlarm", [own("WatchAlarm", 1, 0.995, 1.005)], 3, 20, 7)

# ---- the county
sound("HouseSettle", [own("FieldHouseSettle", 0.85, 0.85, 1.0)], 8, 90, 2)
sound("Raven", [lib([9118067220, 9118066001, 9118066003, 9118066302, 9118065645, 9118066963], 0.5, 0.9, 1.02, sec=2)], 14, 420, 3)
sound("Owl", [lib([9117181540, 9117181886, 9117181543, 9117181035], 0.4, 0.92, 1.0, sec=8)], 14, 420, 3)
# (both of these from a set distance, as loud as the bolt was near: Storm works that out)
sound("Thunder", [own("ThunderNear", 1, 0.9, 1.04)], 300, 3000, 9, "THUNDER")
sound("ThunderFar", [own("ThunderFar", 1, 0.84, 1.06)], 300, 3000, 8, "thunder, a long way off")
sound("Trickle", [own("Trickle", 1, 0.96, 1.04)], 3.5, 55, 3, "water running into something")
sound("Plip", [own("Plip", 1, 0.86, 1.16)], 3, 40, 1)
sound("RadioStatic", [lib([9118026602, 9118027128], 0.35, 0.95, 1.05, sec=3)], 4, 60, 5, "radio static")

# ---- Tallow
sound("Bell", [own("ChurchBell", 1, 0.985, 1.01), lib([9114352428], 0.22, 0.88, 0.94, sec=8)], 46, 1500, 10, "THE CHURCH BELL")
sound("RopePull", [own("RopePull", 1, 0.92, 1.06)], 4, 50, 6)
sound("SignSwing", [own("FieldSignSwing", 1, 0.88, 1.1)], 8, 170, 2)
sound("Halyard", [own("Halyard", 1, 0.94, 1.06)], 8, 190, 2)
sound("TinAlarm", [own("TinFlap", 1, 1.18, 1.26)], 10, 145, 9, "a tin rattles at the window")
sound("TinFlap", [own("TinFlap", 1, 0.85, 1.1)], 9, 190, 2)
sound("LampBuzz", [own("Buzz", 1, 0.98, 1.02)], 2.5, 36, 2)
sound("Reel", [own("Reel", 1, 0.99, 1.01)], 7, 100, 4)

# ---- the Slip
# waves that have come a long way to fall over: small, middling, and the ones you step back from
SMALL = [9120622908, 9120623106, 9120622894, 9120622612, 9120622041]
WAVE = [9120613842, 9120613310, 9120615430, 9120613617, 9120614870, 9120612326, 9120615197, 9120613861, 9120615915]
BIG = [9120617557, 9120617519, 9120617298, 9120612561, 9120612556]
SURGE = [9120606857, 9120607089, 9120607006, 9120607126]
sound("StepPier", [own("StepPier"), lib(CREAK, 0.2, 0.75, 0.95, 0.16, 0.05, sec=3)], 4, 110, 2)
sound("Rung", [own("Rung"), own("Cloth", 0.5)], 4, 90, 4)
sound("Splash", [lib([9120589380, 9120589559, 9119481909, 9119482201, 9119481927], 0.55, 0.88, 1.02, sec=5), own("Slap", 0.6, 0.8, 0.95)], 8, 200, 8, "a splash")
sound("Stroke", [lib([9117942767, 9117940312, 9117940443, 9117942005, 9117941626, 9117942473], 0.32, 0.85, 1.0, sec=2)], 4, 70, 4)
sound("BreakerSmall", [lib(SMALL, 0.34, 0.9, 1.08, sec=5)], 10, 150, 3)
sound("Breaker", [lib(WAVE, 0.5, 0.9, 1.06, sec=7)], 14, 240, 3)
sound("BreakerBig", [lib(BIG, 0.7, 0.84, 0.98, sec=8)], 18, 340, 4)
sound("ShingleDrag", [own("Shingle", 1, 0.9, 1.08)], 8, 120, 2)
sound("WaveSlap", [own("Slap", 1, 0.85, 1.1), lib(SURGE, 0.36, 0.9, 1.1, None, 0.05, sec=3)], 7, 130, 3)
sound("HullKnock", [own("HullKnock", 1, 0.88, 1.06)], 6, 120, 4, "a hull knocking")
sound("BuoyBell", [own("BuoyBell", 1, 0.995, 1.005)], 16, 900, 5, "a bell, out in the bay")
sound("PierGroan", [own("PierGroan", 1, 0.86, 1.06)], 7, 140, 3, "timber groaning")
sound("RopeStretch", [own("RopeStretch", 1, 0.88, 1.08)], 4, 60, 2)
sound("Gull", [lib([9118858259, 9118858279, 9118858265], 0.4, 0.92, 1.06, sec=6)], 14, 380, 4, "gulls")
sound("Wings", [own("Wings", 1, 0.92, 1.1)], 5, 90, 5, "wings")
sound("Whistle", [lib([9114369509, 9114369542], 1.1, 0.95, 0.97, sec=10)], 60, 1600, 10, "THE CANNERY WHISTLE")
sound("Horn", [own("Foghorn", 1.25, 0.99, 1.01)], 120, 3200, 10, "THE FOGHORN")
sound("HornEngine", [own("HornEngine", 1.1, 0.98, 1.02)], 9, 170, 5, "an old engine running")
# The Repeater: a bamboo flute, only the ends of its notes; an inhaler, slowed down, with a whistle in it; a conch blown badly; and
# a train whistle somebody's put a scream in. (No sheet of its own: 100 uploads of sound in 30 days is all there is)
sound("RepeatBreath", [cut([(9114872796, 0.3, 1.02, 5)], 1.0, 0.6, 0.66), cut([(9113888090, 0.2, 0.8, 3)], 0.4, 0.6, 0.7, 0.6, 0.05)], 16, 170, 8, "a thin whistle, breathed in")
sound("RepeatPipe", [cut([(9119035656, 1.43, 2.76, 1.85), (9119036121, 2.69, 4.95, 3.04), (9119036400, 2.62, 4.45, 3.3), (9119035170, 3.3, 6.13, 4.23), (9119034864, 1.23, 3.95, 1.82), (9119036100, 4.97, 6.21, 3.25), (9119035128, 3.56, 5.55, 2.41), (9119034868, 1.18, 5.33, 2.72)], 0.9, 0.78, 1.04)], 12, 150, 6)
sound("RepeatClick", [cut([(9114368840, 0.9, 2.95, 3.2)], 0.8, 0.8, 1.0), own("Tick", 0.7, 0.9, 1.15), own("Tick", 0.6, 0.8, 1.1, None, 0.45)], 7, 80, 5, "something clicking, dry as bones")
sound("RepeatAll", [cut([(9117116113, 0.42, 2.9, 2.4)], 1.0, 1.08, 1.16), cut([(9125450012, 0, 1.4, 1.4)], 0.6, 1.2, 1.3), cut([(9125450065, 0.05, 1.1, 2)], 0.8, 1.4, 1.55, None, 0.1), cut([(9113036005, 0.1, 1.5, 5)], 0.45, 1.5, 1.7, None, 0.05)], 18, 320, 9, "every noise you've made, all at once")
# The Bellwether: a church bell with next to no life in it, slowed right down, twice over and not quite together (that's the crack
# in it); a length of pipe for the buzz. The town's own bell's a clean note, and the buoy's a high one. And what you can make of it
_BELL = [(9113804189, 0.0, 6.6, 3.4), (9113804175, 0.0, 6.6, 2.7), (9113804421, 0.0, 6.0, 3.0)]
_PIPE = [(9125741828, 0.12, 1.9, 1.5)]
sound("TollWalk", [cut(_BELL, 0.85, 0.525, 0.535), cut(_BELL, 0.6, 0.553, 0.562, None, 0.02), cut(_PIPE, 0.35, 0.42, 0.46), own("StepStone", 0.9, 0.42, 0.5)], 24, 460, 8, "a slow bell, walking")
sound("TollCall", [cut(_BELL, 1.0, 0.6, 0.61), cut(_BELL, 0.7, 0.632, 0.642, None, 0.015), cut(_PIPE, 0.55, 0.5, 0.55), own("StepStone", 1.3, 0.5, 0.6)], 34, 720, 10, "THE BELL")
sound("TollFast", [cut([(9113804175, 0.0, 1.5, 3.2), (9113804421, 0.0, 1.5, 3.4)], 1.0, 0.66, 0.69), cut([(9113804189, 0.0, 1.2, 4.0)], 0.6, 0.71, 0.74, None, 0.01), cut(_PIPE, 0.6, 0.6, 0.66)], 34, 720, 10, "THE BELL, FAST")
sound("TollHit", [cut([(9113804175, 0.0, 3.0, 3.6)], 1.0, 0.7, 0.8), cut([(9113804421, 0.0, 2.0, 3.2)], 0.7, 0.88, 0.98), own("PlateHit", 0.8, 0.8, 0.92)], 30, 620, 10, "the bell, struck")
sound("TollCrack", [cut([(9113804175, 0.0, 0.9, 4.0)], 1.0, 0.8, 0.86), cut([(9113809479, 0.55, 2.8, 1.8)], 0.55, 0.5, 0.56), own("PlateBreak", 1.4, 0.62, 0.7), cut([(9116675967, 0.0, 1.0, 1.6)], 0.4, 0.5, 0.6)], 30, 560, 11, "THE BELL BREAKS")
sound("TollStill", [cut([(9113804421, 0.0, 0.34, 2.4)], 0.6, 0.55, 0.6), own("StepStone", 0.7, 0.5, 0.6)], 8, 120, 7, "a bell, stopped")
_BOOM = [(9118586481, 0.2, 2.34, 5.0), (9118586430, 1.32, 4.18, 2.95)]
sound("TollRear", [own("PierGroan", 1.3, 0.5, 0.56), lib(GRIT, 0.7, 0.45, 0.55, None, 0.1, sec=3), own("StepStone", 1.2, 0.4, 0.46, None, 0.05)], 18, 220, 10, "STONE GRINDING, GOING UP")
sound("TollSlam", [cut(_BOOM, 0.9, 0.7, 0.8), cut(_BELL, 1.0, 0.44, 0.45), cut(_BELL, 0.7, 0.475, 0.485, None, 0.02), own("PlateBreak", 1.2, 0.5, 0.58), own("StepStone", 1.6, 0.36, 0.42)], 34, 640, 11, "THE BELL COMES DOWN")
sound("TollFelt", [cut([(9113804421, 0.0, 1.8, 2.4)], 0.5, 0.42, 0.43), own("StepDirt", 1.4, 0.4, 0.44)], 10, 40, 9, "HE FELT THAT")
sound("TollPass", [own("StepDirt", 1.3, 0.36, 0.42), lib(GRIT, 0.22, 0.5, 0.62, None, 0.04, sec=1.2)], 10, 40, 3)
sound("StoneFootSoft", [own("StepDirt", 1.5, 0.44, 0.52), own("StepStone", 0.8, 0.46, 0.56), lib(GRIT, 0.16, 0.55, 0.7, 0.5, 0.06, sec=1.5)], 12, 170, 5)
sound("StoneFootHard", [own("StepStone", 1.6, 0.42, 0.5), own("StepDirt", 0.9, 0.44, 0.52), lib(GRIT, 0.2, 0.55, 0.7, 0.6, 0.05, sec=1.5)], 12, 190, 5)
sound("StoneFootWood", [own("StepStone", 1.0, 0.42, 0.5), own("StepPier", 1.4, 0.55, 0.65)], 12, 180, 5)
sound("Tread", [own("StepDirt", 2.2, 0.46, 0.52), own("StepDirt", 1.6, 0.56, 0.66, None, 0.012), own("StepStone", 0.8, 0.4, 0.5, None, 0.02)], 16, 230, 7, "feet, all together")
sound("HandBell", [cut([(9113584861, 0.0, 2.6, 0.8), (9113584742, 0.13, 2.8, 0.75), (9113584745, 0.23, 2.8, 0.75)], 0.8, 0.5, 0.53), cut([(9113804421, 0.0, 1.6, 2.6)], 0.6, 1.1, 1.18), cut(_PIPE, 0.3, 0.9, 1.0)], 9, 240, 9, "a hand bell")
KELP = [9116144600, 9116144869, 9116145908, 9116144295, 9116144579]
sound("WrackIdle", [own("WrackIdle", 1, 0.9, 1.08)], 4, 42, 5, "bubbling, under the weed")
sound("WrackAlert", [own("WrackAlert", 1, 0.93, 1.06)], 6, 120, 8, "something under there breathes in")
sound("WrackChase", [own("WrackChase", 1, 0.9, 1.08)], 6, 110, 7, "gargling, along the ground")
sound("WrackAttack", [own("WrackAttack", 1, 0.93, 1.06)], 7, 170, 9, "IT COMES UP OUT OF THE SAND")
sound("WrackHurt", [own("WrackHurt", 1, 0.92, 1.08)], 5, 110, 8)
sound("WrackDie", [own("WrackDie", 1, 0.95, 1.03)], 5, 120, 8, "the last of the air comes out")
sound("WeedHeave", [own("WeedHeave", 1, 0.92, 1.06), lib(KELP, 0.35, 0.8, 0.95, None, 0.08, sec=4)], 7, 150, 7, "weed heaves up")
sound("WeedCreak", [own("WeedCreak", 1, 0.86, 1.1)], 3.5, 30, 3, "wet weed creaks")
sound("WeedDrag", [own("WeedDrag", 1, 0.88, 1.1), lib(KELP, 0.16, 0.85, 1.1, 0.6, 0.03, sec=3)], 5, 90, 4, "something dragging")
# ---- one that was a tree
STRAIN = [9126282061, 9126282111, 9126282474, 9126282492, 9126282057, 9126281774]
TIMBER = [9120881979, 9120881682, 9126264414, 9126264422, 9120881086, 9126264157, 9126264740]
POST = [9120950231, 9120951616, 9120950988, 9120950762, 9120950415, 9120946512, 9120948013, 9120947085, 9120946570]
AXE = [9126236679, 9120813076, 9126237063, 9120813307, 9120813557, 9126236544, 9120813088, 9120813314, 9126237086, 9120813363]
BOUGH = [9120258937, 9120259141, 9120258942, 9120259134, 9120259520]
sound("Creak", [own("Groan", 0.7, 0.62, 0.8), lib(TIMBER, 0.34, 0.8, 1.0, None, 0.04, sec=1), lib(STRAIN, 0.24, 0.85, 1.0, 0.5, 0.1, sec=5)], 5, 70, 6, "wood creaks, close by")
sound("Stump", [own("StepDirt", 1.7, 0.5, 0.62), lib(POST, 0.42, 0.7, 0.85, sec=1), own("StepLeaves", 0.55, 0.7, 0.85, None, 0.03)], 5, 100, 6, "one step too many")
sound("BarkFall", [own("StepLeaves", 0.5, 1.25, 1.6), own("StepGravel", 0.18, 1.3, 1.7, None, 0.12)], 2, 30, 4)
sound("Chop", [lib(AXE, 0.6, 0.85, 1.0, sec=1), own("Bash", 0.5, 1.35, 1.6), own("Crack", 0.24, 1.2, 1.45, 0.5, 0.02)], 6, 160, 8)
sound("TreeBreak", [lib([9126240449, 9126240840, 9126240826], 0.6, 0.8, 0.95, sec=3), own("Crack", 0.8, 0.6, 0.75), own("Groan", 0.8, 0.6, 0.7, None, 0.06)], 8, 220, 9, "timber splitting")
sound("TreeFall", [own("Bash", 1.2, 0.45, 0.55), lib([9120842734, 9120864217, 9120870399], 0.5, 0.75, 0.9, sec=3), lib(BOUGH, 0.45, 0.8, 0.95, None, 0.03, sec=3), own("StepLeaves", 1.5, 0.55, 0.7, None, 0.05)], 9, 260, 9, "a tree comes down")
# ---- a wall with nothing behind it, and what's behind it
CHISEL = [9119597778, 9119596951, 9119596085, 9119597075, 9119595489]
RIP = [9126168675, 9126168357, 9126168353, 9126168866, 9126168909, 9126168908, 9126168118, 9126168634, 9126168380, 9126168128]
RIPLOW = [9126169086, 9126169439, 9126171951, 9126169042, 9126169720, 9126169440, 9126171585, 9126169702, 9126169716, 9126171668]
CARD = [9113578867, 9113578876, 9113578628, 9113579415, 9113579653, 9113579268, 9113579527]
sound("PlasterHit", [lib(CHISEL, 0.55, 0.75, 0.95, sec=1), lib(RIP, 0.36, 0.8, 1.0, None, 0.03, sec=2), own("Bash", 0.75, 1.05, 1.25)], 7, 210, 9, "plaster cracks")
sound("PlasterFall", [lib(RIPLOW, 0.5, 0.85, 1.0, sec=4), lib(RUBBLE, 0.45, 0.85, 1.05, None, 0.12, sec=4), own("StepGravel", 0.8, 0.7, 0.85, None, 0.25)], 7, 210, 9, "the wall comes in")
sound("HatchFlap", [lib(CARD, 0.34, 0.75, 0.95, sec=1)], 4, 60, 6, "paper, flapping")
# the one behind it: paper over sticks, and too many of the sticks bend
CRINKLE = [9125723913, 9125724242, 9125724350]
TWIST = [9117204119, 9117204121, 9117205437, 9117205153]
FASTRIP = [9125724621, 9125724895, 9125724939]
KNUCKLE = [9116202331, 9116202539]
SPRINGS = [9113389852, 9113389530, 9113389718, 9113389774, 9113389545, 9113389658, 9113389645, 9113389537]
SHEET = [9113383399, 9113383269]
sound("HatchLift", [lib(CARD, 0.36, 0.55, 0.72, sec=1), lib(CRINKLE, 0.26, 0.8, 0.95, None, 0.04, sec=3)], 4, 75, 7, "paper, lifting off the wall")
sound("LodgerIdle", [own("LodgerIdle", 1, 0.9, 1.08)], 4, 60, 6, "a dry croak")
sound("LodgerAlert", [own("LodgerAlert", 1, 0.94, 1.06)], 5, 110, 8, "a gasp that isn't yours")
sound("LodgerChase", [own("LodgerChase", 1, 0.92, 1.08)], 5, 130, 7, "paper, panting")
sound("LodgerAttack", [own("LodgerAttack", 1, 0.93, 1.07)], 6, 150, 9, "a shriek through paper")
sound("LodgerHurt", [own("LodgerHurt", 1, 0.92, 1.08), lib(FASTRIP, 0.22, 0.95, 1.15, 0.6, 0.02, sec=2)], 5, 110, 8, "paper tears")
sound("LodgerDie", [own("LodgerDie", 1, 0.95, 1.04), lib(TWIST, 0.26, 0.8, 0.95, None, 0.7, sec=3)], 5, 120, 8, "the air goes out of it")
sound("LodgerBreath", [own("LodgerBreath", 1, 0.94, 1.05)], 3, 34, 8, "breathing that isn't yours")
sound("LodgerHiss", [own("LodgerHiss", 1, 0.94, 1.06)], 5, 110, 9, "hissing, in the wall")
sound("LodgerShriek", [own("LodgerShriek", 1, 0.94, 1.05), lib(FASTRIP, 0.4, 0.75, 0.9, None, 0.0, sec=2)], 8, 240, 10, "IT'S OUT OF THE WALL")
sound("LodgerPat", [own("LodgerPat", 1, 0.93, 1.08)], 4, 62, 6, "hands patting on the floor")
sound("LodgerPad", [own("LodgerPad", 1, 0.93, 1.08)], 4, 52, 4)
sound("LodgerJoint", [own("LodgerJoint", 1, 0.88, 1.12), lib(KNUCKLE, 0.2, 0.7, 0.9, 0.5, 0.03, sec=1)], 4, 60, 6, "joints clicking")
sound("BarkGrip", [own("StepWood", 0.34, 1.2, 1.5), own("StepLeaves", 0.4, 1.1, 1.35), lib(GRIT, 0.16, 1.1, 1.4, 0.7, 0.02, sec=1), lib(BONE, 0.14, 0.9, 1.2, 0.18, 0.03, sec=1)], 5, 85, 5, "scrabbling, up a tree")
sound("LodgerClutch", [own("LodgerClutch", 1, 0.96, 1.04)], 4, 50, 10, "HANDS, OVER YOUR EYES")
sound("TapGlass", [own("TapGlass", 1, 0.95, 1.06)], 6, 90, 7, "fingers on the window")
sound("BedCreak", [lib(SPRINGS, 0.34, 0.85, 1.0, sec=3), own("BedSprings", 0.7, 0.9, 1.08), lib(SHEET, 0.22, 0.85, 1.0, None, 0.12, sec=2)], 3, 50, 5, "bedsprings")
sound("FlareStrike", [own("FlareStrike", 1, 0.95, 1.05)], 8, 190, 8, "a flare")
sound("FlareBurn", [own("FlareBurn", 1, 0.98, 1.03)], 5, 110, 6)
sound("TinSet", [lib([9116527569, 9116527779], 0.16, 1.5, 1.95, sec=1)], 4, 70, 1)
sound("Drip", [own("Drip", 1, 0.88, 1.12)], 4, 60, 2)
sound("Chain", [lib([9113757638, 9113757558], 0.3, 0.8, 0.95, sec=4)], 5, 80, 3)

# Keep the public bed names stable. Every rebuild uses the same recordings.
BEDS = {
    "BedForest": "FieldBedForest", "BedTown": "BedTown", "BedSurf": "FieldBedSurf",
    "BedHouse": "FieldBedHouse", "BedRain": "BedRain", "BedPour": "BedPour",
    "BedRoof": "BedRoof", "BedNight": "FieldBedNight",
    "HumLow": "HumLow", "HumMid": "HumMid", "HumHigh": "HumHigh",
}

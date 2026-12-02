"""Write the authored Godot pocket Resources from readable blockout fixtures."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def deck(x, width, top, key, **kwargs):
    return dict(id=key, x=x, w=width, y=top, **kwargs)


def device(key, family, x, y, w, h, **kwargs):
    return dict(id=key, kind=family, x=x, y=y, w=w, h=h, **kwargs)


INTAKE = "01 / THE INTAKE"
WORKS = "02 / THE LOWER WORKS"
DOCK = "03 / THE OUTER DOCK"
ROOMS = [
    dict(room_name="Intake Walk", district=INTAKE, hint="SPACE jumps. Hold SHIFT as you land on cracked glass. A gentle landing keeps it intact.", spawn=(48, 281), exit_x=605, exit_floor="out",
         platforms=[deck(0,112,281,"start"),deck(140,57,260,"a", link="demo"),deck(222,60,264,"v"),deck(308,72,245,"glass", surface="glass"),
                    deck(406,49,254,"b"),deck(478,62,233,"c"),deck(565,75,233,"out")],
         machines=[device("demo","vent",234,144,27,47,active=27, label="Practice vent"),device("drip","vent",487,189,24,44,active=18,period=150,offset=100, label="Intake steam")]),
    dict(room_name="Switchyard", district=INTAKE, hint="Your landing starts the next trap. Feather buys time. Jump and press X to leave an Echo above a plate.", spawn=(58,261), exit_x=602, exit_floor="out",
         platforms=[deck(0,104,261,"start"),deck(134,53,240,"a", link="steam"),deck(211,63,219,"v"),deck(292,41,247,"rest"),
                    deck(353,51,231,"b", link="shutter"),deck(428,53,214,"c"),deck(503,38,243,"d"),deck(556,84,223,"out")],
         machines=[device("steam","vent",218,171,48,48,active=24,label="Steam jet"), device("shutter","shutter",412,185,64,56,active=18,label="Sideways shutter")]),
    dict(room_name="Counterweight", district=INTAKE, hint="Stand still on the pulley deck. After 1.2 seconds it sinks and raises the bridge. Hold into the wired wall, then jump to kick.", spawn=(50,274), exit_x=600, exit_floor="out",
         platforms=[deck(0,110,274,"start"),deck(134,71,256,"pulley", surface="pulley", target="lift"),deck(232,73,317,"lift", surface="lift", raised=249),
                    deck(323,48,232,"s"),deck(401,61,213,"t"),deck(488,48,218,"u"),deck(558,82,211,"out")],
         machines=[device("side","shutter",379,273,67,39,active=22,label="Bulkhead pulse")],
         walls=[dict(id="wall", x=372,y=187,w=12,h=49,link="side", break_on_kick=True)], required=["counterweight","wall_kick"]),
    dict(room_name="Polarity Spillway", district=WORKS, hint="Jump, then press DOWN over the violet plate. Slam converts its steam jet into an updraft. Ride the green arrows to the high catwalk.", spawn=(52,279), exit_x=611, exit_floor="out",
         platforms=[deck(0,111,279,"start"),deck(137,65,267,"violet",link="up",surface="violet"),deck(224,74,269,"vent"),
                    deck(316,67,199,"step"),deck(406,64,179,"s2"),deck(497,57,159,"s3"),deck(578,65,148,"out")],
         machines=[device("up","polarity",221,116,79,153,active=150,lethal=29,label="Polarity steam",orientation=1)], required=["updraft"]),
    dict(room_name="Mimic Hatch", district=WORKS, hint="Look at the cable entering the first hatch. Step onto the hinged deck and follow the lower spillway.", spawn=(48,192), exit_x=608, exit_floor="out",
         platforms=[deck(0,117,192,"start"),deck(142,85,188,"mimic",surface="mimic"),deck(132,131,281,"chute"),
                    deck(290,57,259,"memory",surface="memory",link="preview"),deck(374,61,238,"s"),
                    deck(459,52,222,"b"),deck(536,104,205,"out")],
         machines=[device("preview","piston",391,197,24,41,active=22,label="Memory preview piston")], required=["mimic"]),
    dict(room_name="Memory Pistons", district=WORKS, hint="Land on the three violet plates in order. The pistons repeat your exact rhythm. Wait for the last strike, then cross.", spawn=(48,275), exit_x=620, exit_floor="out",
         platforms=[deck(0,103,275,"start"),deck(128,47,257,"m1",surface="memory",memory=0),deck(195,43,243,"m2",surface="memory",memory=1),
                    deck(261,53,230,"m3",surface="memory",memory=2),deck(342,47,239,"p1"),deck(414,43,224,"p2"),
                    deck(484,48,211,"p3"),deck(553,95,214,"out")],
         machines=[device("ram0","piston",348,185,36,54,active=25,label="Memory piston I"),
                   device("ram1","piston",420,164,31,60,active=25,label="Memory piston II"),
                   device("ram2","piston",491,151,33,60,active=25,label="Memory piston III")], required=["memory"]),
    dict(room_name="Flood Resonance", district=WORKS, hint="The striped shallow basin is safe. Slam there to send a wave under the floating crates. Follow the raised crates across.", spawn=(52,268), exit_x=608, exit_floor="out", water_line=324,
         platforms=[deck(0,112,268,"start"),deck(135,82,299,"basin",surface="basin"),deck(237,51,333,"f1",surface="float",raised=279),
                    deck(309,52,336,"f2",surface="float",raised=260),deck(384,54,338,"f3",surface="float",raised=246),
                    deck(469,51,229,"s"),deck(547,93,216,"out")], required=["wave"]),
    dict(room_name="Magnetized Dock", district=DOCK, hint="The turbine flips your gravity. With boots on the ceiling, jump downward and Slam up into the violet plate.", spawn=(52,272), exit_x=604, exit_floor="out",
         platforms=[deck(0,119,272,"start"),deck(142,55,252,"s"),deck(221,59,253,"turbine"),
                    deck(224,62,78,"ceiling", gravity=-1),deck(307,58,105,"violet", gravity=-1,link="down",surface="violet"),
                    deck(389,83,78,"vent", gravity=-1),deck(490,52,150,"step",gravity=-1),deck(565,75,159,"out",gravity=-1)],
         rings=[dict(id="flip",x=232,y=115,w=28,h=175)],machines=[device("down","polarity",387,78,89,162,active=170,lethal=29,label="Inverted steam",orientation=-1)],required=["flip","updraft"]),
    dict(room_name="Runback", district=DOCK, hint="Plate A fires behind you. Plate B opens the barrier ahead. Dash from above it and your Echo lands behind you.", spawn=(49,269), exit_x=615, exit_floor="out",
         platforms=[deck(0,109,269,"start"),deck(135,63,247,"rear"),deck(222,56,232,"a",link="rear"),deck(302,58,248,"rest"),
                    deck(384,63,232,"b",link="gate"),deck(468,55,217,"step"),deck(547,93,206,"out")],
         machines=[device("rear","shutter",136,198,66,49,active=76,label="Runback shutter"),
                   device("gate","gate",449,112,13,129,active=165,label="Forward gate", echo_only=True)],required=["echo_gate"]),
    dict(room_name="Last Ferry", district=DOCK, hint="Water rewires the deck. Feather onto glass, Slam the violet plate, ride the updraft, then Echo-Dash to the moving ferry.", spawn=(45,275), exit_x=566, exit_floor="ferry",
         flood_trigger=92.0, water_line=352.0,
         platforms=[deck(0,117,275,"start"),deck(143,64,256,"glass",surface="glass",link="trim"),
                    deck(228,69,245,"violet",surface="violet",link="old",rewire="up"),deck(318,71,245,"vent"),
                    deck(408,48,165,"lookout"),deck(550,79,182,"ferry",surface="ferry")],
         machines=[device("trim","vent",211,139,14,33,active=25,label="Upper steam"),
                   device("old","vent",324,193,51,52,active=29,label="Rewired steam"),
                   device("up","polarity",316,93,77,152,active=160,lethal=30,label="Ferry updraft",orientation=1)], required=["feather","updraft","dash"]),
]


def variant(value):
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, dict):
        return "{" + ", ".join(variant(k)+": "+variant(v) for k,v in value.items()) + "}"
    if isinstance(value, list):
        return "[" + ", ".join(map(variant, value)) + "]"
    if isinstance(value, tuple):
        return f"Vector2({value[0]}, {value[1]})"
    return str(value)


for index, room in enumerate(ROOMS, 1):
    lines = ['[gd_resource type="Resource" script_class="FallprintPocket" load_steps=2 format=3]', '',
             '[ext_resource type="Script" path="res://game/pocket_spec.gd" id="1"]', '', '[resource]', 'script = ExtResource("1")']
    for key, value in room.items():
        rendered = variant(value)
        if key in {"platforms","machines","walls","rings"}:
            rendered = "Array[Dictionary](" + rendered + ")"
        if key == "required":
            rendered = "Array[String](" + rendered + ")"
        lines.append(key+" = "+rendered)
    directory = ROOT/"pockets"
    directory.mkdir(exist_ok=True)
    (directory/f"{index:02}.tres").write_text("\n".join(lines)+"\n", encoding="utf-8")

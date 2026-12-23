extends Node

var missions: Array = []
var current_index := 0
var kills_this_mission := 0

func _ready():
    for i in range(1, 13):
        missions.append({
            "id": "M%02d" % i,
            "title": "Mission %d" % i,
            "description": "Complete objective %d" % i,
            "target_kills": 5 + i * 2,
            "reward_xp": 100 * i
        })

func register_kill():
    kills_this_mission += 1
    if kills_this_mission >= missions[current_index]["target_kills"]:
        complete_mission()

func complete_mission():
    print("Mission %s complete!" % missions[current_index]["id"])
    current_index = min(current_index + 1, missions.size() - 1)
    kills_this_mission = 0

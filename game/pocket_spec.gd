class_name FallprintPocket
extends Resource

@export var room_name: String
@export var district: String
@export var hint: String
@export var spawn: Vector2
@export var width: int = 640
@export var exit_x: float = 610.0
@export var exit_floor: String
@export var required: Array[String] = []
@export var platforms: Array[Dictionary] = []
@export var machines: Array[Dictionary] = []
@export var walls: Array[Dictionary] = []
@export var rings: Array[Dictionary] = []
@export var flood_trigger: float = -1.0
@export var water_line: float = 325.0
@export var water_floor: float = 163.0
@export var water_rate: float = 0.22

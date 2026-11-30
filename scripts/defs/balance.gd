class_name Balance
extends Resource
## Every gameplay tunable. Gameplay code reads these and never uses literals.

@export var raster_scale: int = 4
@export var chroma_subsample: int = 2
@export var chroma_weight: float = 0.25
@export var detect_threshold: float = 6.0
@export var detect_threshold_diagnostic: float = 0.5
@export var detect_hz: int = 10
@export var quality_diagnostic: int = 100
@export var quality_min: int = 5
@export var sabotage_step: int = 30
@export var sabotage_time: float = 2.0
@export var interact_range: float = 8.0
@export var player_size_stand: float = 20.0
@export var player_size_crouch: float = 12.0
@export var speed_stand: float = 96.0
@export var speed_crouch: float = 40.0
@export var alarm_max: float = 100.0
@export var alarm_fill: float = 20.0
@export var alarm_drain: float = 8.0
@export var alarm_drain_delay: float = 1.5
@export var alert_after: float = 0.5
@export var alert_repeat: float = 2.0
@export var guard_size: float = 24.0
@export var guard_speed: float = 64.0
@export var guard_alert_speed: float = 88.0
@export var investigate_time: float = 3.0
@export var player_rgb: Color = Color8(214, 110, 64)

extends Node
## Holds selected racing mode, track layout, lap count, and AI difficulty
## when transitioning between GarageUI and Motocross / Circuit Racing scenes.

enum RaceMode { MOTOCROSS = 0, CIRCUIT_GP = 1 }

var active_mode: RaceMode = RaceMode.MOTOCROSS
var selected_layout_index: int = 0
var selected_laps: int = 3
var selected_difficulty: int = 0 # 0=Rookie, 1=Clubman, 2=Pro
var enable_tire_wear: bool = true
var enable_brake_temp: bool = true

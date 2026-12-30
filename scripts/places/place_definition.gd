class_name PlaceDefinition
extends Resource
## One kind of place that can be found: where it may lie and what is there.

## SEA_BED lies under water where a diver gets to, ISLET on the largest island off the coast.
enum Siting { LEVEL, HILLSIDE, COAST, SUMMIT, SEA_BED, ISLET }

const FOLDER := "res://data/places"

@export var id: StringName
@export var display_name: String = ""
## In a sentence, such as "at an old camp".
@export var where: String = ""
## Said when it is found.
@export_multiline var description: String = ""
@export var map_sign: Texture2D

@export_group("Where")
@export var siting := Siting.LEVEL
@export_range(0, 60) var count: int = 4
## Kinds that are hard to put somewhere choose first.
@export var order: int = 0
## Regions it lies in. Empty for all.
@export var biomes: Array[StringName] = []
## Ground this wide has to be free, and may not rise or fall more than this.
@export var radius: float = 6.0
@export var max_fall: float = 1.4
## No grass and no trees grow this close to its middle.
@export var clearing: float = 4.0
## Distance to the next one of its kind.
@export var spacing: float = 500.0
## One of them always lies about this far from where a new game starts.
@export var first_within := Vector2.ZERO
## Saves have this kind of place from this version on. Whatever was built before keeps its room.
@export var since: int = 0

@export_group("What")
@export var cave: CaveShape
@export var pieces: Array[PlacePiece] = []
@export var finds: Array[PlaceFind] = []
## How far one sees from it when one has reached its highest point, as metres on the map.
@export var view: float = 0.0
## Height above the ground from where one sees that far.
@export var view_height: float = 0.0

class_name GameLayers
extends RefCounted
## Physics layers in one place.

const TERRAIN := 1
const SCENERY := 2
const PLAYER := 4
## Stops the player's body and nothing else, see Barrier.
const BARRIER := 8
const SOLID := TERRAIN | SCENERY

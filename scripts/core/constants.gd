class_name Layers
extends RefCounted
## Physics layer bit values. Names mirror [layer_names] in project.godot.

const WORLD := 1 << 0
const PLAYER_BODY := 1 << 1
const ENEMY_BODY := 1 << 2
const PLAYER_HURTBOX := 1 << 3
const ENEMY_HURTBOX := 1 << 4
const INTERACTABLE := 1 << 5

enum Team { PLAYER, ENEMY }


static func hurtbox_layer(team: Team) -> int:
	return PLAYER_HURTBOX if team == Team.PLAYER else ENEMY_HURTBOX


## Hitboxes of a team look for the *other* team's hurtboxes.
static func hitbox_mask(team: Team) -> int:
	return ENEMY_HURTBOX if team == Team.PLAYER else PLAYER_HURTBOX

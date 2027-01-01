class_name MatchCommand
extends RefCounted

## Tiny serializable command packet for Option B Hybrid Deterministic Multiplayer.
## Both offline and real-time online matches route all touchline calls through this queue.

enum CommandType {
	SET_MENTALITY = 0,
	SET_PRESSING = 1,
	TEAM_TALK = 2,
	READY_SECOND_HALF = 3,
	SUBSTITUTE = 4,
	PENALTY_AIM = 5,
	GK_DIVE = 6,
}

enum TeamTalkOption {
	KEEP_IT_TIGHT = 0,
	BALANCED_FOCUS = 1,
	PUSH_FOR_GOALS = 2,
}

enum MatchPhase {
	FIRST_HALF = 0,
	GOAL_CELEBRATION = 1,
	SET_PIECE = 2,
	VAR_CHECK = 3,
	PENALTY_DUEL = 4,
	HALF_TIME = 5,
	SECOND_HALF = 6,
	FULL_TIME = 7,
}

enum VarReason {
	POSSIBLE_PENALTY = 0,
	POSSIBLE_RED_CARD = 1,
}

enum SetPieceType {
	NONE = 0,
	THROW_IN = 1,
	CORNER = 2,
	FREE_KICK = 3,
	GOAL_KICK = 4,
}

enum PenaltyZone {
	TOP_LEFT = 0,
	TOP_CENTER = 1,
	TOP_RIGHT = 2,
	LOW_LEFT = 3,
	LOW_CENTER = 4,
	LOW_RIGHT = 5,
}

enum PenaltyStyle {
	PLACED = 0,
	POWER = 1,
	PANENKA = 2,
}


static func pack_penalty_aim(zone: int, style: int) -> int:
	return clampi(style, 0, 2) * 6 + clampi(zone, 0, 5)


static func unpack_penalty_zone(packed: int) -> int:
	return clampi(packed % 6, 0, 5)


static func unpack_penalty_style(packed: int) -> int:
	return clampi(int(packed / 6), 0, 2)


static func penalty_zone_col(zone: int) -> int:
	return clampi(zone, 0, 5) % 3


static func penalty_zone_is_top(zone: int) -> bool:
	return clampi(zone, 0, 5) < 3

var tick: int = 0
var is_home: bool = true
var type: int = CommandType.SET_MENTALITY
var int_value: int = 0
var out_player_id: String = ""
var in_player_id: String = ""


static func make(
	p_type: int,
	p_is_home: bool = true,
	p_int_value: int = 0,
	p_out_id: String = "",
	p_in_id: String = ""
) -> MatchCommand:
	var c := MatchCommand.new()
	c.type = p_type
	c.is_home = p_is_home
	c.int_value = p_int_value
	c.out_player_id = p_out_id
	c.in_player_id = p_in_id
	return c

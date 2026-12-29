class_name PlayerRoleCatalog
extends RefCounted

## 18 permanent, non-changeable per-player play styles (3 GK, 5 DEF, 5 MID, 5 ATT).
## Every role has real, measurable match-engine behavior and clear trade-offs.

enum Style {
	# GK (3)
	SHOT_STOPPER = 0,
	SWEEPER_KEEPER = 1,
	BALL_PLAYING_GK = 2,

	# DEF (5)
	STOPPER = 10,
	COVER_DEFENDER = 11,
	BALL_PLAYING_DEF = 12,
	WING_BACK = 13,
	LIBERO = 14,

	# MID (5)
	ANCHOR_MID = 20,
	BOX_TO_BOX = 21,
	DEEP_PLAYMAKER = 22,
	BALL_WINNER = 23,
	ATTACKING_MID = 24,

	# ATT (5)
	POACHER = 30,
	TARGET_MAN = 31,
	FALSE_NINE = 32,
	INSIDE_FORWARD = 33,
	PRESSING_FORWARD = 34,
}


class RoleStyleInfo:
	var style: int = Style.BOX_TO_BOX
	var position: int = CharacterEnums.PlayerPosition.MID
	var name: String = ""
	var short_code: String = ""
	var accent_hex: String = "#4CC38A"
	var strength: String = ""
	var trade_off: String = ""

	func _init(p_style: int, p_pos: int, p_name: String, p_code: String, p_hex: String, p_str: String, p_tr: String) -> void:
		style = p_style
		position = p_pos
		name = p_name
		short_code = p_code
		accent_hex = p_hex
		strength = p_str
		trade_off = p_tr


static var _all_infos: Array[RoleStyleInfo] = []
static var _by_style: Dictionary = {}


static func _ensure_init() -> void:
	if not _all_infos.is_empty():
		return
	var P := CharacterEnums.PlayerPosition
	_all_infos = [
		# GK (3)
		RoleStyleInfo.new(Style.SHOT_STOPPER, P.GK, "Shot-stopper", "STK", "#60A5FA",
			"Stays tight on line, +5% save chance, safer long clearances",
			"Rarely sweeps through-balls or asks for back-passes"),
		RoleStyleInfo.new(Style.SWEEPER_KEEPER, P.GK, "Sweeper keeper", "SWK", "#34D399",
			"Pushes high ahead of the box & sweeps loose through-balls",
			"Slight save penalty if caught far off the line"),
		RoleStyleInfo.new(Style.BALL_PLAYING_GK, P.GK, "Ball-playing GK", "BPG", "#67E8F9",
			"Asks for DEF back-passes & launches crisp short ground buildup",
			"Invites high-press pressure near your own box"),
		# DEF (5)
		RoleStyleInfo.new(Style.STOPPER, P.DEF, "Stopper", "STP", "#F87171",
			"Steps out early (+42px) with +10% tackle power to break attacks",
			"Leaves space behind & slightly higher foul risk"),
		RoleStyleInfo.new(Style.COVER_DEFENDER, P.DEF, "Cover defender", "COV", "#60A5FA",
			"Sits deeper (-34px) to clean up through-balls; fewer fouls",
			"Gives opponents extra room for shots from distance"),
		RoleStyleInfo.new(Style.BALL_PLAYING_DEF, P.DEF, "Ball-playing DEF", "BPD", "#67E8F9",
			"+10 passing vision, tighter scatter, smooth GK buildup resets",
			"Slightly slower recovery sprint off the ball"),
		RoleStyleInfo.new(Style.WING_BACK, P.DEF, "Wing-back", "WBK", "#4ADE80",
			"Overlaps wide (+95px) in attack for cutbacks & passing width",
			"Heavy stamina drain & exposes flanks on counters"),
		RoleStyleInfo.new(Style.LIBERO, P.DEF, "Libero", "LIB", "#C084FC",
			"Steps into midfield in possession & plays ambitious through-balls",
			"High risk if dispossessed centrally"),
		# MID (5)
		RoleStyleInfo.new(Style.ANCHOR_MID, P.MID, "Anchor", "ANC", "#60A5FA",
			"Shields DEF line (-62px), low stamina drain, +8% tackle win",
			"Skips box runs & contributes fewer shots"),
		RoleStyleInfo.new(Style.BOX_TO_BOX, P.MID, "Box-to-box", "B2B", "#4ADE80",
			"Tracks back to tackle & crashes late into the opponent's box",
			"Highest stamina drain — plan a sub around 65–70'"),
		RoleStyleInfo.new(Style.DEEP_PLAYMAKER, P.MID, "Deep playmaker", "DLP", "#67E8F9",
			"Asks for the ball, tight 0.78× pass scatter & more through-balls",
			"Softer in physical tackle duels"),
		RoleStyleInfo.new(Style.BALL_WINNER, P.MID, "Ball-winner", "BWM", "#F87171",
			"Hunts the carrier faster with +12% tackle power",
			"Drifts out of shape & draws more yellow cards"),
		RoleStyleInfo.new(Style.ATTACKING_MID, P.MID, "Attacking mid", "AM", "#FBBF24",
			"Pushes into the #10 pocket (+76px) with 1.45× shot threat",
			"Tracks back less when defending"),
		# ATT (5)
		RoleStyleInfo.new(Style.POACHER, P.ATT, "Poacher", "PCH", "#FBBF24",
			"Hugs the offside line & fires 1.55× quicker inside the box",
			"Low passing output & little defensive work"),
		RoleStyleInfo.new(Style.TARGET_MAN, P.ATT, "Target man", "TGT", "#FB923C",
			"Central magnet for lofted balls; shields ball & lays off passes",
			"Slower sprint speed on breaks"),
		RoleStyleInfo.new(Style.FALSE_NINE, P.ATT, "False 9", "F9", "#C084FC",
			"Drops -85px to link midfield & thread weighted through-balls",
			"Takes fewer shots personally (0.72× shot rate)"),
		RoleStyleInfo.new(Style.INSIDE_FORWARD, P.ATT, "Inside forward", "INF", "#4ADE80",
			"Starts wide, drives diagonally at 1.10× speed & cuts in to shoot",
			"More selfish — passes less around the box"),
		RoleStyleInfo.new(Style.PRESSING_FORWARD, P.ATT, "Pressing forward", "PFW", "#F87171",
			"Hunts opponent DEF/GK (1.14× press speed) to force turnovers",
			"Heavy stamina drain & wider shots when tired"),
	]
	for info in _all_infos:
		_by_style[info.style] = info


static func get_for_position(pos: int) -> Array[RoleStyleInfo]:
	_ensure_init()
	var result: Array[RoleStyleInfo] = []
	for info in _all_infos:
		if info.position == pos:
			result.append(info)
	return result


static func get_info(style: int) -> RoleStyleInfo:
	_ensure_init()
	if _by_style.has(style):
		return _by_style[style] as RoleStyleInfo
	return _all_infos[0]


static func is_valid_for_position(style: int, pos: int) -> bool:
	_ensure_init()
	if not _by_style.has(style):
		return false
	return (_by_style[style] as RoleStyleInfo).position == pos


static func pick_smart_default(p: CharacterData, slot_role: int) -> int:
	match slot_role:
		CharacterEnums.PlayerPosition.GK:
			if p.kicking >= p.reflexes + 2:
				return Style.BALL_PLAYING_GK
			if p.gk_speed >= p.diving + 2:
				return Style.SWEEPER_KEEPER
			return Style.SHOT_STOPPER
		CharacterEnums.PlayerPosition.DEF:
			if p.passing >= p.defending - 2:
				return Style.BALL_PLAYING_DEF
			if p.pace >= p.defending and p.dribbling >= p.physical - 4:
				return Style.WING_BACK
			if p.physical >= p.pace + 4:
				return Style.STOPPER
			if p.passing >= 78 and p.dribbling >= 75:
				return Style.LIBERO
			return Style.COVER_DEFENDER
		CharacterEnums.PlayerPosition.MID:
			if p.passing >= p.shooting + 3 and p.passing >= p.defending:
				return Style.DEEP_PLAYMAKER
			if p.shooting >= p.defending + 6:
				return Style.ATTACKING_MID
			if p.defending >= p.passing and p.physical >= p.dribbling:
				return Style.BALL_WINNER
			if p.defending >= p.shooting + 2:
				return Style.ANCHOR_MID
			return Style.BOX_TO_BOX
		CharacterEnums.PlayerPosition.ATT:
			if p.physical >= p.pace + 4:
				return Style.TARGET_MAN
			if p.passing >= p.shooting - 2:
				return Style.FALSE_NINE
			if p.dribbling >= p.shooting and p.pace >= 76:
				return Style.INSIDE_FORWARD
			if p.defending >= 52 or p.physical >= 78:
				return Style.PRESSING_FORWARD
			return Style.POACHER
		_:
			return Style.BOX_TO_BOX

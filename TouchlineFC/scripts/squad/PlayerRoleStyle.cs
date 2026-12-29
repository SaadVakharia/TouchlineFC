using System;
using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Characters;

namespace FiveASideFC.Squad;

/// <summary>
/// 18 individual per-player play styles (3 GK, 5 DEF, 5 MID, 5 ATT).
/// Every role has real, measurable match-engine behavior and clear trade-offs.
/// </summary>
public enum PlayerRoleStyle
{
	// GK (3)
	ShotStopper = 0,
	SweeperKeeper = 1,
	BallPlayingGk = 2,

	// DEF (5)
	Stopper = 10,
	CoverDefender = 11,
	BallPlayingDef = 12,
	WingBack = 13,
	Libero = 14,

	// MID (5)
	AnchorMid = 20,
	BoxToBox = 21,
	DeepPlaymaker = 22,
	BallWinner = 23,
	AttackingMid = 24,

	// ATT (5)
	Poacher = 30,
	TargetMan = 31,
	FalseNine = 32,
	InsideForward = 33,
	PressingForward = 34
}

public sealed class RoleStyleInfo
{
	public PlayerRoleStyle Style { get; init; }
	public PlayerPosition Position { get; init; }
	public string Name { get; init; } = string.Empty;
	public string ShortCode { get; init; } = string.Empty;
	public string AccentHex { get; init; } = "#4CC38A";
	public string Strength { get; init; } = string.Empty;
	public string TradeOff { get; init; } = string.Empty;
}

public static class PlayerRoleCatalog
{
	private static readonly RoleStyleInfo[] AllInfos =
	{
		// GK (3)
		new()
		{
			Style = PlayerRoleStyle.ShotStopper, Position = PlayerPosition.GK,
			Name = "Shot-stopper", ShortCode = "STK", AccentHex = "#60A5FA",
			Strength = "Stays tight on line, +5% save chance, safer long clearances",
			TradeOff = "Rarely sweeps through-balls or asks for back-passes"
		},
		new()
		{
			Style = PlayerRoleStyle.SweeperKeeper, Position = PlayerPosition.GK,
			Name = "Sweeper keeper", ShortCode = "SWK", AccentHex = "#34D399",
			Strength = "Pushes high ahead of the box & sweeps loose through-balls",
			TradeOff = "Slight save penalty if caught far off the line"
		},
		new()
		{
			Style = PlayerRoleStyle.BallPlayingGk, Position = PlayerPosition.GK,
			Name = "Ball-playing GK", ShortCode = "BPG", AccentHex = "#67E8F9",
			Strength = "Asks for DEF back-passes & launches crisp short ground buildup",
			TradeOff = "Invites high-press pressure near your own box"
		},

		// DEF (5)
		new()
		{
			Style = PlayerRoleStyle.Stopper, Position = PlayerPosition.DEF,
			Name = "Stopper", ShortCode = "STP", AccentHex = "#F87171",
			Strength = "Steps out early (+42px) with +10% tackle power to break attacks",
			TradeOff = "Leaves space behind & slightly higher foul risk"
		},
		new()
		{
			Style = PlayerRoleStyle.CoverDefender, Position = PlayerPosition.DEF,
			Name = "Cover defender", ShortCode = "COV", AccentHex = "#60A5FA",
			Strength = "Sits deeper (-34px) to clean up through-balls; fewer fouls",
			TradeOff = "Gives opponents extra room for shots from distance"
		},
		new()
		{
			Style = PlayerRoleStyle.BallPlayingDef, Position = PlayerPosition.DEF,
			Name = "Ball-playing DEF", ShortCode = "BPD", AccentHex = "#67E8F9",
			Strength = "+10 passing vision, tighter scatter, smooth GK buildup resets",
			TradeOff = "Slightly slower recovery sprint off the ball"
		},
		new()
		{
			Style = PlayerRoleStyle.WingBack, Position = PlayerPosition.DEF,
			Name = "Wing-back", ShortCode = "WBK", AccentHex = "#4ADE80",
			Strength = "Overlaps wide (+95px) in attack for cutbacks & passing width",
			TradeOff = "Heavy stamina drain & exposes flanks on counters"
		},
		new()
		{
			Style = PlayerRoleStyle.Libero, Position = PlayerPosition.DEF,
			Name = "Libero", ShortCode = "LIB", AccentHex = "#C084FC",
			Strength = "Steps into midfield in possession & plays ambitious through-balls",
			TradeOff = "High risk if dispossessed centrally"
		},

		// MID (5)
		new()
		{
			Style = PlayerRoleStyle.AnchorMid, Position = PlayerPosition.MID,
			Name = "Anchor", ShortCode = "ANC", AccentHex = "#60A5FA",
			Strength = "Shields DEF line (-62px), low stamina drain, +8% tackle win",
			TradeOff = "Skips box runs & contributes fewer shots"
		},
		new()
		{
			Style = PlayerRoleStyle.BoxToBox, Position = PlayerPosition.MID,
			Name = "Box-to-box", ShortCode = "B2B", AccentHex = "#4ADE80",
			Strength = "Tracks back to tackle & crashes late into the opponent's box",
			TradeOff = "Highest stamina drain — plan a sub around 65–70'"
		},
		new()
		{
			Style = PlayerRoleStyle.DeepPlaymaker, Position = PlayerPosition.MID,
			Name = "Deep playmaker", ShortCode = "DLP", AccentHex = "#67E8F9",
			Strength = "Asks for the ball, tight 0.78× pass scatter & more through-balls",
			TradeOff = "Softer in physical tackle duels"
		},
		new()
		{
			Style = PlayerRoleStyle.BallWinner, Position = PlayerPosition.MID,
			Name = "Ball-winner", ShortCode = "BWM", AccentHex = "#F87171",
			Strength = "Hunts the carrier faster with +12% tackle power",
			TradeOff = "Drifts out of shape & draws more yellow cards"
		},
		new()
		{
			Style = PlayerRoleStyle.AttackingMid, Position = PlayerPosition.MID,
			Name = "Attacking mid", ShortCode = "AM", AccentHex = "#FBBF24",
			Strength = "Pushes into the #10 pocket (+76px) with 1.45× shot threat",
			TradeOff = "Tracks back less when defending"
		},

		// ATT (5)
		new()
		{
			Style = PlayerRoleStyle.Poacher, Position = PlayerPosition.ATT,
			Name = "Poacher", ShortCode = "PCH", AccentHex = "#FBBF24",
			Strength = "Hugs the offside line & fires 1.55× quicker inside the box",
			TradeOff = "Low passing output & little defensive work"
		},
		new()
		{
			Style = PlayerRoleStyle.TargetMan, Position = PlayerPosition.ATT,
			Name = "Target man", ShortCode = "TGT", AccentHex = "#FB923C",
			Strength = "Central magnet for lofted balls; shields ball & lays off passes",
			TradeOff = "Slower sprint speed on breaks"
		},
		new()
		{
			Style = PlayerRoleStyle.FalseNine, Position = PlayerPosition.ATT,
			Name = "False 9", ShortCode = "F9", AccentHex = "#C084FC",
			Strength = "Drops -85px to link midfield & thread weighted through-balls",
			TradeOff = "Takes fewer shots personally (0.72× shot rate)"
		},
		new()
		{
			Style = PlayerRoleStyle.InsideForward, Position = PlayerPosition.ATT,
			Name = "Inside forward", ShortCode = "INF", AccentHex = "#4ADE80",
			Strength = "Starts wide, drives diagonally at 1.10× speed & cuts in to shoot",
			TradeOff = "More selfish — passes less around the box"
		},
		new()
		{
			Style = PlayerRoleStyle.PressingForward, Position = PlayerPosition.ATT,
			Name = "Pressing forward", ShortCode = "PFW", AccentHex = "#F87171",
			Strength = "Hunts opponent DEF/GK (1.14× press speed) to force turnovers",
			TradeOff = "Heavy stamina drain & wider shots when tired"
		}
	};

	private static readonly Dictionary<PlayerRoleStyle, RoleStyleInfo> ByStyle =
		AllInfos.ToDictionary(x => x.Style);

	public static IReadOnlyList<RoleStyleInfo> GetForPosition(PlayerPosition pos) =>
		AllInfos.Where(x => x.Position == pos).ToList();

	public static RoleStyleInfo GetInfo(PlayerRoleStyle style) =>
		ByStyle.TryGetValue(style, out var info) ? info : AllInfos[0];

	public static bool IsValidForPosition(PlayerRoleStyle style, PlayerPosition pos) =>
		ByStyle.TryGetValue(style, out var info) && info.Position == pos;

	/// <summary>
	/// Assigns a realistic signature style matching the player's strongest attributes.
	/// </summary>
	public static PlayerRoleStyle PickSmartDefault(CharacterData p, PlayerPosition slotRole)
	{
		switch (slotRole)
		{
			case PlayerPosition.GK:
				if (p.Kicking >= p.Reflexes + 2) return PlayerRoleStyle.BallPlayingGk;
				if (p.GkSpeed >= p.Diving + 2) return PlayerRoleStyle.SweeperKeeper;
				return PlayerRoleStyle.ShotStopper;

			case PlayerPosition.DEF:
				if (p.Passing >= p.Defending - 2) return PlayerRoleStyle.BallPlayingDef;
				if (p.Pace >= p.Defending && p.Dribbling >= p.Physical - 4) return PlayerRoleStyle.WingBack;
				if (p.Physical >= p.Pace + 4) return PlayerRoleStyle.Stopper;
				if (p.Passing >= 78 && p.Dribbling >= 75) return PlayerRoleStyle.Libero;
				return PlayerRoleStyle.CoverDefender;

			case PlayerPosition.MID:
				if (p.Passing >= p.Shooting + 3 && p.Passing >= p.Defending) return PlayerRoleStyle.DeepPlaymaker;
				if (p.Shooting >= p.Defending + 6) return PlayerRoleStyle.AttackingMid;
				if (p.Defending >= p.Passing && p.Physical >= p.Dribbling) return PlayerRoleStyle.BallWinner;
				if (p.Defending >= p.Shooting + 2) return PlayerRoleStyle.AnchorMid;
				return PlayerRoleStyle.BoxToBox;

			case PlayerPosition.ATT:
				if (p.Physical >= p.Pace + 4) return PlayerRoleStyle.TargetMan;
				if (p.Passing >= p.Shooting - 2) return PlayerRoleStyle.FalseNine;
				if (p.Dribbling >= p.Shooting && p.Pace >= 76) return PlayerRoleStyle.InsideForward;
				if (p.Defending >= 52 || p.Physical >= 78) return PlayerRoleStyle.PressingForward;
				return PlayerRoleStyle.Poacher;

			default:
				return PlayerRoleStyle.BoxToBox;
		}
	}
}

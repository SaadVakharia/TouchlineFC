using System;
using System.Collections.Generic;

namespace FiveASideFC.Squad;

public enum PlayStyle
{
	PassingGame,
	CounterAttack,
	WingPlay,
	LongBall,
	ShootOnSight
}

public enum LineInstruction
{
	HoldPosition,
	PushForward,
	DropDeep
}

public enum MarkingStyle
{
	Zonal,
	ManMarking
}

public enum TacklingIntensity
{
	Careful,
	Normal,
	Aggressive,
	Reckless
}

public enum KeeperStyle
{
	Balanced,
	ShotStopper,
	SweeperKeeper,
	BallPlaying
}

public sealed class TacticalTradeOffSummary
{
	public string StrongAgainst { get; init; } = string.Empty;
	public string VulnerableTo { get; init; } = string.Empty;
	public int StaminaDrainPerMatch { get; init; }
	public string CardRiskLabel { get; init; } = string.Empty;
	public string BalanceNote { get; init; } = string.Empty;
}

/// <summary>
/// Deep anti-meta OSM tactics configuration.
/// Every lever carries a real simulation counter and physical trade-off.
/// </summary>
public sealed class TacticsConfig
{
	public MatchFormat Format { get; set; } = MatchFormat.SevenASide;
	public string FormationId { get; set; } = "7_231";

	public PlayStyle Style { get; set; } = PlayStyle.PassingGame;
	public LineInstruction AttackLine { get; set; } = LineInstruction.HoldPosition;
	public LineInstruction MidfieldLine { get; set; } = LineInstruction.HoldPosition;
	public LineInstruction DefenseLine { get; set; } = LineInstruction.HoldPosition;

	public MarkingStyle Marking { get; set; } = MarkingStyle.Zonal;
	public TacklingIntensity Tackling { get; set; } = TacklingIntensity.Normal;
	public KeeperStyle KeeperStyle { get; set; } = KeeperStyle.Balanced;

	public int Pressing { get; set; } = 55;   // 0..100
	public int Mentality { get; set; } = 55;  // 0..100 (0=Park Bus, 100=All-Out Attack)
	public int Tempo { get; set; } = 55;      // 0..100

	public TacticalTradeOffSummary EvaluateTradeOffs()
	{
		(string strong, string vuln) = Style switch
		{
			PlayStyle.PassingGame => ("Deep blocks and long ball", "High-press counter attack"),
			PlayStyle.CounterAttack => ("All-out attack and wing play", "Patient passing mid-blocks"),
			PlayStyle.WingPlay => ("Narrow central formations", "Compact passing midfield"),
			PlayStyle.LongBall => ("High pressing traps", "Deep zonal marking and tall defenders"),
			PlayStyle.ShootOnSight => ("Weak keepers and low-block congestion", "Counter attack off rebounds"),
			_ => ("Balanced shapes", "Specialized counters")
		};

		int lineEffort =
			(AttackLine == LineInstruction.DropDeep ? 3 : 0) +
			(MidfieldLine == LineInstruction.PushForward ? 4 : 0) +
			(DefenseLine == LineInstruction.PushForward ? 5 : 0);

		int staminaDrain = Math.Clamp(12 + (int)(Pressing * 0.16f + Tempo * 0.10f) + lineEffort, 10, 42);

		string cardRisk = Tackling switch
		{
			TacklingIntensity.Careful => "Very low foul & card risk",
			TacklingIntensity.Normal => "Balanced tackle vs. foul rate",
			TacklingIntensity.Aggressive => "High foul risk vs. strict referees (3–5)",
			TacklingIntensity.Reckless => "Severe red-card & penalty risk",
			_ => "Balanced"
		};

		string note;
		if (Pressing >= 78 && Tempo >= 75)
			note = "Heavy stamina drain — expect second-half fatigue and rotate bench tomorrow";
		else if (Mentality >= 78 && DefenseLine == LineInstruction.PushForward)
			note = "Very high defensive line — strongly exposed to Counter Attack & Long Ball";
		else if (Marking == MarkingStyle.ManMarking && Pressing >= 70)
			note = "Tight Man Marking shuts down star attackers but opens gaps vs. Passing Game";
		else if (Mentality <= 28 && Pressing <= 30)
			note = "Ultra-conservative low block — concedes possession and limits shot volume";
		else
			note = "Balanced risk profile — scout your opponent to fine-tune counters";

		return new TacticalTradeOffSummary
		{
			StrongAgainst = strong,
			VulnerableTo = vuln,
			StaminaDrainPerMatch = staminaDrain,
			CardRiskLabel = cardRisk,
			BalanceNote = note
		};
	}

	/// <summary>
	/// Rock-paper-scissors tactical edge multiplier between two PlayStyles (used by M4 Match Engine).
	/// </summary>
	public static float GetStyleMatchupModifier(PlayStyle mine, PlayStyle theirs)
	{
		if (mine == PlayStyle.PassingGame && theirs == PlayStyle.LongBall) return 1.08f;
		if (mine == PlayStyle.CounterAttack && theirs == PlayStyle.WingPlay) return 1.08f;
		if (mine == PlayStyle.WingPlay && theirs == PlayStyle.ShootOnSight) return 1.06f;
		if (mine == PlayStyle.LongBall && theirs == PlayStyle.PassingGame) return 0.94f;
		if (mine == PlayStyle.PassingGame && theirs == PlayStyle.CounterAttack) return 0.95f;
		if (mine == PlayStyle.CounterAttack && theirs == PlayStyle.PassingGame) return 1.05f;
		return 1.0f;
	}
}

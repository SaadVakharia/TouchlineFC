namespace FiveASideFC.Match;

public enum MatchCommandType
{
	SetMentality,
	SetPressing,
	TeamTalk,
	ReadySecondHalf,
	Substitute,
	PenaltyAim,
	GkDive
}

public enum TeamTalkOption
{
	KeepItTight = 0,
	BalancedFocus = 1,
	PushForGoals = 2
}

/// <summary>
/// Tiny serializable command packet for Option B Hybrid Deterministic Multiplayer.
/// Both offline and real-time online matches route all touchline calls through this queue.
/// </summary>
public sealed class MatchCommand
{
	public int Tick { get; set; }
	public bool IsHome { get; set; } = true;
	public MatchCommandType Type { get; set; }
	public int IntValue { get; set; }
	public string OutPlayerId { get; set; } = string.Empty;
	public string InPlayerId { get; set; } = string.Empty;
}

public enum MatchPhase
{
	FirstHalf,
	GoalCelebration,
	SetPiece,
	VarCheck,
	PenaltyDuel,
	HalfTime,
	SecondHalf,
	FullTime
}

public enum VarReason
{
	PossiblePenalty,
	PossibleRedCard
}

public enum SetPieceType
{
	None,
	ThrowIn,
	Corner,
	FreeKick,
	GoalKick
}

public enum PenaltyZone
{
	Left = 0,
	Center = 1,
	Right = 2
}

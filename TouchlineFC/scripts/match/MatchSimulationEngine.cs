using System;
using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Characters;
using FiveASideFC.Squad;
using Godot;

namespace FiveASideFC.Match;

public sealed class MatchAgent
{
	public int Index { get; init; }
	public bool IsHome { get; init; }
	public CharacterData Player { get; set; } = null!;
	public string SlotLabel { get; init; } = string.Empty;
	public PlayerPosition SlotRole { get; init; }
	public PlayerRoleStyle RoleStyle { get; set; }
	public float RoleFit { get; set; } = 1.0f;

	public Vector2 BaseAnchor { get; set; }
	public float AnchorYRatio { get; init; } = 0.5f;
	public Vector2 Position { get; set; }
	public Vector2 Velocity { get; set; }
	public float Stamina { get; set; } = 100f;
	public int YellowCards { get; set; }
	public bool SentOff { get; set; }
	public float ActionCooldown { get; set; }
	public float KickAnimTimer { get; set; }
	public float DribbleTime { get; set; }

	// Per-match dynamic player stats for live 1.0–10.0 ratings & MOTM
	public int MatchGoals { get; set; }
	public int MatchAssists { get; set; }
	public int MatchShots { get; set; }
	public int MatchShotsOnTarget { get; set; }
	public int MatchPasses { get; set; }
	public int MatchTackles { get; set; }
	public int MatchInterceptions { get; set; }
	public int MatchSaves { get; set; }
	public int MatchFouls { get; set; }
	public int MatchGoalsConceded { get; set; }

	public float ComputeRating(bool isWin, bool isDraw)
	{
		// Iteration 8: Calibrated real-life ratings (6.2-6.8 quiet, 7.2-8.2 strong, 8.5-9.2 elite, 9.5+ rare)
		float r = 6.2f;
		if (SlotRole == PlayerPosition.GK)
		{
			r += MathF.Min(MatchSaves * 0.24f, 1.9f);
			r += MatchPasses * 0.01f;
			if (MatchGoalsConceded == 0) r += 0.65f;
			else r -= MatchGoalsConceded * 0.42f;
		}
		else
		{
			r += MatchGoals * 0.95f;
			r += MatchAssists * 0.60f;
			r += MathF.Min(MatchShotsOnTarget * 0.08f, 0.45f);
			r += MathF.Min(MatchTackles * 0.08f, 0.60f);
			r += MathF.Min(MatchInterceptions * 0.08f, 0.55f);
			r += MathF.Min(MatchPasses * 0.015f, 0.35f);
			if (SlotRole == PlayerPosition.DEF && MatchGoalsConceded == 0) r += 0.32f;
			else if (SlotRole == PlayerPosition.DEF) r -= MatchGoalsConceded * 0.14f;
		}

		r -= MatchFouls * 0.20f;
		r -= YellowCards * 0.38f;
		if (SentOff) r -= 1.85f;
		if (isWin) r += 0.30f;
		else if (isDraw) r += 0.08f;

		return Math.Clamp((float)Math.Round(r, 1), 4.0f, 10.0f);
	}

	public float EffectiveStat(int rawStat)
	{
		float fatigueMult = Mathf.Lerp(0.76f, 1.0f, Mathf.Clamp(Stamina / 100f, 0f, 1f));
		return rawStat * RoleFit * fatigueMult;
	}
}

public enum TimelineEventKind
{
	Goal,
	YellowCard,
	RedCard,
	Substitution
}

public sealed class MatchTimelineEvent
{
	public int Minute { get; init; }
	public TimelineEventKind Kind { get; init; }
	public bool IsHome { get; init; }
	public string Label { get; init; } = string.Empty;
}

public sealed class MatchStatsSnapshot
{
	public int HomeGoals { get; set; }
	public int AwayGoals { get; set; }
	public int HomePasses { get; set; }
	public int AwayPasses { get; set; }
	public int HomeLongBalls { get; set; }
	public int AwayLongBalls { get; set; }
	public int DefToGkPasses { get; set; }
	public int GkLongBalls { get; set; }
	public int HomeInterceptions { get; set; }
	public int AwayInterceptions { get; set; }
	public int HomeShots { get; set; }
	public int AwayShots { get; set; }
	public int HomeShotsOnTarget { get; set; }
	public int AwayShotsOnTarget { get; set; }
	public int HomeSaves { get; set; }
	public int AwaySaves { get; set; }
	public int HomeTackles { get; set; }
	public int AwayTackles { get; set; }
	public int HomeFouls { get; set; }
	public int AwayFouls { get; set; }
	public int HomeCorners { get; set; }
	public int AwayCorners { get; set; }
	public int HomeThrowIns { get; set; }
	public int AwayThrowIns { get; set; }
	public int HomeFreeKicks { get; set; }
	public int AwayFreeKicks { get; set; }
	public int HomePenalties { get; set; }
	public int AwayPenalties { get; set; }
	public int HomeRedCards { get; set; }
	public int AwayRedCards { get; set; }
	public int HomeOffsides { get; set; }
	public int AwayOffsides { get; set; }
	public int VarChecks { get; set; }
	public int VarOverturns { get; set; }
	public float HomePossessionTime { get; set; }
	public float AwayPossessionTime { get; set; }

	public int HomePossessionPct
	{
		get
		{
			float total = HomePossessionTime + AwayPossessionTime;
			return total <= 0.01f ? 50 : Mathf.RoundToInt((HomePossessionTime / total) * 100f);
		}
	}
}

public enum MatchSoundKind
{
	Pass,
	LongKick,
	Shot,
	Tackle,
	Save,
	Parry,
	PostClang,
	WideMiss,
	Whistle
}

/// <summary>
/// Deterministic 7v7 football simulation engine with Option B MatchCommand queue,
/// 45s halves + 15s halftime interval, 2.5D lofted long balls, realistic off-target shots,
/// throw-ins, corners, free kicks (with 2-man wall), goal kicks, 5s blind Penalty Duels, and red cards (6v7).
/// </summary>
public sealed class MatchSimulationEngine
{
	public const float PitchWidth = 960f;
	public const float PitchHeight = 560f;
	public const float PlayMarginX = 18f;
	public const float PlayMarginY = 18f;
	public const float GoalHalfWidth = 56f;
	public const float GoalCenterY = PitchHeight * 0.5f;
	public const float BallGravity = 260f;

	// 1 match minute = 1 real second -> 45s 1st Half, 15s Halftime, 45s 2nd Half
	public const float HalfDurationSeconds = 45f;
	public const float HalfTimeIntervalSeconds = 15f;
	public const float TotalMatchPlaySeconds = HalfDurationSeconds * 2f;
	public const float GoalCelebrationSeconds = 1.45f;
	public const float PenaltyDecisionSeconds = 5.0f;

	public event Action<bool, MatchAgent, MatchAgent?>? GoalScored;
	public event Action<bool, MatchAgent>? SaveMade;
	public event Action<Vector2, string, Color>? PitchCallout;
	public event Action<string>? CommentaryLogged;
	public event Action? HalfTimeStarted;
	public event Action? SecondHalfStarted;
	public event Action<bool, MatchAgent?, MatchAgent?>? PenaltyDuelStarted; // (attackerIsHome, shooter, gk)
	public event Action<bool, PenaltyZone, PenaltyZone, string>? PenaltyResolved; // (attackerHome, aim, dive, "GOAL"/"SAVED"/"WIDE")
	public event Action? PenaltyDuelEnded;
	public event Action<MatchAgent>? Substituted;
	public event Action<MatchAgent, CharacterData>? SubstitutedWithPrev;
	public event Action<int>? AddedTimeAnnounced;
	public event Action<MatchSoundKind>? SoundTriggered;
	public event Action<VarReason, bool, string>? VarCheckStarted; // (reason, forHome, subjectName)
	public event Action<VarReason, bool, string, bool>? VarCheckResolved; // (reason, forHome, outcomeLabel, overturned)
	public event Action? MatchFinished;

	public sealed class ReplayFrame
	{
		public Vector2 BallPos { get; init; }
		public float BallHeight { get; init; }
		public Vector2[] AgentPositions { get; init; } = Array.Empty<Vector2>();
	}

	public List<ReplayFrame> LastGoalReplayFrames { get; } = new();
	private readonly Queue<ReplayFrame> _replayRing = new();
	private float _replaySampleAccum;
	private const float ReplaySampleInterval = 1f / 30f;
	private const int MaxReplayFrames = 96; // Last ~3.2s (~18 KB total RAM)

	// Offside & VAR state
	private MatchAgent? _offsideFlaggedReceiver;
	private bool _offsideFlagActive;
	public VarReason ActiveVarReason { get; private set; }
	public bool ActiveVarForHome { get; private set; }
	public float VarTimer { get; private set; }
	public const float VarDurationSeconds = 2.15f;
	private MatchAgent? _varSubjectAgent;
	private Vector2 _varSpot;
	private bool _varPendingConfirmed;

	public const int MaxSubsPerMatch = 5;

	public List<MatchAgent> Agents { get; } = new();
	public List<CharacterData> HomeBench { get; } = new();
	public List<CharacterData> AwayBench { get; } = new();
	public List<MatchTimelineEvent> TimelineEvents { get; } = new();
	public int HomeSubsUsed { get; private set; }
	public int AwaySubsUsed { get; private set; }
	public MatchStatsSnapshot Stats { get; } = new();
	public List<(Vector2 pos, float height)> BallTrail { get; } = new();
	public List<MatchCommand> CommandLog { get; } = new();

	public MatchPhase Phase { get; private set; } = MatchPhase.FirstHalf;
	public SetPieceType CurrentSetPiece { get; private set; } = SetPieceType.None;
	public int CurrentTick { get; private set; }
	public float HalfTimeRemaining { get; private set; }
	public bool HomeTeamTalkDone { get; private set; }
	public TeamTalkOption HomeTeamTalk { get; private set; } = TeamTalkOption.BalancedFocus;

	public string HomeClubName { get; private set; } = "Touchline FC";
	public string AwayClubName { get; private set; } = "Metro Rovers";
	public TacticsConfig HomeTactics { get; private set; } = new();
	public TacticsConfig AwayTactics { get; private set; } = new();
	public int RefereeStrictness { get; private set; } = 3;

	public Vector2 BallPos { get; private set; } = new(PitchWidth * 0.5f, PitchHeight * 0.5f);
	public Vector2 BallVel { get; private set; } = Vector2.Zero;
	public float BallHeight { get; private set; }
	public float BallVz { get; private set; }

	public MatchAgent? BallOwner { get; private set; }
	public MatchAgent? LastPasser { get; private set; }
	public MatchAgent? LastTouchAgent { get; private set; }
	public bool ShotInFlight { get; private set; }
	public bool LastTouchHome { get; private set; } = true;

	public float ElapsedPlaySeconds { get; private set; }
	public int FirstHalfAddedMinutes { get; private set; }
	public int SecondHalfAddedMinutes { get; private set; }
	public bool InAddedTime { get; private set; }
	public int ActiveAddedMinutes { get; private set; }

	public int MatchMinute
	{
		get
		{
			if (!_halfTimeTriggered)
				return Math.Clamp((int)ElapsedPlaySeconds, 0, 45);
			return Math.Clamp((int)ElapsedPlaySeconds, 45, 90);
		}
	}

	public string FormattedClock
	{
		get
		{
			if (Phase == MatchPhase.HalfTime) return "HT";
			if (Phase == MatchPhase.FullTime) return "FT";
			if (Phase == MatchPhase.VarCheck) return "VAR";
			if (Phase == MatchPhase.PenaltyDuel) return "PEN";
			if (!_halfTimeTriggered)
			{
				if (ElapsedPlaySeconds >= HalfDurationSeconds)
				{
					int extra = Math.Clamp((int)(ElapsedPlaySeconds - HalfDurationSeconds) + 1, 1, Math.Max(1, FirstHalfAddedMinutes));
					return $"45+{extra}'";
				}
				return $"{Math.Clamp((int)ElapsedPlaySeconds, 0, 45):D2}'";
			}
			if (ElapsedPlaySeconds >= TotalMatchPlaySeconds)
			{
				int extra = Math.Clamp((int)(ElapsedPlaySeconds - TotalMatchPlaySeconds) + 1, 1, Math.Max(1, SecondHalfAddedMinutes));
				return $"90+{extra}'";
			}
			return $"{Math.Clamp((int)ElapsedPlaySeconds, 45, 90):D2}'";
		}
	}
	public bool IsRunning => Phase != MatchPhase.FullTime;
	public bool IsFinished => Phase == MatchPhase.FullTime;

	// Goal & Set-piece states
	public bool LastGoalHome { get; private set; }
	public float GoalCelebrationTimer { get; private set; }

	public bool SetPieceForHome { get; private set; }
	public Vector2 SetPieceSpot { get; private set; }
	public float SetPieceTimer { get; private set; }
	private MatchAgent? _setPieceTaker;

	// Penalty Duel state (Option B blind 5s choice)
	public bool PenaltyAttackerHome { get; private set; }
	public float PenaltyTimer { get; private set; }
	private PenaltyZone? _penaltyAimChoice;
	private PenaltyZone? _penaltyDiveChoice;
	private MatchAgent? _penaltyShooter;
	private MatchAgent? _penaltyGk;

	private float _kickoffFreezeTimer;
	private bool _halfTimeTriggered;
	private bool _firstHalfAddedAnnounced;
	private bool _secondHalfAddedAnnounced;
	private float _firstHalfStoppageAccum;
	private float _secondHalfStoppageAccum;
	private bool _homeReadySecondHalf;
	private bool _awayReadySecondHalf;
	private bool _awayLateShiftDone;
	private bool _awayDesperatePressDone;
	private bool _awayProtectLeadDone;
	public void SetAwayBench(IEnumerable<CharacterData> bench)
	{
		AwayBench.Clear();
		AwayBench.AddRange(bench.Take(MaxSubsPerMatch));
	}

	public float GetPublicOffsideLineX(bool attackingHome) => GetOffsideLineX(attackingHome);

	private bool _awayStyleSwitchDone;
	private bool _awaySub1Done;
	private bool _awaySub2Done;
	private bool _awaySub3Done;
	private float _looseBallStuckTimer;
	private float _trailAccum;
	private DeterministicRandom _rng = new("MATCH-DEFAULT");
	private readonly Queue<MatchCommand> _pendingCommands = new();
	private readonly Dictionary<MatchAgent, Vector2> _setPieceTargets = new();

	private MatchAgent? _homePresser;
	private MatchAgent? _homeCover;
	private MatchAgent? _awayPresser;
	private MatchAgent? _awayCover;
	private readonly Dictionary<MatchAgent, Vector2> _supportOffsets = new();

	public void StartMatch(
		string matchSeed,
		string homeName,
		List<(CharacterData player, FormationSlot slot)> homeLineup,
		TacticsConfig homeTactics,
		string awayName,
		List<(CharacterData player, FormationSlot slot)> awayLineup,
		TacticsConfig awayTactics)
	{
		_rng = new DeterministicRandom(matchSeed);
		HomeClubName = homeName;
		AwayClubName = awayName;
		HomeTactics = homeTactics;
		AwayTactics = awayTactics;
		RefereeStrictness = _rng.NextInt(1, 6);

		Agents.Clear();
		HomeBench.Clear();
		AwayBench.Clear();
		TimelineEvents.Clear();
		HomeSubsUsed = 0;
		AwaySubsUsed = 0;
		BallTrail.Clear();
		CommandLog.Clear();
		_pendingCommands.Clear();
		_supportOffsets.Clear();

		Stats.HomeGoals = Stats.AwayGoals = 0;
		Stats.HomePasses = Stats.AwayPasses = 0;
		Stats.HomeLongBalls = Stats.AwayLongBalls = 0;
		Stats.DefToGkPasses = Stats.GkLongBalls = 0;
		Stats.HomeInterceptions = Stats.AwayInterceptions = 0;
		Stats.HomeShots = Stats.AwayShots = 0;
		Stats.HomeShotsOnTarget = Stats.AwayShotsOnTarget = 0;
		Stats.HomeSaves = Stats.AwaySaves = 0;
		Stats.HomeTackles = Stats.AwayTackles = 0;
		Stats.HomeFouls = Stats.AwayFouls = 0;
		Stats.HomeCorners = Stats.AwayCorners = 0;
		Stats.HomeThrowIns = Stats.AwayThrowIns = 0;
		Stats.HomeFreeKicks = Stats.AwayFreeKicks = 0;
		Stats.HomePenalties = Stats.AwayPenalties = 0;
		Stats.HomeRedCards = Stats.AwayRedCards = 0;
		Stats.HomeOffsides = Stats.AwayOffsides = 0;
		Stats.VarChecks = Stats.VarOverturns = 0;
		Stats.HomePossessionTime = Stats.AwayPossessionTime = 0f;
		LastGoalReplayFrames.Clear();
		_replayRing.Clear();
		_replaySampleAccum = 0f;
		_offsideFlaggedReceiver = null;
		_offsideFlagActive = false;
		VarTimer = 0f;
		_varSubjectAgent = null;

		CurrentTick = 0;
		ElapsedPlaySeconds = 0f;
		HalfTimeRemaining = 0f;
		GoalCelebrationTimer = 0f;
		SetPieceTimer = 0f;
		CurrentSetPiece = SetPieceType.None;
		BallHeight = 0f;
		BallVz = 0f;
		_halfTimeTriggered = false;
		_firstHalfAddedAnnounced = false;
		_secondHalfAddedAnnounced = false;
		_firstHalfStoppageAccum = 0f;
		_secondHalfStoppageAccum = 0f;
		FirstHalfAddedMinutes = 0;
		SecondHalfAddedMinutes = 0;
		InAddedTime = false;
		ActiveAddedMinutes = 0;
		_setPieceTargets.Clear();
		_homeReadySecondHalf = false;
		_awayReadySecondHalf = false;
		HomeTeamTalkDone = false;
		HomeTeamTalk = TeamTalkOption.BalancedFocus;
		_awayLateShiftDone = false;
		_awayDesperatePressDone = false;
		_awayProtectLeadDone = false;
		_awayStyleSwitchDone = false;
		_awaySub1Done = false;
		_awaySub2Done = false;
		_awaySub3Done = false;
		_looseBallStuckTimer = 0f;
		_trailAccum = 0f;
		LastPasser = null;
		LastTouchAgent = null;
		_penaltyAimChoice = null;
		_penaltyDiveChoice = null;
		Phase = MatchPhase.FirstHalf;

		int idx = 0;
		foreach (var (player, slot) in homeLineup)
		{
			float yNorm = Mathf.Clamp(slot.NormalizedPos.X, 0.08f, 0.92f);
			Vector2 anchor = new(
				GetBaseLineX(slot.Position, isHome: true),
				Mathf.Lerp(64f, PitchHeight - 64f, yNorm)
			);
			Agents.Add(new MatchAgent
			{
				Index = idx++,
				IsHome = true,
				Player = player,
				SlotLabel = slot.Label,
				SlotRole = slot.Position,
				RoleStyle = player.RoleStyle,
				RoleFit = SquadManager.GetRoleFitMultiplier(player.Position, slot.Position),
				BaseAnchor = anchor,
				AnchorYRatio = yNorm,
				Position = anchor
			});
		}

		foreach (var (player, slot) in awayLineup)
		{
			float yNorm = Mathf.Clamp(slot.NormalizedPos.X, 0.08f, 0.92f);
			Vector2 anchor = new(
				GetBaseLineX(slot.Position, isHome: false),
				Mathf.Lerp(64f, PitchHeight - 64f, yNorm)
			);
			Agents.Add(new MatchAgent
			{
				Index = idx++,
				IsHome = false,
				Player = player,
				SlotLabel = slot.Label,
				SlotRole = slot.Position,
				RoleStyle = player.RoleStyle,
				RoleFit = SquadManager.GetRoleFitMultiplier(player.Position, slot.Position),
				BaseAnchor = anchor,
				AnchorYRatio = yNorm,
				Position = anchor
			});
		}

		ResetKickoff(homeStarts: true);
		CommentaryLogged?.Invoke($"0' Kick-off! {HomeClubName} vs {AwayClubName} (Ref strictness {RefereeStrictness}/5)");
	}

	public void SetHomeBench(IEnumerable<CharacterData> benchPlayers)
	{
		HomeBench.Clear();
		HomeBench.AddRange(benchPlayers);
	}

	public void DebugSetAgentRole(string playerId, PlayerRoleStyle style)
	{
		var a = Agents.FirstOrDefault(x => x.Player.PlayerId == playerId);
		if (a != null && PlayerRoleCatalog.IsValidForPosition(style, a.SlotRole))
			a.RoleStyle = style;
	}

	private KeeperStyle GetTeamKeeperStyle(bool isHome)
	{
		var gk = Agents.FirstOrDefault(a => a.IsHome == isHome && !a.SentOff && a.SlotRole == PlayerPosition.GK);
		if (gk != null)
		{
			return gk.RoleStyle switch
			{
				PlayerRoleStyle.SweeperKeeper => KeeperStyle.SweeperKeeper,
				PlayerRoleStyle.BallPlayingGk => KeeperStyle.BallPlaying,
				_ => KeeperStyle.ShotStopper
			};
		}
		return KeeperStyle.ShotStopper;
	}

	public void QueueCommand(MatchCommand cmd)
	{
		cmd.Tick = CurrentTick;
		_pendingCommands.Enqueue(cmd);
	}

	private void ProcessPendingCommands()
	{
		while (_pendingCommands.Count > 0)
		{
			var cmd = _pendingCommands.Dequeue();
			CommandLog.Add(cmd);

			var t = cmd.IsHome ? HomeTactics : AwayTactics;
			switch (cmd.Type)
			{
				case MatchCommandType.SetMentality:
					t.Mentality = Math.Clamp(cmd.IntValue, 0, 100);
					CommentaryLogged?.Invoke($"{MatchMinute}' {(cmd.IsHome ? HomeClubName : AwayClubName)} shift mentality to {(t.Mentality < 40 ? "Defend" : t.Mentality > 70 ? "Attack" : "Balanced")}");
					break;

				case MatchCommandType.SetPressing:
					t.Pressing = Math.Clamp(cmd.IntValue, 0, 100);
					CommentaryLogged?.Invoke($"{MatchMinute}' {(cmd.IsHome ? HomeClubName : AwayClubName)} set pressing to {(t.Pressing < 40 ? "Low" : t.Pressing > 70 ? "High" : "Medium")}");
					break;

				case MatchCommandType.TeamTalk:
					if (cmd.IsHome && !HomeTeamTalkDone)
					{
						HomeTeamTalkDone = true;
						HomeTeamTalk = (TeamTalkOption)Math.Clamp(cmd.IntValue, 0, 2);
						if (HomeTeamTalk == TeamTalkOption.KeepItTight)
						{
							HomeTactics.Mentality = 35;
							HomeTactics.DefenseLine = LineInstruction.HoldPosition;
						}
						else if (HomeTeamTalk == TeamTalkOption.PushForGoals)
						{
							HomeTactics.Mentality = 75;
							HomeTactics.AttackLine = LineInstruction.PushForward;
						}
						string talkMsg = HomeTeamTalk switch
						{
							TeamTalkOption.KeepItTight => "Stay compact and protect the line!",
							TeamTalkOption.PushForGoals => "Push higher and test the keeper!",
							_ => "Keep moving the ball cleanly!"
						};
						CommentaryLogged?.Invoke($"HT Team talk: \"{talkMsg}\"");
					}
					break;

				case MatchCommandType.ReadySecondHalf:
					if (cmd.IsHome) _homeReadySecondHalf = true;
					else _awayReadySecondHalf = true;
					if (Phase == MatchPhase.HalfTime && _homeReadySecondHalf && _awayReadySecondHalf)
						BeginSecondHalf();
					break;

				case MatchCommandType.PenaltyAim:
					if (Phase == MatchPhase.PenaltyDuel && cmd.IsHome == PenaltyAttackerHome)
					{
						_penaltyAimChoice = (PenaltyZone)Math.Clamp(cmd.IntValue, 0, 2);
						if (_penaltyAimChoice.HasValue && _penaltyDiveChoice.HasValue)
							ResolvePenaltyDuel();
					}
					break;

				case MatchCommandType.GkDive:
					if (Phase == MatchPhase.PenaltyDuel && cmd.IsHome != PenaltyAttackerHome)
					{
						_penaltyDiveChoice = (PenaltyZone)Math.Clamp(cmd.IntValue, 0, 2);
						if (_penaltyAimChoice.HasValue && _penaltyDiveChoice.HasValue)
							ResolvePenaltyDuel();
					}
					break;

				case MatchCommandType.Substitute:
				{
					bool isHome = cmd.IsHome;
					int used = isHome ? HomeSubsUsed : AwaySubsUsed;
					var bench = isHome ? HomeBench : AwayBench;
					if (used < MaxSubsPerMatch)
					{
						var outAgent = Agents.FirstOrDefault(a => a.IsHome == isHome && !a.SentOff && a.Player.PlayerId == cmd.OutPlayerId);
						var inPlayer = bench.FirstOrDefault(p => p.PlayerId == cmd.InPlayerId);
						if (outAgent != null && inPlayer != null)
						{
							var prevPlayer = outAgent.Player;
							string outName = prevPlayer.DisplayName.Split(' ')[^1];
							string inName = inPlayer.DisplayName.Split(' ')[^1];
							bench.Remove(inPlayer);
							outAgent.Player = inPlayer;
							outAgent.RoleFit = SquadManager.GetRoleFitMultiplier(inPlayer.Position, outAgent.SlotRole);
							outAgent.RoleStyle = inPlayer.RoleStyle;
							outAgent.Stamina = 100f;
							outAgent.YellowCards = 0;
							outAgent.MatchGoals = 0;
							outAgent.MatchAssists = 0;
							outAgent.MatchShots = 0;
							outAgent.MatchShotsOnTarget = 0;
							outAgent.MatchPasses = 0;
							outAgent.MatchTackles = 0;
							outAgent.MatchInterceptions = 0;
							outAgent.MatchSaves = 0;
							outAgent.MatchFouls = 0;
							outAgent.MatchGoalsConceded = 0;
							if (isHome) HomeSubsUsed++; else AwaySubsUsed++;
							int left = MaxSubsPerMatch - (isHome ? HomeSubsUsed : AwaySubsUsed);
							TimelineEvents.Add(new MatchTimelineEvent
							{
								Minute = MatchMinute,
								Kind = TimelineEventKind.Substitution,
								IsHome = isHome,
								Label = $"{FormattedClock} SUB ({(isHome ? HomeClubName : AwayClubName)}): {outName} -> {inName}"
							});
							PitchCallout?.Invoke(outAgent.Position + new Vector2(0, -34), $"SUB: {inName}", Color.FromHtml("#67E8F9"));
							CommentaryLogged?.Invoke($"{FormattedClock} {(isHome ? HomeClubName : AwayClubName)} sub: {outAgent.SlotLabel} {inName} replaces {outName} ({left} left).");
							Substituted?.Invoke(outAgent);
							SubstitutedWithPrev?.Invoke(outAgent, prevPlayer);
						}
					}
					break;
				}
			}
		}
	}

	public void Step(float dt)
	{
		if (Phase == MatchPhase.FullTime)
			return;

		CurrentTick++;
		ProcessPendingCommands();

		if (Phase == MatchPhase.GoalCelebration)
		{
			GoalCelebrationTimer -= dt;
			BallHeight = Mathf.Max(0f, BallHeight - 25f * dt);
			BallVel *= Mathf.Pow(0.08f, dt);
			BallPos = new Vector2(
				Mathf.Clamp(BallPos.X + BallVel.X * dt, 4f, PitchWidth - 4f),
				Mathf.Clamp(BallPos.Y + BallVel.Y * dt, GoalCenterY - GoalHalfWidth + 6f, GoalCenterY + GoalHalfWidth - 6f)
			);
			if (GoalCelebrationTimer <= 0f)
			{
				Phase = _halfTimeTriggered ? MatchPhase.SecondHalf : MatchPhase.FirstHalf;
				ResetKickoff(homeStarts: !LastGoalHome);
			}
			return;
		}

		if (Phase == MatchPhase.HalfTime)
		{
			HalfTimeRemaining = Mathf.Max(0f, HalfTimeRemaining - dt);
			foreach (var a in Agents)
			{
				if (!a.SentOff)
					a.Stamina = Mathf.Min(100f, a.Stamina + (8f / HalfTimeIntervalSeconds) * dt);
			}
			if (HalfTimeRemaining <= 0f)
				BeginSecondHalf();
			return;
		}

		if (Phase == MatchPhase.VarCheck)
		{
			VarTimer = Mathf.Max(0f, VarTimer - dt);
			if (VarTimer <= 0f)
				ResolveVarCheck();
			return;
		}

		if (Phase == MatchPhase.PenaltyDuel)
		{
			PenaltyTimer = Mathf.Max(0f, PenaltyTimer - dt);
			if (PenaltyTimer <= 0f)
				ResolvePenaltyDuel();
			return;
		}

		if (Phase == MatchPhase.SetPiece)
		{
			SetPieceTimer -= dt;
			// Smoothly walk EVERY player to their set-piece formation target (zero instant teleporting!)
			foreach (var a in Agents)
			{
				if (a.SentOff) continue;
				if (!_setPieceTargets.TryGetValue(a, out var spTarget)) continue;
				Vector2 to = spTarget - a.Position;
				float d = to.Length();
				if (d > 3f)
				{
					float jogSpeed = a == _setPieceTaker ? 245f : 195f;
					a.Velocity = to.Normalized() * jogSpeed;
					a.Position += a.Velocity * dt;
				}
				else
				{
					a.Velocity = Vector2.Zero;
				}
			}

			if (BallPos.DistanceTo(SetPieceSpot) > 3f)
				BallPos = BallPos.Lerp(SetPieceSpot, Mathf.Clamp(dt * 8f, 0f, 1f));
			else
				BallPos = SetPieceSpot;

			bool takerReady = _setPieceTaker == null || _setPieceTaker.Position.DistanceTo(SetPieceSpot) < 28f;
			if (SetPieceTimer <= 0f && (takerReady || SetPieceTimer < -0.9f))
				ExecuteSetPiece();
			return;
		}

		if (_kickoffFreezeTimer > 0f)
		{
			_kickoffFreezeTimer -= dt;
			return;
		}

		// Live FirstHalf / SecondHalf play
		ElapsedPlaySeconds += dt;

		// Sample lightweight 30Hz ring buffer for instant slow-motion Goal Replays
		_replaySampleAccum += dt;
		if (_replaySampleAccum >= ReplaySampleInterval)
		{
			_replaySampleAccum -= ReplaySampleInterval;
			var positions = new Vector2[Agents.Count];
			for (int i = 0; i < Agents.Count; i++)
				positions[i] = Agents[i].Position;
			_replayRing.Enqueue(new ReplayFrame
			{
				BallPos = BallPos,
				BallHeight = BallHeight,
				AgentPositions = positions
			});
			while (_replayRing.Count > MaxReplayFrames)
				_replayRing.Dequeue();
		}

		if (!_halfTimeTriggered && !_firstHalfAddedAnnounced && ElapsedPlaySeconds >= HalfDurationSeconds)
		{
			_firstHalfAddedAnnounced = true;
			FirstHalfAddedMinutes = Math.Clamp((int)Math.Ceiling(_firstHalfStoppageAccum), 1, 4);
			ActiveAddedMinutes = FirstHalfAddedMinutes;
			InAddedTime = true;
			AddedTimeAnnounced?.Invoke(FirstHalfAddedMinutes);
			CommentaryLogged?.Invoke($"45' +{FirstHalfAddedMinutes} minutes of added time indicated.");
		}

		if (!_halfTimeTriggered && ElapsedPlaySeconds >= HalfDurationSeconds + FirstHalfAddedMinutes)
		{
			_halfTimeTriggered = true;
			InAddedTime = false;
			ActiveAddedMinutes = 0;
			Phase = MatchPhase.HalfTime;
			HalfTimeRemaining = HalfTimeIntervalSeconds;
			_homeReadySecondHalf = false;
			_awayReadySecondHalf = true;
			BallOwner = null;
			BallVel = Vector2.Zero;
			BallHeight = 0f;
			BallVz = 0f;
			CommentaryLogged?.Invoke($"45+{FirstHalfAddedMinutes}' Half time ({HomeClubName} {Stats.HomeGoals} - {Stats.AwayGoals} {AwayClubName}) — 15s tactical break");
			HalfTimeStarted?.Invoke();
			return;
		}

		if (_halfTimeTriggered && !_secondHalfAddedAnnounced && ElapsedPlaySeconds >= TotalMatchPlaySeconds)
		{
			_secondHalfAddedAnnounced = true;
			SecondHalfAddedMinutes = Math.Clamp((int)Math.Ceiling(_secondHalfStoppageAccum), 1, 6);
			ActiveAddedMinutes = SecondHalfAddedMinutes;
			InAddedTime = true;
			AddedTimeAnnounced?.Invoke(SecondHalfAddedMinutes);
			CommentaryLogged?.Invoke($"90' +{SecondHalfAddedMinutes} minutes of added time indicated.");
		}

		// Iteration 4: Smart Away AI Manager late-game tactical shifts (routed through MatchCommand queue!)
		if (_halfTimeTriggered && !InAddedTime)
			UpdateAwayAiTactics();

		if (_halfTimeTriggered && ElapsedPlaySeconds >= TotalMatchPlaySeconds + SecondHalfAddedMinutes)
		{
			InAddedTime = false;
			ActiveAddedMinutes = 0;
			Phase = MatchPhase.FullTime;
			CommentaryLogged?.Invoke($"90+{SecondHalfAddedMinutes}' Full time! {HomeClubName} {Stats.HomeGoals} - {Stats.AwayGoals} {AwayClubName}");
			MatchFinished?.Invoke();
			return;
		}

		if (BallOwner != null)
		{
			_looseBallStuckTimer = 0f;
			BallHeight = 0f;
			BallVz = 0f;
			if (BallOwner.IsHome) Stats.HomePossessionTime += dt;
			else Stats.AwayPossessionTime += dt;
		}
		else
		{
			if (BallVel.Length() < 16f && BallHeight < 2f)
				_looseBallStuckTimer += dt;
			else
				_looseBallStuckTimer = 0f;

			if (_looseBallStuckTimer > 1.5f)
			{
				Vector2 centerDir = (new Vector2(PitchWidth * 0.5f, PitchHeight * 0.5f) - BallPos).Normalized();
				BallPos = ClampBallToPlayfield(BallPos + centerDir * 14f);
				foreach (var ag in Agents)
					ag.ActionCooldown = 0f;
				_looseBallStuckTimer = 0f;
			}
		}

		UpdateAgents(dt);
		UpdateBall(dt);

		_trailAccum += dt;
		if (_trailAccum >= 0.025f)
		{
			_trailAccum = 0f;
			if (BallOwner == null && (BallVel.Length() > 140f || BallHeight > 3f))
			{
				BallTrail.Add((BallPos, BallHeight));
				if (BallTrail.Count > 11)
					BallTrail.RemoveAt(0);
			}
			else if (BallTrail.Count > 0)
			{
				BallTrail.RemoveAt(0);
			}
		}
	}

	private void RecordStoppage(float extraMinutes)
	{
		if (!_halfTimeTriggered) _firstHalfStoppageAccum += extraMinutes;
		else _secondHalfStoppageAccum += extraMinutes;
	}

	private void BeginSecondHalf()
	{
		Phase = MatchPhase.SecondHalf;
		ElapsedPlaySeconds = HalfDurationSeconds;
		InAddedTime = false;
		ActiveAddedMinutes = 0;
		HalfTimeRemaining = 0f;
		ResetKickoff(homeStarts: false, freezeDuration: 1.45f);
		CommentaryLogged?.Invoke("45' Second half kicks off!");
		SecondHalfStarted?.Invoke();
	}

	public MatchAgent? GetManOfTheMatch()
	{
		bool draw = Stats.HomeGoals == Stats.AwayGoals;
		bool homeWon = Stats.HomeGoals > Stats.AwayGoals;
		return Agents
			.OrderByDescending(a => a.ComputeRating(a.IsHome ? homeWon : (!homeWon && !draw), draw))
			.ThenByDescending(a => a.MatchGoals * 3 + a.MatchAssists * 2 + a.MatchSaves)
			.FirstOrDefault();
	}

	private bool ChancePerSecond(float ratePerSec, float dt)
	{
		if (ratePerSec <= 0f) return false;
		return _rng.Chance(1f - Mathf.Exp(-ratePerSec * dt));
	}

	private static float GetBaseLineX(PlayerPosition role, bool isHome)
	{
		float xFromOwn = role switch
		{
			PlayerPosition.GK => 38f,
			PlayerPosition.DEF => 245f,
			PlayerPosition.MID => 410f,
			PlayerPosition.ATT => 575f,
			_ => 410f
		};
		return isHome ? xFromOwn : PitchWidth - xFromOwn;
	}

	private (float defX, float midX, float attX) ComputeTeamLines(bool isHome, TacticsConfig t, bool teamHasBall)
	{
		float ownBallX = isHome ? BallPos.X : PitchWidth - BallPos.X;
		float ballRatio = Mathf.Clamp(ownBallX / PitchWidth, 0f, 1f);

		float mentalityMod = ((t.Mentality - 50f) / 50f) * 34f;
		float defInstr = t.DefenseLine switch { LineInstruction.PushForward => 44f, LineInstruction.DropDeep => -32f, _ => 0f };
		float midInstr = t.MidfieldLine switch { LineInstruction.PushForward => 36f, LineInstruction.DropDeep => -28f, _ => 0f };
		float attInstr = t.AttackLine switch { LineInstruction.PushForward => 42f, LineInstruction.DropDeep => -32f, _ => 0f };

		float phasePush = teamHasBall ? 36f : -16f;
		float attackSqueeze = teamHasBall && ownBallX > PitchWidth * 0.52f
			? Mathf.Lerp(0f, 88f, Mathf.Clamp((ownBallX - PitchWidth * 0.52f) / (PitchWidth * 0.34f), 0f, 1f))
			: 0f;
		float effectiveDefInstr = t.DefenseLine == LineInstruction.DropDeep && teamHasBall && ownBallX > PitchWidth * 0.55f
			? -10f
			: defInstr;
		float defFromOwn = Mathf.Lerp(162f, 392f, ballRatio) + mentalityMod + effectiveDefInstr + phasePush * 0.75f + attackSqueeze;
		float hardFloor = ownBallX < 215f ? 118f : (teamHasBall && ownBallX > 520f ? 265f : 162f);
		defFromOwn = Mathf.Clamp(defFromOwn, hardFloor, 445f);

		float midFromOwn = Mathf.Clamp(defFromOwn + 148f + midInstr * 0.6f, 275f, 685f);
		float attFromOwn = Mathf.Clamp(midFromOwn + 142f + attInstr * 0.6f + (teamHasBall ? 24f : -10f), 425f, 825f);

		return isHome ? (defFromOwn, midFromOwn, attFromOwn) : (PitchWidth - defFromOwn, PitchWidth - midFromOwn, PitchWidth - attFromOwn);
	}

	private void AssignRolesForTick(bool isLooseBall, Vector2 looseTarget)
	{
		Vector2 focusPoint = isLooseBall ? looseTarget : BallPos;
		_homePresser = FindNearestOutfield(true, focusPoint, exclude: null);
		_homeCover = FindNearestOutfield(true, focusPoint, exclude: _homePresser);
		_awayPresser = FindNearestOutfield(false, focusPoint, exclude: null);
		_awayCover = FindNearestOutfield(false, focusPoint, exclude: _awayPresser);

		_supportOffsets.Clear();
		if (BallOwner != null)
		{
			bool ownerHome = BallOwner.IsHome;
			float dirSign = ownerHome ? 1f : -1f;
			var mates = Agents
				.Where(a => !a.SentOff && a.IsHome == ownerHome && a != BallOwner && a.SlotRole != PlayerPosition.GK)
				.OrderBy(a => a.Position.DistanceTo(BallOwner.Position))
				.Take(2)
				.ToList();

			if (mates.Count >= 1)
				_supportOffsets[mates[0]] = new Vector2(108f * dirSign, BallOwner.Position.Y > GoalCenterY ? -98f : 98f);
			if (mates.Count >= 2)
				_supportOffsets[mates[1]] = new Vector2(72f * dirSign, BallOwner.Position.Y > GoalCenterY ? 102f : -102f);
		}
	}

	private void UpdateAgents(float dt)
	{
		bool isLooseBall = BallOwner == null;
		Vector2 looseTarget = ClampBallToPlayfield(BallPos + BallVel * 0.16f);
		AssignRolesForTick(isLooseBall, looseTarget);

		var homeLines = ComputeTeamLines(true, HomeTactics, BallOwner != null && BallOwner.IsHome);
		var awayLines = ComputeTeamLines(false, AwayTactics, BallOwner != null && !BallOwner.IsHome);

		foreach (var a in Agents)
		{
			if (a.SentOff) continue;

			if (a.ActionCooldown > 0f) a.ActionCooldown = Mathf.Max(0f, a.ActionCooldown - dt);
			if (a.KickAnimTimer > 0f) a.KickAnimTimer = Mathf.Max(0f, a.KickAnimTimer - dt);

			var tactics = a.IsHome ? HomeTactics : AwayTactics;
			var oppTactics = a.IsHome ? AwayTactics : HomeTactics;
			bool teamHasBall = BallOwner != null && BallOwner.IsHome == a.IsHome;
			float styleMod = TacticsConfig.GetStyleMatchupModifier(tactics.Style, oppTactics.Style);

			if (BallOwner == a)
			{
				a.DribbleTime += dt;
				HandleBallCarrier(a, tactics, styleMod, dt);
				continue;
			}

			a.DribbleTime = 0f;
			bool isPresser = a == _homePresser || a == _awayPresser;
			bool isCover = a == _homeCover || a == _awayCover;
			var lines = a.IsHome ? homeLines : awayLines;
			Vector2 target = ComputeAgentTarget(a, tactics, lines, teamHasBall, isLooseBall, isPresser, isCover, looseTarget);

			Vector2 toTarget = target - a.Position;
			float dist = toTarget.Length();
			float baseSpeed = a.SlotRole == PlayerPosition.GK
				? 128f + a.EffectiveStat(a.Player.GkSpeed) * 0.72f
				: 162f + a.EffectiveStat(a.Player.Pace) * 0.82f;

			if (a.RoleStyle == PlayerRoleStyle.TargetMan) baseSpeed *= 0.92f;
			else if (a.RoleStyle == PlayerRoleStyle.BallPlayingDef && !teamHasBall) baseSpeed *= 0.94f;
			else if (a.RoleStyle == PlayerRoleStyle.PressingForward && !teamHasBall) baseSpeed *= 1.14f;
			else if (a.RoleStyle == PlayerRoleStyle.BallWinner && !teamHasBall) baseSpeed *= 1.12f;

			if (isPresser && (!teamHasBall || isLooseBall))
				baseSpeed *= isLooseBall ? 1.14f : Mathf.Lerp(0.95f, 1.14f, tactics.Pressing / 100f);

			float tempoMult = Mathf.Lerp(0.92f, 1.14f, tactics.Tempo / 100f);
			float speed = baseSpeed * tempoMult;

			if (dist > 3f)
			{
				Vector2 dir = toTarget / dist;
				a.Velocity = a.Velocity.Lerp(dir * speed, Mathf.Clamp(dt * 9.0f, 0f, 1f));
				a.Position += a.Velocity * dt;
				float roleMult = a.SlotRole == PlayerPosition.GK ? 0.22f
					: a.SlotRole == PlayerPosition.MID ? 1.18f
					: a.SlotRole == PlayerPosition.ATT ? 1.08f
					: 0.94f;
				float styleDrainMult = a.RoleStyle switch
				{
					PlayerRoleStyle.BoxToBox => 1.16f,
					PlayerRoleStyle.PressingForward => 1.18f,
					PlayerRoleStyle.WingBack => 1.14f,
					PlayerRoleStyle.BallWinner => 1.10f,
					PlayerRoleStyle.AnchorMid => 0.84f,
					PlayerRoleStyle.Poacher => 0.86f,
					PlayerRoleStyle.CoverDefender => 0.88f,
					_ => 1.0f
				};
				float drain = (0.28f + (tactics.Pressing + tactics.Tempo) * 0.0022f) * roleMult * styleDrainMult * dt;
				a.Stamina = Mathf.Max(24f, a.Stamina - drain);
			}
			else
			{
				a.Velocity *= 0.80f;
				a.Stamina = Mathf.Min(100f, a.Stamina + 0.06f * dt);
			}

			a.Position = ClampToPitch(a.Position);

			// Attempt tackle against opponent ball carrier (realistic 27px tackle reach)
			if (BallOwner != null && BallOwner.IsHome != a.IsHome && a.ActionCooldown <= 0f)
			{
				float reach = a.SlotRole == PlayerPosition.GK ? 32f : 27f;
				if (a.Position.DistanceTo(BallOwner.Position) < reach)
					TryTackle(a, BallOwner, tactics, 1.0f);
			}
			// Intercept/claim ball ONLY when reachable height (lofted long balls soar overhead!)
			else if (BallOwner == null && a.ActionCooldown <= 0f)
			{
				float maxHeight = a.SlotRole == PlayerPosition.GK ? 28f : 14f;
				if (BallHeight <= maxHeight)
				{
					float pickupRadius = a.SlotRole == PlayerPosition.GK
						? (ShotInFlight ? 42f : 32f)
						: 22f;
					if (a.Position.DistanceTo(BallPos) < pickupRadius)
						TryClaimLooseBall(a, 1.0f);
				}
			}
		}

		// Teammates hold wide readable spacing (44px); off-ball opponents keep 27px buffer,
		// while duels involving the ball carrier close cleanly to 20px so tackles stay crisp!
		for (int i = 0; i < Agents.Count; i++)
		{
			if (Agents[i].SentOff) continue;
			for (int j = i + 1; j < Agents.Count; j++)
			{
				if (Agents[j].SentOff) continue;
				bool sameTeam = Agents[i].IsHome == Agents[j].IsHome;
				bool isCarrierDuel = !sameTeam && (BallOwner == Agents[i] || BallOwner == Agents[j]);
				float minSep = sameTeam ? 44f : (isCarrierDuel ? 20f : 27f);
				Vector2 delta = Agents[j].Position - Agents[i].Position;
				float d = delta.Length();
				if (d > 0.1f && d < minSep)
				{
					Vector2 push = (delta / d) * (minSep - d) * 0.30f;
					Agents[i].Position = ClampToPitch(Agents[i].Position - push);
					Agents[j].Position = ClampToPitch(Agents[j].Position + push);
				}
			}
		}
	}

	private Vector2 ComputeAgentTarget(
		MatchAgent a,
		TacticsConfig t,
		(float defX, float midX, float attX) lines,
		bool teamHasBall,
		bool isLooseBall,
		bool isPresser,
		bool isCover,
		Vector2 looseTarget)
	{
		if (a.SlotRole == PlayerPosition.GK)
		{
			var ks = GetTeamKeeperStyle(a.IsHome);
			float sweepReachX = ks switch
			{
				KeeperStyle.ShotStopper => 92f,
				KeeperStyle.SweeperKeeper => 222f,
				KeeperStyle.BallPlaying => 150f,
				_ => 134f
			};
			float sweepReachY = ks == KeeperStyle.SweeperKeeper ? 168f : 120f;
			bool ballInOwnBox = a.IsHome
				? BallPos.X < sweepReachX && Mathf.Abs(BallPos.Y - GoalCenterY) < sweepReachY
				: BallPos.X > PitchWidth - sweepReachX && Mathf.Abs(BallPos.Y - GoalCenterY) < sweepReachY;

			if (isLooseBall && ballInOwnBox && !ShotInFlight)
				return ClampToPitch(BallPos);

			float ownBallRatio = Mathf.Clamp((a.IsHome ? BallPos.X : PitchWidth - BallPos.X) / PitchWidth, 0f, 1f);
			float gkDistFromLine = ks switch
			{
				KeeperStyle.ShotStopper => 34f,
				KeeperStyle.SweeperKeeper => teamHasBall ? Mathf.Lerp(54f, 122f, ownBallRatio) : Mathf.Lerp(42f, 84f, ownBallRatio),
				KeeperStyle.BallPlaying => teamHasBall ? Mathf.Lerp(48f, 86f, ownBallRatio) : Mathf.Lerp(40f, 58f, ownBallRatio),
				_ => teamHasBall ? Mathf.Lerp(38f, 52f, ownBallRatio) : 38f
			};
			float gkX = a.IsHome ? gkDistFromLine : PitchWidth - gkDistFromLine;

			float yTrackFactor = ks switch
			{
				KeeperStyle.ShotStopper => 0.36f,
				KeeperStyle.SweeperKeeper => 0.56f,
				KeeperStyle.BallPlaying => 0.52f,
				_ => 0.44f
			};
			float maxShiftY = ks == KeeperStyle.SweeperKeeper ? GoalHalfWidth + 14f
				: ks == KeeperStyle.BallPlaying ? GoalHalfWidth + 8f
				: GoalHalfWidth - 12f;
			float ballRelY = Mathf.Clamp((BallPos.Y - GoalCenterY) * yTrackFactor, -maxShiftY, maxShiftY);

			// Ball-playing GK shifts subtly toward the nearest DEF to create an open back-pass lane!
			if (ks == KeeperStyle.BallPlaying && teamHasBall && BallOwner != null && BallOwner.SlotRole == PlayerPosition.DEF)
				ballRelY = Mathf.Clamp(Mathf.Lerp(ballRelY, (BallOwner.Position.Y - GoalCenterY) * 0.55f, 0.45f), -maxShiftY, maxShiftY);

			return new Vector2(gkX, GoalCenterY + ballRelY);
		}

		if (isLooseBall && isPresser)
			return looseTarget;

		if (!teamHasBall && !isLooseBall && isPresser && BallOwner != null)
			return BallOwner.Position;

		if (!teamHasBall && !isLooseBall && isCover && BallOwner != null)
		{
			Vector2 ownGoal = new(a.IsHome ? 40f : PitchWidth - 40f, GoalCenterY);
			Vector2 toGoal = (ownGoal - BallOwner.Position).Normalized();
			Vector2 coverSpot = BallOwner.Position + toGoal * 68f;
			float safeX = a.IsHome ? Mathf.Max(coverSpot.X, 118f) : Mathf.Min(coverSpot.X, PitchWidth - 118f);
			return new Vector2(safeX, Mathf.Clamp(coverSpot.Y, 52f, PitchHeight - 52f));
		}

		// Iteration 6 + Smart Offside-Line Awareness: Box-crash / far-post runs shaped by per-player RoleStyle!
		bool ballInOppThird = a.IsHome ? BallPos.X > PitchWidth - 310f : BallPos.X < 310f;
		bool crashesBox = a.RoleStyle is PlayerRoleStyle.Poacher or PlayerRoleStyle.TargetMan or PlayerRoleStyle.InsideForward or PlayerRoleStyle.PressingForward
			|| a.RoleStyle == PlayerRoleStyle.BoxToBox
			|| a.RoleStyle == PlayerRoleStyle.AttackingMid;
		if (teamHasBall && ballInOppThird && BallOwner != null && crashesBox && a.RoleStyle != PlayerRoleStyle.FalseNine)
		{
			float boxTargetX = a.IsHome ? PitchWidth - 118f : 118f;
			float offLineX = GetOffsideLineX(a.IsHome);
			float iq = (a.EffectiveStat(a.Player.Pace) + a.EffectiveStat(a.Player.Shooting)) * 0.5f;
			float holdMargin = Mathf.Lerp(-12f, 2f, Mathf.Clamp((iq - 55f) / 38f, 0f, 1f));
			if (a.RoleStyle == PlayerRoleStyle.Poacher) holdMargin -= 4f; // Gambles aggressively on the defender's shoulder!
			float safeRunX = a.IsHome
				? Mathf.Min(boxTargetX, Mathf.Max(BallPos.X, offLineX - holdMargin))
				: Mathf.Max(boxTargetX, Mathf.Min(BallPos.X, offLineX + holdMargin));

			bool sameSide = MathF.Sign(a.AnchorYRatio - 0.5f) == MathF.Sign(BallOwner.Position.Y - GoalCenterY);
			float crashY = a.RoleStyle == PlayerRoleStyle.TargetMan
				? GoalCenterY + _rng.NextRange(-12f, 12f) // Pins center-back directly in front of goal
				: sameSide
					? GoalCenterY + MathF.Sign(BallOwner.Position.Y - GoalCenterY) * (a.RoleStyle == PlayerRoleStyle.InsideForward ? 42f : 28f)
					: GoalCenterY - MathF.Sign(BallOwner.Position.Y - GoalCenterY) * 44f;
			return new Vector2(Mathf.Clamp(safeRunX, 118f, PitchWidth - 118f), Mathf.Clamp(crashY, 82f, PitchHeight - 82f));
		}

		if (teamHasBall && BallOwner != null && _supportOffsets.TryGetValue(a, out var supOff))
		{
			Vector2 sup = BallOwner.Position + supOff;
			float offLineX = GetOffsideLineX(a.IsHome);
			float maxAttX = a.IsHome ? Mathf.Max(BallPos.X, offLineX - 8f) : PitchWidth - 115f;
			float minAttX = a.IsHome ? 115f : Mathf.Min(BallPos.X, offLineX + 8f);
			return new Vector2(
				Mathf.Clamp(sup.X, Mathf.Max(115f, minAttX), Mathf.Min(PitchWidth - 115f, maxAttX)),
				Mathf.Clamp(sup.Y, 56f, PitchHeight - 56f));
		}

		float dirSignA = a.IsHome ? 1f : -1f;
		float lineX = a.SlotRole switch { PlayerPosition.DEF => lines.defX, PlayerPosition.MID => lines.midX, _ => lines.attX };

		// Per-player tactical positioning offsets (18 real roles!)
		float roleXShift = a.RoleStyle switch
		{
			PlayerRoleStyle.Stopper => teamHasBall ? 18f : 42f,
			PlayerRoleStyle.CoverDefender => -34f,
			PlayerRoleStyle.BallPlayingDef => teamHasBall ? -20f : -6f,
			PlayerRoleStyle.WingBack => teamHasBall ? 95f : 8f,
			PlayerRoleStyle.Libero => teamHasBall ? 68f : -8f,
			PlayerRoleStyle.AnchorMid => -62f,
			PlayerRoleStyle.BoxToBox => teamHasBall ? 92f : -55f,
			PlayerRoleStyle.DeepPlaymaker => teamHasBall ? -30f : -18f,
			PlayerRoleStyle.BallWinner => teamHasBall ? -12f : 26f,
			PlayerRoleStyle.AttackingMid => teamHasBall ? 76f : 52f,
			PlayerRoleStyle.Poacher => 32f,
			PlayerRoleStyle.TargetMan => teamHasBall ? 12f : 18f,
			PlayerRoleStyle.FalseNine => teamHasBall ? -85f : -28f,
			PlayerRoleStyle.InsideForward => teamHasBall ? 24f : 10f,
			PlayerRoleStyle.PressingForward => teamHasBall ? 8f : 46f,
			_ => 0f
		};
		lineX += roleXShift * dirSignA;

		// Attackers never lazily camp offside in open play!
		if (teamHasBall && a.SlotRole != PlayerPosition.DEF)
		{
			float offLineX = GetOffsideLineX(a.IsHome);
			if (a.IsHome) lineX = Mathf.Min(lineX, Mathf.Max(BallPos.X, offLineX - 10f));
			else lineX = Mathf.Max(lineX, Mathf.Min(BallPos.X, offLineX + 10f));
		}
		float wingSpread = (t.Style == PlayStyle.WingPlay && a.SlotRole != PlayerPosition.DEF)
			? (a.AnchorYRatio < 0.5f ? -36f : 36f)
			: 0f;
		if (a.RoleStyle == PlayerRoleStyle.WingBack && teamHasBall)
			wingSpread += a.AnchorYRatio < 0.5f ? -38f : 38f;
		else if (a.RoleStyle == PlayerRoleStyle.InsideForward && teamHasBall)
			wingSpread += a.AnchorYRatio < 0.5f ? -48f : 48f;

		float baseY = Mathf.Lerp(58f, PitchHeight - 58f, a.AnchorYRatio);
		if (a.RoleStyle is PlayerRoleStyle.Libero or PlayerRoleStyle.TargetMan)
			baseY = Mathf.Lerp(baseY, GoalCenterY, 0.58f); // Hold central spine!
		float targetY = baseY + (BallPos.Y - GoalCenterY) * 0.24f + wingSpread;
		return new Vector2(Mathf.Clamp(lineX, 118f, PitchWidth - 118f), Mathf.Clamp(targetY, 48f, PitchHeight - 48f));
	}

	private void HandleBallCarrier(MatchAgent carrier, TacticsConfig t, float bonus, float dt)
	{
		float targetGoalX = carrier.IsHome ? PitchWidth - 18f : 18f;
		float dirSign = carrier.IsHome ? 1f : -1f;
		Vector2 goalCenter = new(targetGoalX, GoalCenterY);
		float distToGoal = carrier.Position.DistanceTo(goalCenter);

		Vector2 goalAim = new(targetGoalX, Mathf.Lerp(GoalCenterY, carrier.Position.Y, 0.25f));
		Vector2 driveDir = (goalAim - carrier.Position).Normalized();

		MatchAgent? nearestOpp = FindNearestOpponent(carrier);
		float oppDist = nearestOpp != null ? carrier.Position.DistanceTo(nearestOpp.Position) : 999f;
		if (nearestOpp != null && oppDist < 85f)
		{
			Vector2 away = (carrier.Position - nearestOpp.Position).Normalized();
			driveDir = (driveDir + away * 0.45f).Normalized();
		}

		float dribbleSpeed = (146f + carrier.EffectiveStat(carrier.Player.Dribbling) * 0.62f) * bonus;
		if (carrier.RoleStyle == PlayerRoleStyle.InsideForward) dribbleSpeed *= 1.10f;
		else if (carrier.RoleStyle == PlayerRoleStyle.TargetMan) dribbleSpeed *= 0.90f;
		carrier.Velocity = carrier.Velocity.Lerp(driveDir * dribbleSpeed, Mathf.Clamp(dt * 8f, 0f, 1f));
		carrier.Position = ClampToPitch(carrier.Position + carrier.Velocity * dt);
		if (carrier.SlotRole != PlayerPosition.GK)
			carrier.Stamina = Mathf.Max(24f, carrier.Stamina - 0.38f * dt);
		BallPos = ClampBallToPlayfield(carrier.Position + driveDir * 14f);
		BallVel = carrier.Velocity;
		LastTouchHome = carrier.IsHome;
		LastTouchAgent = carrier;

		if (carrier.ActionCooldown > 0f)
			return;

		// GK distributes based on per-player RoleStyle + Team PlayStyle
		if (carrier.SlotRole == PlayerPosition.GK)
		{
			var gkKs = GetTeamKeeperStyle(carrier.IsHome);
			float holdTime = gkKs switch
			{
				KeeperStyle.BallPlaying => 0.26f,
				KeeperStyle.SweeperKeeper => 0.30f,
				KeeperStyle.ShotStopper => 0.40f,
				_ => 0.35f
			};
			if (carrier.DribbleTime > holdTime)
			{
				float longChance = gkKs switch
				{
					KeeperStyle.ShotStopper => t.Style == PlayStyle.LongBall ? 0.54f : 0.28f,
					KeeperStyle.BallPlaying => t.Style == PlayStyle.LongBall ? 0.14f : 0.02f,
					KeeperStyle.SweeperKeeper => t.Style == PlayStyle.LongBall ? 0.34f : 0.07f,
					_ => t.Style == PlayStyle.LongBall ? 0.38f : 0.09f
				};
				PassToBestTeammate(carrier, t, bonus, forceLoft: _rng.Chance(longChance));
			}
			return;
		}

		float shootRange = t.Style == PlayStyle.ShootOnSight ? 295f : 235f;
		if (carrier.RoleStyle is PlayerRoleStyle.AttackingMid or PlayerRoleStyle.Poacher) shootRange += 24f;
		bool inPenaltyBox = distToGoal < 148f;
		bool tightBylineAngle = (carrier.IsHome ? carrier.Position.X > PitchWidth - 165f : carrier.Position.X < 165f)
			&& Mathf.Abs(carrier.Position.Y - GoalCenterY) > 90f;

		// Smart Cutback AI: wide attackers / overlapping wing-backs near the byline pull it back!
		if (tightBylineAngle && carrier.DribbleTime > 0.25f)
		{
			bool foundCutback = TryPlayCutbackPass(carrier, t, bonus);
			if (foundCutback) return;
		}

		if (distToGoal < shootRange && !tightBylineAngle)
		{
			float closeness = 1f - distToGoal / shootRange;
			float shotRate = inPenaltyBox ? 1.05f + closeness * 0.95f : 0.24f + closeness * 0.56f;
			if (t.Style == PlayStyle.ShootOnSight) shotRate *= 1.30f;
			shotRate *= carrier.RoleStyle switch
			{
				PlayerRoleStyle.Poacher => 1.55f,
				PlayerRoleStyle.AttackingMid => 1.45f,
				PlayerRoleStyle.InsideForward => 1.30f,
				PlayerRoleStyle.FalseNine => 0.72f,
				PlayerRoleStyle.AnchorMid => 0.55f,
				PlayerRoleStyle.DeepPlaymaker => 0.78f,
				_ => 1.0f
			};
			if (ChancePerSecond(shotRate, dt))
			{
				Vector2 shotCorner = new(targetGoalX, GoalCenterY + _rng.NextRange(-GoalHalfWidth * 1.05f, GoalHalfWidth * 1.05f));
				TakeShot(carrier, shotCorner, bonus, oppDist < 44f);
				return;
			}
		}

		if (inPenaltyBox)
		{
			float maxBoxHold = carrier.RoleStyle == PlayerRoleStyle.Poacher ? 0.90f : 1.55f;
			if (carrier.DribbleTime > maxBoxHold || oppDist < 34f)
			{
				Vector2 shotCorner = new(targetGoalX, GoalCenterY + _rng.NextRange(-GoalHalfWidth * 1.05f, GoalHalfWidth * 1.05f));
				TakeShot(carrier, shotCorner, bonus, oppDist < 44f);
			}
			return;
		}

		// Double-team pressure awareness: quickly recycle possession when crowded by 2+ defenders!
		int nearbyOpps = 0;
		foreach (var o in Agents)
		{
			if (!o.SentOff && o.IsHome != carrier.IsHome && o.Position.DistanceTo(carrier.Position) < 58f)
				nearbyOpps++;
		}

		float passRate = t.Style switch
		{
			PlayStyle.PassingGame => 1.30f,
			PlayStyle.LongBall => 1.12f,
			PlayStyle.CounterAttack => 1.16f,
			_ => 0.98f
		};
		passRate *= carrier.RoleStyle switch
		{
			PlayerRoleStyle.DeepPlaymaker => 1.65f,
			PlayerRoleStyle.FalseNine => 1.40f,
			PlayerRoleStyle.BallPlayingDef => 1.32f,
			PlayerRoleStyle.TargetMan => 1.25f,
			PlayerRoleStyle.InsideForward => 0.78f,
			PlayerRoleStyle.Poacher => 0.65f,
			_ => 1.0f
		};
		passRate *= Mathf.Lerp(0.80f, 1.30f, t.Tempo / 100f);
		if (nearbyOpps >= 2)
			passRate *= 2.80f;
		else if (oppDist < 65f)
			passRate *= 1.80f;

		bool forcedPass = carrier.DribbleTime > (carrier.RoleStyle == PlayerRoleStyle.TargetMan ? 3.2f : 2.6f)
			&& (carrier.Position.X - PitchWidth * 0.5f) * dirSign < 180f;
		if (forcedPass || ChancePerSecond(passRate, dt))
		{
			bool tryLoft = (t.Style == PlayStyle.LongBall && _rng.Chance(0.24f)) ||
				(carrier.RoleStyle == PlayerRoleStyle.Libero && _rng.Chance(0.18f)) ||
				(carrier.SlotRole == PlayerPosition.DEF && carrier.RoleStyle != PlayerRoleStyle.BallPlayingDef && _rng.Chance(0.05f));
			PassToBestTeammate(carrier, t, bonus, forceLoft: tryLoft);
		}
	}

	private void LaunchLoftedBall(MatchAgent passer, Vector2 aim, float scatter, float apexVz, string? callout, MatchAgent? offsideCheckReceiver = null)
	{
		Vector2 dir = (aim - passer.Position).Normalized().Rotated(_rng.NextRange(-scatter, scatter));
		float dist = passer.Position.DistanceTo(aim);
		float flightTime = Mathf.Max(0.45f, (2f * apexVz) / BallGravity);
		float speed = Mathf.Clamp(dist / flightTime * 1.08f, 260f, 560f);

		BallOwner = null;
		ShotInFlight = false;
		BallHeight = 2f;
		BallVz = apexVz;
		BallVel = dir * speed;
		LastPasser = passer;
		LastTouchAgent = passer;
		LastTouchHome = passer.IsHome;
		passer.ActionCooldown = 0.50f;
		passer.KickAnimTimer = 0.28f;
		passer.DribbleTime = 0f;

		if (offsideCheckReceiver != null)
			EvaluateOffsideAtPass(passer, offsideCheckReceiver);
		else
		{
			_offsideFlagActive = false;
			_offsideFlaggedReceiver = null;
		}

		if (passer.IsHome) { Stats.HomePasses++; Stats.HomeLongBalls++; }
		else { Stats.AwayPasses++; Stats.AwayLongBalls++; }
		if (passer.SlotRole == PlayerPosition.GK) Stats.GkLongBalls++;
		passer.MatchPasses++;

		if (!string.IsNullOrEmpty(callout))
			PitchCallout?.Invoke(passer.Position + new Vector2(0, -34), callout, Color.FromHtml("#93C5FD"));
		SoundTriggered?.Invoke(MatchSoundKind.LongKick);
	}

	private bool TryPlayCutbackPass(MatchAgent carrier, TacticsConfig t, float bonus)
	{
		float boxX = carrier.IsHome ? PitchWidth - 135f : 135f;
		var receiver = Agents
			.Where(a => !a.SentOff && a.IsHome == carrier.IsHome && a != carrier && a.SlotRole != PlayerPosition.GK)
			.Where(a => !IsAgentOffside(carrier.IsHome, a.Position, BallPos))
			.Where(a => Mathf.Abs(a.Position.X - boxX) < 120f && Mathf.Abs(a.Position.Y - GoalCenterY) < 92f)
			.OrderBy(a => a.Position.DistanceTo(new Vector2(boxX, GoalCenterY)))
			.FirstOrDefault();

		if (receiver == null) return false;
		float blockRisk = ComputeLaneBlockRisk(carrier, receiver);
		if (blockRisk > 0.72f) return false;

		PlayGroundPass(carrier, receiver, 0.045f, "CUTBACK!");
		if (_rng.Chance(0.55f))
			CommentaryLogged?.Invoke($"{MatchMinute}' {carrier.Player.DisplayName} pulls it back for {receiver.Player.DisplayName.Split(' ')[^1]}!");
		return true;
	}

	private float ComputeLaneBlockRisk(MatchAgent passer, MatchAgent receiver)
	{
		Vector2 a = passer.Position;
		Vector2 ab = receiver.Position - a;
		float lenSq = ab.LengthSquared();
		if (lenSq < 1f) return 0f;

		float worst = 0f;
		foreach (var opp in Agents)
		{
			if (opp.SentOff || opp.IsHome == passer.IsHome) continue;
			float proj = Mathf.Clamp((opp.Position - a).Dot(ab) / lenSq, 0f, 1f);
			if (proj < 0.08f || proj > 0.92f) continue;
			Vector2 closest = a + ab * proj;
			float perpDist = opp.Position.DistanceTo(closest);
			if (perpDist < 34f)
			{
				float risk = 1f - (perpDist / 34f);
				if (risk > worst) worst = risk;
			}
		}
		return worst;
	}

	private void PassToBestTeammate(MatchAgent carrier, TacticsConfig t, float bonus, bool forceLoft = false)
	{
		float dirSign = carrier.IsHome ? 1f : -1f;
		float passVision = carrier.SlotRole == PlayerPosition.GK
			? carrier.EffectiveStat(carrier.Player.Kicking)
			: carrier.EffectiveStat(carrier.Player.Passing);
		if (carrier.RoleStyle is PlayerRoleStyle.BallPlayingDef or PlayerRoleStyle.DeepPlaymaker or PlayerRoleStyle.FalseNine)
			passVision += 11f;

		var teamKs = GetTeamKeeperStyle(carrier.IsHome);
		float gkHalfLimit = teamKs switch
		{
			KeeperStyle.BallPlaying => 0.62f,
			KeeperStyle.SweeperKeeper => 0.58f,
			KeeperStyle.ShotStopper => 0.44f,
			_ => 0.54f
		};
		bool allowGkBackPass = !forceLoft && carrier.SlotRole == PlayerPosition.DEF &&
			(carrier.IsHome ? carrier.Position.X < PitchWidth * gkHalfLimit : carrier.Position.X > PitchWidth * (1f - gkHalfLimit));
		float gkMaxDist = teamKs switch
		{
			KeeperStyle.BallPlaying => 420f,
			KeeperStyle.SweeperKeeper => 380f,
			KeeperStyle.ShotStopper => 280f,
			_ => 340f
		};
		float pressureThresh = teamKs switch
		{
			KeeperStyle.BallPlaying => 170f,
			KeeperStyle.SweeperKeeper => 140f,
			KeeperStyle.ShotStopper => 78f,
			_ => 120f
		};
		MatchAgent? carrierOpp = FindNearestOpponent(carrier);
		float carrierOppDist = carrierOpp != null ? carrier.Position.DistanceTo(carrierOpp.Position) : 999f;
		bool defUnderPressure = carrierOppDist < pressureThresh;

		var teammates = Agents
			.Where(a => !a.SentOff && a.IsHome == carrier.IsHome && a != carrier &&
				(a.SlotRole != PlayerPosition.GK || (allowGkBackPass && carrier.Position.DistanceTo(a.Position) < gkMaxDist)))
			.ToList();
		if (teammates.Count == 0) return;

		MatchAgent? best = null;
		float bestScore = -9999f;

		foreach (var tm in teammates)
		{
			float advance = (tm.Position.X - carrier.Position.X) * dirSign;
			float dist = carrier.Position.DistanceTo(tm.Position);
			if (dist < 46f) continue;

			MatchAgent? tmMarker = FindNearestOpponent(tm);
			float spaceBonus = tmMarker != null ? Mathf.Min(tm.Position.DistanceTo(tmMarker.Position), 130f) * 0.60f : 55f;

			// Smart lane-occlusion check: avoid kicking straight into an opponent's shins!
			float laneRisk = ComputeLaneBlockRisk(carrier, tm);
			float lanePenalty = forceLoft ? laneRisk * 22f : laneRisk * Mathf.Lerp(55f, 145f, Mathf.Clamp(passVision / 95f, 0f, 1f));

			float score;
			if (tm.SlotRole == PlayerPosition.GK)
			{
				if (laneRisk > 0.45f) continue; // Never play a blind back-pass across a striker!
				float baseGkScore = teamKs switch
				{
					KeeperStyle.BallPlaying => defUnderPressure ? 178f : 118f,
					KeeperStyle.SweeperKeeper => defUnderPressure ? 148f : 78f,
					KeeperStyle.ShotStopper => defUnderPressure ? 88f : -25f,
					_ => defUnderPressure ? 132f : 52f
				};
				if (carrier.RoleStyle == PlayerRoleStyle.BallPlayingDef) baseGkScore += 48f;
				score = baseGkScore + spaceBonus * 0.6f - lanePenalty * 1.3f - dist * 0.06f;
				if (t.Style == PlayStyle.PassingGame) score += 38f;
				if (t.Mentality < 40) score += 24f;
			}
			else
			{
				// Smart offside awareness: playmakers penalize offside runners (rushed/low-PAS players can still mistime!)
				float offsidePenalty = 0f;
				if (IsAgentOffside(carrier.IsHome, tm.Position, BallPos))
					offsidePenalty = Mathf.Lerp(55f, 135f, Mathf.Clamp(passVision / 95f, 0f, 1f));

				score = advance * 0.82f + spaceBonus - dist * 0.12f - lanePenalty - offsidePenalty;
				if (carrier.SlotRole == PlayerPosition.GK && !forceLoft && tm.SlotRole != PlayerPosition.ATT && dist < 380f)
					score += teamKs == KeeperStyle.BallPlaying ? 140f : 95f;
				if (tm.RoleStyle is PlayerRoleStyle.DeepPlaymaker or PlayerRoleStyle.FalseNine)
					score += 48f; // Constantly show for the ball!
				if (forceLoft && tm.RoleStyle == PlayerRoleStyle.TargetMan)
					score += 95f; // Primary aerial target for long balls!
				if (forceLoft && dist > 200f) score += 160f;
				if (t.Style == PlayStyle.LongBall && tm.SlotRole == PlayerPosition.ATT) score += 130f;
				if (t.Style == PlayStyle.WingPlay && Mathf.Abs(tm.Position.Y - GoalCenterY) > 105f) score += 75f;
				if (t.Style == PlayStyle.PassingGame && dist < 245f) score += 70f;
			}
			score += _rng.NextRange(-28f, 28f);

			if (score > bestScore)
			{
				bestScore = score;
				best = tm;
			}
		}

		if (best == null) return;

		float passSkill = passVision;

		float scatter = Mathf.Lerp(0.16f, 0.035f, Mathf.Clamp((passSkill * bonus) / 100f, 0f, 1f))
			* Mathf.Lerp(0.90f, 1.32f, t.Tempo / 100f);
		if (carrier.SlotRole == PlayerPosition.GK)
		{
			scatter *= teamKs switch
			{
				KeeperStyle.BallPlaying => 0.80f,
				KeeperStyle.ShotStopper => 1.15f,
				_ => 1.0f
			};
		}
		else if (carrier.RoleStyle == PlayerRoleStyle.DeepPlaymaker) scatter *= 0.78f;
		else if (carrier.RoleStyle is PlayerRoleStyle.BallPlayingDef or PlayerRoleStyle.FalseNine) scatter *= 0.84f;

		// Safe DEF -> GK back-pass reset!
		if (carrier.SlotRole == PlayerPosition.DEF && best.SlotRole == PlayerPosition.GK)
		{
			Stats.DefToGkPasses++;
			PlayGroundPass(carrier, best, Mathf.Min(scatter, 0.04f), "BACK PASS");
			if (_rng.Chance(0.55f))
				CommentaryLogged?.Invoke($"{FormattedClock} {carrier.Player.DisplayName} plays it safely back to the keeper.");
			return;
		}

		// Iteration 5: Weighted through-ball into stride when attacker breaks into open space ahead
		MatchAgent? bestMarker = FindNearestOpponent(best);
		float bestSpace = bestMarker != null ? best.Position.DistanceTo(bestMarker.Position) : 120f;
		float bestAdvance = (best.Position.X - carrier.Position.X) * dirSign;
		float throughChance = carrier.RoleStyle switch
		{
			PlayerRoleStyle.DeepPlaymaker => 0.62f,
			PlayerRoleStyle.FalseNine => 0.58f,
			PlayerRoleStyle.Libero => 0.54f,
			PlayerRoleStyle.AttackingMid => 0.52f,
			_ => 0.38f
		};
		bool isThroughBall = !forceLoft && best.SlotRole == PlayerPosition.ATT && bestAdvance > 72f && bestSpace > 44f && _rng.Chance(throughChance);

		Vector2 aim = isThroughBall
			? new Vector2(
				Mathf.Clamp(best.Position.X + best.Velocity.X * 0.42f + dirSign * 30f, 44f, PitchWidth - 44f),
				Mathf.Clamp(best.Position.Y + best.Velocity.Y * 0.35f, 26f, PitchHeight - 26f))
			: new Vector2(
				Mathf.Clamp(best.Position.X + best.Velocity.X * 0.28f, 36f, PitchWidth - 36f),
				Mathf.Clamp(best.Position.Y + best.Velocity.Y * 0.28f, 24f, PitchHeight - 24f));

		float passDist = carrier.Position.DistanceTo(aim);
		float loftThreshold = (carrier.SlotRole == PlayerPosition.GK && t.Style != PlayStyle.LongBall) ? 520f : 385f;
		if (forceLoft || passDist > loftThreshold)
		{
			float vz = Mathf.Clamp(110f + passDist * 0.14f, 118f, 165f);
			LaunchLoftedBall(carrier, aim, scatter * 1.15f, vz, "LONG BALL!", offsideCheckReceiver: best);
			CommentaryLogged?.Invoke($"{FormattedClock} {carrier.Player.DisplayName} launches a lofted ball!");
			return;
		}

		// Slight chance for imperfect wide passes to drift near/over touchline (triggers Throw-in!)
		Vector2 dir = (aim - carrier.Position).Normalized().Rotated(_rng.NextRange(-scatter, scatter));

		LastPasser = carrier;
		LastTouchAgent = carrier;
		LastTouchHome = carrier.IsHome;
		if (carrier.IsHome) Stats.HomePasses++;
		else Stats.AwayPasses++;
		carrier.MatchPasses++;

		BallOwner = null;
		ShotInFlight = false;
		BallHeight = 0f;
		BallVz = 0f;
		BallVel = dir * Mathf.Clamp(360f + passDist * 0.72f, 390f, isThroughBall ? 610f : 580f);
		carrier.ActionCooldown = 0.48f;
		carrier.KickAnimTimer = 0.24f;
		carrier.DribbleTime = 0f;

		// Evaluate real-life OFFSIDE at the moment the pass is struck (never from Throw-In / Corner / Goal Kick!)
		EvaluateOffsideAtPass(carrier, best);

		if (isThroughBall)
		{
			PitchCallout?.Invoke(carrier.Position + new Vector2(0, -34), "THROUGH!", Color.FromHtml("#6EE7B7"));
			if (_rng.Chance(0.45f))
				CommentaryLogged?.Invoke($"{FormattedClock} {carrier.Player.DisplayName} threads a through ball to {best.Player.DisplayName.Split(' ')[^1]}!");
		}
		SoundTriggered?.Invoke(MatchSoundKind.Pass);
	}

	private void TakeShot(MatchAgent shooter, Vector2 goalPos, float bonus, bool underPressure)
	{
		if (shooter.IsHome) Stats.HomeShots++;
		else Stats.AwayShots++;
		shooter.MatchShots++;

		// Iteration 2: Realistic shot accuracy (~45-58% on-target) & wider off-target misses
		float shootSkill = shooter.EffectiveStat(shooter.Player.Shooting) * bonus;
		float dist = shooter.Position.DistanceTo(goalPos);
		float distSpread = Mathf.Lerp(0.16f, 0.44f, Mathf.Clamp(dist / 270f, 0f, 1f));
		float pressureSpread = underPressure ? 0.14f : 0f;
		float fatigueSpread = shooter.Stamina < 55f ? 0.08f : 0f;
		float spread = Mathf.Lerp(0.40f, 0.20f, Mathf.Clamp(shootSkill / 100f, 0f, 1f)) + distSpread * 0.85f + pressureSpread + fatigueSpread;
		Vector2 dir = (goalPos - shooter.Position).Normalized().Rotated(_rng.NextRange(-spread, spread));

		BallOwner = null;
		ShotInFlight = true;
		BallHeight = 2f;
		BallVz = _rng.NextRange(24f, 68f); // Rising drive!
		LastTouchHome = shooter.IsHome;
		LastTouchAgent = shooter;
		BallVel = dir * (560f + shootSkill * 2.1f);
		shooter.ActionCooldown = 0.72f;
		shooter.KickAnimTimer = 0.30f;
		shooter.DribbleTime = 0f;
		PitchCallout?.Invoke(shooter.Position + new Vector2(0, -34), "SHOT!", Color.FromHtml("#FDE68A"));
		CommentaryLogged?.Invoke($"{MatchMinute}' {shooter.Player.DisplayName} strikes toward goal!");
		SoundTriggered?.Invoke(MatchSoundKind.Shot);
	}

	private void TryTackle(MatchAgent defender, MatchAgent carrier, TacticsConfig defTactics, float bonus)
	{
		float intensityBonus = defTactics.Tackling switch
		{
			TacklingIntensity.Careful => 0.85f,
			TacklingIntensity.Normal => 1.00f,
			TacklingIntensity.Aggressive => 1.16f,
			TacklingIntensity.Reckless => 1.30f,
			_ => 1.0f
		};

		float defPower = (defender.EffectiveStat(defender.Player.Defending) * 0.65f +
			defender.EffectiveStat(defender.Player.Physical) * 0.35f) * intensityBonus * bonus;
		defPower *= defender.RoleStyle switch
		{
			PlayerRoleStyle.BallWinner => 1.12f,
			PlayerRoleStyle.Stopper => 1.10f,
			PlayerRoleStyle.PressingForward => 1.10f,
			PlayerRoleStyle.AnchorMid => 1.08f,
			PlayerRoleStyle.DeepPlaymaker => 0.92f,
			_ => 1.0f
		};
		float attPower = carrier.EffectiveStat(carrier.Player.Dribbling) * 0.65f +
			carrier.EffectiveStat(carrier.Player.Pace) * 0.35f;
		if (carrier.RoleStyle == PlayerRoleStyle.TargetMan) attPower *= 1.14f; // Shields ball well!

		// Iteration 1: Calibrated tackle cooldowns, realistic foul & yellow/red card rates
		float winProb = Mathf.Clamp(0.42f + (defPower - attPower) * 0.0045f, 0.24f, 0.68f);

		float foulBase = defTactics.Tackling switch
		{
			TacklingIntensity.Careful => 0.018f,
			TacklingIntensity.Normal => 0.048f,
			TacklingIntensity.Aggressive => 0.105f,
			TacklingIntensity.Reckless => 0.185f,
			_ => 0.048f
		};
		foulBase *= defender.RoleStyle switch
		{
			PlayerRoleStyle.Stopper => 1.25f,
			PlayerRoleStyle.BallWinner => 1.22f,
			PlayerRoleStyle.CoverDefender => 0.72f,
			_ => 1.0f
		};
		bool inDefBoxTackle = defender.IsHome
			? carrier.Position.X < 145f && Mathf.Abs(carrier.Position.Y - GoalCenterY) < 130f
			: carrier.Position.X > PitchWidth - 145f && Mathf.Abs(carrier.Position.Y - GoalCenterY) < 130f;
		float foulProb = foulBase * (0.65f + RefereeStrictness * 0.16f) * (inDefBoxTackle ? 1.45f : 1.0f);

		if (_rng.Chance(foulProb))
		{
			OnFoulCommitted(defender, carrier);
			return;
		}

		// Contested duel near the sideline frequently knocks the ball out for a real Throw-in
		bool nearTouchline = carrier.Position.Y < 82f || carrier.Position.Y > PitchHeight - 82f;
		if (nearTouchline && _rng.Chance(0.42f))
		{
			float ty = carrier.Position.Y < GoalCenterY ? PlayMarginY + 2f : PitchHeight - PlayMarginY - 2f;
			BeginSetPiece(SetPieceType.ThrowIn, forHome: carrier.IsHome, new Vector2(Mathf.Clamp(carrier.Position.X, 60f, PitchWidth - 60f), ty));
			return;
		}

		// Contested duel near defending endline can go out for a Corner Kick
		bool nearDefEndline = defender.IsHome ? carrier.Position.X < 74f : carrier.Position.X > PitchWidth - 74f;
		if (nearDefEndline && _rng.Chance(0.32f))
		{
			float cy = carrier.Position.Y < GoalCenterY ? 22f : PitchHeight - 22f;
			float cx = defender.IsHome ? 22f : PitchWidth - 22f;
			BeginSetPiece(SetPieceType.Corner, forHome: carrier.IsHome, new Vector2(cx, cy));
			return;
		}

		if (_rng.Chance(winProb))
		{
			if (defender.IsHome) Stats.HomeTackles++;
			else Stats.AwayTackles++;
			defender.MatchTackles++;

			LastPasser = null;
			BallOwner = defender;
			ShotInFlight = false;
			LastTouchHome = defender.IsHome;
			LastTouchAgent = defender;
			carrier.ActionCooldown = 0.88f;
			defender.ActionCooldown = 0.56f;
			defender.DribbleTime = 0f;

			if (_rng.Chance(0.22f))
				CommentaryLogged?.Invoke($"{MatchMinute}' Clean tackle by {defender.Player.DisplayName}!");
			SoundTriggered?.Invoke(MatchSoundKind.Tackle);
		}
		else
		{
			defender.ActionCooldown = 1.25f;
		}
	}

	private float GetOffsideLineX(bool attackingHome)
	{
		float best = attackingHome ? PitchWidth * 0.5f : PitchWidth * 0.5f;
		float first = attackingHome ? float.MinValue : float.MaxValue;
		float second = first;
		int count = 0;

		foreach (var o in Agents)
		{
			if (o.SentOff || o.IsHome == attackingHome) continue;
			float x = o.Position.X;
			count++;
			if (attackingHome)
			{
				if (x > first) { second = first; first = x; }
				else if (x > second) second = x;
			}
			else
			{
				if (x < first) { second = first; first = x; }
				else if (x < second) second = x;
			}
		}
		if (count < 2) return best;
		return second;
	}

	private bool IsAgentOffside(bool attackingHome, Vector2 receiverPos, Vector2 ballPos)
	{
		bool inOppHalf = attackingHome ? receiverPos.X > PitchWidth * 0.5f + 8f : receiverPos.X < PitchWidth * 0.5f - 8f;
		if (!inOppHalf) return false;
		bool aheadOfBall = attackingHome ? receiverPos.X > ballPos.X + 8f : receiverPos.X < ballPos.X - 8f;
		if (!aheadOfBall) return false;

		float lineX = GetOffsideLineX(attackingHome);
		return attackingHome ? receiverPos.X > lineX + 10f : receiverPos.X < lineX - 10f;
	}

	private void EvaluateOffsideAtPass(MatchAgent passer, MatchAgent intended)
	{
		_offsideFlagActive = false;
		_offsideFlaggedReceiver = null;
		if (intended.SlotRole == PlayerPosition.GK) return;
		if (IsAgentOffside(passer.IsHome, intended.Position, BallPos))
		{
			_offsideFlaggedReceiver = intended;
			_offsideFlagActive = true;
		}
	}

	private void TriggerVarCheck(VarReason reason, bool forHome, MatchAgent? subject, Vector2 spot, bool confirmed)
	{
		Stats.VarChecks++;
		ActiveVarReason = reason;
		ActiveVarForHome = forHome;
		VarTimer = VarDurationSeconds;
		_varSubjectAgent = subject;
		_varSpot = spot;
		_varPendingConfirmed = confirmed;
		BallOwner = null;
		BallVel = Vector2.Zero;
		ShotInFlight = false;
		RecordStoppage(0.85f);
		Phase = MatchPhase.VarCheck;

		string subjName = subject != null ? subject.Player.DisplayName : (forHome ? HomeClubName : AwayClubName);
		string label = reason == VarReason.PossiblePenalty ? "POSSIBLE PENALTY" : "POSSIBLE RED CARD";
		CommentaryLogged?.Invoke($"{MatchMinute}' VAR CHECK: Reviewing {label.ToLower()} ({subjName})...");
		SoundTriggered?.Invoke(MatchSoundKind.Whistle);
		VarCheckStarted?.Invoke(reason, forHome, subjName);
	}

	private void ResolveVarCheck()
	{
		bool overturned = !_varPendingConfirmed;
		if (overturned) Stats.VarOverturns++;

		if (ActiveVarReason == VarReason.PossiblePenalty)
		{
			if (_varPendingConfirmed)
			{
				CommentaryLogged?.Invoke($"{MatchMinute}' VAR: PENALTY CONFIRMED!");
				VarCheckResolved?.Invoke(ActiveVarReason, ActiveVarForHome, "PENALTY CONFIRMED", false);
				BeginPenaltyDuel(ActiveVarForHome, _varSubjectAgent);
			}
			else
			{
				CommentaryLogged?.Invoke($"{MatchMinute}' VAR: NO PENALTY — overturned! Free kick to defending team.");
				VarCheckResolved?.Invoke(ActiveVarReason, ActiveVarForHome, "NO PENALTY — OVERTURNED", true);
				BeginSetPiece(SetPieceType.FreeKick, forHome: !ActiveVarForHome, _varSpot);
			}
		}
		else
		{
			var defender = _varSubjectAgent;
			if (_varPendingConfirmed && defender != null)
			{
				defender.YellowCards = 2;
				defender.SentOff = true;
				if (defender.IsHome) Stats.HomeRedCards++;
				else Stats.AwayRedCards++;
				TimelineEvents.Add(new MatchTimelineEvent
				{
					Minute = MatchMinute,
					Kind = TimelineEventKind.RedCard,
					IsHome = defender.IsHome,
					Label = $"{MatchMinute}' RED CARD (VAR): {defender.Player.DisplayName}"
				});
				PitchCallout?.Invoke(defender.Position + new Vector2(0, -36), "RED CARD!", Color.FromHtml("#EF4444"));
				CommentaryLogged?.Invoke($"{MatchMinute}' VAR: RED CARD CONFIRMED! {defender.Player.DisplayName} is sent off!");
				VarCheckResolved?.Invoke(ActiveVarReason, ActiveVarForHome, "RED CARD CONFIRMED", false);
			}
			else
			{
				CommentaryLogged?.Invoke($"{MatchMinute}' VAR: RED CARD OVERTURNED — yellow card only!");
				VarCheckResolved?.Invoke(ActiveVarReason, ActiveVarForHome, "YELLOW ONLY — OVERTURNED", true);
			}

			bool inDefBox = defender != null && (defender.IsHome
				? _varSpot.X < 140f && Mathf.Abs(_varSpot.Y - GoalCenterY) < 130f
				: _varSpot.X > PitchWidth - 140f && Mathf.Abs(_varSpot.Y - GoalCenterY) < 130f);
			if (inDefBox)
				BeginPenaltyDuel(ActiveVarForHome, null);
			else
				BeginSetPiece(SetPieceType.FreeKick, ActiveVarForHome, _varSpot);
		}
	}

	private void OnFoulCommitted(MatchAgent defender, MatchAgent fouled)
	{
		if (defender.IsHome) Stats.HomeFouls++;
		else Stats.AwayFouls++;
		defender.MatchFouls++;
		RecordStoppage(0.45f);

		defender.ActionCooldown = 1.35f;
		// Real-life booking curve: ~20-34% yellow on first offense; ~14% second yellow (with VAR check!)
		float cardProb = 0.12f + RefereeStrictness * 0.042f;
		if (_rng.Chance(cardProb))
		{
			if (defender.YellowCards == 0)
			{
				defender.YellowCards = 1;
				RecordStoppage(0.35f);
				TimelineEvents.Add(new MatchTimelineEvent
				{
					Minute = MatchMinute,
					Kind = TimelineEventKind.YellowCard,
					IsHome = defender.IsHome,
					Label = $"{FormattedClock} Yellow card: {defender.Player.DisplayName}"
				});
				PitchCallout?.Invoke(defender.Position + new Vector2(0, -34), "YELLOW!", Color.FromHtml("#FACC15"));
				CommentaryLogged?.Invoke($"{MatchMinute}' Yellow card for {defender.Player.DisplayName} ({(defender.IsHome ? HomeClubName : AwayClubName)})!");
			}
			else if (_rng.Chance(0.14f))
			{
				// Dramatic VAR review for borderline second-yellow red cards!
				if (_rng.Chance(0.60f))
				{
					TriggerVarCheck(VarReason.PossibleRedCard, fouled.IsHome, defender, fouled.Position, confirmed: _rng.Chance(0.55f));
					return;
				}
				defender.YellowCards = 2;
				defender.SentOff = true;
				RecordStoppage(0.75f);
				if (defender.IsHome) Stats.HomeRedCards++;
				else Stats.AwayRedCards++;
				TimelineEvents.Add(new MatchTimelineEvent
				{
					Minute = MatchMinute,
					Kind = TimelineEventKind.RedCard,
					IsHome = defender.IsHome,
					Label = $"{FormattedClock} RED CARD: {defender.Player.DisplayName}"
				});
				PitchCallout?.Invoke(defender.Position + new Vector2(0, -36), "RED CARD!", Color.FromHtml("#EF4444"));
				CommentaryLogged?.Invoke($"{MatchMinute}' RED CARD! {defender.Player.DisplayName} is sent off — down a player!");
			}
		}

		// Determine Penalty vs Free Kick (with VAR check on borderline box fouls!)
		bool inDefBox = defender.IsHome
			? fouled.Position.X < 140f && Mathf.Abs(fouled.Position.Y - GoalCenterY) < 130f
			: fouled.Position.X > PitchWidth - 140f && Mathf.Abs(fouled.Position.Y - GoalCenterY) < 130f;

		if (inDefBox)
		{
			if (_rng.Chance(0.52f))
				TriggerVarCheck(VarReason.PossiblePenalty, fouled.IsHome, fouled, fouled.Position, confirmed: _rng.Chance(0.65f));
			else
				BeginPenaltyDuel(attackerIsHome: fouled.IsHome, fouled);
		}
		else
		{
			SoundTriggered?.Invoke(MatchSoundKind.Whistle);
			BeginSetPiece(SetPieceType.FreeKick, fouled.IsHome, fouled.Position);
		}
	}

	public void DebugForceFreeKick(bool forHome, Vector2 spot)
	{
		BallPos = spot;
		BeginSetPiece(SetPieceType.FreeKick, forHome, spot);
	}

	public float DebugGetSetPieceTakerDist() =>
		_setPieceTaker != null ? _setPieceTaker.Position.DistanceTo(SetPieceSpot) : -1f;

	private void BeginSetPiece(SetPieceType type, bool forHome, Vector2 spot)
	{
		Phase = MatchPhase.SetPiece;
		CurrentSetPiece = type;
		SetPieceForHome = forHome;
		SetPieceSpot = spot;
		SetPieceTimer = type switch { SetPieceType.Corner => 1.45f, SetPieceType.FreeKick => 1.75f, SetPieceType.ThrowIn => 1.05f, _ => 0.95f };
		BallOwner = null;
		BallVel = Vector2.Zero;
		BallHeight = 0f;
		BallVz = 0f;
		ShotInFlight = false;
		RecordStoppage(type == SetPieceType.Corner ? 0.40f : type == SetPieceType.FreeKick ? 0.35f : 0.22f);

		_setPieceTargets.Clear();
		var homeLines = ComputeTeamLines(true, HomeTactics, forHome);
		var awayLines = ComputeTeamLines(false, AwayTactics, !forHome);
		foreach (var a in Agents)
		{
			if (a.SentOff) continue;
			if (a.SlotRole == PlayerPosition.GK)
			{
				_setPieceTargets[a] = new Vector2(a.IsHome ? 38f : PitchWidth - 38f, GoalCenterY);
				continue;
			}
			var lines = a.IsHome ? homeLines : awayLines;
			float lx = a.SlotRole switch { PlayerPosition.DEF => lines.defX, PlayerPosition.MID => lines.midX, _ => lines.attX };
			float ly = Mathf.Lerp(58f, PitchHeight - 58f, a.AnchorYRatio);
			_setPieceTargets[a] = new Vector2(Mathf.Clamp(lx, 118f, PitchWidth - 118f), Mathf.Clamp(ly, 48f, PitchHeight - 48f));
		}

		switch (type)
		{
			case SetPieceType.ThrowIn:
				if (forHome) Stats.HomeThrowIns++; else Stats.AwayThrowIns++;
				PitchCallout?.Invoke(spot + new Vector2(0, spot.Y < 80 ? 22 : -30), "THROW-IN", Color.FromHtml("#CBD5E1"));
				break;
			case SetPieceType.Corner:
				if (forHome) Stats.HomeCorners++; else Stats.AwayCorners++;
				PitchCallout?.Invoke(spot + new Vector2(forHome ? -30 : 30, spot.Y < 80 ? 24 : -32), "CORNER!", Color.FromHtml("#FDE68A"));
				CommentaryLogged?.Invoke($"{FormattedClock} Corner kick for {(forHome ? HomeClubName : AwayClubName)}!");
				break;
			case SetPieceType.FreeKick:
				if (forHome) Stats.HomeFreeKicks++; else Stats.AwayFreeKicks++;
				PitchCallout?.Invoke(spot + new Vector2(0, -34), "FREE KICK", Color.FromHtml("#FDE68A"));
				CommentaryLogged?.Invoke($"{FormattedClock} Free kick awarded to {(forHome ? HomeClubName : AwayClubName)}!");
				break;
			case SetPieceType.GoalKick:
				PitchCallout?.Invoke(spot + new Vector2(forHome ? 28 : -28, -32), "GOAL KICK", Color.FromHtml("#CBD5E1"));
				break;
		}

		// GK steps up sometimes for deep defensive free kicks (like real life!)
		float spotOwnX = forHome ? spot.X : PitchWidth - spot.X;
		bool deepDefFk = type == SetPieceType.FreeKick && spotOwnX < 280f;
		bool gkTakesDeepFk = deepDefFk && _rng.Chance(0.45f);

		_setPieceTaker = (type == SetPieceType.GoalKick || gkTakesDeepFk)
			? Agents.FirstOrDefault(a => !a.SentOff && a.IsHome == forHome && a.SlotRole == PlayerPosition.GK)
			: Agents.Where(a => !a.SentOff && a.IsHome == forHome && a.SlotRole != PlayerPosition.GK)
				.OrderBy(a => a.Position.DistanceTo(spot)).FirstOrDefault();

		if (_setPieceTaker != null)
			_setPieceTargets[_setPieceTaker] = spot + new Vector2(forHome ? -10f : 10f, 0f);

		if (type == SetPieceType.FreeKick)
		{
			float dirS = forHome ? 1f : -1f;
			Vector2 oppGoal = new(forHome ? PitchWidth - 18f : 18f, GoalCenterY);
			float distToOppGoal = spot.DistanceTo(oppGoal);
			bool midFk = !deepDefFk && spotOwnX <= 620f;
			bool attFk = spotOwnX > 620f;

			// Zone-aware FREE KICK positioning (like real football!)
			var attTeam = Agents.Where(a => !a.SentOff && a != _setPieceTaker && a.SlotRole != PlayerPosition.GK && a.IsHome == forHome).ToList();
			var defTeam = Agents.Where(a => !a.SentOff && a.SlotRole != PlayerPosition.GK && a.IsHome != forHome).ToList();

			if (deepDefFk)
			{
				// Deep defensive FK: whole attacking team pushes forward smoothly to stretch the pitch & offer options
				foreach (var a in attTeam)
				{
					float pushUp = a.SlotRole switch
					{
						PlayerPosition.DEF => 70f,
						PlayerPosition.MID => 115f,
						_ => 145f
					};
					float targetX = forHome
						? Mathf.Max(a.Position.X + pushUp, spot.X + (a.SlotRole == PlayerPosition.DEF ? 45f : 140f))
						: Mathf.Min(a.Position.X - pushUp, spot.X - (a.SlotRole == PlayerPosition.DEF ? 45f : 140f));
					_setPieceTargets[a] = ClampToPitch(new Vector2(targetX, Mathf.Lerp(58f, PitchHeight - 58f, a.AnchorYRatio)));
				}
			}
			else if (midFk)
			{
				// Midfield FK: attacking team steps UP together (even on DropDeep!), rest-defense behind ball, mids/forwards ahead!
				foreach (var a in attTeam)
				{
					float offsetX = a.SlotRole switch
					{
						PlayerPosition.DEF => -75f,
						PlayerPosition.MID => 95f,
						_ => 185f
					};
					float tx = spot.X + offsetX * dirS;
					float ty = Mathf.Lerp(64f, PitchHeight - 64f, a.AnchorYRatio);
					_setPieceTargets[a] = ClampToPitch(new Vector2(tx, ty));
				}

				// Defending team drops compactly ahead of their own goal (respecting the 10-yard rule)
				foreach (var a in defTeam)
				{
					float defOff = a.SlotRole switch
					{
						PlayerPosition.DEF => 195f,
						PlayerPosition.MID => 115f,
						_ => 75f
					};
					float tx = spot.X + defOff * dirS;
					float ty = Mathf.Lerp(68f, PitchHeight - 68f, a.AnchorYRatio);
					_setPieceTargets[a] = ClampToPitch(new Vector2(tx, ty));
				}
			}
			else if (attFk)
			{
				// Attacking-third FK: load the penalty box edge & far post (3-4 runners) + 1-2 rest defenders back!
				float boxLineX = forHome ? PitchWidth - 142f : 142f;
				float[] runnerYs = { GoalCenterY - 58f, GoalCenterY - 14f, GoalCenterY + 34f, GoalCenterY + 62f };
				var sortedAtt = attTeam.OrderByDescending(a => (int)a.SlotRole).ToList();
				int rIdx = 0;
				foreach (var a in sortedAtt)
				{
					if (a.SlotRole == PlayerPosition.DEF && rIdx >= 3)
					{
						// Rest defense near halfway line
						_setPieceTargets[a] = ClampToPitch(new Vector2(PitchWidth * 0.5f - 55f * dirS, Mathf.Lerp(150f, PitchHeight - 150f, a.AnchorYRatio)));
					}
					else if (rIdx < 4)
					{
						float rx = boxLineX + (rIdx % 2 == 0 ? 18f : -14f) * dirS;
						_setPieceTargets[a] = ClampToPitch(new Vector2(rx, runnerYs[rIdx]));
						rIdx++;
					}
					else
					{
						_setPieceTargets[a] = ClampToPitch(new Vector2(PitchWidth * 0.5f + 20f * dirS, Mathf.Lerp(140f, PitchHeight - 140f, a.AnchorYRatio)));
					}
				}

				// Defending team tracks the box line (compact, clear of the ball)
				foreach (var a in defTeam)
				{
					float tx = a.SlotRole == PlayerPosition.DEF
						? (forHome ? PitchWidth - 102f : 102f)
						: a.SlotRole == PlayerPosition.MID
							? (forHome ? PitchWidth - 180f : 180f)
							: PitchWidth * 0.5f + 40f * dirS;
					_setPieceTargets[a] = ClampToPitch(new Vector2(tx, Mathf.Lerp(78f, PitchHeight - 78f, a.AnchorYRatio)));
				}
			}

			// Real-football 10-yard respect rule: push all defenders outside the wall >= 70px away from the ball
			var wallSet = new HashSet<MatchAgent>();
			if (distToOppGoal < 340f)
			{
				Vector2 toGoal = (oppGoal - spot).Normalized();
				Vector2 perp = new(-toGoal.Y, toGoal.X);
				var wall = defTeam.OrderBy(a => a.Position.DistanceTo(spot)).Take(2).ToList();
				for (int i = 0; i < wall.Count; i++)
				{
					wallSet.Add(wall[i]);
					_setPieceTargets[wall[i]] = ClampToPitch(spot + toGoal * 64f + perp * (i == 0 ? -12f : 12f));
				}
			}

			foreach (var d in defTeam)
			{
				if (wallSet.Contains(d)) continue;
				Vector2 tgt = _setPieceTargets[d];
				Vector2 away = tgt - spot;
				if (away.Length() < 74f)
				{
					Vector2 pushDir = away.Length() > 1f ? away.Normalized() : new Vector2(dirS, 0f);
					_setPieceTargets[d] = ClampToPitch(spot + pushDir * 78f);
				}
			}
		}
		else if (type == SetPieceType.Corner)
		{
			float boxX = forHome ? PitchWidth - 108f : 108f;
			var boxRunners = Agents.Where(a => !a.SentOff && a != _setPieceTaker && a.SlotRole != PlayerPosition.GK && (a.SlotRole == PlayerPosition.ATT || a.IsHome != forHome))
				.OrderBy(a => a.Position.DistanceTo(new Vector2(boxX, GoalCenterY))).Take(4).ToList();
			for (int i = 0; i < boxRunners.Count; i++)
				_setPieceTargets[boxRunners[i]] = new Vector2(boxX + _rng.NextRange(-26f, 26f), GoalCenterY + _rng.NextRange(-58f, 58f));
		}
	}

	private void ExecuteSetPiece()
	{
		var taker = _setPieceTaker ?? Agents.FirstOrDefault(a => !a.SentOff && a.IsHome == SetPieceForHome);
		if (taker == null)
		{
			Phase = _halfTimeTriggered ? MatchPhase.SecondHalf : MatchPhase.FirstHalf;
			CurrentSetPiece = SetPieceType.None;
			return;
		}

		bool forHome = SetPieceForHome;
		var tactics = forHome ? HomeTactics : AwayTactics;
		Phase = _halfTimeTriggered ? MatchPhase.SecondHalf : MatchPhase.FirstHalf;
		var type = CurrentSetPiece;
		CurrentSetPiece = SetPieceType.None;

		if (type == SetPieceType.ThrowIn)
		{
			var tm = Agents.Where(a => !a.SentOff && a.IsHome == forHome && a != taker && a.SlotRole != PlayerPosition.GK)
				.OrderBy(a => a.Position.DistanceTo(SetPieceSpot)).FirstOrDefault();
			Vector2 aim = tm != null ? ClampBallToPlayfield(tm.Position) : new Vector2(PitchWidth * 0.5f, GoalCenterY);
			LaunchLoftedBall(taker, aim, 0.08f, 92f, null);
		}
		else if (type == SetPieceType.Corner)
		{
			Vector2 boxTarget = new(forHome ? PitchWidth - 96f : 96f, GoalCenterY + _rng.NextRange(-46f, 46f));
			LaunchLoftedBall(taker, boxTarget, 0.09f, 138f, "CROSS!");
			CommentaryLogged?.Invoke($"{MatchMinute}' {taker.Player.DisplayName} whips the corner into the box!");
		}
		else if (type == SetPieceType.FreeKick)
		{
			Vector2 oppGoal = new(forHome ? PitchWidth - 18f : 18f, GoalCenterY);
			float dist = SetPieceSpot.DistanceTo(oppGoal);
			float dirSign = forHome ? 1f : -1f;
			var mates = Agents.Where(a => !a.SentOff && a.IsHome == forHome && a != taker).ToList();

			if (dist < 320f)
			{
				// Attacking-third free kick: mostly direct curling strike, sometimes clever lay-off!
				if (_rng.Chance(0.75f))
				{
					Vector2 corner = new(oppGoal.X, GoalCenterY + _rng.NextRange(-GoalHalfWidth * 0.95f, GoalHalfWidth * 0.95f));
					TakeShot(taker, corner, 1.08f, underPressure: false);
					BallVz = 98f;
				}
				else
				{
					var layOff = mates.Where(a => a.SlotRole != PlayerPosition.GK)
						.OrderBy(a => a.Position.DistanceTo(SetPieceSpot)).FirstOrDefault();
					if (layOff != null)
						PlayGroundPass(taker, layOff, 0.04f, "SHORT FK");
					else
					{
						Vector2 corner = new(oppGoal.X, GoalCenterY + _rng.NextRange(-GoalHalfWidth * 0.9f, GoalHalfWidth * 0.9f));
						TakeShot(taker, corner, 1.08f, underPressure: false);
					}
				}
			}
			else
			{
				// Defensive / Midfield free kick variations (Short, Back pass to GK/CB, Wide switch, or Targeted Long Ball!)
				float roll = _rng.NextRange(0f, 1f);
				if (tactics.Style == PlayStyle.PassingGame) roll -= 0.14f;
				else if (tactics.Style == PlayStyle.LongBall) roll += 0.25f;

				var gkMate = mates.FirstOrDefault(a => a.SlotRole == PlayerPosition.GK);
				var nearMate = mates.Where(a => a.SlotRole != PlayerPosition.GK)
					.OrderBy(a => a.Position.DistanceTo(SetPieceSpot)).FirstOrDefault();
				var wideMate = mates.Where(a => a.SlotRole != PlayerPosition.GK && Mathf.Abs(a.Position.Y - SetPieceSpot.Y) > 95f)
					.OrderBy(a => a.Position.DistanceTo(SetPieceSpot)).FirstOrDefault();
				var forwardMate = mates.Where(a => a.SlotRole == PlayerPosition.ATT || (a.Position.X - SetPieceSpot.X) * dirSign > 120f)
					.OrderByDescending(a => (a.Position.X - SetPieceSpot.X) * dirSign).FirstOrDefault();

				if (roll < 0.42f && nearMate != null)
				{
					PlayGroundPass(taker, nearMate, 0.04f, "SHORT FK");
					CommentaryLogged?.Invoke($"{FormattedClock} {taker.Player.DisplayName} takes it short to {nearMate.Player.DisplayName.Split(' ')[^1]}.");
				}
				else if (roll < 0.62f && gkMate != null && taker != gkMate && taker.Position.DistanceTo(gkMate.Position) < 340f)
				{
					Stats.DefToGkPasses++;
					PlayGroundPass(taker, gkMate, 0.03f, "BACK PASS");
					CommentaryLogged?.Invoke($"{FormattedClock} {taker.Player.DisplayName} resets back to the keeper.");
				}
				else if (roll < 0.80f && wideMate != null)
				{
					PlayGroundPass(taker, wideMate, 0.05f, "WIDE FK");
					CommentaryLogged?.Invoke($"{FormattedClock} {taker.Player.DisplayName} spreads the free kick wide!");
				}
				else if (forwardMate != null)
				{
					Vector2 targetPos = ClampBallToPlayfield(forwardMate.Position + new Vector2(45f * dirSign, 0f));
					LaunchLoftedBall(taker, targetPos, 0.08f, 132f, "LONG FK");
					CommentaryLogged?.Invoke($"{FormattedClock} {taker.Player.DisplayName} picks out {forwardMate.Player.DisplayName.Split(' ')[^1]} long!");
				}
				else if (nearMate != null)
				{
					PlayGroundPass(taker, nearMate, 0.04f, "SHORT FK");
				}
			}
		}
		else if (type == SetPieceType.GoalKick)
		{
			var gkStyleKick = GetTeamKeeperStyle(forHome);
			float gkLoftChance = gkStyleKick switch
			{
				KeeperStyle.ShotStopper => tactics.Style == PlayStyle.LongBall ? 0.62f : 0.34f,
				KeeperStyle.BallPlaying => tactics.Style == PlayStyle.LongBall ? 0.18f : 0.04f,
				KeeperStyle.SweeperKeeper => tactics.Style == PlayStyle.LongBall ? 0.38f : 0.10f,
				_ => tactics.Style == PlayStyle.LongBall ? 0.48f : 0.14f
			};
			PassToBestTeammate(taker, tactics, 1.0f, forceLoft: _rng.Chance(gkLoftChance));
		}
	}

	private void PlayGroundPass(MatchAgent passer, MatchAgent receiver, float scatter, string? callout)
	{
		Vector2 aim = ClampBallToPlayfield(receiver.Position + receiver.Velocity * 0.22f);
		Vector2 dir = (aim - passer.Position).Normalized().Rotated(_rng.NextRange(-scatter, scatter));
		float dist = passer.Position.DistanceTo(aim);

		BallOwner = null;
		ShotInFlight = false;
		BallHeight = 0f;
		BallVz = 0f;
		BallVel = dir * Mathf.Clamp(330f + dist * 0.72f, 340f, 560f);
		LastPasser = passer;
		LastTouchAgent = passer;
		LastTouchHome = passer.IsHome;
		passer.ActionCooldown = 0.45f;
		passer.KickAnimTimer = 0.22f;
		passer.DribbleTime = 0f;
		if (passer.IsHome) Stats.HomePasses++; else Stats.AwayPasses++;
		passer.MatchPasses++;

		if (!string.IsNullOrEmpty(callout))
			PitchCallout?.Invoke(passer.Position + new Vector2(0, -34), callout, Color.FromHtml("#A7F3D0"));
		SoundTriggered?.Invoke(MatchSoundKind.Pass);
	}

	private void BeginPenaltyDuel(bool attackerIsHome, MatchAgent? shooterHint)
	{
		if (attackerIsHome) Stats.HomePenalties++;
		else Stats.AwayPenalties++;

		PenaltyAttackerHome = attackerIsHome;
		PenaltyTimer = PenaltyDecisionSeconds;
		_penaltyAimChoice = null;
		_penaltyDiveChoice = null;

		_penaltyShooter = shooterHint != null && !shooterHint.SentOff && shooterHint.SlotRole != PlayerPosition.GK
			? shooterHint
			: Agents.Where(a => !a.SentOff && a.IsHome == attackerIsHome && a.SlotRole != PlayerPosition.GK)
				.OrderByDescending(a => a.Player.Shooting).FirstOrDefault();

		_penaltyGk = Agents.FirstOrDefault(a => !a.SentOff && a.IsHome != attackerIsHome && a.SlotRole == PlayerPosition.GK)
			?? Agents.FirstOrDefault(a => !a.SentOff && a.IsHome != attackerIsHome);

		Vector2 spot = new(attackerIsHome ? PitchWidth - 102f : 102f, GoalCenterY);
		BallOwner = null;
		BallVel = Vector2.Zero;
		BallHeight = 0f;
		BallVz = 0f;
		BallPos = spot;

		if (_penaltyShooter != null) _penaltyShooter.Position = spot + new Vector2(attackerIsHome ? -18f : 18f, 0f);
		if (_penaltyGk != null) _penaltyGk.Position = new Vector2(attackerIsHome ? PitchWidth - 28f : 28f, GoalCenterY);

		// Clear everyone else outside the box
		foreach (var a in Agents)
		{
			if (a.SentOff || a == _penaltyShooter || a == _penaltyGk) continue;
			float x = attackerIsHome ? Mathf.Min(a.Position.X, PitchWidth - 175f) : Mathf.Max(a.Position.X, 175f);
			a.Position = new Vector2(x, a.Position.Y);
		}

		// AI side commits deterministically right away (in online PvP, waits for opponent packet!)
		if (!attackerIsHome) _penaltyAimChoice = (PenaltyZone)_rng.NextInt(0, 3);
		else _penaltyDiveChoice = (PenaltyZone)_rng.NextInt(0, 3);

		Phase = MatchPhase.PenaltyDuel;
		RecordStoppage(0.85f);
		PitchCallout?.Invoke(spot + new Vector2(0, -38), "PENALTY!", Color.FromHtml("#FACC15"));
		CommentaryLogged?.Invoke($"{MatchMinute}' PENALTY awarded to {(attackerIsHome ? HomeClubName : AwayClubName)}!");
		PenaltyDuelStarted?.Invoke(attackerIsHome, _penaltyShooter, _penaltyGk);
	}

	private void ResolvePenaltyDuel()
	{
		var aim = _penaltyAimChoice ?? (PenaltyZone)_rng.NextInt(0, 3);
		var dive = _penaltyDiveChoice ?? (PenaltyZone)_rng.NextInt(0, 3);

		float goalX = PenaltyAttackerHome ? PitchWidth - 8f : 8f;
		float targetY = aim switch
		{
			PenaltyZone.Left => GoalCenterY - GoalHalfWidth * 0.72f,
			PenaltyZone.Right => GoalCenterY + GoalHalfWidth * 0.72f,
			_ => GoalCenterY
		};
		float diveY = dive switch
		{
			PenaltyZone.Left => GoalCenterY - GoalHalfWidth * 0.70f,
			PenaltyZone.Right => GoalCenterY + GoalHalfWidth * 0.70f,
			_ => GoalCenterY
		};
		if (_penaltyGk != null)
			_penaltyGk.Position = new Vector2(PenaltyAttackerHome ? PitchWidth - 28f : 28f, diveY);

		float sho = _penaltyShooter?.EffectiveStat(_penaltyShooter.Player.Shooting) ?? 70f;
		float gk = _penaltyGk != null ? _penaltyGk.EffectiveStat(_penaltyGk.Player.Reflexes) : 68f;
		bool missedWide = _rng.Chance(Mathf.Lerp(0.14f, 0.04f, sho / 100f));

		if (PenaltyAttackerHome) Stats.HomeShots++; else Stats.AwayShots++;
		if (_penaltyShooter != null) _penaltyShooter.MatchShots++;

		if (missedWide)
		{
			PenaltyResolved?.Invoke(PenaltyAttackerHome, aim, dive, "WIDE");
			PenaltyDuelEnded?.Invoke();
			PitchCallout?.Invoke(new Vector2(goalX + (PenaltyAttackerHome ? -48 : 48), targetY), "WIDE!", Color.FromHtml("#E2E8F0"));
			CommentaryLogged?.Invoke($"{MatchMinute}' Penalty blasted wide!");
			Phase = _halfTimeTriggered ? MatchPhase.SecondHalf : MatchPhase.FirstHalf;
			if (_penaltyGk != null) { BallOwner = _penaltyGk; LastTouchHome = !PenaltyAttackerHome; _penaltyGk.ActionCooldown = 0.25f; }
			return;
		}

		bool saved = aim == dive && _rng.Chance(Mathf.Clamp(0.68f + (gk - sho) * 0.008f, 0.42f, 0.88f));
		if (saved)
		{
			if (_penaltyShooter != null) _penaltyShooter.MatchShotsOnTarget++;
			if (_penaltyGk != null)
			{
				_penaltyGk.MatchSaves++;
				if (_penaltyGk.IsHome) Stats.HomeSaves++; else Stats.AwaySaves++;
				SaveMade?.Invoke(_penaltyGk.IsHome, _penaltyGk);
				BallOwner = _penaltyGk;
				LastTouchHome = _penaltyGk.IsHome;
				_penaltyGk.ActionCooldown = 0.3f;
			}
			PenaltyResolved?.Invoke(PenaltyAttackerHome, aim, dive, "SAVED");
			PenaltyDuelEnded?.Invoke();
			PitchCallout?.Invoke(new Vector2(goalX + (PenaltyAttackerHome ? -48 : 48), diveY), "SAVED!", Color.FromHtml("#67E8F9"));
			CommentaryLogged?.Invoke($"{MatchMinute}' BRILLIANT PENALTY SAVE by {_penaltyGk?.Player.DisplayName ?? "the keeper"}!");
			Phase = _halfTimeTriggered ? MatchPhase.SecondHalf : MatchPhase.FirstHalf;
		}
		else
		{
			if (_penaltyShooter != null) _penaltyShooter.MatchShotsOnTarget++;
			PenaltyResolved?.Invoke(PenaltyAttackerHome, aim, dive, "GOAL");
			PenaltyDuelEnded?.Invoke();
			LastTouchAgent = _penaltyShooter;
			LastTouchHome = PenaltyAttackerHome;
			LastPasser = null;
			BallPos = new Vector2(goalX, targetY);
			OnGoal(PenaltyAttackerHome);
		}
	}

	private void TryClaimLooseBall(MatchAgent a, float bonus)
	{
		if (ShotInFlight && a.SlotRole == PlayerPosition.GK && a.IsHome != LastTouchHome)
		{
			float gkRating = (a.EffectiveStat(a.Player.Reflexes) * 0.35f +
				a.EffectiveStat(a.Player.Diving) * 0.30f +
				a.EffectiveStat(a.Player.Positioning) * 0.20f +
				a.EffectiveStat(a.Player.Handling) * 0.15f) * bonus;

			float shooterSho = LastTouchAgent != null ? LastTouchAgent.EffectiveStat(LastTouchAgent.Player.Shooting) : 68f;
			float diff = gkRating - shooterSho;
			var gkStyle = GetTeamKeeperStyle(a.IsHome);
			float gkLineDist = a.IsHome ? a.Position.X : PitchWidth - a.Position.X;
			float styleSaveMod = gkStyle == KeeperStyle.ShotStopper ? 0.05f
				: (gkStyle == KeeperStyle.SweeperKeeper && gkLineDist > 56f ? -0.04f : 0f);
			float saveProb = Mathf.Clamp(0.82f + diff * 0.0055f + styleSaveMod, 0.56f, 0.95f);
			if (_rng.Chance(saveProb))
			{
				if (a.IsHome) Stats.HomeSaves++; else Stats.AwaySaves++;
				a.MatchSaves++;
				if (LastTouchAgent != null) LastTouchAgent.MatchShotsOnTarget++;
				if (LastTouchHome) Stats.HomeShotsOnTarget++; else Stats.AwayShotsOnTarget++;
				ShotInFlight = false;
				LastPasser = null;
				LastTouchHome = a.IsHome;
				LastTouchAgent = a;
				a.ActionCooldown = 0.45f;
				a.DribbleTime = 0f;
				SaveMade?.Invoke(a.IsHome, a);

				// Iteration 7: Real-life parried rebounds (~32% of stops push laterally for corners or dramatic tap-ins!)
				bool parry = BallVel.Length() > 480f && _rng.Chance(0.32f);
				if (parry)
				{
					float outDirX = a.IsHome ? 1f : -1f;
					float pushWideY = BallPos.Y >= GoalCenterY ? 1f : -1f;
					if (_rng.Chance(0.46f))
					{
						// Tipped round the post -> Corner kick!
						float cy = pushWideY > 0 ? PitchHeight - 22f : 22f;
						float cx = a.IsHome ? 22f : PitchWidth - 22f;
						PitchCallout?.Invoke(a.Position + new Vector2(0, -36), "TIPPED WIDE!", Color.FromHtml("#67E8F9"));
						CommentaryLogged?.Invoke($"{FormattedClock} {a.Player.DisplayName} tips it round the post — corner!");
						SoundTriggered?.Invoke(MatchSoundKind.Parry);
						BeginSetPiece(SetPieceType.Corner, forHome: !a.IsHome, new Vector2(cx, cy));
						return;
					}
					// Parried into the danger zone for a rebound chance!
					BallOwner = null;
					BallVel = new Vector2(outDirX * _rng.NextRange(180f, 290f), pushWideY * _rng.NextRange(110f, 210f));
					BallHeight = 3f;
					BallVz = 62f;
					PitchCallout?.Invoke(a.Position + new Vector2(0, -36), "PARRIED!", Color.FromHtml("#67E8F9"));
					CommentaryLogged?.Invoke($"{FormattedClock} Parried by {a.Player.DisplayName} — loose in the box!");
					SoundTriggered?.Invoke(MatchSoundKind.Parry);
					return;
				}

				BallOwner = a;
				BallHeight = 0f;
				BallVz = 0f;
				PitchCallout?.Invoke(a.Position + new Vector2(0, -36), "SAVED!", Color.FromHtml("#67E8F9"));
				CommentaryLogged?.Invoke($"{MatchMinute}' Great save by {a.Player.DisplayName}!");
				SoundTriggered?.Invoke(MatchSoundKind.Save);
			}
			else
			{
				a.ActionCooldown = 0.55f;
			}
			return;
		}

		if (LastTouchHome != a.IsHome)
		{
			if (ShotInFlight)
			{
				if (_rng.Chance(0.58f))
				{
					ShotInFlight = false;
					if (a.IsHome) Stats.HomeInterceptions++; else Stats.AwayInterceptions++;
					a.MatchInterceptions++;
					// Deflected behind the defending endline -> real Corner Kick!
					bool nearOwnEndline = a.IsHome ? a.Position.X < 160f : a.Position.X > PitchWidth - 160f;
					if (nearOwnEndline && _rng.Chance(0.45f))
					{
						float cy = a.Position.Y < GoalCenterY ? 22f : PitchHeight - 22f;
						float cx = a.IsHome ? 22f : PitchWidth - 22f;
						PitchCallout?.Invoke(a.Position + new Vector2(0, -32), "BLOCKED!", Color.FromHtml("#CBD5E1"));
						CommentaryLogged?.Invoke($"{FormattedClock} Shot deflected behind by {a.Player.DisplayName} — corner!");
						BeginSetPiece(SetPieceType.Corner, forHome: !a.IsHome, new Vector2(cx, cy));
						return;
					}
					BallVel = new Vector2(-BallVel.X * 0.45f, BallVel.Y * 0.5f + _rng.NextRange(-90f, 90f));
					BallVz = 55f;
					a.ActionCooldown = 0.35f;
					PitchCallout?.Invoke(a.Position + new Vector2(0, -32), "BLOCKED!", Color.FromHtml("#CBD5E1"));
					CommentaryLogged?.Invoke($"{FormattedClock} Shot blocked by {a.Player.DisplayName}!");
					return;
				}
			}
			else
			{
				if (a.IsHome) Stats.HomeInterceptions++; else Stats.AwayInterceptions++;
				a.MatchInterceptions++;
				if (_rng.Chance(0.16f))
					CommentaryLogged?.Invoke($"{FormattedClock} Intercepted by {a.Player.DisplayName}!");
			}
			LastPasser = null;
		}

		// Enforce OFFSIDE when the flagged attacking receiver touches the ball before any defender!
		if (_offsideFlagActive && !ShotInFlight && LastTouchHome == a.IsHome && a == _offsideFlaggedReceiver)
		{
			_offsideFlagActive = false;
			_offsideFlaggedReceiver = null;
			if (a.IsHome) Stats.HomeOffsides++;
			else Stats.AwayOffsides++;
			SoundTriggered?.Invoke(MatchSoundKind.Whistle);
			PitchCallout?.Invoke(a.Position + new Vector2(0, -34), "OFFSIDE!", Color.FromHtml("#FBBF24"));
			CommentaryLogged?.Invoke($"{MatchMinute}' OFFSIDE! Flag raised against {a.Player.DisplayName} — free kick.");
			BeginSetPiece(SetPieceType.FreeKick, forHome: !a.IsHome, ClampToPitch(a.Position));
			return;
		}
		// Any opponent touch or safe teammate touch clears the pending offside flag
		if (LastTouchHome != a.IsHome || a != _offsideFlaggedReceiver)
		{
			_offsideFlagActive = false;
			_offsideFlaggedReceiver = null;
		}

		BallOwner = a;
		ShotInFlight = false;
		BallHeight = 0f;
		BallVz = 0f;
		LastTouchHome = a.IsHome;
		LastTouchAgent = a;
		a.ActionCooldown = 0.20f;
		a.DribbleTime = 0f;
	}

	private void UpdateBall(float dt)
	{
		if (BallOwner != null)
			return;

		// 2.5D vertical arc physics (lofted long balls, throw-ins, corners, free kicks!)
		if (BallHeight > 0f || BallVz != 0f)
		{
			BallVz -= BallGravity * dt;
			BallHeight += BallVz * dt;
			if (BallHeight <= 0f)
			{
				BallHeight = 0f;
				if (Mathf.Abs(BallVz) > 45f)
					BallVz = -BallVz * 0.40f; // Crisp turf bounce!
				else
					BallVz = 0f;
			}
		}

		BallPos += BallVel * dt;
		float drag = BallHeight > 4f ? 0.72f : 0.48f;
		BallVel *= Mathf.Pow(drag, dt);

		bool inGoalY = Mathf.Abs(BallPos.Y - GoalCenterY) <= GoalHalfWidth;
		bool hitPost = Mathf.Abs(Mathf.Abs(BallPos.Y - GoalCenterY) - GoalHalfWidth) <= 9f;

		if (BallPos.X >= PitchWidth - PlayMarginX && inGoalY)
		{
			OnGoal(homeScored: true);
			return;
		}
		if (BallPos.X <= PlayMarginX && inGoalY)
		{
			OnGoal(homeScored: false);
			return;
		}

		// Left / Right endline: Post clang, Corner (if defender touched last), or Goal Kick (if attacker fired wide!)
		if (BallPos.X < PlayMarginX)
		{
			if (ShotInFlight && hitPost)
			{
				PitchCallout?.Invoke(new Vector2(40, BallPos.Y), "POST!", Color.FromHtml("#FBBF24"));
				CommentaryLogged?.Invoke($"{MatchMinute}' OFF THE POST!");
				SoundTriggered?.Invoke(MatchSoundKind.PostClang);
				BallPos = new Vector2(PlayMarginX + 3f, BallPos.Y);
				BallVel = new Vector2(Mathf.Max(220f, Mathf.Abs(BallVel.X) * 0.72f), BallVel.Y + _rng.NextRange(-80f, 80f));
				ShotInFlight = false;
			}
			else if (!LastTouchHome)
			{
				// Away fired wide -> Home Goal Kick
				if (ShotInFlight) { CommentaryLogged?.Invoke($"{MatchMinute}' Shot goes wide!"); SoundTriggered?.Invoke(MatchSoundKind.WideMiss); }
				BeginSetPiece(SetPieceType.GoalKick, forHome: true, new Vector2(54f, GoalCenterY + _rng.NextRange(-30f, 30f)));
			}
			else
			{
				// Home knocked over own endline -> Away Corner!
				float cy = BallPos.Y < GoalCenterY ? 22f : PitchHeight - 22f;
				BeginSetPiece(SetPieceType.Corner, forHome: false, new Vector2(22f, cy));
			}
			return;
		}
		if (BallPos.X > PitchWidth - PlayMarginX)
		{
			if (ShotInFlight && hitPost)
			{
				PitchCallout?.Invoke(new Vector2(PitchWidth - 56, BallPos.Y), "POST!", Color.FromHtml("#FBBF24"));
				CommentaryLogged?.Invoke($"{MatchMinute}' OFF THE POST!");
				SoundTriggered?.Invoke(MatchSoundKind.PostClang);
				BallPos = new Vector2(PitchWidth - PlayMarginX - 3f, BallPos.Y);
				BallVel = new Vector2(-Mathf.Max(220f, Mathf.Abs(BallVel.X) * 0.72f), BallVel.Y + _rng.NextRange(-80f, 80f));
				ShotInFlight = false;
			}
			else if (LastTouchHome)
			{
				if (ShotInFlight) { CommentaryLogged?.Invoke($"{MatchMinute}' Shot goes wide!"); SoundTriggered?.Invoke(MatchSoundKind.WideMiss); }
				BeginSetPiece(SetPieceType.GoalKick, forHome: false, new Vector2(PitchWidth - 54f, GoalCenterY + _rng.NextRange(-30f, 30f)));
			}
			else
			{
				float cy = BallPos.Y < GoalCenterY ? 22f : PitchHeight - 22f;
				BeginSetPiece(SetPieceType.Corner, forHome: true, new Vector2(PitchWidth - 22f, cy));
			}
			return;
		}

		// Top / Bottom touchline: real THROW-IN to the opposite team!
		if (BallPos.Y < PlayMarginY || BallPos.Y > PitchHeight - PlayMarginY)
		{
			float throwY = BallPos.Y < PlayMarginY ? PlayMarginY + 2f : PitchHeight - PlayMarginY - 2f;
			float throwX = Mathf.Clamp(BallPos.X, 60f, PitchWidth - 60f);
			BeginSetPiece(SetPieceType.ThrowIn, forHome: !LastTouchHome, new Vector2(throwX, throwY));
		}
	}

	private void UpdateAwayAiTactics()
	{
		int min = MatchMinute;
		int diff = Stats.AwayGoals - Stats.HomeGoals; // < 0 means Away trailing
		if (min >= 56 && !_awayStyleSwitchDone && diff < 0 && Stats.AwayShots + 2 <= Stats.HomeShots)
		{
			_awayStyleSwitchDone = true;
			AwayTactics.Style = AwayTactics.Style == PlayStyle.CounterAttack ? PlayStyle.WingPlay : PlayStyle.CounterAttack;
			CommentaryLogged?.Invoke($"{min}' {AwayClubName} adapt tactics -> {AwayTactics.Style}!");
		}
		if (min >= 68 && !_awayLateShiftDone && diff < 0)
		{
			_awayLateShiftDone = true;
			QueueCommand(new MatchCommand { IsHome = false, Type = MatchCommandType.SetMentality, IntValue = 82 });
		}
		if (min >= 78 && !_awayDesperatePressDone && diff < 0)
		{
			_awayDesperatePressDone = true;
			QueueCommand(new MatchCommand { IsHome = false, Type = MatchCommandType.SetPressing, IntValue = 85 });
		}
		if (min >= 80 && !_awayProtectLeadDone && diff == 1)
		{
			_awayProtectLeadDone = true;
			QueueCommand(new MatchCommand { IsHome = false, Type = MatchCommandType.SetMentality, IntValue = 32 });
		}

		// Away AI fatigue substitutions (fresh bench legs around 60', 70', 78'!)
		if (min >= 60 && !_awaySub1Done) { _awaySub1Done = true; TryQueueAwaySub(); }
		if (min >= 70 && !_awaySub2Done) { _awaySub2Done = true; TryQueueAwaySub(); }
		if (min >= 78 && !_awaySub3Done) { _awaySub3Done = true; TryQueueAwaySub(); }
	}

	private void TryQueueAwaySub()
	{
		if (AwaySubsUsed >= MaxSubsPerMatch || AwayBench.Count == 0) return;
		var tired = Agents
			.Where(a => !a.IsHome && !a.SentOff && a.SlotRole != PlayerPosition.GK && a.Stamina < 82f)
			.OrderBy(a => a.Stamina)
			.FirstOrDefault();
		if (tired == null) return;
		var fresh = AwayBench
			.OrderByDescending(p => SquadManager.GetRoleFitMultiplier(p.Position, tired.SlotRole))
			.ThenByDescending(p => p.Overall)
			.FirstOrDefault();
		if (fresh == null) return;
		QueueCommand(new MatchCommand { IsHome = false, Type = MatchCommandType.Substitute, OutPlayerId = tired.Player.PlayerId, InPlayerId = fresh.PlayerId });
	}

	private void OnGoal(bool homeScored)
	{
		if (homeScored) { Stats.HomeGoals++; Stats.HomeShotsOnTarget++; }
		else { Stats.AwayGoals++; Stats.AwayShotsOnTarget++; }

		MatchAgent scorer = (LastTouchAgent != null && !LastTouchAgent.SentOff && LastTouchAgent.IsHome == homeScored)
			? LastTouchAgent
			: Agents.Where(a => !a.SentOff && a.IsHome == homeScored && a.SlotRole != PlayerPosition.GK)
				.OrderBy(a => a.Position.DistanceTo(BallPos)).FirstOrDefault() ?? Agents[0];

		MatchAgent? assister = (LastPasser != null && LastPasser.IsHome == homeScored && LastPasser != scorer)
			? LastPasser
			: null;

		scorer.MatchGoals++;
		scorer.MatchShotsOnTarget++;
		if (assister != null) assister.MatchAssists++;
		RecordStoppage(0.85f);
		foreach (var a in Agents)
		{
			if (!a.SentOff && a.IsHome != homeScored && (a.SlotRole == PlayerPosition.GK || a.SlotRole == PlayerPosition.DEF))
				a.MatchGoalsConceded++;
		}

		string club = homeScored ? HomeClubName : AwayClubName;
		string assistText = assister != null ? $" (ast. {assister.Player.DisplayName.Split(' ')[^1]})" : "";
		string prefix = Phase == MatchPhase.PenaltyDuel ? $"{MatchMinute}'" : FormattedClock;
		TimelineEvents.Add(new MatchTimelineEvent
		{
			Minute = MatchMinute,
			Kind = TimelineEventKind.Goal,
			IsHome = homeScored,
			Label = $"{prefix} GOAL! {scorer.Player.DisplayName}{assistText}"
		});
		CommentaryLogged?.Invoke($"{prefix} GOAL! {scorer.Player.DisplayName}{assistText} scores for {club}! ({Stats.HomeGoals}-{Stats.AwayGoals})");

		LastGoalHome = homeScored;
		BallOwner = null;
		ShotInFlight = false;
		BallHeight = 0f;
		BallVz = 0f;
		BallPos = new Vector2(homeScored ? PitchWidth - 8f : 8f, Mathf.Clamp(BallPos.Y, GoalCenterY - GoalHalfWidth + 8f, GoalCenterY + GoalHalfWidth - 8f));
		GoalCelebrationTimer = GoalCelebrationSeconds;
		Phase = MatchPhase.GoalCelebration;

		// Snapshot lightweight 3.2s ring buffer for instant slow-motion Goal Replay
		LastGoalReplayFrames.Clear();
		foreach (var rf in _replayRing)
			LastGoalReplayFrames.Add(rf);

		GoalScored?.Invoke(homeScored, scorer, assister);
	}

	private void ResetKickoff(bool homeStarts, float freezeDuration = 0.65f)
	{
		BallPos = new Vector2(PitchWidth * 0.5f, PitchHeight * 0.5f);
		BallVel = Vector2.Zero;
		BallHeight = 0f;
		BallVz = 0f;
		BallTrail.Clear();
		ShotInFlight = false;
		LastPasser = null;
		CurrentSetPiece = SetPieceType.None;
		_looseBallStuckTimer = 0f;
		_offsideFlagActive = false;
		_offsideFlaggedReceiver = null;
		_replayRing.Clear();
		_kickoffFreezeTimer = freezeDuration;

		foreach (var a in Agents)
		{
			if (a.SentOff) continue;
			float safeX = a.IsHome
				? Mathf.Min(GetBaseLineX(a.SlotRole, true), PitchWidth * 0.44f)
				: Mathf.Max(GetBaseLineX(a.SlotRole, false), PitchWidth * 0.56f);
			a.Position = new Vector2(safeX, Mathf.Lerp(64f, PitchHeight - 64f, a.AnchorYRatio));
			a.Velocity = Vector2.Zero;
			a.ActionCooldown = 0.25f;
			a.DribbleTime = 0f;
		}

		BallOwner = Agents
			.Where(a => !a.SentOff && a.IsHome == homeStarts && a.SlotRole != PlayerPosition.GK)
			.OrderBy(a => a.Position.DistanceTo(BallPos)).FirstOrDefault();

		if (BallOwner != null)
		{
			BallOwner.Position = BallPos + new Vector2(homeStarts ? -14f : 14f, 0f);
			LastTouchHome = homeStarts;
			LastTouchAgent = BallOwner;
		}
	}

	private MatchAgent? FindNearestOutfield(bool isHome, Vector2 point, MatchAgent? exclude)
	{
		MatchAgent? best = null;
		float bestDist = float.MaxValue;
		foreach (var a in Agents)
		{
			if (a.SentOff || a.IsHome != isHome || a.SlotRole == PlayerPosition.GK || a == exclude) continue;
			float d = a.Position.DistanceTo(point);
			if (d < bestDist) { bestDist = d; best = a; }
		}
		return best;
	}

	private MatchAgent? FindNearestOpponent(MatchAgent agent)
	{
		MatchAgent? best = null;
		float bestDist = float.MaxValue;
		foreach (var a in Agents)
		{
			if (a.SentOff || a.IsHome == agent.IsHome) continue;
			float d = a.Position.DistanceTo(agent.Position);
			if (d < bestDist) { bestDist = d; best = a; }
		}
		return best;
	}

	private static Vector2 ClampToPitch(Vector2 p) =>
		new(Mathf.Clamp(p.X, PlayMarginX, PitchWidth - PlayMarginX), Mathf.Clamp(p.Y, PlayMarginY, PitchHeight - PlayMarginY));

	private static Vector2 ClampBallToPlayfield(Vector2 p) =>
		new(Mathf.Clamp(p.X, PlayMarginX + 2f, PitchWidth - PlayMarginX - 2f), Mathf.Clamp(p.Y, PlayMarginY + 2f, PitchHeight - PlayMarginY - 2f));
}

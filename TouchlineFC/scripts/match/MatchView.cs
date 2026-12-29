using System;
using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Cards;
using FiveASideFC.Characters;
using FiveASideFC.Squad;
using FiveASideFC.Systems;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Match;

/// <summary>
/// Custom 2D pitch drawing node: mowed 16-bit turf stripes, chalk markings, goal nets,
/// stamina mini-bars, shot/pass motion trail, ball with shadow, and clear team/possession indicators.
/// </summary>
internal partial class PixelPitchDrawer : Node2D
{
	public MatchSimulationEngine? Engine { get; set; }
	public List<(MatchAgent agent, CharacterRenderer node)>? AgentVisuals { get; set; }
	public (Vector2 pos, float height)? ReplayBallOverride { get; set; }
	public bool ShowTacticalLines { get; set; }

	public override void _Draw()
	{
		float w = MatchSimulationEngine.PitchWidth;
		float h = MatchSimulationEngine.PitchHeight;

		// Mowed turf alternating stripes
		Color turfA = Color.FromHtml("#1F5A36");
		Color turfB = Color.FromHtml("#24663E");
		int stripes = 12;
		float sw = w / stripes;
		for (int i = 0; i < stripes; i++)
			DrawRect(new Rect2(i * sw, 0, sw + 1, h), i % 2 == 0 ? turfA : turfB);

		Color chalk = new(0.94f, 0.96f, 0.94f, 0.56f);
		Color netCol = new(0.94f, 0.96f, 0.94f, 0.25f);

		// Outer pitch border
		DrawRect(new Rect2(14, 14, w - 28, h - 28), chalk, filled: false, width: 3f);
		// Halfway line & center circle
		DrawLine(new Vector2(w * 0.5f, 14), new Vector2(w * 0.5f, h - 14), chalk, 3f);
		DrawArc(new Vector2(w * 0.5f, h * 0.5f), 64f, 0f, Mathf.Tau, 40, chalk, 3f);
		DrawCircle(new Vector2(w * 0.5f, h * 0.5f), 4f, chalk);

		// Penalty boxes + spots
		float penW = 126f;
		float penH = 260f;
		float penY = (h - penH) * 0.5f;
		DrawRect(new Rect2(14, penY, penW, penH), chalk, filled: false, width: 3f);
		DrawRect(new Rect2(w - 14 - penW, penY, penW, penH), chalk, filled: false, width: 3f);
		DrawCircle(new Vector2(14 + 88f, h * 0.5f), 3f, chalk);
		DrawCircle(new Vector2(w - 14 - 88f, h * 0.5f), 3f, chalk);

		// Goal mouths (Left = Home defends, Right = Away defends)
		float gY = MatchSimulationEngine.GoalCenterY - MatchSimulationEngine.GoalHalfWidth;
		float gH = MatchSimulationEngine.GoalHalfWidth * 2f;
		DrawRect(new Rect2(2, gY, 12, gH), netCol, filled: true);
		DrawRect(new Rect2(2, gY, 12, gH), chalk, filled: false, width: 2f);
		DrawRect(new Rect2(w - 14, gY, 12, gH), netCol, filled: true);
		DrawRect(new Rect2(w - 14, gY, 12, gH), chalk, filled: false, width: 2f);

		if (Engine == null) return;

		// Subtle goal net flash when celebrating a goal
		if (Engine.Phase == MatchPhase.GoalCelebration)
		{
			Color flashCol = Engine.LastGoalHome
				? new Color(0.20f, 0.88f, 0.52f, 0.42f)
				: new Color(0.95f, 0.30f, 0.34f, 0.42f);
			DrawRect(new Rect2(Engine.LastGoalHome ? w - 14 : 2, gY, 12, gH), flashCol, filled: true);
		}

		// Team rings, stamina mini-bars (< 75%), and yellow card indicator — locked directly to sprite render position & alpha!
		bool inReplay = ReplayBallOverride.HasValue;
		bool hideHighlightRing = inReplay || Engine.Phase == MatchPhase.HalfTime || Engine.Phase == MatchPhase.FullTime;
		if (AgentVisuals != null && AgentVisuals.Count > 0)
		{
			foreach (var (a, node) in AgentVisuals)
			{
				if (a.SentOff) continue;
				float alpha = node.Modulate.A;
				if (alpha <= 0.08f) continue;

				Vector2 pos = node.Position;
				bool hasBall = !hideHighlightRing && Engine.BallOwner == a;
				Color ring = a.IsHome
					? (hasBall ? new Color(0.29f, 0.87f, 0.50f, alpha) : new Color(0.20f, 0.80f, 0.48f, 0.56f * alpha))
					: (hasBall ? new Color(0.98f, 0.44f, 0.52f, alpha) : new Color(0.95f, 0.30f, 0.34f, 0.56f * alpha));
				DrawArc(pos + new Vector2(0, 2), hasBall ? 15f : 11f, 0f, Mathf.Tau, 20, ring, hasBall ? 3.0f : 1.6f);

				if (!inReplay && a.Stamina < 75f && alpha > 0.45f)
				{
					float frac = Mathf.Clamp(a.Stamina / 100f, 0f, 1f);
					Color sCol = frac < 0.45f ? new Color(0.90f, 0.28f, 0.30f, alpha) : new Color(0.85f, 0.64f, 0.25f, alpha);
					DrawRect(new Rect2(pos.X - 10f, pos.Y + 13f, 20f, 3f), new Color(0f, 0f, 0f, 0.55f * alpha));
					DrawRect(new Rect2(pos.X - 10f, pos.Y + 13f, 20f * frac, 3f), sCol);
				}

				if (!inReplay && a.YellowCards > 0 && alpha > 0.45f)
				{
					DrawRect(new Rect2(pos.X + 9f, pos.Y - 22f, 5f, 7f), new Color(0.98f, 0.80f, 0.08f, alpha));
				}
			}
		}

		// Subtle dugout benches & center tunnel entrance on bottom touchline
		DrawRect(new Rect2(246f, h - 13f, 88f, 11f), new Color(0.08f, 0.14f, 0.10f, 0.72f));
		DrawRect(new Rect2(246f, h - 13f, 88f, 11f), new Color(0.29f, 0.87f, 0.50f, 0.55f), false, 1f);
		DrawRect(new Rect2(w - 334f, h - 13f, 88f, 11f), new Color(0.08f, 0.12f, 0.16f, 0.72f));
		DrawRect(new Rect2(w - 334f, h - 13f, 88f, 11f), new Color(0.98f, 0.44f, 0.52f, 0.55f), false, 1f);
		DrawRect(new Rect2(w * 0.5f - 28f, h - 12f, 56f, 12f), new Color(0.03f, 0.04f, 0.04f, 0.85f));
		DrawLine(new Vector2(w * 0.5f - 28f, h - 12f), new Vector2(w * 0.5f + 28f, h - 12f), new Color(1f, 1f, 1f, 0.45f), 1.4f);

		// Optional Tactical Lines overlay (offside lines + DEF compact block + forward pass lane)
		if (ShowTacticalLines && Engine.Phase != MatchPhase.HalfTime && Engine.Phase != MatchPhase.FullTime)
		{
			float homeAttOffX = Engine.GetPublicOffsideLineX(attackingHome: true);
			float awayAttOffX = Engine.GetPublicOffsideLineX(attackingHome: false);
			DrawDashedVerticalLine(homeAttOffX, 18f, h - 18f, new Color(0.98f, 0.80f, 0.25f, 0.55f));
			DrawDashedVerticalLine(awayAttOffX, 18f, h - 18f, new Color(0.38f, 0.74f, 0.98f, 0.55f));

			// Subtle connecting lines between defenders
			DrawDefLineChain(true, new Color(0.29f, 0.87f, 0.50f, 0.36f));
			DrawDefLineChain(false, new Color(0.98f, 0.44f, 0.52f, 0.36f));

			// Faint directional arrow from ball carrier
			if (Engine.BallOwner != null && Engine.BallOwner.Velocity.LengthSquared() > 25f)
			{
				Vector2 dir = Engine.BallOwner.Velocity.Normalized();
				DrawLine(Engine.BallOwner.Position, Engine.BallOwner.Position + dir * 70f, new Color(1f, 1f, 1f, 0.35f), 1.5f);
			}
		}

		// Crisp 2.5D ball motion trail (hidden during slow-mo replay so live trail doesn't float detached!)
		if (!inReplay)
		{
			for (int i = 0; i < Engine.BallTrail.Count; i++)
			{
				var (tPos, tH) = Engine.BallTrail[i];
				float frac = (float)(i + 1) / (Engine.BallTrail.Count + 1);
				Color trailCol = Engine.ShotInFlight
					? new Color(1.0f, 0.85f, 0.35f, frac * 0.48f)
					: (tH > 6f
						? new Color(0.58f, 0.77f, 0.99f, frac * 0.42f)
						: new Color(0.98f, 0.99f, 1.0f, frac * 0.34f));
				DrawCircle(tPos + new Vector2(0, -tH), Mathf.Lerp(2.0f, 5.0f, frac), trailCol);
			}
		}

		// 2.5D Ball shadow (stays on turf & softens when lofted) + raised football
		Vector2 bPos = ReplayBallOverride?.pos ?? Engine.BallPos;
		float bH = ReplayBallOverride?.height ?? Engine.BallHeight;
		float hNorm = Mathf.Clamp(bH / 34f, 0f, 1f);
		float shadowR = Mathf.Lerp(5.5f, 3.8f, hNorm);
		float ballR = Mathf.Lerp(5.8f, 8.2f, hNorm);
		Vector2 visualBallPos = bPos + new Vector2(0, -bH);

		DrawCircle(bPos + new Vector2(0, 4), shadowR, new Color(0f, 0f, 0f, Mathf.Lerp(0.42f, 0.20f, hNorm)));
		DrawCircle(visualBallPos, ballR, Color.FromHtml("#F8FAFC"));
		DrawArc(visualBallPos, ballR, 0f, Mathf.Tau, 16, Color.FromHtml("#181A2E"), 1.8f);
	}

	private void DrawDashedVerticalLine(float x, float y0, float y1, Color col)
	{
		for (float y = y0; y < y1; y += 16f)
			DrawLine(new Vector2(x, y), new Vector2(x, Mathf.Min(y + 8f, y1)), col, 1.4f);
	}

	private void DrawDefLineChain(bool isHome, Color col)
	{
		if (Engine == null) return;
		var defs = Engine.Agents.Where(a => !a.SentOff && a.IsHome == isHome && a.SlotRole == PlayerPosition.DEF)
			.OrderBy(a => a.Position.Y).ToList();
		for (int i = 0; i < defs.Count - 1; i++)
			DrawLine(defs[i].Position, defs[i + 1].Position, col, 1.4f);
	}
}

/// <summary>
/// Milestone 4: Live 2D 16-Bit Pixel 7v7 Match Viewer with MatchCommand queue,
/// 45s halves + 15s Halftime Tactical Break, broadcast GOAL card,
/// refined emerald active toggles, and Home vs Away comparison stat bars.
/// </summary>
public partial class MatchView : Control
{
	private const string RendererScenePath = "res://scenes/character_preview/CharacterRenderer.tscn";

	private static readonly string[] BotClubNames =
	{
		"Metro Rovers", "Harbor Athletic", "Ironworks FC", "Solstice United",
		"Northgate City", "Redbrick Sporting", "Cedar Park FC", "Crown Wanderers"
	};

	private sealed class StatBarRow
	{
		public Label LeftVal = null!;
		public Label RightVal = null!;
		public ColorRect LeftBar = null!;
		public ColorRect RightBar = null!;
	}

	private PackedScene _rendererScene = null!;
	private readonly MatchSimulationEngine _engine = new();
	private readonly List<(MatchAgent agent, CharacterRenderer node)> _agentVisuals = new();
	private readonly List<(CharacterRenderer node, Vector2 from, Vector2 to, float timer, float dur)> _walkingOffSprites = new();
	private readonly Dictionary<MatchAgent, (Vector2 from, float timer, float dur)> _walkingInAgents = new();
	private float _tunnelWalkProgress; // 0 = on pitch, 1 = exited into tunnel (HT / FT)
	private float _kickoffWalkTimer;   // > 0 = players jogging out from tunnel onto kickoff spots
	private float _kickoffWalkDur = 1.15f;
	private bool _waitingForKickoff;
	private bool _wasGoalCelebration;
	private Button _linesBtn = null!;
	private PlayerDetailModal _detailModal = null!;

	private PixelPitchDrawer _pitchDrawer = null!;
	private Node2D _worldRoot = null!;
	private Node2D _playersLayer = null!;
	private Control _pitchOverlayLayer = null!;
	private readonly Dictionary<MatchAgent, Label> _agentNameLabels = new();
	private PanelContainer _carrierPill = null!;
	private Label _carrierLabel = null!;
	private readonly StyleBoxFlat _carrierStyleHome = new()
	{
		BgColor = new Color(0.04f, 0.06f, 0.05f, 0.54f),
		BorderColor = new Color(0.29f, 0.87f, 0.50f, 0.72f),
		BorderWidthBottom = 1,
		CornerRadiusTopLeft = 4,
		CornerRadiusTopRight = 4,
		CornerRadiusBottomLeft = 3,
		CornerRadiusBottomRight = 3,
		ContentMarginLeft = 5,
		ContentMarginRight = 5,
		ContentMarginTop = 0,
		ContentMarginBottom = 1
	};
	private readonly StyleBoxFlat _carrierStyleAway = new()
	{
		BgColor = new Color(0.04f, 0.06f, 0.05f, 0.54f),
		BorderColor = new Color(0.98f, 0.44f, 0.52f, 0.72f),
		BorderWidthBottom = 1,
		CornerRadiusTopLeft = 4,
		CornerRadiusTopRight = 4,
		CornerRadiusBottomLeft = 3,
		CornerRadiusBottomRight = 3,
		ContentMarginLeft = 5,
		ContentMarginRight = 5,
		ContentMarginTop = 0,
		ContentMarginBottom = 1
	};
	private bool _carrierStyleIsHome = true;
	private FifaCornerPlayerHud _homeCornerHud = null!;
	private FifaCornerPlayerHud _awayCornerHud = null!;
	private string _lastHomeHudId = string.Empty;
	private string _lastAwayHudId = string.Empty;
	private AppearanceConfig? _lastHomeHudKit;
	private AppearanceConfig? _lastAwayHudKit;
	private Label _scoreLabel = null!;
	private ClubBadgeControl _homeBadge = null!;
	private ClubBadgeControl _awayBadge = null!;
	private Label _homeNameLabel = null!;
	private Label _awayNameLabel = null!;
	private Label _scoreNumLabel = null!;
	private string _awayKitHex = "#E1424A";
	private string _awayKitPattern = "solid";
	private BadgeShape _awayBadgeShape = BadgeShape.Circle;
	private BadgeEmblem _awayBadgeEmblem = BadgeEmblem.Star;
	private Label _refBadge = null!;
	private Label _setPieceStrip = null!;
	private Label _clockLabel = null!;
	private Label _addedTimeBadge = null!;
	private GoalBroadcastOverlay _goalOverlay = null!;
	private PenaltyGoalOverlay _penaltyOverlay = null!;
	private VarCheckOverlay _varOverlay = null!;
	private PanelContainer _replayBanner = null!;
	private Button _replayBtn = null!;
	private bool _isPlayingReplay;
	private float _replayCursor;
	private FullTimeSummaryOverlay _ftOverlay = null!;
	private PanelContainer _halfTimeOverlay = null!;
	private Label _htScoreLabel = null!;
	private Label _htStatsLabel = null!;
	private ColorRect _htTimerFill = null!;
	private Label _htTimerLabel = null!;
	private readonly Button[] _teamTalkBtns = new Button[3];
	private RichTextLabel _commentaryBox = null!;

	private StatBarRow _possRow = null!;
	private StatBarRow _passRow = null!;
	private StatBarRow _shotRow = null!;
	private StatBarRow _saveRow = null!;
	private StatBarRow _tackleRow = null!;
	private StatBarRow _interceptRow = null!;
	private StatBarRow _foulRow = null!;
	private StatBarRow _staminaRow = null!;

	private MatchTimelineBar _timelineBar = null!;
	private LiveSubsOverlay _subsOverlay = null!;

	// Right Sidebar Tab Switcher: Stats | Ratings | Lineups
	private int _rightTab;
	private bool _ratingsShowHome = true;
	private float _rightTabRefreshAccum;
	private Button _rTabStatsBtn = null!;
	private Button _rTabRatingsBtn = null!;
	private Button _rTabLineupsBtn = null!;
	private VBoxContainer _statsPane = null!;
	private VBoxContainer _ratingsPane = null!;
	private VBoxContainer _lineupsPane = null!;
	private Button _ratHomeBtn = null!;
	private Button _ratAwayBtn = null!;
	private VBoxContainer _liveRatingsList = null!;
	private VBoxContainer _liveLineupsBox = null!;
	private bool _lineupsShowHome = true;
	private Button _linHomeBtn = null!;
	private Button _linAwayBtn = null!;
	private readonly Dictionary<string, (PanelContainer card, ColorRect stamFill, Label metaPlaceholder, HBoxContainer pills, Label rateLbl, PanelContainer ratePill)> _ratingRowCache = new();
	private int _cachedRatingsSide = -1;
	private int _cachedRatingsTick;
	private Button _pauseBtn = null!;
	private Button _subsBtn = null!;
	private Button _summaryBtn = null!;
	private bool _paused;
	private Button _kickoffBtn = null!;
	private Button _speedBtn = null!;
	private Button _defendBtn = null!;
	private Button _balancedBtn = null!;
	private Button _attackBtn = null!;
	private Button _pressLowBtn = null!;
	private Button _pressMedBtn = null!;
	private Button _pressHighBtn = null!;

	private readonly List<string> _commentaryLines = new();
	private readonly List<(Label label, float life, float maxLife)> _callouts = new();
	private float _simSpeed = 1f;
	private int _matchCounter = 1;
	private float _trauma;
	private float _shakeTime;
	private float _goalBannerTimer;
	private float _subsLiveRefreshTimer;
	private int _lastReward;
	private bool _rewardPaid;

	public override void _Ready()
	{
		_rendererScene = ResourceLoader.Load<PackedScene>(RendererScenePath);
		BuildLayout();

		_engine.GoalScored += OnGoalScored;
		_engine.SaveMade += OnSaveMade;
		_engine.PitchCallout += OnPitchCallout;
		_engine.CommentaryLogged += OnCommentary;
		_engine.HalfTimeStarted += OnHalfTimeStarted;
		_engine.SecondHalfStarted += OnSecondHalfStarted;
		_engine.PenaltyDuelStarted += OnPenaltyDuelStarted;
		_engine.PenaltyResolved += OnPenaltyResolved;
		_engine.PenaltyDuelEnded += OnPenaltyDuelEnded;
		_engine.AddedTimeAnnounced += OnAddedTimeAnnounced;
		_engine.Substituted += OnPlayerSubstituted;
		_engine.SubstitutedWithPrev += OnPlayerSubstitutedVisual;
		_engine.SoundTriggered += OnMatchSoundTriggered;
		_engine.VarCheckStarted += OnVarCheckStarted;
		_engine.VarCheckResolved += OnVarCheckResolved;
		_engine.MatchFinished += OnMatchFinished;
		ClubIdentity.Instance.Changed += OnClubIdentityChanged;

		PreparePreviewMatch();
	}

	public override void _ExitTree()
	{
		ClubIdentity.Instance.Changed -= OnClubIdentityChanged;
	}

	private void OnClubIdentityChanged()
	{
		_homeBadge.ApplyFromClub(ClubIdentity.Instance.Data);
		_homeCornerHud.SetTeamAccent(Color.FromHtml(ClubIdentity.Instance.Data.KitPrimaryHex));
		_homeNameLabel.Text = ClubIdentity.Instance.Data.ClubName;
		_lastHomeHudId = string.Empty;
		_lastAwayHudId = string.Empty;
		foreach (var (agent, node) in _agentVisuals)
			node.ApplyAppearance(BuildTeamKitAppearance(agent.Player.Appearance, agent.IsHome, agent.SlotRole == PlayerPosition.GK));
		UpdateHud();
	}

	public override void _Process(double delta)
	{
		// Never run, play SFX, or award match rewards while user is on another tab!
		if (!IsVisibleInTree())
		{
			AudioManager.Instance?.SetMatchCrowdAmbience(false);
			return;
		}

		// Adaptive stadium crowd bed: quiet at halftime, rises when ball enters either final third!
		bool liveCrowd = !_paused && _engine.Phase != MatchPhase.FullTime;
		if (liveCrowd)
		{
			float tension = _engine.Phase == MatchPhase.HalfTime ? 0.08f
				: _engine.Phase == MatchPhase.PenaltyDuel ? 1.0f
				: (_engine.BallPos.X < 280f || _engine.BallPos.X > MatchSimulationEngine.PitchWidth - 280f) ? 0.88f
				: 0.42f;
			AudioManager.Instance?.SetMatchCrowdAmbience(true, tension);
		}
		else
		{
			AudioManager.Instance?.SetMatchCrowdAmbience(false);
		}

		float dt = (float)delta;

		if (_isPlayingReplay && _engine.LastGoalReplayFrames.Count > 0)
		{
			_replayCursor += dt * 30f * 0.60f; // Crisp 0.60x slow-motion replay!
			int idx = (int)_replayCursor;
			if (idx >= _engine.LastGoalReplayFrames.Count)
			{
				StopGoalReplay();
			}
			else
			{
				var rf = _engine.LastGoalReplayFrames[idx];
				Vector2 rScale = _worldRoot.Scale;
				Vector2 rHostSz = _pitchOverlayLayer.Size;
				_carrierPill.Visible = false;
				for (int i = 0; i < _agentVisuals.Count && i < rf.AgentPositions.Length; i++)
				{
					var (ag, nd) = _agentVisuals[i];
					nd.Position = rf.AgentPositions[i];
					nd.Modulate = Colors.White;
					nd.ZIndex = 10 + (int)(rf.AgentPositions[i].Y * 0.1f);
					if (_agentNameLabels.TryGetValue(ag, out var rLbl))
					{
						rLbl.Visible = !ag.SentOff;
						Vector2 sp = nd.Position * rScale;
						float lw = rLbl.Size.X;
						rLbl.Position = new Vector2(
							Mathf.Clamp(sp.X - lw * 0.5f, 2f, Mathf.Max(2f, rHostSz.X - lw - 2f)),
							Mathf.Clamp(sp.Y + 14f * rScale.Y, 2f, Mathf.Max(2f, rHostSz.Y - 18f))
						);
					}
				}
				_pitchDrawer.ReplayBallOverride = (rf.BallPos, rf.BallHeight);
				_pitchDrawer.QueueRedraw();
			}
			return;
		}

		// Gate engine stepping while players finish jogging out from the tunnel (1st-half & 2nd-half kickoff!)
		if (_kickoffWalkTimer > 0f)
		{
			_kickoffWalkTimer = Mathf.Max(0f, _kickoffWalkTimer - dt);
			if (_kickoffWalkTimer <= 0f)
				AudioManager.Instance?.PlayWhistle();
		}
		else if (_engine.IsRunning && !_paused)
		{
			float remaining = dt * _simSpeed;
			const float maxStep = 1f / 60f;
			while (remaining > 0f && _engine.IsRunning)
			{
				float step = Mathf.Min(remaining, maxStep);
				_engine.Step(step);
				remaining -= step;
			}
		}

		// Dismiss goal broadcast card cleanly the moment kickoff resets (no lingering banner over center circle!)
		bool isGoalCelebNow = _engine.Phase == MatchPhase.GoalCelebration;
		if (_wasGoalCelebration && !isGoalCelebNow)
		{
			_goalOverlay.Visible = false;
			_goalBannerTimer = 0f;
		}
		_wasGoalCelebration = isGoalCelebNow;

		Vector2 scale = _worldRoot.Scale;
		Vector2 hostSz = _pitchOverlayLayer.Size;
		bool showNames = !_waitingForKickoff && _engine.Phase != MatchPhase.HalfTime && !isGoalCelebNow;

		bool wantTunnelExit = _waitingForKickoff || _engine.Phase == MatchPhase.HalfTime || _engine.Phase == MatchPhase.FullTime;
		_tunnelWalkProgress = _waitingForKickoff ? 1f : Mathf.MoveToward(_tunnelWalkProgress, wantTunnelExit ? 1f : 0f, dt * 0.65f);
		Vector2 tunnelPos = new(MatchSimulationEngine.PitchWidth * 0.5f, MatchSimulationEngine.PitchHeight + 8f);

		_homeCornerHud.Visible = !_waitingForKickoff;
		_awayCornerHud.Visible = !_waitingForKickoff;

		// Update temporary outgoing substitution sprites jogging off toward their dugout
		for (int i = _walkingOffSprites.Count - 1; i >= 0; i--)
		{
			var w = _walkingOffSprites[i];
			float nt = w.timer + dt;
			float f = Mathf.Clamp(nt / w.dur, 0f, 1f);
			w.node.Position = w.from.Lerp(w.to, f);
			w.node.Modulate = new Color(1f, 1f, 1f, 1f - f * 0.85f);
			w.node.SetMatchMotion((w.to - w.from).Normalized() * 140f, false, false, false);
			if (f >= 1f)
			{
				w.node.QueueFree();
				_walkingOffSprites.RemoveAt(i);
			}
			else
			{
				_walkingOffSprites[i] = (w.node, w.from, w.to, nt, w.dur);
			}
		}

		// Sync 14 pixel sprites, live procedural animations & crisp 1:1 native-resolution surname tags
		bool isGoalCeleb = _engine.Phase == MatchPhase.GoalCelebration;
		foreach (var (agent, node) in _agentVisuals)
		{
			node.Visible = !agent.SentOff && !_waitingForKickoff;
			Vector2 renderPos = agent.Position;
			float alpha = 1f;

			if (_waitingForKickoff)
			{
				renderPos = tunnelPos;
				alpha = 0f;
			}
			else if (_walkingInAgents.TryGetValue(agent, out var win))
			{
				float nt = win.timer + dt;
				float f = Mathf.Clamp(nt / win.dur, 0f, 1f);
				renderPos = win.from.Lerp(agent.Position, f);
				alpha = Mathf.Lerp(0.3f, 1f, f);
				if (f >= 1f) _walkingInAgents.Remove(agent);
				else _walkingInAgents[agent] = (win.from, nt, win.dur);
			}
			else if (_kickoffWalkTimer > 0f)
			{
				float f = 1f - (_kickoffWalkTimer / Mathf.Max(0.1f, _kickoffWalkDur));
				renderPos = tunnelPos.Lerp(agent.Position, Mathf.Clamp(f, 0f, 1f));
				alpha = Mathf.Lerp(0.25f, 1f, f);
			}
			else if (_tunnelWalkProgress > 0.01f)
			{
				renderPos = agent.Position.Lerp(tunnelPos, _tunnelWalkProgress);
				alpha = 1f - _tunnelWalkProgress * 0.90f;
			}

			node.Position = renderPos;
			node.Modulate = new Color(1f, 1f, 1f, alpha);
			node.ZIndex = 10 + (int)(renderPos.Y * 0.1f);

			bool celeb = isGoalCeleb && agent.IsHome == _engine.LastGoalHome;
			bool gkDive = agent.SlotRole == PlayerPosition.GK && _engine.ShotInFlight && agent.IsHome != _engine.LastTouchHome && _engine.BallPos.DistanceTo(agent.Position) < 120f;
			Vector2 animVel = wantTunnelExit ? (tunnelPos - agent.Position).Normalized() * 140f : agent.Velocity;
			node.SetMatchMotion(animVel, agent.KickAnimTimer > 0f, celeb, gkDive);

			if (_agentNameLabels.TryGetValue(agent, out var nameLbl))
			{
				bool isCarrier = _engine.BallOwner == agent;
				nameLbl.Visible = showNames && !agent.SentOff && !isCarrier && _tunnelWalkProgress < 0.3f;
				if (nameLbl.Visible)
				{
					Vector2 screenPos = renderPos * scale;
					float lw = nameLbl.Size.X;
					nameLbl.Position = new Vector2(
						Mathf.Clamp(screenPos.X - lw * 0.5f, 2f, Mathf.Max(2f, hostSz.X - lw - 2f)),
						Mathf.Clamp(screenPos.Y + 14f * scale.Y, 2f, Mathf.Max(2f, hostSz.Y - 18f))
					);
				}
			}
		}

		// Subtle native-resolution tag under the active ball carrier (hidden during kickoff walk, HT, FT & goal cards)
		if (_engine.BallOwner != null && showNames && _kickoffWalkTimer <= 0.05f && _tunnelWalkProgress < 0.25f)
		{
			bool home = _engine.BallOwner.IsHome;
			if (home != _carrierStyleIsHome || !_carrierPill.Visible)
			{
				_carrierStyleIsHome = home;
				_carrierLabel.AddThemeColorOverride("font_color", home ? new Color(0.90f, 0.99f, 0.93f, 0.96f) : new Color(1.0f, 0.90f, 0.91f, 0.96f));
				_carrierPill.AddThemeStyleboxOverride("panel", home ? _carrierStyleHome : _carrierStyleAway);
			}
			string surname = _engine.BallOwner.Player.DisplayName.Split(' ')[^1];
			int carrierNum = _engine.BallOwner.IsHome
				? SquadManager.Instance.GetJerseyNumber(_engine.BallOwner.Player)
				: (_engine.BallOwner.Index % 7) + 1;
			string tagText = $"#{carrierNum} {surname}";
			if (_carrierLabel.Text != tagText)
			{
				_carrierLabel.Text = tagText;
				_carrierPill.ResetSize();
			}
			_carrierPill.Visible = true;
			Vector2 pillSz = _carrierPill.GetCombinedMinimumSize();
			var ownerPair = _agentVisuals.FirstOrDefault(v => v.agent == _engine.BallOwner);
			Vector2 ownerPos = ownerPair.node != null ? ownerPair.node.Position : _engine.BallOwner.Position;
			Vector2 screenPos = ownerPos * scale;
			_carrierPill.Position = new Vector2(
				Mathf.Clamp(screenPos.X - pillSz.X * 0.5f, 4f, Mathf.Max(4f, hostSz.X - pillSz.X - 4f)),
				Mathf.Clamp(screenPos.Y + 14f * scale.Y, 4f, Mathf.Max(4f, hostSz.Y - pillSz.Y - 4f))
			);
		}
		else
		{
			_carrierPill.Visible = false;
		}

		// Update live FIFA-style bottom-left (Home) & bottom-right (Away) corner HUD chips
		bool matchDraw = _engine.Stats.HomeGoals == _engine.Stats.AwayGoals;
		bool homeLead = _engine.Stats.HomeGoals > _engine.Stats.AwayGoals;
		MatchAgent? homeFocus = (_engine.BallOwner != null && _engine.BallOwner.IsHome)
			? _engine.BallOwner
			: _engine.Agents.Where(a => a.IsHome && !a.SentOff).OrderBy(a => a.Position.DistanceTo(_engine.BallPos)).FirstOrDefault();
		MatchAgent? awayFocus = (_engine.BallOwner != null && !_engine.BallOwner.IsHome)
			? _engine.BallOwner
			: _engine.Agents.Where(a => !a.IsHome && !a.SentOff).OrderBy(a => a.Position.DistanceTo(_engine.BallPos)).FirstOrDefault();

		if (homeFocus != null && homeFocus.Player.PlayerId != _lastHomeHudId)
		{
			_lastHomeHudId = homeFocus.Player.PlayerId;
			_lastHomeHudKit = BuildTeamKitAppearance(homeFocus.Player.Appearance, true, homeFocus.SlotRole == PlayerPosition.GK);
		}
		if (awayFocus != null && awayFocus.Player.PlayerId != _lastAwayHudId)
		{
			_lastAwayHudId = awayFocus.Player.PlayerId;
			_lastAwayHudKit = BuildTeamKitAppearance(awayFocus.Player.Appearance, false, awayFocus.SlotRole == PlayerPosition.GK);
		}

		_homeCornerHud.UpdateAgent(
			homeFocus,
			hasPossession: _engine.BallOwner != null && _engine.BallOwner.IsHome,
			teamWin: homeLead,
			isDraw: matchDraw,
			kit: _lastHomeHudKit);
		_awayCornerHud.UpdateAgent(
			awayFocus,
			hasPossession: _engine.BallOwner != null && !_engine.BallOwner.IsHome,
			teamWin: !homeLead && !matchDraw,
			isDraw: matchDraw,
			kit: _lastAwayHudKit);

		_pitchDrawer.QueueRedraw();
		_timelineBar.QueueRedraw();
		UpdateHud();

		// Update live ratings, stamina bars, and G/A/SV badges inside Substitutions modal in-place!
		if (_subsOverlay.Visible)
		{
			_subsLiveRefreshTimer += dt;
			if (_subsLiveRefreshTimer >= 0.25f)
			{
				_subsLiveRefreshTimer = 0f;
				_subsOverlay.UpdateLiveStats();
			}
		}

		if (_trauma > 0f)
		{
			_trauma = Mathf.Max(0f, _trauma - 2.2f * dt);
			_shakeTime += dt * 40f;
			float s = _trauma * _trauma;
			_worldRoot.Position = new Vector2(Mathf.Sin(_shakeTime * 1.7f) * 10f * s, Mathf.Sin(_shakeTime * 2.3f) * 7f * s);
		}
		else if (_worldRoot.Position != Vector2.Zero)
		{
			_worldRoot.Position = Vector2.Zero;
		}

		if (_goalBannerTimer > 0f)
		{
			_goalBannerTimer -= dt;
			if (_goalBannerTimer <= 0f)
				_goalOverlay.Visible = false;
		}

		for (int i = _callouts.Count - 1; i >= 0; i--)
		{
			var c = _callouts[i];
			float nextLife = c.life - dt;
			if (nextLife <= 0f)
			{
				c.label.QueueFree();
				_callouts.RemoveAt(i);
			}
			else
			{
				c.label.Position += new Vector2(0, -24f * dt);
				c.label.Modulate = new Color(1f, 1f, 1f, Mathf.Clamp(nextLife / (c.maxLife * 0.45f), 0f, 1f));
				_callouts[i] = (c.label, nextLife, c.maxLife);
			}
		}
	}

	private void BuildLayout()
	{
		var rootVBox = new VBoxContainer { AnchorRight = 1f, AnchorBottom = 1f };
		rootVBox.AddThemeConstantOverride("separation", 12);
		AddChild(rootVBox);

		// Top Scoreboard Bar
		var scorePanel = new PanelContainer();
		scorePanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 12, padH: 16, padV: 10));
		rootVBox.AddChild(scorePanel);

		var scoreVBox = new VBoxContainer();
		scoreVBox.AddThemeConstantOverride("separation", 6);
		scorePanel.AddChild(scoreVBox);

		var scoreRow = new HBoxContainer();
		scoreRow.AddThemeConstantOverride("separation", 10);
		scoreVBox.AddChild(scoreRow);

		_clockLabel = new Label { Text = "00'", CustomMinimumSize = new Vector2(68, 0) };
		UiTheme.ApplyDisplayFont(_clockLabel, 28);
		_clockLabel.AddThemeColorOverride("font_color", UiTheme.Accent);
		scoreRow.AddChild(_clockLabel);

		_addedTimeBadge = new Label
		{
			Text = "+2'",
			Visible = false,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		_addedTimeBadge.AddThemeFontSizeOverride("font_size", 15);
		_addedTimeBadge.AddThemeColorOverride("font_color", Color.FromHtml("#FACC15"));
		scoreRow.AddChild(_addedTimeBadge);

		var centerScoreRow = new HBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, Alignment = BoxContainer.AlignmentMode.Center };
		centerScoreRow.AddThemeConstantOverride("separation", 8);
		scoreRow.AddChild(centerScoreRow);

		_homeBadge = new ClubBadgeControl { CustomMinimumSize = new Vector2(28, 28), SizeFlagsVertical = SizeFlags.ShrinkCenter };
		_homeBadge.ApplyFromClub(ClubIdentity.Instance.Data);
		centerScoreRow.AddChild(_homeBadge);

		_homeNameLabel = new Label { Text = ClubIdentity.Instance.Data.ClubName, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(_homeNameLabel, 24);
		_homeNameLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		centerScoreRow.AddChild(_homeNameLabel);

		_scoreNumLabel = new Label { Text = "0 - 0", CustomMinimumSize = new Vector2(68, 0), HorizontalAlignment = HorizontalAlignment.Center, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(_scoreNumLabel, 30);
		_scoreNumLabel.AddThemeColorOverride("font_color", UiTheme.Accent);
		centerScoreRow.AddChild(_scoreNumLabel);
		_scoreLabel = _scoreNumLabel;

		_awayNameLabel = new Label { Text = "Metro Rovers", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(_awayNameLabel, 24);
		_awayNameLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		centerScoreRow.AddChild(_awayNameLabel);

		_awayBadge = new ClubBadgeControl { CustomMinimumSize = new Vector2(28, 28), SizeFlagsVertical = SizeFlags.ShrinkCenter };
		_awayBadge.Apply(BadgeShape.Circle, BadgeEmblem.Chevron, "#E1424A", "#F8FAFC");
		centerScoreRow.AddChild(_awayBadge);

		_refBadge = new Label
		{
			Text = "Ref 3/5",
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		_refBadge.AddThemeFontSizeOverride("font_size", 14);
		_refBadge.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		scoreRow.AddChild(_refBadge);

		_speedBtn = new Button { Text = "1x", Icon = LoadIcon("speed"), CustomMinimumSize = new Vector2(62, 36) };
		UiTheme.StyleSecondaryButton(_speedBtn, height: 36);
		_speedBtn.Pressed += CycleSpeed;
		scoreRow.AddChild(_speedBtn);

		_linesBtn = new Button { Text = "Lines", CustomMinimumSize = new Vector2(62, 36), TooltipText = "Toggle offside & tactical lines on pitch" };
		UiTheme.StyleSecondaryButton(_linesBtn, height: 36);
		_linesBtn.Pressed += () =>
		{
			_pitchDrawer.ShowTacticalLines = !_pitchDrawer.ShowTacticalLines;
			StyleEmeraldPill(_linesBtn, _pitchDrawer.ShowTacticalLines);
			_pitchDrawer.QueueRedraw();
		};
		scoreRow.AddChild(_linesBtn);

		_pauseBtn = new Button { Text = "Kick off", Icon = LoadIcon("play"), CustomMinimumSize = new Vector2(96, 36) };
		UiTheme.StyleSecondaryButton(_pauseBtn, height: 36);
		_pauseBtn.Pressed += () =>
		{
			bool startingKickoff = _waitingForKickoff || (_paused && _engine.ElapsedPlaySeconds <= 0.01f);
			_waitingForKickoff = false;
			_paused = !_paused;
			if (startingKickoff)
			{
				_paused = false;
				_kickoffWalkDur = 1.25f;
				_kickoffWalkTimer = 1.25f;
				_tunnelWalkProgress = 0f;
			}
			if (_paused)
				StylePrimaryActionBtn(_pauseBtn, _engine.ElapsedPlaySeconds <= 0.01f ? "Kick off" : "Resume", "play");
			else
				StyleSecondaryActionBtn(_pauseBtn, "Pause", "pause");
		};
		scoreRow.AddChild(_pauseBtn);

		_summaryBtn = new Button { Text = "Summary", Icon = LoadIcon("album"), CustomMinimumSize = new Vector2(96, 36), Visible = false };
		UiTheme.StyleSecondaryButton(_summaryBtn, height: 36);
		_summaryBtn.Pressed += () => _ftOverlay.Open(_engine, _lastReward, a => BuildTeamKitAppearance(a.Player.Appearance, a.IsHome, a.SlotRole == PlayerPosition.GK));
		scoreRow.AddChild(_summaryBtn);

		_replayBtn = new Button { Text = "Replay", Icon = LoadIcon("play"), CustomMinimumSize = new Vector2(82, 36), Visible = false };
		UiTheme.StyleSecondaryButton(_replayBtn, height: 36);
		_replayBtn.Pressed += StartGoalReplay;
		scoreRow.AddChild(_replayBtn);

		_kickoffBtn = new Button { Text = "Restart", Icon = LoadIcon("restart"), CustomMinimumSize = new Vector2(92, 36) };
		UiTheme.StyleSecondaryButton(_kickoffBtn, height: 36);
		_kickoffBtn.Pressed += StartNewLiveMatch;
		scoreRow.AddChild(_kickoffBtn);

		_timelineBar = new MatchTimelineBar { Engine = _engine };
		scoreVBox.AddChild(_timelineBar);

		// Main Responsive Split
		var split = new BoxContainer { SizeFlagsVertical = SizeFlags.ExpandFill };
		split.AddThemeConstantOverride("separation", 16);
		rootVBox.AddChild(split);
		Resized += () => { split.Vertical = Size.X < 920f; };

		var leftCol = new VBoxContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 2.05f
		};
		leftCol.AddThemeConstantOverride("separation", 12);
		split.AddChild(leftCol);

		// 2D Pixel Pitch Viewport
		var pitchPanel = new PanelContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill
		};
		pitchPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 14, padH: 8, padV: 8));
		leftCol.AddChild(pitchPanel);

		var pitchHost = new Control
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill
		};
		pitchPanel.AddChild(pitchHost);

		var vpContainer = new SubViewportContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f,
			Stretch = true,
			TextureFilter = TextureFilterEnum.Nearest
		};
		pitchHost.AddChild(vpContainer);

		var vp = new SubViewport
		{
			Size = new Vector2I((int)MatchSimulationEngine.PitchWidth, (int)MatchSimulationEngine.PitchHeight),
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		vpContainer.AddChild(vp);

		_worldRoot = new Node2D();
		vp.AddChild(_worldRoot);

		void FitPitch()
		{
			if (vp.Size.X <= 0 || vp.Size.Y <= 0) return;
			float sx = vp.Size.X / MatchSimulationEngine.PitchWidth;
			float sy = vp.Size.Y / MatchSimulationEngine.PitchHeight;
			_worldRoot.Scale = new Vector2(sx, sy);
		}
		vp.SizeChanged += FitPitch;
		Callable.From(FitPitch).CallDeferred();

		_pitchDrawer = new PixelPitchDrawer { Engine = _engine, AgentVisuals = _agentVisuals };
		_worldRoot.AddChild(_pitchDrawer);

		_playersLayer = new Node2D { YSortEnabled = true };
		_worldRoot.AddChild(_playersLayer);

		// Native-resolution UI overlay above SubViewport so names & callouts are razor sharp (zero scaling blur!)
		_pitchOverlayLayer = new Control
		{
			AnchorRight = 1f,
			AnchorBottom = 1f,
			ClipContents = true,
			MouseFilter = MouseFilterEnum.Ignore
		};
		pitchHost.AddChild(_pitchOverlayLayer);

		// Subtle compact tag under the active ball carrier
		_carrierPill = new PanelContainer { Visible = false, MouseFilter = MouseFilterEnum.Ignore, ZIndex = 20 };
		_carrierLabel = new Label { HorizontalAlignment = HorizontalAlignment.Center, MouseFilter = MouseFilterEnum.Ignore };
		_carrierLabel.AddThemeFontSizeOverride("font_size", 13);
		_carrierLabel.AddThemeColorOverride("font_outline_color", new Color(0f, 0f, 0f, 0.85f));
		_carrierLabel.AddThemeConstantOverride("outline_size", 2);
		_carrierPill.AddChild(_carrierLabel);
		_pitchOverlayLayer.AddChild(_carrierPill);

		// FIFA / EA FC-style bottom-left (Home) & bottom-right (Away) live possession player chips
		_homeCornerHud = new FifaCornerPlayerHud(_rendererScene, isHome: true)
		{
			AnchorTop = 1f,
			AnchorBottom = 1f,
			OffsetLeft = 10f,
			OffsetTop = -58f,
			OffsetRight = 204f,
			OffsetBottom = -10f,
			ZIndex = 25
		};
		_pitchOverlayLayer.AddChild(_homeCornerHud);

		_awayCornerHud = new FifaCornerPlayerHud(_rendererScene, isHome: false)
		{
			AnchorLeft = 1f,
			AnchorTop = 1f,
			AnchorRight = 1f,
			AnchorBottom = 1f,
			OffsetLeft = -204f,
			OffsetTop = -58f,
			OffsetRight = -10f,
			OffsetBottom = -10f,
			ZIndex = 25
		};
		_pitchOverlayLayer.AddChild(_awayCornerHud);

		// Elevated Broadcast GOAL card overlay (Card48 portrait + confetti + live rating)
		var goalCenter = new CenterContainer { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		pitchHost.AddChild(goalCenter);
		_goalOverlay = new GoalBroadcastOverlay(_rendererScene) { ZIndex = 60 };
		goalCenter.AddChild(_goalOverlay);

		// Upgraded 15s Halftime Tactical Break Overlay
		var htCenter = new CenterContainer { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		pitchHost.AddChild(htCenter);

		_halfTimeOverlay = new PanelContainer { Visible = false, CustomMinimumSize = new Vector2(460, 0), ZIndex = 60 };
		_halfTimeOverlay.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(new Color(0.055f, 0.068f, 0.062f, 0.97f), radius: 16, padH: 24, padV: 20, border: UiTheme.Accent, borderWidth: 2));
		htCenter.AddChild(_halfTimeOverlay);

		var htVBox = new VBoxContainer();
		htVBox.AddThemeConstantOverride("separation", 10);
		_halfTimeOverlay.AddChild(htVBox);

		var htTitle = new Label { Text = "HALF TIME", HorizontalAlignment = HorizontalAlignment.Center };
		UiTheme.ApplyDisplayFont(htTitle, 36);
		htTitle.AddThemeColorOverride("font_color", UiTheme.Accent);
		htVBox.AddChild(htTitle);

		_htScoreLabel = new Label { Text = "0 - 0", HorizontalAlignment = HorizontalAlignment.Center };
		UiTheme.ApplyDisplayFont(_htScoreLabel, 30);
		_htScoreLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		htVBox.AddChild(_htScoreLabel);

		_htStatsLabel = new Label { Text = "", HorizontalAlignment = HorizontalAlignment.Center };
		_htStatsLabel.AddThemeFontSizeOverride("font_size", 14);
		_htStatsLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		htVBox.AddChild(_htStatsLabel);

		var htTrack = new ColorRect { Color = UiTheme.BgRaised, CustomMinimumSize = new Vector2(0, 6) };
		htVBox.AddChild(htTrack);
		_htTimerFill = new ColorRect { Color = UiTheme.Accent, AnchorRight = 1f, AnchorBottom = 1f };
		htTrack.AddChild(_htTimerFill);

		_htTimerLabel = new Label { Text = "2nd half starts in 15s (+8% stamina recovery)", HorizontalAlignment = HorizontalAlignment.Center };
		_htTimerLabel.AddThemeFontSizeOverride("font_size", 14);
		_htTimerLabel.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		htVBox.AddChild(_htTimerLabel);

		var talkRow = new HBoxContainer();
		talkRow.AddThemeConstantOverride("separation", 8);
		htVBox.AddChild(talkRow);

		_teamTalkBtns[0] = MakeTeamTalkBtn("Keep it tight", TeamTalkOption.KeepItTight);
		_teamTalkBtns[1] = MakeTeamTalkBtn("Balanced", TeamTalkOption.BalancedFocus);
		_teamTalkBtns[2] = MakeTeamTalkBtn("Push for goals", TeamTalkOption.PushForGoals);
		talkRow.AddChild(_teamTalkBtns[0]);
		talkRow.AddChild(_teamTalkBtns[1]);
		talkRow.AddChild(_teamTalkBtns[2]);

		var htBtnRow = new HBoxContainer();
		htBtnRow.AddThemeConstantOverride("separation", 8);
		htVBox.AddChild(htBtnRow);

		var htSubBtn = new Button { Text = "Make sub", Icon = LoadIcon("subs"), CustomMinimumSize = new Vector2(126, 40) };
		UiTheme.StyleSecondaryButton(htSubBtn, height: 40);
		htSubBtn.Pressed += () => _subsOverlay.Open(_engine);
		htBtnRow.AddChild(htSubBtn);

		var readyBtn = new Button { Text = "Start 2nd half now", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		UiTheme.StylePrimaryButton(readyBtn, height: 40);
		readyBtn.Pressed += () => _engine.QueueCommand(new MatchCommand { IsHome = true, Type = MatchCommandType.ReadySecondHalf });
		htBtnRow.AddChild(readyBtn);

		// Bespoke 2D Pixel Penalty Goal Visual Screen (Option B real-time multiplayer ready!)
		var penCenter = new CenterContainer { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		pitchHost.AddChild(penCenter);
		_penaltyOverlay = new PenaltyGoalOverlay(_rendererScene) { ZIndex = 60 };
		_penaltyOverlay.ZoneSelected += zone =>
		{
			var cmdType = _engine.PenaltyAttackerHome ? MatchCommandType.PenaltyAim : MatchCommandType.GkDive;
			_engine.QueueCommand(new MatchCommand { IsHome = true, Type = cmdType, IntValue = (int)zone });
		};
		penCenter.AddChild(_penaltyOverlay);

		// Broadcast VAR Check Overlay (borderline penalties & red cards)
		var varCenter = new CenterContainer { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		pitchHost.AddChild(varCenter);
		_varOverlay = new VarCheckOverlay();
		varCenter.AddChild(_varOverlay);

		// Slow-Motion Goal Replay Badge (top-right inside pitchHost with Skip button)
		_replayBanner = new PanelContainer
		{
			Visible = false,
			AnchorLeft = 1f,
			AnchorRight = 1f,
			OffsetLeft = -212f,
			OffsetTop = 10f,
			OffsetRight = -10f,
			OffsetBottom = 46f,
			ZIndex = 70
		};
		_replayBanner.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(new Color(0.06f, 0.04f, 0.04f, 0.92f), radius: 8, padH: 10, padV: 4, border: Color.FromHtml("#EF4444"), borderWidth: 1));
		var rpRow = new HBoxContainer();
		rpRow.AddThemeConstantOverride("separation", 8);
		_replayBanner.AddChild(rpRow);
		var rpDot = new Label { Text = "● REPLAY 0.6x", SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(rpDot, 18);
		rpDot.AddThemeColorOverride("font_color", Color.FromHtml("#FCA5A5"));
		rpRow.AddChild(rpDot);
		var rpSkip = new Button { Text = "Skip", CustomMinimumSize = new Vector2(52, 26) };
		UiTheme.StyleSecondaryButton(rpSkip, height: 26);
		rpSkip.Pressed += StopGoalReplay;
		rpRow.AddChild(rpSkip);
		_pitchOverlayLayer.AddChild(_replayBanner);

		// Full-Time Match Summary & Dynamic Player Ratings Screen (mounted on root MatchView so it never clips!)
		_ftOverlay = new FullTimeSummaryOverlay(_rendererScene);
		_ftOverlay.NextMatchPressed += StartNewLiveMatch;
		AddChild(_ftOverlay);

		// Live 5-Man Bench Substitutions Modal (mounted on root MatchView so it never clips inside pitchHost!)
		_subsOverlay = new LiveSubsOverlay(_rendererScene, (p, isGk) => BuildTeamKitAppearance(p.Appearance, true, isGk));
		_subsOverlay.SubstitutionRequested += (outId, inId) =>
		{
			_engine.QueueCommand(new MatchCommand { IsHome = true, Type = MatchCommandType.Substitute, OutPlayerId = outId, InPlayerId = inId });
		};
		AddChild(_subsOverlay);

		// Clickable Player Profile Modal (Home editable + Away read-only scouting!)
		_detailModal = new PlayerDetailModal { ZIndex = 75 };
		AddChild(_detailModal);

		// Live Touchline Tactical Controls Bar (refined emerald active pills!)
		var controlsPanel = new PanelContainer();
		controlsPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 12, padH: 14, padV: 10));
		leftCol.AddChild(controlsPanel);

		var ctrlRow = new HBoxContainer();
		ctrlRow.AddThemeConstantOverride("separation", 6);
		controlsPanel.AddChild(ctrlRow);

		ctrlRow.AddChild(MakeSmallIcon("mentality", UiTheme.TextSecondary));
		ctrlRow.AddChild(MakeCtrlLabel("Mentality"));
		_defendBtn = MakeToggleBtn("Defend", () => SetLiveMentality(25));
		_balancedBtn = MakeToggleBtn("Balanced", () => SetLiveMentality(55));
		_attackBtn = MakeToggleBtn("Attack", () => SetLiveMentality(85));
		ctrlRow.AddChild(_defendBtn);
		ctrlRow.AddChild(_balancedBtn);
		ctrlRow.AddChild(_attackBtn);

		ctrlRow.AddChild(new Control { CustomMinimumSize = new Vector2(4, 0) });
		ctrlRow.AddChild(MakeSmallIcon("pressing", UiTheme.TextSecondary));
		ctrlRow.AddChild(MakeCtrlLabel("Press"));
		_pressLowBtn = MakeToggleBtn("Low", () => SetLivePressing(25));
		_pressMedBtn = MakeToggleBtn("Med", () => SetLivePressing(55));
		_pressHighBtn = MakeToggleBtn("High", () => SetLivePressing(85));
		ctrlRow.AddChild(_pressLowBtn);
		ctrlRow.AddChild(_pressMedBtn);
		ctrlRow.AddChild(_pressHighBtn);

		ctrlRow.AddChild(new Control { SizeFlagsHorizontal = SizeFlags.ExpandFill });

		_subsBtn = new Button { Text = "Subs & tactics (5)", Icon = LoadIcon("subs"), CustomMinimumSize = new Vector2(158, 34) };
		UiTheme.StyleSecondaryButton(_subsBtn, height: 34);
		_subsBtn.Pressed += () => _subsOverlay.Open(_engine);
		ctrlRow.AddChild(_subsBtn);

		// Right Column: Comparison Stat Bars & Commentary Ticker
		var rightPanel = new PanelContainer
		{
			CustomMinimumSize = new Vector2(316, 0),
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 0.95f
		};
		rightPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 14, padH: 16, padV: 14));
		split.AddChild(rightPanel);

		var rvbox = new VBoxContainer();
		rvbox.AddThemeConstantOverride("separation", 8);
		rightPanel.AddChild(rvbox);

		// Right Sidebar Tab Switcher (Stats | Ratings | Lineups)
		var rTabRow = new HBoxContainer();
		rTabRow.AddThemeConstantOverride("separation", 6);
		rvbox.AddChild(rTabRow);

		_rTabStatsBtn = new Button { Text = "Stats", Icon = LoadIcon("matchday"), SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_rTabRatingsBtn = new Button { Text = "Ratings", Icon = LoadIcon("stamina"), SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_rTabLineupsBtn = new Button { Text = "Lineups", Icon = LoadIcon("squad"), SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_rTabStatsBtn.Pressed += () => SetRightTab(0);
		_rTabRatingsBtn.Pressed += () => SetRightTab(1);
		_rTabLineupsBtn.Pressed += () => SetRightTab(2);
		rTabRow.AddChild(_rTabStatsBtn);
		rTabRow.AddChild(_rTabRatingsBtn);
		rTabRow.AddChild(_rTabLineupsBtn);

		// TAB 0: Live Stats + Commentary
		_statsPane = new VBoxContainer { SizeFlagsVertical = SizeFlags.ExpandFill };
		_statsPane.AddThemeConstantOverride("separation", 7);
		rvbox.AddChild(_statsPane);

		_possRow = AddStatBarRow(_statsPane, "matchday", "Possession");
		_passRow = AddStatBarRow(_statsPane, "pass", "Passes");
		_shotRow = AddStatBarRow(_statsPane, "shot", "Shots");
		_saveRow = AddStatBarRow(_statsPane, "save", "GK saves");
		_tackleRow = AddStatBarRow(_statsPane, "tackling", "Tackles");
		_interceptRow = AddStatBarRow(_statsPane, "intercept", "Interceptions");
		_foulRow = AddStatBarRow(_statsPane, "foul", "Fouls");
		_staminaRow = AddStatBarRow(_statsPane, "stamina", "Avg stamina");

		_setPieceStrip = new Label
		{
			Text = "CRN 0-0  ·  FK 0-0  ·  THR 0-0  ·  OFF 0-0  ·  VAR 0",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		_setPieceStrip.AddThemeFontSizeOverride("font_size", 13);
		_setPieceStrip.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		_statsPane.AddChild(_setPieceStrip);

		_statsPane.AddChild(UiTheme.MakeChalkRule());

		var commHeadRow = new HBoxContainer();
		commHeadRow.AddThemeConstantOverride("separation", 8);
		_statsPane.AddChild(commHeadRow);
		commHeadRow.AddChild(MakeSmallIcon("commentary", UiTheme.TextSecondary, 17));
		var commHeader = new Label { Text = "Live commentary" };
		UiTheme.ApplyDisplayFont(commHeader, 22);
		commHeader.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		commHeadRow.AddChild(commHeader);

		_commentaryBox = new RichTextLabel
		{
			BbcodeEnabled = true,
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			ScrollFollowing = true
		};
		_commentaryBox.AddThemeFontSizeOverride("normal_font_size", 14);
		_commentaryBox.AddThemeColorOverride("default_color", UiTheme.TextSecondary);
		_statsPane.AddChild(_commentaryBox);

		// TAB 1: Live Player Ratings (BOTH Home & Away!)
		_ratingsPane = new VBoxContainer { Visible = false, SizeFlagsVertical = SizeFlags.ExpandFill };
		_ratingsPane.AddThemeConstantOverride("separation", 8);
		rvbox.AddChild(_ratingsPane);

		var ratSwitch = new HBoxContainer();
		ratSwitch.AddThemeConstantOverride("separation", 6);
		_ratingsPane.AddChild(ratSwitch);

		_ratHomeBtn = new Button { Text = "Home", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_ratAwayBtn = new Button { Text = "Away", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_ratHomeBtn.Pressed += () => { _ratingsShowHome = true; RefreshLiveRatingsPane(); };
		_ratAwayBtn.Pressed += () => { _ratingsShowHome = false; RefreshLiveRatingsPane(); };
		ratSwitch.AddChild(_ratHomeBtn);
		ratSwitch.AddChild(_ratAwayBtn);

		var ratScroll = new ScrollContainer { SizeFlagsVertical = SizeFlags.ExpandFill, HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled };
		_ratingsPane.AddChild(ratScroll);

		_liveRatingsList = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_liveRatingsList.AddThemeConstantOverride("separation", 6);
		ratScroll.AddChild(_liveRatingsList);

		// TAB 2: Visual Lineups & Formations (Mowed Mini-Pitch + Team Badges + Tactics Chips!)
		_lineupsPane = new VBoxContainer { Visible = false, SizeFlagsVertical = SizeFlags.ExpandFill };
		_lineupsPane.AddThemeConstantOverride("separation", 8);
		rvbox.AddChild(_lineupsPane);

		var linSwitch = new HBoxContainer();
		linSwitch.AddThemeConstantOverride("separation", 6);
		_lineupsPane.AddChild(linSwitch);

		_linHomeBtn = new Button { Text = "Home", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_linAwayBtn = new Button { Text = "Away", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_linHomeBtn.Pressed += () => { _lineupsShowHome = true; RefreshLiveLineupsPane(); };
		_linAwayBtn.Pressed += () => { _lineupsShowHome = false; RefreshLiveLineupsPane(); };
		linSwitch.AddChild(_linHomeBtn);
		linSwitch.AddChild(_linAwayBtn);

		var linScroll = new ScrollContainer { SizeFlagsVertical = SizeFlags.ExpandFill, HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled };
		_lineupsPane.AddChild(linScroll);

		var linMargin = new MarginContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		linMargin.AddThemeConstantOverride("margin_right", 8);
		linScroll.AddChild(linMargin);

		_liveLineupsBox = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_liveLineupsBox.AddThemeConstantOverride("separation", 6);
		linMargin.AddChild(_liveLineupsBox);

		SetRightTab(0);
	}

	private Button MakeTeamTalkBtn(string label, TeamTalkOption opt)
	{
		var btn = new Button { Text = label, SizeFlagsHorizontal = SizeFlags.ExpandFill };
		UiTheme.StyleSecondaryButton(btn, height: 36);
		btn.Pressed += () =>
		{
			_engine.QueueCommand(new MatchCommand { IsHome = true, Type = MatchCommandType.TeamTalk, IntValue = (int)opt });
			for (int i = 0; i < 3; i++)
				StyleEmeraldPill(_teamTalkBtns[i], i == (int)opt);
			RefreshLiveControlStates();
		};
		return btn;
	}

	private static Texture2D LoadIcon(string name) =>
		ResourceLoader.Load<Texture2D>($"res://assets/icons/icon_{name}.png");

	private static TextureRect MakeSmallIcon(string name, Color tint, int size = 15) => new()
	{
		Texture = LoadIcon(name),
		CustomMinimumSize = new Vector2(size, size),
		StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
		ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
		TextureFilter = TextureFilterEnum.Linear,
		Modulate = tint,
		SizeFlagsVertical = SizeFlags.ShrinkCenter,
		MouseFilter = MouseFilterEnum.Ignore
	};

	private static StatBarRow AddStatBarRow(VBoxContainer parent, string iconName, string title)
	{
		var box = new VBoxContainer();
		box.AddThemeConstantOverride("separation", 2);
		parent.AddChild(box);

		var labelRow = new HBoxContainer();
		labelRow.AddThemeConstantOverride("separation", 4);
		box.AddChild(labelRow);

		var leftVal = new Label { Text = "0", CustomMinimumSize = new Vector2(40, 0) };
		leftVal.AddThemeFontSizeOverride("font_size", 15);
		leftVal.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		labelRow.AddChild(leftVal);

		var midWrap = new HBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, Alignment = BoxContainer.AlignmentMode.Center };
		midWrap.AddThemeConstantOverride("separation", 5);
		midWrap.AddChild(MakeSmallIcon(iconName, UiTheme.TextMuted, 13));
		var midTitle = new Label { Text = title };
		midTitle.AddThemeFontSizeOverride("font_size", 14);
		midTitle.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		midWrap.AddChild(midTitle);
		labelRow.AddChild(midWrap);

		var rightVal = new Label { Text = "0", CustomMinimumSize = new Vector2(40, 0), HorizontalAlignment = HorizontalAlignment.Right };
		rightVal.AddThemeFontSizeOverride("font_size", 15);
		rightVal.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		labelRow.AddChild(rightVal);

		var barRow = new HBoxContainer { CustomMinimumSize = new Vector2(0, 5) };
		barRow.AddThemeConstantOverride("separation", 2);
		box.AddChild(barRow);

		var leftBar = new ColorRect { Color = UiTheme.Accent, SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsStretchRatio = 1f };
		var rightBar = new ColorRect { Color = Color.FromHtml("#C4555A"), SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsStretchRatio = 1f };
		barRow.AddChild(leftBar);
		barRow.AddChild(rightBar);

		return new StatBarRow { LeftVal = leftVal, RightVal = rightVal, LeftBar = leftBar, RightBar = rightBar };
	}

	private static void UpdateStatBar(StatBarRow row, int left, int right, string suffix = "")
	{
		row.LeftVal.Text = $"{left}{suffix}";
		row.RightVal.Text = $"{right}{suffix}";
		int sum = left + right;
		row.LeftBar.SizeFlagsStretchRatio = sum > 0 ? Math.Max(0.05f, (float)left / sum) : 0.5f;
		row.RightBar.SizeFlagsStretchRatio = sum > 0 ? Math.Max(0.05f, (float)right / sum) : 0.5f;
	}

	private static Label MakeCtrlLabel(string text)
	{
		var l = new Label { Text = text, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		l.AddThemeFontSizeOverride("font_size", 15);
		l.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		return l;
	}

	private static Button MakeToggleBtn(string text, Action onClick)
	{
		var b = new Button { Text = text, CustomMinimumSize = new Vector2(60, 34) };
		UiTheme.StyleSecondaryButton(b, height: 34);
		b.Pressed += onClick;
		return b;
	}

	private void RefreshLiveControlStates()
	{
		int m = _engine.HomeTactics.Mentality;
		int p = _engine.HomeTactics.Pressing;
		StyleEmeraldPill(_defendBtn, m < 40);
		StyleEmeraldPill(_balancedBtn, m >= 40 && m <= 70);
		StyleEmeraldPill(_attackBtn, m > 70);
		StyleEmeraldPill(_pressLowBtn, p < 40);
		StyleEmeraldPill(_pressMedBtn, p >= 40 && p <= 70);
		StyleEmeraldPill(_pressHighBtn, p > 70);
	}

	private static void StyleNeutralActiveTab(Button btn, bool active)
	{
		btn.AddThemeConstantOverride("icon_max_width", 16);
		btn.TextureFilter = TextureFilterEnum.Linear;
		if (!active)
		{
			UiTheme.StyleSecondaryButton(btn, height: 34);
			return;
		}
		var box = new StyleBoxFlat
		{
			BgColor = UiTheme.BgRaised,
			BorderColor = UiTheme.Accent,
			BorderWidthBottom = 2,
			CornerRadiusTopLeft = 8,
			CornerRadiusTopRight = 8,
			CornerRadiusBottomLeft = 0,
			CornerRadiusBottomRight = 0,
			ContentMarginLeft = 10,
			ContentMarginRight = 10,
			ContentMarginTop = 5,
			ContentMarginBottom = 5
		};
		btn.AddThemeStyleboxOverride("normal", box);
		btn.AddThemeStyleboxOverride("hover", box);
		btn.AddThemeStyleboxOverride("pressed", box);
		btn.AddThemeStyleboxOverride("focus", box);
		btn.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("font_hover_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("font_pressed_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_normal_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_hover_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_pressed_color", UiTheme.TextPrimary);
	}

	private static void StyleEmeraldPill(Button btn, bool active)
	{
		btn.AddThemeConstantOverride("icon_max_width", 16);
		btn.TextureFilter = TextureFilterEnum.Linear;
		if (!active)
		{
			UiTheme.StyleSecondaryButton(btn, height: 34);
			return;
		}
		var box = UiTheme.MakePanel(new Color(0.11f, 0.24f, 0.17f, 1f), radius: 8, padH: 10, padV: 5, border: UiTheme.Accent, borderWidth: 1);
		btn.AddThemeStyleboxOverride("normal", box);
		btn.AddThemeStyleboxOverride("hover", box);
		btn.AddThemeStyleboxOverride("pressed", box);
		btn.AddThemeStyleboxOverride("focus", box);
		btn.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("font_hover_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("font_pressed_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_normal_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_hover_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_pressed_color", UiTheme.TextPrimary);
	}

	private void SetLiveMentality(int val)
	{
		SquadManager.Instance.Tactics.Mentality = val;
		_engine.QueueCommand(new MatchCommand { IsHome = true, Type = MatchCommandType.SetMentality, IntValue = val });
		RefreshLiveControlStates();
	}

	private void SetLivePressing(int val)
	{
		SquadManager.Instance.Tactics.Pressing = val;
		_engine.QueueCommand(new MatchCommand { IsHome = true, Type = MatchCommandType.SetPressing, IntValue = val });
		RefreshLiveControlStates();
	}

	private void CycleSpeed()
	{
		_simSpeed = _simSpeed switch
		{
			< 1.5f => 2f,
			< 3.0f => 4f,
			_ => 1f
		};
		_speedBtn.Text = $"{(int)_simSpeed}x";
	}

	public void ToggleKickoffForCapture()
	{
		if (_paused && _engine.Phase != MatchPhase.FullTime)
		{
			_waitingForKickoff = false;
			_tunnelWalkProgress = 0f;
			_kickoffWalkTimer = 0f;
			_paused = false;
			_simSpeed = 4f;
			_speedBtn.Text = "4x";
			_pauseBtn.Text = "Pause";
			_pauseBtn.Icon = LoadIcon("pause");
			UiTheme.StyleSecondaryButton(_pauseBtn, height: 36);
		}
	}

	private void StylePrimaryActionBtn(Button btn, string text, string iconName)
	{
		btn.Text = text;
		btn.Icon = LoadIcon(iconName);
		UiTheme.StylePrimaryButton(btn, height: 36);
		btn.AddThemeColorOverride("icon_normal_color", UiTheme.DarkInk);
		btn.AddThemeColorOverride("icon_hover_color", UiTheme.DarkInk);
		btn.AddThemeColorOverride("icon_pressed_color", UiTheme.DarkInk);
		btn.AddThemeColorOverride("icon_focus_color", UiTheme.DarkInk);
	}

	private void StyleSecondaryActionBtn(Button btn, string text, string iconName)
	{
		btn.Text = text;
		btn.Icon = LoadIcon(iconName);
		UiTheme.StyleSecondaryButton(btn, height: 36);
		btn.AddThemeColorOverride("icon_normal_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_hover_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_pressed_color", UiTheme.TextPrimary);
		btn.AddThemeColorOverride("icon_focus_color", UiTheme.TextPrimary);
	}

	public void PreparePreviewMatch()
	{
		StartNewLiveMatch();
		// Stay paused at 00' with an empty pitch (players waiting in tunnel!) until user clicks Kick off
		_waitingForKickoff = true;
		_tunnelWalkProgress = 1f;
		_kickoffWalkTimer = 0f;
		_paused = true;
		StylePrimaryActionBtn(_pauseBtn, "Kick off", "play");
		ApplyPreKickoffHiddenState();
	}

	private void ApplyPreKickoffHiddenState()
	{
		Vector2 tunnelPos = new(MatchSimulationEngine.PitchWidth * 0.5f, MatchSimulationEngine.PitchHeight + 8f);
		foreach (var (_, node) in _agentVisuals)
		{
			node.Position = tunnelPos;
			node.Modulate = new Color(1f, 1f, 1f, 0f);
			node.Visible = false;
		}
		foreach (var lbl in _agentNameLabels.Values)
			lbl.Visible = false;
		_carrierPill.Visible = false;
		_homeCornerHud.Visible = false;
		_awayCornerHud.Visible = false;
		_pitchDrawer.QueueRedraw();
	}

	private void StartNewLiveMatch()
	{
		_rewardPaid = false;
		_waitingForKickoff = false;
		_paused = false;
		_pauseBtn.Disabled = false;
		_pauseBtn.Text = "Pause";
		_pauseBtn.Icon = LoadIcon("pause");
		StyleEmeraldPill(_pauseBtn, false);
		_summaryBtn.Visible = false;
		_replayBtn.Visible = false;
		StopGoalReplay();
		_varOverlay.Visible = false;
		_trauma = 0f;
		_goalBannerTimer = 0f;
		_wasGoalCelebration = false;
		_goalOverlay.Visible = false;
		_halfTimeOverlay.Visible = false;
		_penaltyOverlay.Visible = false;
		_subsOverlay.Visible = false;
		_ftOverlay.Visible = false;
		_addedTimeBadge.Visible = false;
		_commentaryLines.Clear();
		_commentaryBox.Text = "";
		foreach (var c in _callouts) c.label.QueueFree();
		_callouts.Clear();

		SquadManager.Instance.EnsureValidLineup();
		var activeSlots = SquadManager.Instance.GetActiveSlots();
		var ownedMap = CollectionManager.Instance.GetOwnedCharacters().ToDictionary(c => c.PlayerId);
		var gen = new CharacterGenerator();

		var homeLineup = new List<(CharacterData, FormationSlot)>();
		for (int i = 0; i < activeSlots.Length; i++)
		{
			string id = i < SquadManager.Instance.StartingSlotPlayerIds.Count
				? SquadManager.Instance.StartingSlotPlayerIds[i]
				: string.Empty;
			var p = ownedMap.TryGetValue(id, out var owned)
				? owned
				: gen.GenerateById($"SUB-HOME-{i}", activeSlots[i].Position, PlayerRarity.Common);
			homeLineup.Add((p, activeSlots[i]));
		}

		// Scale live exhibition opponent close to player's Team OVR for competitive matches
		int homeAvgOvr = homeLineup.Count > 0 ? (int)Math.Round(homeLineup.Average(x => x.Item1.Overall)) : 65;
		PlayerRarity botRarity = homeAvgOvr >= 86 ? PlayerRarity.Epic
			: homeAvgOvr >= 76 ? PlayerRarity.Rare
			: PlayerRarity.Common;

		int botSeed = _matchCounter++;
		string botName = BotClubNames[botSeed % BotClubNames.Length];
		var botForm = MatchFormatConfig.AllFormations[botSeed % MatchFormatConfig.AllFormations.Count];
		var botLineup = new List<(CharacterData, FormationSlot)>();
		for (int i = 0; i < botForm.Slots.Length; i++)
		{
			var bp = gen.GenerateById($"BOT-{botSeed}-P{i}", botForm.Slots[i].Position, botRarity);
			botLineup.Add((bp, botForm.Slots[i]));
		}

		var botTactics = new TacticsConfig
		{
			FormationId = botForm.Id,
			Style = (PlayStyle)(botSeed % 5),
			Pressing = 50,
			Mentality = 50,
			Tempo = 55
		};

		string[] awayHexes = { "#E1424A", "#2563EB", "#F97316", "#9333EA", "#0EA5E9", "#DC2626", "#D97706", "#4F46E5" };
		string[] awayPats = { "solid", "stripes", "hoops", "chest_band", "sash", "halves" };
		int botIdx = Math.Abs(botSeed) % awayHexes.Length;
		_awayKitHex = awayHexes[botIdx];
		_awayKitPattern = awayPats[Math.Abs(botSeed) % awayPats.Length];
		var botShape = (BadgeShape)(Math.Abs(botSeed) % Enum.GetValues<BadgeShape>().Length);
		var botEmblem = (BadgeEmblem)(Math.Abs(botSeed / 3) % Enum.GetValues<BadgeEmblem>().Length);
		_awayBadgeShape = botShape;
		_awayBadgeEmblem = botEmblem;
		_awayBadge.Apply(botShape, botEmblem, _awayKitHex, "#F8FAFC");
		_homeCornerHud.SetTeamAccent(Color.FromHtml(ClubIdentity.Instance.Data.KitPrimaryHex));
		_awayCornerHud.SetTeamAccent(Color.FromHtml(_awayKitHex));

		_engine.StartMatch(
			$"MATCH-{botSeed}-{DateTime.UtcNow.Ticks % 10000}",
			ClubIdentity.Instance.Data.ClubName, homeLineup, SquadManager.Instance.Tactics,
			botName, botLineup, botTactics);

		// Load the 5 active Matchday Subs (from SquadManager.SubPlayerIds) into the match engine!
		var benchPlayers = SquadManager.Instance.SubPlayerIds
			.Where(id => ownedMap.ContainsKey(id))
			.Select(id => ownedMap[id])
			.ToList();
		_engine.SetHomeBench(benchPlayers);

		// Load 5 rival Away bench players so Away AI makes realistic fatigue substitutions!
		var awayBench = new List<CharacterData>();
		PlayerPosition[] benchPos = { PlayerPosition.ATT, PlayerPosition.MID, PlayerPosition.DEF, PlayerPosition.MID, PlayerPosition.GK };
		for (int i = 0; i < benchPos.Length; i++)
			awayBench.Add(gen.GenerateById($"BOT-{botSeed}-SUB{i}", benchPos[i], botRarity));
		_engine.SetAwayBench(awayBench);

		_tunnelWalkProgress = 0f;
		_kickoffWalkDur = 1.15f;
		_kickoffWalkTimer = 1.15f;
		foreach (var w in _walkingOffSprites) w.node.QueueFree();
		_walkingOffSprites.Clear();
		_walkingInAgents.Clear();

		RebuildPlayerSprites();
		RefreshLiveControlStates();
		_kickoffBtn.Text = "Restart";
	}

	private AppearanceConfig BuildTeamKitAppearance(AppearanceConfig src, bool isHome, bool isGk)
	{
		return isHome
			? ClubIdentity.Instance.ApplyHomeKit(src, isGk)
			: ClubIdentity.Instance.ApplyAwayKit(src, isGk, awayPrimaryHex: _awayKitHex, awayPattern: _awayKitPattern);
	}

	private void RebuildPlayerSprites()
	{
		foreach (Node child in _playersLayer.GetChildren())
			child.QueueFree();
		foreach (var lbl in _agentNameLabels.Values)
			lbl.QueueFree();
		_agentNameLabels.Clear();
		_agentVisuals.Clear();

		foreach (var a in _engine.Agents)
		{
			var rend = _rendererScene.Instantiate<CharacterRenderer>();
			rend.ScaleMode = CharacterScaleMode.Pitch24;
			rend.Scale = new Vector2(1.45f, 1.45f);
			rend.Position = a.Position;
			rend.EnableIdleAnimation = true;
			_playersLayer.AddChild(rend);
			rend.ApplyAppearance(BuildTeamKitAppearance(a.Player.Appearance, a.IsHome, a.SlotRole == PlayerPosition.GK));
			_agentVisuals.Add((a, rend));

			var nameLbl = new Label
			{
				Text = a.Player.DisplayName.Split(' ')[^1],
				HorizontalAlignment = HorizontalAlignment.Center,
				Size = new Vector2(90f, 18f),
				MouseFilter = MouseFilterEnum.Ignore
			};
			nameLbl.AddThemeFontSizeOverride("font_size", 13);
			nameLbl.AddThemeColorOverride("font_color", a.IsHome ? new Color(0.88f, 0.99f, 0.92f, 0.92f) : new Color(1.0f, 0.88f, 0.89f, 0.90f));
			nameLbl.AddThemeColorOverride("font_outline_color", new Color(0f, 0f, 0f, 0.90f));
			nameLbl.AddThemeConstantOverride("outline_size", 3);
			_pitchOverlayLayer.AddChild(nameLbl);
			_agentNameLabels[a] = nameLbl;
		}
	}

	private void OnMatchSoundTriggered(MatchSoundKind kind)
	{
		if (!IsVisibleInTree() || _paused) return;
		var audio = AudioManager.Instance;
		if (audio == null) return;

		switch (kind)
		{
			case MatchSoundKind.Pass: audio.PlayPass(); break;
			case MatchSoundKind.LongKick: audio.PlayLongKick(); break;
			case MatchSoundKind.Shot: audio.PlayShot(); break;
			case MatchSoundKind.Tackle: audio.PlayTackle(); break;
			case MatchSoundKind.Save: audio.PlaySave(parried: false); break;
			case MatchSoundKind.Parry: audio.PlaySave(parried: true); break;
			case MatchSoundKind.PostClang: audio.PlayPostClang(); break;
			case MatchSoundKind.WideMiss: audio.PlayCrowdOoh(); break;
			case MatchSoundKind.Whistle: audio.PlayWhistle(); break;
		}
	}

	private void StartGoalReplay()
	{
		if (_engine.LastGoalReplayFrames.Count < 6) return;
		_isPlayingReplay = true;
		_replayCursor = 0f;
		_goalOverlay.Visible = false;
		_replayBanner.Visible = true;
		AudioManager.Instance?.SetMatchCrowdAmbience(true, 0.72f);
	}

	private void StopGoalReplay()
	{
		if (!_isPlayingReplay) return;
		_isPlayingReplay = false;
		_replayBanner.Visible = false;
		_pitchDrawer.ReplayBallOverride = null;
		foreach (var (agent, node) in _agentVisuals)
		{
			node.Position = agent.Position;
			node.ZIndex = 10 + (int)(agent.Position.Y * 0.1f);
		}
		_pitchDrawer.QueueRedraw();
	}

	private void OnVarCheckStarted(VarReason reason, bool forHome, string subjectName)
	{
		// Clear lingering FREE KICK / FOUL callouts so nothing collides behind the VAR broadcast card
		foreach (var c in _callouts) c.label.QueueFree();
		_callouts.Clear();
		_varOverlay.Open(reason, subjectName);
		AudioManager.Instance?.SetMatchCrowdAmbience(true, 0.90f);
	}

	private void OnVarCheckResolved(VarReason reason, bool forHome, string outcomeLabel, bool overturned)
	{
		_varOverlay.ShowOutcome(outcomeLabel, overturned);
		if (overturned) AudioManager.Instance?.PlayCrowdOoh();
		else AudioManager.Instance?.PlayCrowdRoar();
	}

	private void OnGoalScored(bool homeScored, MatchAgent scorer, MatchAgent? assister)
	{
		_replayBtn.Visible = _engine.LastGoalReplayFrames.Count >= 6;
		_trauma = 0.78f;
		AudioManager.Instance?.PlayGoal();

		if (homeScored)
			CollectionManager.Instance.RecordGoal(scorer.Player.PlayerId, assister?.Player.PlayerId);

		bool draw = _engine.Stats.HomeGoals == _engine.Stats.AwayGoals;
		bool scorerWin = scorer.IsHome ? _engine.Stats.HomeGoals > _engine.Stats.AwayGoals : _engine.Stats.AwayGoals > _engine.Stats.HomeGoals;
		var kit = BuildTeamKitAppearance(scorer.Player.Appearance, scorer.IsHome, scorer.SlotRole == PlayerPosition.GK);
		_goalOverlay.ShowGoal(
			homeScored, scorer, assister, kit,
			_engine.FormattedClock, _engine.Stats.HomeGoals, _engine.Stats.AwayGoals,
			scorer.ComputeRating(scorerWin, draw));
		_goalBannerTimer = 1.85f;
	}

	private void OnSaveMade(bool homeGk, MatchAgent gk)
	{
		if (homeGk)
			CollectionManager.Instance.RecordSave(gk.Player.PlayerId);
	}

	private void OnPitchCallout(Vector2 pos, string text, Color color)
	{
		Vector2 scale = _worldRoot.Scale;
		Vector2 screenPos = pos * scale;
		Vector2 hostSz = _pitchOverlayLayer.Size;
		float cx = Mathf.Clamp(screenPos.X - 60f, 8f, Mathf.Max(8f, hostSz.X - 128f));
		// Keep callouts safely ABOVE the 58px bottom-left & bottom-right FIFA corner HUD chips
		float maxY = Mathf.Max(12f, hostSz.Y - 90f);
		float cy = Mathf.Clamp(screenPos.Y, 12f, maxY);

		// Nudge upward if overlapping another active callout
		for (int attempt = 0; attempt < 4; attempt++)
		{
			bool collides = false;
			foreach (var (existing, _, _) in _callouts)
			{
				if (Mathf.Abs(existing.Position.X - cx) < 98f && Mathf.Abs(existing.Position.Y - cy) < 28f)
				{
					collides = true;
					break;
				}
			}
			if (!collides) break;
			cy = Mathf.Clamp(cy - 28f, 12f, maxY);
		}

		var lbl = new Label
		{
			Text = text,
			HorizontalAlignment = HorizontalAlignment.Center,
			Size = new Vector2(120f, 24f),
			Position = new Vector2(cx, cy),
			ZIndex = 30,
			MouseFilter = MouseFilterEnum.Ignore
		};
		UiTheme.ApplyDisplayFont(lbl, 21);
		lbl.AddThemeColorOverride("font_color", color);
		lbl.AddThemeColorOverride("font_outline_color", new Color(0f, 0f, 0f, 0.92f));
		lbl.AddThemeConstantOverride("outline_size", 4);
		_pitchOverlayLayer.AddChild(lbl);
		_callouts.Add((lbl, 0.95f, 0.95f));
	}

	private void OnPlayerSubstitutedVisual(MatchAgent agent, CharacterData prevPlayer)
	{
		Vector2 dugout = agent.IsHome ? new Vector2(290f, MatchSimulationEngine.PitchHeight + 6f) : new Vector2(MatchSimulationEngine.PitchWidth - 290f, MatchSimulationEngine.PitchHeight + 6f);
		// Spawn outgoing player jogging off to their dugout!
		var outRend = _rendererScene.Instantiate<CharacterRenderer>();
		outRend.ScaleMode = CharacterScaleMode.Pitch24;
		outRend.Scale = new Vector2(1.45f, 1.45f);
		outRend.Position = agent.Position;
		outRend.EnableIdleAnimation = false;
		_playersLayer.AddChild(outRend);
		outRend.ApplyAppearance(BuildTeamKitAppearance(prevPlayer.Appearance, agent.IsHome, agent.SlotRole == PlayerPosition.GK));
		_walkingOffSprites.Add((outRend, agent.Position, dugout, 0f, 1.25f));

		// Incoming fresh player sprints in from the dugout onto their pitch spot!
		_walkingInAgents[agent] = (dugout, 0f, 1.10f);
		AudioManager.Instance?.PlayWhistle();
	}

	private void OnPlayerSubstituted(MatchAgent agent)
	{
		var pair = _agentVisuals.FirstOrDefault(v => v.agent == agent);
		if (pair.node != null)
			pair.node.ApplyAppearance(BuildTeamKitAppearance(agent.Player.Appearance, agent.IsHome, agent.SlotRole == PlayerPosition.GK));
		if (_agentNameLabels.TryGetValue(agent, out var lbl))
			lbl.Text = agent.Player.DisplayName.Split(' ')[^1];
	}

	private void OnHalfTimeStarted()
	{
		AudioManager.Instance?.PlayWhistle();
		var s = _engine.Stats;
		_htScoreLabel.Text = $"{_engine.HomeClubName}  {s.HomeGoals} - {s.AwayGoals}  {_engine.AwayClubName}";
		_htStatsLabel.Text = $"Poss {s.HomePossessionPct}%-{100 - s.HomePossessionPct}%  ·  Shots {s.HomeShots}-{s.AwayShots}  ·  Saves {s.HomeSaves}-{s.AwaySaves}  ·  Fouls {s.HomeFouls}-{s.AwayFouls}";
		for (int i = 0; i < 3; i++) StyleEmeraldPill(_teamTalkBtns[i], i == 1);
		_htTimerFill.AnchorRight = 1f;
		_halfTimeOverlay.Visible = true;
	}

	private void OnSecondHalfStarted()
	{
		_halfTimeOverlay.Visible = false;
		// Walk every player smoothly back out of the tunnel onto kickoff spots before 2nd-half play begins!
		_tunnelWalkProgress = 0f;
		_kickoffWalkDur = 1.25f;
		_kickoffWalkTimer = 1.25f;
	}

	private void OnPenaltyDuelStarted(bool attackerIsHome, MatchAgent? shooter, MatchAgent? gk)
	{
		AudioManager.Instance?.PlayWhistle();
		var gkKit = gk != null
			? BuildTeamKitAppearance(gk.Player.Appearance, gk.IsHome, true)
			: new AppearanceConfig { JerseyPrimaryHex = "#22D3EE" };
		_penaltyOverlay.Open(attackerIsHome, shooter, gk, gkKit);
	}

	private void OnPenaltyResolved(bool attackerHome, PenaltyZone aim, PenaltyZone dive, string outcome)
	{
		_penaltyOverlay.PlayResultAndHide(aim, dive, outcome);
	}

	private void OnPenaltyDuelEnded()
	{
		// PlayResultAndHide animates and closes smoothly after 0.95s
	}

	private void OnAddedTimeAnnounced(int extraMinutes)
	{
		AudioManager.Instance?.PlayWhistle();
		_addedTimeBadge.Text = $"+{extraMinutes}'";
		_addedTimeBadge.Visible = true;
	}

	private void OnCommentary(string line)
	{
		_commentaryLines.Add(line);
		if (_commentaryLines.Count > 45)
			_commentaryLines.RemoveAt(0);
		_commentaryBox.Text = string.Join("\n", _commentaryLines);
	}

	private void OnMatchFinished()
	{
		if (_rewardPaid) return;
		_rewardPaid = true;
		AudioManager.Instance?.PlayWhistle();
		AudioManager.Instance?.PlayCrowdRoar();
		AudioManager.Instance?.SetMatchCrowdAmbience(false);

		int reward = _engine.Stats.HomeGoals > _engine.Stats.AwayGoals ? 250
			: _engine.Stats.HomeGoals == _engine.Stats.AwayGoals ? 120
			: 60;
		_lastReward = reward;
		_summaryBtn.Visible = true;
		_pauseBtn.Disabled = true;
		CollectionManager.Instance.BeginBatch();
		try
		{
			CollectionManager.Instance.RecordMatchAppearance(_engine.Agents.Where(a => a.IsHome).Select(a => a.Player.PlayerId));
			foreach (var a in _engine.Agents.Where(a => a.IsHome && a.YellowCards > 0))
				CollectionManager.Instance.RecordYellowCard(a.Player.PlayerId);
			CollectionManager.Instance.AddCoins(reward);
		}
		finally
		{
			CollectionManager.Instance.EndBatch();
		}
		OnCommentary($"Match reward: +{reward} coins added to club budget");
		_kickoffBtn.Text = "Play next match";
		_ftOverlay.Open(_engine, reward, a => BuildTeamKitAppearance(a.Player.Appearance, a.IsHome, a.SlotRole == PlayerPosition.GK));
	}

	private void UpdateHud()
	{
		_clockLabel.Text = _engine.FormattedClock;
		_addedTimeBadge.Visible = _engine.InAddedTime && _engine.ActiveAddedMinutes > 0;
		if (_homeNameLabel.Text != _engine.HomeClubName) _homeNameLabel.Text = _engine.HomeClubName;
		if (_awayNameLabel.Text != _engine.AwayClubName) _awayNameLabel.Text = _engine.AwayClubName;
		string sc = $"{_engine.Stats.HomeGoals} - {_engine.Stats.AwayGoals}";
		if (_scoreNumLabel.Text != sc) _scoreNumLabel.Text = sc;

		if (_engine.Phase == MatchPhase.HalfTime)
		{
			_htTimerFill.AnchorRight = Mathf.Clamp(_engine.HalfTimeRemaining / MatchSimulationEngine.HalfTimeIntervalSeconds, 0f, 1f);
			_htTimerLabel.Text = $"2nd half starts in {Mathf.CeilToInt(_engine.HalfTimeRemaining)}s  (+8% stamina recovery)";
		}
		if (_engine.Phase == MatchPhase.PenaltyDuel && _penaltyOverlay.Visible)
			_penaltyOverlay.UpdateTimer(_engine.PenaltyTimer, MatchSimulationEngine.PenaltyDecisionSeconds);
		if (_engine.Phase == MatchPhase.VarCheck && _varOverlay.Visible)
			_varOverlay.UpdateProgress(_engine.VarTimer, MatchSimulationEngine.VarDurationSeconds);

		// Throttle live Ratings / Lineups sidebar rebuilds to ~3x/sec and ONLY when that tab is visible
		if (_rightTab == 1 || _rightTab == 2)
		{
			_rightTabRefreshAccum += (float)GetProcessDeltaTime();
			if (_rightTabRefreshAccum >= 0.35f)
			{
				_rightTabRefreshAccum = 0f;
				if (_rightTab == 1) RefreshLiveRatingsPane();
				else RefreshLiveLineupsPane();
			}
		}

		int subsLeft = MatchSimulationEngine.MaxSubsPerMatch - _engine.HomeSubsUsed;
		_subsBtn.Text = $"Subs & tactics ({subsLeft})";
		_subsBtn.Disabled = _engine.Phase == MatchPhase.FullTime;
		_pauseBtn.Disabled = _engine.Phase == MatchPhase.FullTime;
		if (!_waitingForKickoff && !_paused && _engine.Phase != MatchPhase.FullTime)
			UiTheme.StyleSecondaryButton(_subsBtn, height: 34);

		int homeStam = _engine.Agents.Where(a => a.IsHome).Select(a => (int)a.Stamina).DefaultIfEmpty(100).Sum() / 7;
		int awayStam = _engine.Agents.Where(a => !a.IsHome).Select(a => (int)a.Stamina).DefaultIfEmpty(100).Sum() / 7;
		int homePoss = _engine.Stats.HomePossessionPct;

		_refBadge.Text = $"Ref {_engine.RefereeStrictness}/5";
		_setPieceStrip.Text = $"Corners {_engine.Stats.HomeCorners}–{_engine.Stats.AwayCorners} · FK {_engine.Stats.HomeFreeKicks}–{_engine.Stats.AwayFreeKicks} · Throws {_engine.Stats.HomeThrowIns}–{_engine.Stats.AwayThrowIns} · Off {_engine.Stats.HomeOffsides}–{_engine.Stats.AwayOffsides} · VAR {_engine.Stats.VarChecks}";
		UpdateStatBar(_possRow, homePoss, 100 - homePoss, "%");
		UpdateStatBar(_passRow, _engine.Stats.HomePasses, _engine.Stats.AwayPasses);
		UpdateStatBar(_shotRow, _engine.Stats.HomeShots, _engine.Stats.AwayShots);
		UpdateStatBar(_saveRow, _engine.Stats.HomeSaves, _engine.Stats.AwaySaves);
		UpdateStatBar(_tackleRow, _engine.Stats.HomeTackles, _engine.Stats.AwayTackles);
		UpdateStatBar(_interceptRow, _engine.Stats.HomeInterceptions, _engine.Stats.AwayInterceptions);
		UpdateStatBar(_foulRow, _engine.Stats.HomeFouls, _engine.Stats.AwayFouls);
		UpdateStatBar(_staminaRow, homeStam, awayStam, "%");
	}

	public void SetRightTabForCapture(int idx) => SetRightTab(idx);

	private void SetRightTab(int idx)
	{
		_rightTab = idx;
		_statsPane.Visible = idx == 0;
		_ratingsPane.Visible = idx == 1;
		_lineupsPane.Visible = idx == 2;

		StyleNeutralActiveTab(_rTabStatsBtn, idx == 0);
		StyleNeutralActiveTab(_rTabRatingsBtn, idx == 1);
		StyleNeutralActiveTab(_rTabLineupsBtn, idx == 2);

		if (idx == 1) { _cachedRatingsSide = -1; RefreshLiveRatingsPane(); }
		else if (idx == 2) RefreshLiveLineupsPane();
	}

	private PanelContainer MakeSidebarIconPill(string iconName, string text, Color bg, Color fg)
	{
		var pill = new PanelContainer { MouseFilter = MouseFilterEnum.Ignore };
		pill.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(bg, radius: 5, padH: 4, padV: 1));
		var h = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		h.AddThemeConstantOverride("separation", 3);
		pill.AddChild(h);
		h.AddChild(MakeSmallIcon(iconName, fg, 11));
		var lbl = new Label { Text = text, MouseFilter = MouseFilterEnum.Ignore };
		lbl.AddThemeFontSizeOverride("font_size", 11);
		lbl.AddThemeColorOverride("font_color", fg);
		h.AddChild(lbl);
		return pill;
	}

	private PanelContainer MakeSidebarCardRect(Color col)
	{
		var p = new PanelContainer
		{
			CustomMinimumSize = new Vector2(8, 11),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		p.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(col, radius: 2, padH: 0, padV: 0, border: new Color(0f, 0f, 0f, 0.7f), borderWidth: 1));
		return p;
	}

	private void RefreshLiveRatingsPane()
	{
		if (_engine.Agents.Count == 0) return;
		_ratHomeBtn.Text = _engine.HomeClubName.Split(' ')[0];
		_ratAwayBtn.Text = _engine.AwayClubName.Split(' ')[0];
		StyleNeutralActiveTab(_ratHomeBtn, _ratingsShowHome);
		StyleNeutralActiveTab(_ratAwayBtn, !_ratingsShowHome);

		bool draw = _engine.Stats.HomeGoals == _engine.Stats.AwayGoals;
		bool homeWin = _engine.Stats.HomeGoals > _engine.Stats.AwayGoals;
		bool isTeamWin = _ratingsShowHome ? homeWin : (!homeWin && !draw);
		Color accent = _ratingsShowHome ? Color.FromHtml(ClubIdentity.Instance.Data.KitPrimaryHex) : Color.FromHtml(_awayKitHex);

		int sideKey = _ratingsShowHome ? 1 : 0;
		var list = _engine.Agents
			.Where(a => a.IsHome == _ratingsShowHome)
			.OrderByDescending(a => a.ComputeRating(isTeamWin, draw))
			.ToList();

		bool needRebuild = _cachedRatingsSide != sideKey || _liveRatingsList.GetChildCount() != list.Count;
		if (!needRebuild)
		{
			foreach (var a in list)
			{
				if (!_ratingRowCache.ContainsKey(a.Player.PlayerId)) { needRebuild = true; break; }
			}
		}

		if (needRebuild)
		{
			_cachedRatingsSide = sideKey;
			_ratingRowCache.Clear();
			foreach (Node n in _liveRatingsList.GetChildren()) n.QueueFree();

			foreach (var a in list)
			{
				int num = a.IsHome ? SquadManager.Instance.GetJerseyNumber(a.Player) : (a.Index % 7) + 1;
				var card = new PanelContainer { MouseDefaultCursorShape = CursorShape.PointingHand };
				card.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 10, padH: 7, padV: 6, border: UiTheme.Hairline, borderWidth: 1));
				var capturedAgent = a;
				card.GuiInput += ev =>
				{
					if (ev is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left)
					{
						int sn = capturedAgent.IsHome ? SquadManager.Instance.GetJerseyNumber(capturedAgent.Player) : (capturedAgent.Index % 7) + 1;
						_detailModal.OpenForMatchScout(capturedAgent.Player, sn, capturedAgent.IsHome);
					}
				};
				var row = new HBoxContainer();
				row.AddThemeConstantOverride("separation", 8);
				card.AddChild(row);

				// Crisp Card48 pixel bust portrait wearing uniform matchday kit!
				var pFrame = new PanelContainer { CustomMinimumSize = new Vector2(40, 42) };
				pFrame.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 7, padH: 1, padV: 1, border: accent, borderWidth: 1));
				var vpc = new SubViewportContainer { CustomMinimumSize = new Vector2(36, 38), Stretch = false, TextureFilter = TextureFilterEnum.Nearest };
				var vp = new SubViewport
				{
					Size = new Vector2I(36, 38),
					TransparentBg = true,
					CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
					RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
				};
				var rend = _rendererScene.Instantiate<CharacterRenderer>();
				rend.ScaleMode = CharacterScaleMode.Card48;
				rend.Position = new Vector2(18, 49);
				rend.Scale = new Vector2(1.05f, 1.05f);
				rend.EnableIdleAnimation = false;
				vp.AddChild(rend);
				rend.ApplyAppearance(BuildTeamKitAppearance(a.Player.Appearance, a.IsHome, a.SlotRole == PlayerPosition.GK));
				vpc.AddChild(vp);
				pFrame.AddChild(vpc);
				row.AddChild(pFrame);

				var info = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
				info.AddThemeConstantOverride("separation", 3);
				row.AddChild(info);

				var topLine = new HBoxContainer();
				topLine.AddThemeConstantOverride("separation", 5);
				info.AddChild(topLine);

				var posTag = new Label { Text = a.SlotLabel, CustomMinimumSize = new Vector2(22, 0) };
				posTag.AddThemeFontSizeOverride("font_size", 11);
				posTag.AddThemeColorOverride("font_color", UiTheme.TextMuted);
				topLine.AddChild(posTag);

				var rInfo = PlayerRoleCatalog.GetInfo(a.RoleStyle);
				var rolePill = new PanelContainer { SizeFlagsVertical = SizeFlags.ShrinkCenter, MouseFilter = MouseFilterEnum.Ignore };
				rolePill.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgRaised, radius: 4, padH: 4, padV: 0, border: UiTheme.Hairline, borderWidth: 1));
				var roleLbl = new Label { Text = rInfo.ShortCode, MouseFilter = MouseFilterEnum.Ignore };
				roleLbl.AddThemeFontSizeOverride("font_size", 11);
				roleLbl.AddThemeColorOverride("font_color", Color.FromHtml(rInfo.AccentHex));
				rolePill.AddChild(roleLbl);
				topLine.AddChild(rolePill);

				var nm = new Label { Text = $"#{num} {a.Player.DisplayName.Split(' ')[^1]}", SizeFlagsHorizontal = SizeFlags.ExpandFill, ClipText = true };
				nm.AddThemeFontSizeOverride("font_size", 14);
				nm.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
				topLine.AddChild(nm);

				var flag = UiTheme.MakeFlagIcon(a.Player.NationalityCode);
				flag.CustomMinimumSize = new Vector2(15, 10);
				topLine.AddChild(flag);

				// Visual Stamina bar + FotMob-style icon pills row!
				var botLine = new HBoxContainer();
				botLine.AddThemeConstantOverride("separation", 5);
				info.AddChild(botLine);

				var stamTrack = new ColorRect { Color = new Color(1f, 1f, 1f, 0.12f), CustomMinimumSize = new Vector2(56, 5), SizeFlagsVertical = SizeFlags.ShrinkCenter };
				var stamFill = new ColorRect { Color = UiTheme.Positive, AnchorRight = 1f, AnchorBottom = 1f };
				stamTrack.AddChild(stamFill);
				botLine.AddChild(stamTrack);

				var pills = new HBoxContainer();
				pills.AddThemeConstantOverride("separation", 3);
				botLine.AddChild(pills);

				var ratePill = new PanelContainer { CustomMinimumSize = new Vector2(40, 30), SizeFlagsVertical = SizeFlags.ShrinkCenter };
				var rLbl = new Label { Text = "6.2", HorizontalAlignment = HorizontalAlignment.Center, SizeFlagsVertical = SizeFlags.ShrinkCenter };
				UiTheme.ApplyDisplayFont(rLbl, 18);
				ratePill.AddChild(rLbl);
				row.AddChild(ratePill);

				_ratingRowCache[a.Player.PlayerId] = (card, stamFill, nm, pills, rLbl, ratePill);
				_liveRatingsList.AddChild(card);
			}
		}

		// Update ratings, stamina bars, icon badges & sort order smoothly in-place!
		for (int i = 0; i < list.Count; i++)
		{
			var a = list[i];
			if (!_ratingRowCache.TryGetValue(a.Player.PlayerId, out var ui)) continue;
			_liveRatingsList.MoveChild(ui.card, i);

			float rating = a.ComputeRating(isTeamWin, draw);
			Color rCol = rating >= 8.0f ? Color.FromHtml("#F2B738")
				: rating >= 7.0f ? Color.FromHtml("#4ADE80")
				: rating >= 6.0f ? UiTheme.TextPrimary
				: Color.FromHtml("#FB7185");
			Color rBg = rating >= 8.0f ? new Color(0.28f, 0.21f, 0.06f, 0.95f)
				: rating >= 7.0f ? new Color(0.08f, 0.28f, 0.16f, 0.95f)
				: rating >= 6.0f ? UiTheme.BgRaised
				: new Color(0.32f, 0.10f, 0.12f, 0.95f);

			ui.rateLbl.Text = $"{rating:F1}";
			ui.rateLbl.AddThemeColorOverride("font_color", rCol);
			ui.ratePill.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(rBg, radius: 7, padH: 4, padV: 2, border: rCol * new Color(1f, 1f, 1f, 0.45f), borderWidth: 1));

			float frac = Mathf.Clamp(a.Stamina / 100f, 0.04f, 1f);
			ui.stamFill.AnchorRight = frac;
			ui.stamFill.Color = a.Stamina >= 70f ? UiTheme.Positive : a.Stamina >= 45f ? UiTheme.Warning : UiTheme.Negative;

			foreach (Node p in ui.pills.GetChildren()) p.QueueFree();
			if (a.MatchGoals > 0)
				ui.pills.AddChild(MakeSidebarIconPill("matchday", $"{a.MatchGoals}", new Color(0.08f, 0.30f, 0.16f, 1f), Color.FromHtml("#4ADE80")));
			if (a.MatchAssists > 0)
				ui.pills.AddChild(MakeSidebarIconPill("pass", $"{a.MatchAssists}", new Color(0.06f, 0.24f, 0.30f, 1f), Color.FromHtml("#67E8F9")));
			if (a.SlotRole == PlayerPosition.GK && a.MatchSaves > 0)
				ui.pills.AddChild(MakeSidebarIconPill("save", $"{a.MatchSaves}", new Color(0.28f, 0.21f, 0.06f, 1f), Color.FromHtml("#F2B738")));
			else if (a.MatchTackles > 0)
				ui.pills.AddChild(MakeSidebarIconPill("tackling", $"{a.MatchTackles}", UiTheme.BgRaised, UiTheme.TextSecondary));
			if (a.SentOff)
				ui.pills.AddChild(MakeSidebarCardRect(Color.FromHtml("#EF4444")));
			else if (a.YellowCards > 0)
				ui.pills.AddChild(MakeSidebarCardRect(Color.FromHtml("#FACC15")));

			ui.card.Modulate = a.SentOff ? new Color(1f, 1f, 1f, 0.55f) : Colors.White;
		}
		_cachedRatingsTick++;
	}

	private void RefreshLiveLineupsPane()
	{
		if (_engine.Agents.Count == 0) return;
		_linHomeBtn.Text = _engine.HomeClubName.Split(' ')[0];
		_linAwayBtn.Text = _engine.AwayClubName.Split(' ')[0];
		StyleNeutralActiveTab(_linHomeBtn, _lineupsShowHome);
		StyleNeutralActiveTab(_linAwayBtn, !_lineupsShowHome);

		foreach (Node n in _liveLineupsBox.GetChildren()) n.QueueFree();

		bool isHome = _lineupsShowHome;
		var tac = isHome ? _engine.HomeTactics : _engine.AwayTactics;
		string clubName = isHome ? _engine.HomeClubName : _engine.AwayClubName;
		Color accent = isHome ? Color.FromHtml(ClubIdentity.Instance.Data.KitPrimaryHex) : Color.FromHtml(_awayKitHex);

		var homeAgents = _engine.Agents.Where(a => a.IsHome).ToList();
		var awayAgents = _engine.Agents.Where(a => !a.IsHome).ToList();
		var agents = isHome ? homeAgents : awayAgents;
		int homeOvr = homeAgents.Count > 0 ? Mathf.RoundToInt(homeAgents.Average(a => a.Player.Overall * a.RoleFit)) : 0;
		int awayOvr = awayAgents.Count > 0 ? Mathf.RoundToInt(awayAgents.Average(a => a.Player.Overall * a.RoleFit)) : 0;
		var formDef = MatchFormatConfig.GetFormationOrDefault(MatchFormat.SevenASide, tac.FormationId);
		string shapeName = (isHome && SquadManager.Instance.HasCustomShape) ? $"{formDef.Name} (Custom)" : formDef.Name;

		// Club header with real badge + OVR comparison bar + 3 live summary metrics
		bool isDraw = _engine.Stats.HomeGoals == _engine.Stats.AwayGoals;
		bool homeWon = _engine.Stats.HomeGoals > _engine.Stats.AwayGoals;
		bool teamWin = isHome ? homeWon : (!homeWon && !isDraw);
		float avgRating = agents.Count > 0 ? agents.Average(a => a.ComputeRating(teamWin, isDraw)) : 6.2f;
		int avgStam = agents.Count > 0 ? Mathf.RoundToInt(agents.Average(a => a.Stamina)) : 100;
		int subsLeft = MatchSimulationEngine.MaxSubsPerMatch - (isHome ? _engine.HomeSubsUsed : _engine.AwaySubsUsed);

		var hdrCard = new PanelContainer();
		hdrCard.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 10, padH: 10, padV: 8, border: accent * new Color(1f, 1f, 1f, 0.45f), borderWidth: 1));
		var hdrV = new VBoxContainer();
		hdrV.AddThemeConstantOverride("separation", 6);
		hdrCard.AddChild(hdrV);

		var hdrRow = new HBoxContainer();
		hdrRow.AddThemeConstantOverride("separation", 8);
		hdrV.AddChild(hdrRow);

		var badge = new ClubBadgeControl { CustomMinimumSize = new Vector2(34, 34), SizeFlagsVertical = SizeFlags.ShrinkCenter };
		if (isHome) badge.ApplyFromClub(ClubIdentity.Instance.Data);
		else badge.Apply(_awayBadgeShape, _awayBadgeEmblem, _awayKitHex, "#F8FAFC");
		hdrRow.AddChild(badge);

		var hv = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		hv.AddThemeConstantOverride("separation", 0);
		hdrRow.AddChild(hv);

		var cLbl = new Label { Text = clubName, ClipText = true };
		UiTheme.ApplyDisplayFont(cLbl, 20);
		cLbl.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		hv.AddChild(cLbl);

		var fLbl = new Label { Text = shapeName, ClipText = true };
		fLbl.AddThemeFontSizeOverride("font_size", 12);
		fLbl.AddThemeColorOverride("font_color", accent.Lightened(0.20f));
		hv.AddChild(fLbl);

		var ovrPill = new PanelContainer { SizeFlagsVertical = SizeFlags.ShrinkCenter };
		ovrPill.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 7, padH: 8, padV: 3, border: accent * new Color(1f, 1f, 1f, 0.7f), borderWidth: 1));
		var ovrLbl = new Label { Text = $"OVR {(isHome ? homeOvr : awayOvr)}" };
		UiTheme.ApplyDisplayFont(ovrLbl, 16);
		ovrLbl.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		ovrPill.AddChild(ovrLbl);
		hdrRow.AddChild(ovrPill);

		// Compact OVR comparison bar (Home vs Away)
		var ovrBarRow = new HBoxContainer { CustomMinimumSize = new Vector2(0, 4) };
		ovrBarRow.AddThemeConstantOverride("separation", 2);
		float ovrSum = Math.Max(1f, homeOvr + awayOvr);
		ovrBarRow.AddChild(new ColorRect { Color = isHome ? UiTheme.Accent : UiTheme.TextMuted * new Color(1f, 1f, 1f, 0.45f), SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsStretchRatio = homeOvr / ovrSum });
		ovrBarRow.AddChild(new ColorRect { Color = !isHome ? Color.FromHtml("#C4555A") : UiTheme.TextMuted * new Color(1f, 1f, 1f, 0.45f), SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsStretchRatio = awayOvr / ovrSum });
		hdrV.AddChild(ovrBarRow);

		// 3-column summary metrics: Avg rating · Stamina · Subs left
		var metaRow = new HBoxContainer();
		metaRow.AddThemeConstantOverride("separation", 6);
		hdrV.AddChild(metaRow);
		metaRow.AddChild(MakeLineupMiniStat("Rating", $"{avgRating:F1}", avgRating >= 7f ? UiTheme.Positive : UiTheme.TextPrimary));
		metaRow.AddChild(MakeLineupMiniStat("Stamina", $"{avgStam}%", avgStam >= 70 ? UiTheme.Positive : avgStam >= 45 ? UiTheme.Warning : UiTheme.Negative));
		metaRow.AddChild(MakeLineupMiniStat("Subs left", $"{subsLeft}/{MatchSimulationEngine.MaxSubsPerMatch}", UiTheme.TextPrimary));
		_liveLineupsBox.AddChild(hdrCard);

		// Clean Anti-Overlap Mowed Mini-Pitch (horizontal band layout per line -> ZERO head collisions!)
		const float pw = 296f;
		const float ph = 248f;
		var pitchWrap = new PanelContainer { CustomMinimumSize = new Vector2(pw + 4f, ph + 4f), SizeFlagsHorizontal = SizeFlags.ShrinkCenter };
		pitchWrap.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.TurfBg, radius: 10, padH: 2, padV: 2, border: UiTheme.TurfLine, borderWidth: 1));
		var pitchCanvas = new MiniFormationPitch { CustomMinimumSize = new Vector2(pw, ph) };
		pitchWrap.AddChild(pitchCanvas);
		_liveLineupsBox.AddChild(pitchWrap);

		var slots = isHome
			? SquadManager.Instance.GetActiveSlots()
			: MatchFormatConfig.GetFormationOrDefault(MatchFormat.SevenASide, tac.FormationId).Slots;

		// Assign clean horizontal line bands (ATT / MID / DEF / GK) and evenly space teammates horizontally!
		var nodeCenters = new Vector2[agents.Count];
		var bandRows = new (PlayerPosition role, float yFrac)[]
		{
			(PlayerPosition.GK, 0.875f),
			(PlayerPosition.DEF, 0.635f),
			(PlayerPosition.MID, 0.395f),
			(PlayerPosition.ATT, 0.155f)
		};
		foreach (var (role, yFrac) in bandRows)
		{
			var rowIdx = new List<int>();
			for (int i = 0; i < agents.Count; i++)
				if (agents[i].SlotRole == role) rowIdx.Add(i);
			if (rowIdx.Count == 0) continue;

			// Sort left-to-right by formation slot X so wingers/fullbacks stay on their true side
			rowIdx.Sort((aIdx, bIdx) =>
			{
				float ax = aIdx < slots.Length ? slots[aIdx].NormalizedPos.X : 0.5f;
				float bx = bIdx < slots.Length ? slots[bIdx].NormalizedPos.X : 0.5f;
				return ax.CompareTo(bx);
			});

			float rowY = yFrac * ph;
			for (int k = 0; k < rowIdx.Count; k++)
			{
				float xFrac = rowIdx.Count == 1
					? 0.5f
					: rowIdx.Count == 2
						? (k == 0 ? 0.31f : 0.69f)
						: Mathf.Lerp(0.18f, 0.82f, k / (float)(rowIdx.Count - 1));
				nodeCenters[rowIdx[k]] = new Vector2(xFrac * pw, rowY);
			}
		}

		for (int i = 0; i < agents.Count; i++)
		{
			var a = agents[i];
			Vector2 cPos = nodeCenters[i];
			int num = isHome ? SquadManager.Instance.GetJerseyNumber(a.Player) : (a.Index % 7) + 1;
			float rating = a.ComputeRating(teamWin, isDraw);
			var rInfo = PlayerRoleCatalog.GetInfo(a.RoleStyle);

			var holder = new Control
			{
				Position = new Vector2(cPos.X - 38f, cPos.Y - 29f),
				CustomMinimumSize = new Vector2(76f, 58f),
				MouseFilter = MouseFilterEnum.Ignore
			};

			// Portrait chip (clickable to scout/inspect)
			var pChip = new PanelContainer
			{
				Position = new Vector2(21f, 3f),
				CustomMinimumSize = new Vector2(34, 34),
				MouseDefaultCursorShape = CursorShape.PointingHand
			};
			var capturedLineupAgent = a;
			pChip.GuiInput += ev =>
			{
				if (ev is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left)
				{
					int sn = capturedLineupAgent.IsHome ? SquadManager.Instance.GetJerseyNumber(capturedLineupAgent.Player) : (capturedLineupAgent.Index % 7) + 1;
					_detailModal.OpenForMatchScout(capturedLineupAgent.Player, sn, capturedLineupAgent.IsHome);
				}
			};
			pChip.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(new Color(0.05f, 0.07f, 0.06f, 0.90f), radius: 7, padH: 1, padV: 1, border: a.SentOff ? UiTheme.Negative : accent, borderWidth: 1));
			var vpc = new SubViewportContainer { CustomMinimumSize = new Vector2(30, 30), Stretch = false, TextureFilter = TextureFilterEnum.Nearest, MouseFilter = MouseFilterEnum.Ignore };
			var vp = new SubViewport
			{
				Size = new Vector2I(30, 30),
				TransparentBg = true,
				CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
				RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
			};
			var rend = _rendererScene.Instantiate<CharacterRenderer>();
			rend.ScaleMode = CharacterScaleMode.Card48;
			rend.Position = new Vector2(15, 42);
			rend.Scale = new Vector2(0.90f, 0.90f);
			rend.EnableIdleAnimation = false;
			vp.AddChild(rend);
			rend.ApplyAppearance(BuildTeamKitAppearance(a.Player.Appearance, a.IsHome, a.SlotRole == PlayerPosition.GK));
			vpc.AddChild(vp);
			pChip.AddChild(vpc);
			holder.AddChild(pChip);

			// Live Rating pill (top-right corner of portrait)
			Color rCol = rating >= 8.0f ? Color.FromHtml("#F2B738") : rating >= 7.0f ? Color.FromHtml("#4ADE80") : rating >= 6.0f ? UiTheme.TextPrimary : Color.FromHtml("#FB7185");
			var rBadge = new PanelContainer { Position = new Vector2(44f, 0f), MouseFilter = MouseFilterEnum.Ignore };
			rBadge.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(new Color(0.05f, 0.06f, 0.055f, 0.95f), radius: 4, padH: 3, padV: 0, border: rCol * new Color(1f, 1f, 1f, 0.65f), borderWidth: 1));
			var rbLbl = new Label { Text = $"{rating:F1}", MouseFilter = MouseFilterEnum.Ignore };
			rbLbl.AddThemeFontSizeOverride("font_size", 10);
			rbLbl.AddThemeColorOverride("font_color", rCol);
			rBadge.AddChild(rbLbl);
			holder.AddChild(rBadge);

			// Subtle card / goal dot badge (top-left)
			if (a.SentOff || a.YellowCards > 0)
			{
				var cDot = MakeSidebarCardRect(a.SentOff ? Color.FromHtml("#EF4444") : Color.FromHtml("#FACC15"));
				cDot.Position = new Vector2(15f, 1f);
				holder.AddChild(cDot);
			}
			else if (a.MatchGoals > 0)
			{
				var gDot = new PanelContainer { Position = new Vector2(14f, 0f), MouseFilter = MouseFilterEnum.Ignore };
				gDot.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(Color.FromHtml("#14532D"), radius: 5, padH: 3, padV: 0, border: Color.FromHtml("#4ADE80"), borderWidth: 1));
				var gLbl = new Label { Text = $"{a.MatchGoals}G", MouseFilter = MouseFilterEnum.Ignore };
				gLbl.AddThemeFontSizeOverride("font_size", 9);
				gLbl.AddThemeColorOverride("font_color", Color.FromHtml("#86EFAC"));
				gDot.AddChild(gLbl);
				holder.AddChild(gDot);
			}

			// Stamina micro-bar right under portrait
			var sTrack = new ColorRect { Position = new Vector2(22f, 37f), Size = new Vector2(32f, 3f), Color = new Color(0f, 0f, 0f, 0.72f), MouseFilter = MouseFilterEnum.Ignore };
			float sFrac = Mathf.Clamp(a.Stamina / 100f, 0.05f, 1f);
			sTrack.AddChild(new ColorRect { AnchorRight = sFrac, AnchorBottom = 1f, Color = a.Stamina >= 70f ? UiTheme.Positive : a.Stamina >= 45f ? UiTheme.Warning : UiTheme.Negative, MouseFilter = MouseFilterEnum.Ignore });
			holder.AddChild(sTrack);

			// Crisp nameplate (#num Surname)
			var tag = new PanelContainer { Position = new Vector2(0f, 41f), CustomMinimumSize = new Vector2(76f, 15f), MouseFilter = MouseFilterEnum.Ignore };
			tag.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(new Color(0.03f, 0.04f, 0.04f, 0.92f), radius: 4, padH: 3, padV: 0));
			var tLbl = new Label { Text = $"#{num} {a.Player.DisplayName.Split(' ')[^1]}", HorizontalAlignment = HorizontalAlignment.Center, ClipText = true, MouseFilter = MouseFilterEnum.Ignore };
			tLbl.AddThemeFontSizeOverride("font_size", 10);
			tLbl.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
			tag.AddChild(tLbl);
			holder.AddChild(tag);

			pitchCanvas.AddChild(holder);
		}

		// Complete Tactical Setup Grid (Style, Tackling, Marking + Mentality, Pressing, Tempo bars)
		var tacHead = new Label { Text = "Tactical setup" };
		tacHead.AddThemeFontSizeOverride("font_size", 14);
		tacHead.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		_liveLineupsBox.AddChild(tacHead);

		var tacGrid = new GridContainer { Columns = 2, SizeFlagsHorizontal = SizeFlags.ExpandFill };
		tacGrid.AddThemeConstantOverride("h_separation", 6);
		tacGrid.AddThemeConstantOverride("v_separation", 6);
		_liveLineupsBox.AddChild(tacGrid);

		tacGrid.AddChild(MakeTacticChip("style", "Style", FormatPlayStyleShort(tac.Style), accent));
		tacGrid.AddChild(MakeTacticChip("tackling", "Tackling", tac.Tackling.ToString(), accent));
		tacGrid.AddChild(MakeTacticChip("marking", "Marking", tac.Marking == MarkingStyle.ManMarking ? "Man" : "Zonal", accent));
		tacGrid.AddChild(MakeTacticMeterChip("mentality", "Mentality", tac.Mentality, accent));
		tacGrid.AddChild(MakeTacticMeterChip("pressing", "Pressing", tac.Pressing, accent));
		tacGrid.AddChild(MakeTacticMeterChip("tempo", "Tempo", tac.Tempo, accent));

		// Line Instructions strip (ATT / MID / DEF)
		var lineRow = new HBoxContainer();
		lineRow.AddThemeConstantOverride("separation", 6);
		_liveLineupsBox.AddChild(lineRow);
		lineRow.AddChild(MakeLineInstrPill("attack", "ATT", tac.AttackLine));
		lineRow.AddChild(MakeLineInstrPill("midfield", "MID", tac.MidfieldLine));
		lineRow.AddChild(MakeLineInstrPill("defense", "DEF", tac.DefenseLine));

		// Substitutes Bench list (clickable scouting!)
		var bench = isHome ? _engine.HomeBench : _engine.AwayBench;
		var benchHead = new Label { Text = $"Bench ({bench.Count} available)" };
		benchHead.AddThemeFontSizeOverride("font_size", 14);
		benchHead.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		_liveLineupsBox.AddChild(benchHead);

		if (bench.Count == 0)
		{
			var none = new Label { Text = "No unused substitutes remaining" };
			none.AddThemeFontSizeOverride("font_size", 12);
			none.AddThemeColorOverride("font_color", UiTheme.TextMuted);
			_liveLineupsBox.AddChild(none);
		}
		else
		{
			var benchGrid = new GridContainer { Columns = 2, SizeFlagsHorizontal = SizeFlags.ExpandFill };
			benchGrid.AddThemeConstantOverride("h_separation", 6);
			benchGrid.AddThemeConstantOverride("v_separation", 4);
			_liveLineupsBox.AddChild(benchGrid);

			for (int bi = 0; bi < bench.Count; bi++)
			{
				var bp = bench[bi];
				int bNum = isHome ? SquadManager.Instance.GetJerseyNumber(bp) : 12 + bi;
				var brInfo = PlayerRoleCatalog.GetInfo(bp.RoleStyle);
				var bCard = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, MouseDefaultCursorShape = CursorShape.PointingHand };
				bCard.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 7, padH: 7, padV: 4, border: UiTheme.Hairline, borderWidth: 1));
				var capturedBp = bp;
				var capturedBNum = bNum;
				bCard.GuiInput += ev =>
				{
					if (ev is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left)
						_detailModal.OpenForMatchScout(capturedBp, capturedBNum, isHome);
				};
				var bh = new HBoxContainer();
				bh.AddThemeConstantOverride("separation", 5);
				bCard.AddChild(bh);

				var bPos = new Label { Text = bp.Position.ToString() };
				bPos.AddThemeFontSizeOverride("font_size", 11);
				bPos.AddThemeColorOverride("font_color", Color.FromHtml(brInfo.AccentHex));
				bh.AddChild(bPos);

				var bNm = new Label { Text = $"#{bNum} {bp.DisplayName.Split(' ')[^1]}", SizeFlagsHorizontal = SizeFlags.ExpandFill, ClipText = true };
				bNm.AddThemeFontSizeOverride("font_size", 12);
				bNm.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
				bh.AddChild(bNm);

				var bOvr = new Label { Text = bp.Overall.ToString() };
				bOvr.AddThemeFontSizeOverride("font_size", 12);
				bOvr.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
				bh.AddChild(bOvr);
				benchGrid.AddChild(bCard);
			}
		}
	}

	private static PanelContainer MakeLineupMiniStat(string label, string val, Color valCol)
	{
		var box = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		box.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 6, padH: 6, padV: 3));
		var h = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		h.AddThemeConstantOverride("separation", 4);
		box.AddChild(h);
		var l = new Label { Text = label };
		l.AddThemeFontSizeOverride("font_size", 11);
		l.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		h.AddChild(l);
		var v = new Label { Text = val };
		v.AddThemeFontSizeOverride("font_size", 12);
		v.AddThemeColorOverride("font_color", valCol);
		h.AddChild(v);
		return box;
	}

	private static PanelContainer MakeTacticMeterChip(string iconName, string label, int value, Color accent)
	{
		var box = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		box.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 8, padH: 8, padV: 5, border: UiTheme.Hairline, borderWidth: 1));
		var v = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		v.AddThemeConstantOverride("separation", 3);
		box.AddChild(v);
		var h = new HBoxContainer();
		h.AddThemeConstantOverride("separation", 5);
		v.AddChild(h);
		h.AddChild(MakeSmallIcon(iconName, accent.Lightened(0.18f), 13));
		var l1 = new Label { Text = label, SizeFlagsHorizontal = SizeFlags.ExpandFill };
		l1.AddThemeFontSizeOverride("font_size", 11);
		l1.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		h.AddChild(l1);
		var l2 = new Label { Text = $"{value}" };
		l2.AddThemeFontSizeOverride("font_size", 12);
		l2.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		h.AddChild(l2);
		var track = new ColorRect { Color = new Color(1f, 1f, 1f, 0.10f), CustomMinimumSize = new Vector2(0, 3) };
		track.AddChild(new ColorRect { AnchorRight = Mathf.Clamp(value / 100f, 0.04f, 1f), AnchorBottom = 1f, Color = accent });
		v.AddChild(track);
		return box;
	}

	private static PanelContainer MakeLineInstrPill(string iconName, string lineTag, LineInstruction instr)
	{
		string text = instr switch
		{
			LineInstruction.PushForward => "Push",
			LineInstruction.DropDeep => "Drop",
			_ => "Hold"
		};
		Color col = instr switch
		{
			LineInstruction.PushForward => Color.FromHtml("#4ADE80"),
			LineInstruction.DropDeep => Color.FromHtml("#60A5FA"),
			_ => UiTheme.TextSecondary
		};
		var box = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		box.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 7, padH: 6, padV: 4, border: UiTheme.Hairline, borderWidth: 1));
		var h = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		h.AddThemeConstantOverride("separation", 4);
		box.AddChild(h);
		h.AddChild(MakeSmallIcon(iconName, UiTheme.TextMuted, 12));
		var l = new Label { Text = $"{lineTag} · {text}" };
		l.AddThemeFontSizeOverride("font_size", 11);
		l.AddThemeColorOverride("font_color", col);
		h.AddChild(l);
		return box;
	}

	private static string FormatPlayStyleShort(PlayStyle s) => s switch
	{
		PlayStyle.PassingGame => "Passing",
		PlayStyle.CounterAttack => "Counter",
		PlayStyle.WingPlay => "Wing play",
		PlayStyle.LongBall => "Long ball",
		PlayStyle.ShootOnSight => "Shoot first",
		_ => s.ToString()
	};

	private static PanelContainer MakeTacticChip(string iconName, string label, string value, Color accent)
	{
		var box = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		box.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 8, padH: 8, padV: 5, border: UiTheme.Hairline, borderWidth: 1));
		var h = new HBoxContainer();
		h.AddThemeConstantOverride("separation", 6);
		box.AddChild(h);
		h.AddChild(MakeSmallIcon(iconName, accent.Lightened(0.18f), 14));
		var v = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		v.AddThemeConstantOverride("separation", 0);
		h.AddChild(v);
		var l1 = new Label { Text = label };
		l1.AddThemeFontSizeOverride("font_size", 11);
		l1.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		v.AddChild(l1);
		var l2 = new Label { Text = value, SizeFlagsHorizontal = SizeFlags.ExpandFill, ClipText = true };
		l2.AddThemeFontSizeOverride("font_size", 14);
		l2.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		v.AddChild(l2);
		return box;
	}
}

internal partial class MiniFormationPitch : Control
{
	public override void _Draw()
	{
		float w = Size.X;
		float h = Size.Y;
		Color a = Color.FromHtml("#1F5A36");
		Color b = Color.FromHtml("#24663E");
		int stripes = 8;
		float sh = h / stripes;
		for (int i = 0; i < stripes; i++)
			DrawRect(new Rect2(0f, i * sh, w, sh + 1f), i % 2 == 0 ? a : b);

		Color line = new(1f, 1f, 1f, 0.34f);
		DrawRect(new Rect2(4f, 4f, w - 8f, h - 8f), line, false, 1.4f);
		DrawLine(new Vector2(4f, h * 0.5f), new Vector2(w - 4f, h * 0.5f), line, 1.4f);
		DrawArc(new Vector2(w * 0.5f, h * 0.5f), 28f, 0f, Mathf.Tau, 24, line, 1.4f);
		DrawRect(new Rect2(w * 0.5f - 62f, 4f, 124f, 44f), line, false, 1.4f);
		DrawRect(new Rect2(w * 0.5f - 62f, h - 48f, 124f, 44f), line, false, 1.4f);
	}
}

internal static class ControlTapExt
{
	public static T Tap<T>(this T obj, Action<T> fn) { fn(obj); return obj; }
}

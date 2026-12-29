using FiveASideFC.Cards;
using FiveASideFC.Characters;
using FiveASideFC.Match;
using FiveASideFC.Squad;
using FiveASideFC.Systems;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Main;

/// <summary>
/// Top-level club navigation shell for Touchline FC.
/// Features clean player-only navigation, collapsible Dev tools bar, procedural SFX toggle,
/// and responsive desktop top-bar / mobile bottom-bar switching (< 920px).
/// </summary>
public partial class MainShellController : Control
{
	private const string GeneratorPreviewScenePath = "res://scenes/character_preview/CharacterPreview.tscn";

	private AudioManager _audio = null!;
	private Label _coinsLabel = null!;
	private Label _tokensLabel = null!;
	private Label _ownedLabel = null!;

	private HBoxContainer _topNavTabsHost = null!;
	private PanelContainer _bottomNavPanel = null!;
	private HBoxContainer _bottomNavTabsHost = null!;
	private PanelContainer _devBarPanel = null!;

	private Button _packsTabBtn = null!;
	private Button _collectionTabBtn = null!;
	private Button _squadTabBtn = null!;
	private Button _matchTabBtn = null!;
	private Button _muteBtn = null!;
	private Button _devToggleBtn = null!;

	private PackOpeningView _packsView = null!;
	private CollectionView _collectionView = null!;
	private SquadTacticsView _squadView = null!;
	private MatchView _matchView = null!;
	private Control _labView = null!;
	private ClubDesignerModal _clubDesigner = null!;
	private ClubBadgeControl _topClubBadge = null!;
	private Label _topClubName = null!;

	private int _currentTab;
	private bool _isMobileNav;

	public override void _Ready()
	{
		Theme = BuildGlobalTheme();

		_audio = new AudioManager();
		AddChild(_audio);

		BuildLayout();
		CollectionManager.Instance.Changed += UpdateCurrencyHud;
		ClubIdentity.Instance.Changed += UpdateClubBrandHud;
		Resized += UpdateResponsiveNav;
		UpdateCurrencyHud();
		UpdateClubBrandHud();
		ShowTab(0);
		UpdateResponsiveNav();

		CheckAutomatedScreenshotMode();
	}

	private static Theme BuildGlobalTheme()
	{
		var theme = new Theme();
		var tipPanel = new StyleBoxFlat
		{
			BgColor = new Color(0.075f, 0.088f, 0.082f, 0.98f),
			BorderColor = UiTheme.HairlineStrong,
			BorderWidthTop = 2,
			BorderWidthBottom = 1,
			BorderWidthLeft = 1,
			BorderWidthRight = 1,
			CornerRadiusTopLeft = 10,
			CornerRadiusTopRight = 10,
			CornerRadiusBottomLeft = 10,
			CornerRadiusBottomRight = 10,
			ContentMarginLeft = 12,
			ContentMarginRight = 12,
			ContentMarginTop = 9,
			ContentMarginBottom = 9,
			ShadowColor = new Color(0f, 0f, 0f, 0.65f),
			ShadowSize = 12,
			ShadowOffset = new Vector2(0, 4)
		};
		theme.SetStylebox("panel", "TooltipPanel", tipPanel);
		theme.SetColor("font_color", "TooltipLabel", UiTheme.TextPrimary);
		theme.SetFontSize("font_size", "TooltipLabel", 15);
		return theme;
	}

	private async void CheckAutomatedScreenshotMode()
	{
		string? outDir = null;
		string? matchFramesDir = null;
		bool runMatchTest = false;
		bool runPerfProfile = false;
		bool runFreeKickTest = false;
		bool mobileCapture = false;
		foreach (string arg in OS.GetCmdlineUserArgs())
		{
			if (arg.StartsWith("--capture-screens="))
				outDir = arg["--capture-screens=".Length..];
			if (arg == "--mobile")
				mobileCapture = true;
			if (arg.StartsWith("--capture-match-frames="))
				matchFramesDir = arg["--capture-match-frames=".Length..];
			if (arg == "--test-match-sim")
				runMatchTest = true;
			if (arg == "--profile-perf")
				runPerfProfile = true;
			if (arg == "--test-freekicks")
				runFreeKickTest = true;
		}

		if (runFreeKickTest)
		{
			RunFreeKickOnlySim();
			GetTree().Quit(0);
			return;
		}

		if (runPerfProfile)
		{
			await RunPerfProfileAsync();
			GetTree().Quit(0);
			return;
		}

		if (runMatchTest)
		{
			RunMatchSimSoakTest();
			GetTree().Quit(0);
			return;
		}

		if (!string.IsNullOrEmpty(matchFramesDir))
		{
			await CaptureMatchFramesAsync(matchFramesDir);
			GetTree().Quit(0);
			return;
		}

		if (string.IsNullOrEmpty(outDir))
			return;

		if (mobileCapture)
		{
			GetWindow().Size = new Vector2I(430, 860);
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
		}

		System.IO.Directory.CreateDirectory(outDir);
		string[] names = { "01_open_packs.png", "02_my_collection.png", "03_squad_tactics.png", "04_matchday.png", "05_generator_lab.png" };

		for (int i = 0; i < names.Length; i++)
		{
			ShowTab(i);
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			var img = GetViewport().GetTexture().GetImage();
			img.SavePng(System.IO.Path.Combine(outDir, names[i]));

			if (i == 3)
			{
				_matchView.SetRightTabForCapture(1);
				await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
				await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
				GetViewport().GetTexture().GetImage().SavePng(System.IO.Path.Combine(outDir, "04_matchday_ratings.png"));

				_matchView.SetRightTabForCapture(2);
				await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
				await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
				GetViewport().GetTexture().GetImage().SavePng(System.IO.Path.Combine(outDir, "04_matchday_lineups.png"));
				_matchView.SetRightTabForCapture(0);
			}
		}

		GetTree().Quit(0);
	}

	private async System.Threading.Tasks.Task RunPerfProfileAsync()
	{
		// Backup user's real save so profiling never pollutes their collection or coins
		string saveFull = ProjectSettings.GlobalizePath(CollectionManager.SavePath);
		string? backupJson = System.IO.File.Exists(saveFull) ? System.IO.File.ReadAllText(saveFull) : null;
		string squadFull = ProjectSettings.GlobalizePath(SquadManager.SavePath);
		string? backupSquad = System.IO.File.Exists(squadFull) ? System.IO.File.ReadAllText(squadFull) : null;

		try
		{
			// Warm 3 frames
			for (int i = 0; i < 3; i++)
				await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

			var sw = new System.Diagnostics.Stopwatch();
			var mgr = CollectionManager.Instance;
			var sampleId = System.Linq.Enumerable.FirstOrDefault(mgr.GetOwnedCharacters())?.PlayerId ?? "FC-0001";

			double MeasureMs(System.Action action)
			{
				sw.Restart();
				action();
				sw.Stop();
				return sw.Elapsed.TotalMilliseconds;
			}

			double addCoinsMs = MeasureMs(() => mgr.AddCoins(500));
			double addTokensMs = MeasureMs(() => mgr.AddTokens(50));
			double recordGoalMs = MeasureMs(() => mgr.RecordGoal(sampleId, null));
			double recordSaveMs = MeasureMs(() => mgr.RecordSave(sampleId));
			double tabToCollectionMs = MeasureMs(() => ShowTab(1));
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			double tabToSquadMs = MeasureMs(() => ShowTab(2));
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			double tabToMatchMs = MeasureMs(() => ShowTab(3));
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			double tabToPacksMs = MeasureMs(() => ShowTab(0));
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

			double tabWarmCollectionMs = MeasureMs(() => ShowTab(1));
			double tabWarmSquadMs = MeasureMs(() => ShowTab(2));
			double tabWarmMatchMs = MeasureMs(() => ShowTab(3));
			double tabWarmPacksMs = MeasureMs(() => ShowTab(0));

			var packMgr = new PackManager("L1");
			double openPackMs = MeasureMs(() =>
			{
				mgr.AddCoins(600);
				packMgr.TryOpenPack(PackManager.Packs[2], out _, out _);
			});

			// Steady-state frame times across 90 frames on Matchday
			ShowTab(3);
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			var frameTimes = new System.Collections.Generic.List<double>(90);
			long lastTicks = System.Diagnostics.Stopwatch.GetTimestamp();
			double ticksToMs = 1000.0 / System.Diagnostics.Stopwatch.Frequency;
			for (int f = 0; f < 90; f++)
			{
				await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
				long now = System.Diagnostics.Stopwatch.GetTimestamp();
				frameTimes.Add((now - lastTicks) * ticksToMs);
				lastTicks = now;
			}
			frameTimes.Sort();
			double p50 = frameTimes[frameTimes.Count / 2];
			double p95 = frameTimes[(int)(frameTimes.Count * 0.95)];
			double max = frameTimes[^1];

			GD.Print("=== PERF PROFILE ===");
			GD.Print($"OwnedPlayers={mgr.OwnedCount}");
			GD.Print($"AddCoins={addCoinsMs:F2}ms  AddTokens={addTokensMs:F2}ms");
			GD.Print($"RecordGoal={recordGoalMs:F2}ms  RecordSave={recordSaveMs:F2}ms");
			GD.Print($"TabCold: Col={tabToCollectionMs:F2}ms  Squad={tabToSquadMs:F2}ms  Match={tabToMatchMs:F2}ms  Packs={tabToPacksMs:F2}ms");
			GD.Print($"TabWarm: Col={tabWarmCollectionMs:F2}ms  Squad={tabWarmSquadMs:F2}ms  Match={tabWarmMatchMs:F2}ms  Packs={tabWarmPacksMs:F2}ms");
			GD.Print($"OpenGoldPack(+coins+3pulls)={openPackMs:F2}ms");
			GD.Print($"MatchFrames(90): p50={p50:F2}ms  p95={p95:F2}ms  max={max:F2}ms");
			GD.Print("====================");
		}
		finally
		{
			if (backupJson != null) System.IO.File.WriteAllText(saveFull, backupJson);
			if (backupSquad != null) System.IO.File.WriteAllText(squadFull, backupSquad);
		}
	}

	private async System.Threading.Tasks.Task CaptureMatchFramesAsync(string outDir)
	{
		System.IO.Directory.CreateDirectory(outDir);
		ShowTab(3); // Matchday
		await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
		await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

		// Capture 16 frames spread across a LIVE kicked-off match at 4x speed!
		_matchView.ToggleKickoffForCapture();
		const int totalFrames = 16;
		for (int i = 0; i < totalFrames; i++)
		{
			var timer = GetTree().CreateTimer(i == 0 ? 0.35 : 1.0);
			await ToSignal(timer, SceneTreeTimer.SignalName.Timeout);
			await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
			var img = GetViewport().GetTexture().GetImage();
			img.SavePng(System.IO.Path.Combine(outDir, $"match_{i:D2}.png"));
		}
	}

	private static void RunFreeKickOnlySim()
	{
		var gen = new FiveASideFC.Characters.CharacterGenerator();
		var f = MatchFormatConfig.GetFormationOrDefault(MatchFormat.SevenASide, "7_231");
		var spots = new (string name, bool forHome, float x, float y)[]
		{
			("DEF-FK (Home @ 190)", true, 190f, 280f),
			("MID-FK (Home @ 460)", true, 460f, 260f),
			("ATT-FK (Home @ 710)", true, 710f, 230f),
			("DEF-FK (Away @ 770)", false, 770f, 280f),
			("MID-FK (Away @ 500)", false, 500f, 260f),
			("ATT-FK (Away @ 250)", false, 250f, 230f),
		};

		// Test BOTH user's DropDeep vs Away HoldPosition AND balanced HoldPosition vs HoldPosition
		var configs = new (string label, LineInstruction homeDef, LineInstruction awayDef)[]
		{
			("Home=DropDeep vs Away=HoldPos", LineInstruction.DropDeep, LineInstruction.HoldPosition),
			("Home=HoldPos vs Away=HoldPos", LineInstruction.HoldPosition, LineInstruction.HoldPosition),
		};

		GD.Print("=== FREE KICK ONLY SIMULATION ===");
		foreach (var cfg in configs)
		{
			GD.Print($"\n--- {cfg.label} ---");
			foreach (var sp in spots)
			{
				var eng = new MatchSimulationEngine();
				var hl = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
				var al = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
				for (int i = 0; i < f.Slots.Length; i++)
				{
					hl.Add((gen.GenerateById($"FK-H-{i}", f.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), f.Slots[i]));
					al.Add((gen.GenerateById($"FK-A-{i}", f.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), f.Slots[i]));
				}
				var ht = new TacticsConfig { Format = MatchFormat.SevenASide, FormationId = f.Id, DefenseLine = cfg.homeDef };
				var at = new TacticsConfig { Format = MatchFormat.SevenASide, FormationId = f.Id, DefenseLine = cfg.awayDef };
				eng.StartMatch($"FK-{cfg.label}-{sp.name}", "Home", hl, ht, "Away", al, at);

				// Record kickoff/pre-FK X averages
				float preHomeX = 0f, preAwayX = 0f;
				int hc = 0, ac = 0;
				foreach (var a in eng.Agents)
				{
					if (a.SlotRole == FiveASideFC.Characters.PlayerPosition.GK) continue;
					if (a.IsHome) { preHomeX += a.Position.X; hc++; }
					else { preAwayX += a.Position.X; ac++; }
				}
				preHomeX /= hc; preAwayX /= ac;

				// Force the exact free kick!
				string fkOutcome = "";
				eng.CommentaryLogged += msg => { if (msg.Contains("short") || msg.Contains("keeper") || msg.Contains("wide") || msg.Contains("long") || msg.Contains("strikes")) fkOutcome = msg; };
				eng.DebugForceFreeKick(sp.forHome, new Vector2(sp.x, sp.y));

				float takerDistAtKick = 999f;
				float homeMoveForward = 0f, awayMoveForward = 0f;
				float postHomeAvgX = 0f, postAwayAvgX = 0f;
				int steps = 0;
				bool shotCaptured = false;
				while (steps < 240)
				{
					eng.Step(1f / 60f);
					steps++;
					if (!shotCaptured && eng.Phase != MatchPhase.SetPiece)
					{
						shotCaptured = true;
						int h = 0, aw = 0;
						float hFwd = 0f, aFwd = 0f;
						foreach (var a in eng.Agents)
						{
							if (a.SlotRole == FiveASideFC.Characters.PlayerPosition.GK) continue;
							if (a.IsHome) { postHomeAvgX += a.Position.X; hFwd += (a.Position.X - preHomeX); h++; }
							else { postAwayAvgX += a.Position.X; aFwd += (preAwayX - a.Position.X); aw++; }
						}
						postHomeAvgX /= h; postAwayAvgX /= aw;
						homeMoveForward = hFwd / h;
						awayMoveForward = aFwd / aw;
						takerDistAtKick = eng.DebugGetSetPieceTakerDist();
						break;
					}
				}

				float attackTeamDelta = sp.forHome ? homeMoveForward : awayMoveForward;
				float defendTeamDelta = sp.forHome ? awayMoveForward : homeMoveForward;
				GD.Print($"  {sp.name,-22} | AtKick: TakerDist={takerDistAtKick,4:F0}px | HomeAvgX={preHomeX:F0}->{postHomeAvgX:F0} | AwayAvgX={preAwayX:F0}->{postAwayAvgX:F0} | AttTeamFwd={attackTeamDelta:+0.0;-0.0}px | DefTeamFwd={defendTeamDelta:+0.0;-0.0}px | {fkOutcome}");
			}
		}
		GD.Print("=================================");
	}

	private static void RunMatchSimSoakTest()
	{
		var gen = new FiveASideFC.Characters.CharacterGenerator();
		var formations = MatchFormatConfig.AllFormations;
		float worstStallOverall = 0f;
		int totalGoals = 0, totalPasses = 0, totalShots = 0, totalSaves = 0, totalTackles = 0, totalFouls = 0;
		int totalLong = 0, totalThrows = 0, totalCorners = 0, totalFk = 0, totalPens = 0, totalReds = 0, totalOnTarget = 0;
		int totalOffsides = 0, totalVar = 0, totalVarOverturns = 0, totalReplayFrames = 0;
		int totalDefToGk = 0, totalGkLong = 0;
		float totalFtStamina = 0f, totalMid70Stamina = 0f;
		int mid70Samples = 0;

		for (int m = 1; m <= 10; m++)
		{
			var eng = new MatchSimulationEngine();
			var homeForm = formations[m % formations.Count];
			var awayForm = formations[(m + 2) % formations.Count];
			var homeLineup = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
			var awayLineup = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
			for (int i = 0; i < homeForm.Slots.Length; i++)
			{
				homeLineup.Add((gen.GenerateById($"SOAK-H-{m}-{i}", homeForm.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), homeForm.Slots[i]));
				awayLineup.Add((gen.GenerateById($"SOAK-A-{m}-{i}", awayForm.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), awayForm.Slots[i]));
			}
			var ht = new TacticsConfig { FormationId = homeForm.Id, Style = (PlayStyle)(m % 5), Pressing = 55, Mentality = 55, Tempo = 55 };
			var at = new TacticsConfig { FormationId = awayForm.Id, Style = (PlayStyle)((m + 1) % 5), Pressing = 50, Mentality = 50, Tempo = 55 };
			eng.StartMatch($"SOAK-{m}", "Touchline FC", homeLineup, ht, $"Bot {m}", awayLineup, at);

			float stallTimer = 0f;
			float maxStall = 0f;
			var lastBall = eng.BallPos;
			int steps = 0;
			int defNearGkSamples = 0, defTotalSamples = 0;
			float sumDefX = 0f, sumMidX = 0f, sumAttX = 0f;
			int cntDef = 0, cntMid = 0, cntAtt = 0;
			int homeBoxCongestion = 0, ballDefThird = 0, ballMidThird = 0, ballAttThird = 0;
			int ballBounceSamples = 0;
			float sumDefGapToGk = 0f;
			bool capturedMid70 = false;

			while (eng.IsRunning && steps < 10000)
			{
				eng.Step(1f / 60f);
				steps++;
				if (eng.Phase != MatchPhase.HalfTime && eng.Phase != MatchPhase.GoalCelebration &&
					eng.Phase != MatchPhase.SetPiece && eng.Phase != MatchPhase.PenaltyDuel &&
					eng.Phase != MatchPhase.VarCheck &&
					eng.BallOwner == null && eng.BallPos.DistanceTo(lastBall) < 0.5f)
				{
					stallTimer += 1f / 60f;
					if (stallTimer > maxStall) maxStall = stallTimer;
				}
				else
				{
					stallTimer = 0f;
				}
				lastBall = eng.BallPos;

				if (steps % 10 == 0)
				{
					if (!capturedMid70 && eng.MatchMinute >= 70)
					{
						capturedMid70 = true;
						foreach (var a in eng.Agents)
							if (a.SlotRole == FiveASideFC.Characters.PlayerPosition.MID) { totalMid70Stamina += a.Stamina; mid70Samples++; }
					}
					if (eng.BallPos.X < MatchSimulationEngine.PitchWidth / 3f) ballDefThird++;
					else if (eng.BallPos.X < MatchSimulationEngine.PitchWidth * 2f / 3f) ballMidThird++;
					else ballAttThird++;

					if (eng.BallPos.X < 28f || eng.BallPos.X > MatchSimulationEngine.PitchWidth - 28f ||
						eng.BallPos.Y < 28f || eng.BallPos.Y > MatchSimulationEngine.PitchHeight - 28f)
						ballBounceSamples++;

					int nearHomeGk = 0;
					float homeGkX = 38f;
					foreach (var a in eng.Agents)
					{
						if (!a.IsHome) continue;
						if (a.SlotRole == FiveASideFC.Characters.PlayerPosition.GK) { homeGkX = a.Position.X; continue; }
						if (a.Position.X < 140f) nearHomeGk++;
						if (a.SlotRole == FiveASideFC.Characters.PlayerPosition.DEF)
						{
							defTotalSamples++;
							sumDefX += a.Position.X;
							sumDefGapToGk += Mathf.Abs(a.Position.X - homeGkX);
							cntDef++;
							if (a.Position.X < 120f) defNearGkSamples++;
						}
						else if (a.SlotRole == FiveASideFC.Characters.PlayerPosition.MID) { sumMidX += a.Position.X; cntMid++; }
						else if (a.SlotRole == FiveASideFC.Characters.PlayerPosition.ATT) { sumAttX += a.Position.X; cntAtt++; }
					}
					if (nearHomeGk >= 2) homeBoxCongestion++;
				}
			}
			if (maxStall > worstStallOverall) worstStallOverall = maxStall;
			var s = eng.Stats;
			totalGoals += s.HomeGoals + s.AwayGoals;
			totalPasses += s.HomePasses + s.AwayPasses;
			totalShots += s.HomeShots + s.AwayShots;
			totalSaves += s.HomeSaves + s.AwaySaves;
			totalTackles += s.HomeTackles + s.AwayTackles;
			totalFouls += s.HomeFouls + s.AwayFouls;
			totalLong += s.HomeLongBalls + s.AwayLongBalls;
			totalThrows += s.HomeThrowIns + s.AwayThrowIns;
			totalCorners += s.HomeCorners + s.AwayCorners;
			totalFk += s.HomeFreeKicks + s.AwayFreeKicks;
			totalPens += s.HomePenalties + s.AwayPenalties;
			totalReds += s.HomeRedCards + s.AwayRedCards;
			totalOffsides += s.HomeOffsides + s.AwayOffsides;
			totalVar += s.VarChecks;
			totalVarOverturns += s.VarOverturns;
			totalDefToGk += s.DefToGkPasses;
			totalGkLong += s.GkLongBalls;
			float ftStamSum = 0f;
			foreach (var a in eng.Agents) ftStamSum += a.Stamina;
			totalFtStamina += ftStamSum / System.Math.Max(1, eng.Agents.Count);
			if (eng.LastGoalReplayFrames.Count > 0) totalReplayFrames = eng.LastGoalReplayFrames.Count;
			totalOnTarget += s.HomeShotsOnTarget + s.AwayShotsOnTarget;
			int thirdSum = System.Math.Max(1, ballDefThird + ballMidThird + ballAttThird);
			float avgDefX = cntDef > 0 ? sumDefX / cntDef : 0;
			float avgMidX = cntMid > 0 ? sumMidX / cntMid : 0;
			float avgAttX = cntAtt > 0 ? sumAttX / cntAtt : 0;
			float defNearPct = defTotalSamples > 0 ? 100f * defNearGkSamples / defTotalSamples : 0;
			float avgGapGk = cntDef > 0 ? sumDefGapToGk / cntDef : 0;
			float congPct = 100f * homeBoxCongestion / thirdSum;
			GD.Print($"[SOAK {m:D2} {homeForm.Id}] {s.HomeGoals}-{s.AwayGoals} | Poss {s.HomePossessionPct}% | Shot {s.HomeShots}+{s.AwayShots} | Save {s.HomeSaves}+{s.AwaySaves} | DefX={avgDefX:F0} (gapGK={avgGapGk:F0}, <120px={defNearPct:F0}%) MidX={avgMidX:F0} AttX={avgAttX:F0} | BoxCong={congPct:F0}% | Ball3rds={100*ballDefThird/thirdSum}/{100*ballMidThird/thirdSum}/{100*ballAttThird/thirdSum}% | Edge={100*ballBounceSamples/thirdSum}% | MaxStall={maxStall:F2}s");
		}
		GD.Print($"[SOAK SUMMARY] 10 matches: AvgGoals={totalGoals / 10f:F1}, AvgPasses={totalPasses / 10f:F1}, AvgShots={totalShots / 10f:F1} (OnTgt={100f*totalOnTarget/System.Math.Max(1,totalShots):F0}%), AvgSaves={totalSaves / 10f:F1}, AvgTackles={totalTackles / 10f:F1}, AvgFouls={totalFouls / 10f:F1}, WorstBallStall={worstStallOverall:F2}s");
		GD.Print($"[SET PIECES (10m total)] LongBalls={totalLong} (GKLong={totalGkLong}), DefToGk={totalDefToGk}, ThrowIns={totalThrows}, Corners={totalCorners}, FreeKicks={totalFk}, Penalties={totalPens}, RedCards={totalReds}, Offsides={totalOffsides}, VAR={totalVar} (Overturned={totalVarOverturns}), ReplayBuf={totalReplayFrames}f");
		GD.Print($"[STAMINA] AvgFT={totalFtStamina / 10f:F1}%, AvgMID@70'={(mid70Samples > 0 ? totalMid70Stamina / mid70Samples : 0f):F1}%");
		// Added time & dynamic rating check on last simulated match
		var sampleEng = new MatchSimulationEngine();
		var sf = formations[0];
		var shl = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
		var sal = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
		for (int i = 0; i < sf.Slots.Length; i++)
		{
			shl.Add((gen.GenerateById($"RT-H-{i}", sf.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), sf.Slots[i]));
			sal.Add((gen.GenerateById($"RT-A-{i}", sf.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), sf.Slots[i]));
		}
		sampleEng.StartMatch("RATING-CHECK", "Touchline FC", shl, new TacticsConfig(), "Rovers", sal, new TacticsConfig());
		sampleEng.SetHomeBench(new[] { gen.GenerateById("SUB-TEST-1", FiveASideFC.Characters.PlayerPosition.ATT, FiveASideFC.Characters.PlayerRarity.Rare) });
		bool subTested = false;
		float maxSpJump = 0f;
		var prevPosVec = new Vector2[14];
		for (int i = 0; i < sampleEng.Agents.Count; i++) prevPosVec[i] = sampleEng.Agents[i].Position;
		while (sampleEng.IsRunning)
		{
			if (!subTested && sampleEng.MatchMinute >= 50)
			{
				subTested = true;
				var outA = sampleEng.Agents[6];
				sampleEng.QueueCommand(new MatchCommand { IsHome = true, Type = MatchCommandType.Substitute, OutPlayerId = outA.Player.PlayerId, InPlayerId = "SUB-TEST-1" });
			}
			sampleEng.Step(1f / 60f);
			if (sampleEng.Phase == MatchPhase.SetPiece)
			{
				for (int i = 0; i < sampleEng.Agents.Count; i++)
				{
					float d = sampleEng.Agents[i].Position.DistanceTo(prevPosVec[i]);
					if (d > maxSpJump) maxSpJump = d;
				}
			}
			for (int i = 0; i < sampleEng.Agents.Count; i++) prevPosVec[i] = sampleEng.Agents[i].Position;
		}
		var motm = sampleEng.GetManOfTheMatch();
		bool sd = sampleEng.Stats.HomeGoals == sampleEng.Stats.AwayGoals;
		bool sw = sampleEng.Stats.HomeGoals > sampleEng.Stats.AwayGoals;
		float mRate = motm != null ? motm.ComputeRating(motm.IsHome ? sw : (!sw && !sd), sd) : 0f;
		GD.Print($"[VERIFY] AddedTime=+{sampleEng.FirstHalfAddedMinutes}'/+{sampleEng.SecondHalfAddedMinutes}' | MaxSetPieceStep={maxSpJump:F2}px (smooth!) | SubsUsed={sampleEng.HomeSubsUsed} | TimelineEvents={sampleEng.TimelineEvents.Count} | MOTM={motm?.Player.DisplayName} ({mRate:F1}) | Score={sampleEng.Stats.HomeGoals}-{sampleEng.Stats.AwayGoals}");

		// Targeted Defense Line comparison (2-3-1 Control): DropDeep vs HoldPosition vs PushForward
		foreach (var line in new[] { LineInstruction.DropDeep, LineInstruction.HoldPosition, LineInstruction.PushForward })
		{
			var eng = new MatchSimulationEngine();
			var f = formations[0];
			var hl = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
			var al = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
			for (int i = 0; i < f.Slots.Length; i++)
			{
				hl.Add((gen.GenerateById($"DL-H-{i}", f.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), f.Slots[i]));
				al.Add((gen.GenerateById($"DL-A-{i}", f.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), f.Slots[i]));
			}
			var ht = new TacticsConfig { FormationId = f.Id, Style = PlayStyle.PassingGame, DefenseLine = line, Pressing = 55, Mentality = 55, Tempo = 55 };
			var at = new TacticsConfig { FormationId = f.Id, Style = PlayStyle.CounterAttack, DefenseLine = LineInstruction.HoldPosition, Pressing = 55, Mentality = 55, Tempo = 55 };
			eng.StartMatch($"DL-{line}", "Touchline FC", hl, ht, "Counter Bot", al, at);

			int samples = 0, defNear = 0, defDefendingNear = 0, defDefendingTotal = 0;
			float minDefX = 999f, sumDefX = 0f, sumDefAttX = 0f, sumDefDefX = 0f;
			int cntAtt = 0;
			for (int st = 0; st < 5400 && eng.IsRunning; st++)
			{
				eng.Step(1f / 60f);
				if (st % 10 != 0) continue;
				bool homeDef = eng.BallOwner != null && !eng.BallOwner.IsHome;
				bool homeAtt = eng.BallOwner != null && eng.BallOwner.IsHome;
				foreach (var a in eng.Agents)
				{
					if (!a.IsHome || a.SlotRole != FiveASideFC.Characters.PlayerPosition.DEF) continue;
					samples++;
					sumDefX += a.Position.X;
					if (a.Position.X < minDefX) minDefX = a.Position.X;
					if (a.Position.X < 120f) defNear++;
					if (homeDef) { defDefendingTotal++; sumDefDefX += a.Position.X; if (a.Position.X < 120f) defDefendingNear++; }
					if (homeAtt) { cntAtt++; sumDefAttX += a.Position.X; }
				}
			}
			GD.Print($"[DEFLINE {line}] Score {eng.Stats.HomeGoals}-{eng.Stats.AwayGoals} | AvgDefX={sumDefX / System.Math.Max(1, samples):F0} MinDefX={minDefX:F0} <120px={100f * defNear / System.Math.Max(1, samples):F0}% | WhenDefending AvgX={sumDefDefX / System.Math.Max(1, defDefendingTotal):F0} (<120px={100f * defDefendingNear / System.Math.Max(1, defDefendingTotal):F0}%) | WhenAttacking AvgX={sumDefAttX / System.Math.Max(1, cntAtt):F0}");
		}

		// Multi-tier rating comparison: Balanced (Rare vs Rare), Slight (Epic vs Rare), Big (Legendary vs Common)
		var tiers = new[]
		{
			(name: "BALANCED Rare vs Rare", h: FiveASideFC.Characters.PlayerRarity.Rare, a: FiveASideFC.Characters.PlayerRarity.Rare),
			(name: "MISMATCH Epic vs Rare", h: FiveASideFC.Characters.PlayerRarity.Epic, a: FiveASideFC.Characters.PlayerRarity.Rare),
			(name: "GULF Legendary vs Common", h: FiveASideFC.Characters.PlayerRarity.Legendary, a: FiveASideFC.Characters.PlayerRarity.Common)
		};
		foreach (var tier in tiers)
		{
			int hGoals = 0, aGoals = 0, hWins = 0, draws = 0, aWins = 0, shots = 0, saves = 0;
			for (int m = 0; m < 10; m++)
			{
				var eng = new MatchSimulationEngine();
				var f = formations[m % formations.Count];
				var hl = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
				var al = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
				for (int i = 0; i < f.Slots.Length; i++)
				{
					hl.Add((gen.GenerateById($"T-{tier.h}-H-{m}-{i}", f.Slots[i].Position, tier.h), f.Slots[i]));
					al.Add((gen.GenerateById($"T-{tier.a}-A-{m}-{i}", f.Slots[i].Position, tier.a), f.Slots[i]));
				}
				var ht = new TacticsConfig { FormationId = f.Id, Style = PlayStyle.PassingGame, Pressing = 55, Mentality = 55, Tempo = 55 };
				var at = new TacticsConfig { FormationId = f.Id, Style = PlayStyle.PassingGame, Pressing = 55, Mentality = 55, Tempo = 55 };
				eng.StartMatch($"TIER-{tier.h}-{tier.a}-{m}", "Home", hl, ht, "Away", al, at);
				while (eng.IsRunning) eng.Step(1f / 60f);
				hGoals += eng.Stats.HomeGoals;
				aGoals += eng.Stats.AwayGoals;
				shots += eng.Stats.HomeShots + eng.Stats.AwayShots;
				saves += eng.Stats.HomeSaves + eng.Stats.AwaySaves;
				if (eng.Stats.HomeGoals > eng.Stats.AwayGoals) hWins++;
				else if (eng.Stats.HomeGoals == eng.Stats.AwayGoals) draws++;
				else aWins++;
			}
			GD.Print($"[TIER {tier.name}] W-D-L={hWins}-{draws}-{aWins} | AvgScore={hGoals/10f:F1}-{aGoals/10f:F1} (Total={((hGoals+aGoals)/10f):F1}) | AvgShots={shots/10f:F1} | AvgSaves={saves/10f:F1}");
		}

		// Keeper play style comparison (both teams forced to same GK role over 6 matches each)
		foreach (PlayerRoleStyle ks in new[] { PlayerRoleStyle.ShotStopper, PlayerRoleStyle.SweeperKeeper, PlayerRoleStyle.BallPlayingGk })
		{
			int defToGk = 0, gkLong = 0, goals = 0, saves = 0, samples = 0;
			float sumGkDist = 0f;
			for (int m = 0; m < 6; m++)
			{
				var eng = new MatchSimulationEngine();
				var f = formations[m % formations.Count];
				var hl = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
				var al = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
				for (int i = 0; i < f.Slots.Length; i++)
				{
					hl.Add((gen.GenerateById($"KS-{ks}-H-{m}-{i}", f.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), f.Slots[i]));
					al.Add((gen.GenerateById($"KS-{ks}-A-{m}-{i}", f.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), f.Slots[i]));
				}
				var ht = new TacticsConfig { FormationId = f.Id, Style = PlayStyle.PassingGame, Pressing = 55, Mentality = 55, Tempo = 55 };
				var at = new TacticsConfig { FormationId = f.Id, Style = PlayStyle.PassingGame, Pressing = 55, Mentality = 55, Tempo = 55 };
				eng.StartMatch($"KS-{ks}-{m}", "Home", hl, ht, "Away", al, at);
				foreach (var ag in eng.Agents)
					if (ag.SlotRole == PlayerPosition.GK) eng.DebugSetAgentRole(ag.Player.PlayerId, ks);
				int step = 0;
				while (eng.IsRunning)
				{
					eng.Step(1f / 60f);
					if (++step % 15 == 0)
					{
						foreach (var ag in eng.Agents)
						{
							if (ag.SlotRole != FiveASideFC.Characters.PlayerPosition.GK) continue;
							sumGkDist += ag.IsHome ? ag.Position.X : (MatchSimulationEngine.PitchWidth - ag.Position.X);
							samples++;
						}
					}
				}
				defToGk += eng.Stats.DefToGkPasses;
				gkLong += eng.Stats.GkLongBalls;
				goals += eng.Stats.HomeGoals + eng.Stats.AwayGoals;
				saves += eng.Stats.HomeSaves + eng.Stats.AwaySaves;
			}
			GD.Print($"[KEEPER {ks,-13}] AvgGkLineDist={sumGkDist / System.Math.Max(1, samples),4:F1}px | DefToGk={defToGk,2} | GkLong={gkLong,2} | AvgGoals={goals / 6f:F1} | AvgSaves={saves / 6f:F1}");
		}

		// Per-player role impact check (DEF / MID / ATT contrasting pairs over 5 matches each)
		var roleTests = new (string label, PlayerPosition pos, PlayerRoleStyle role)[]
		{
			("DEF Stopper", PlayerPosition.DEF, PlayerRoleStyle.Stopper),
			("DEF Cover", PlayerPosition.DEF, PlayerRoleStyle.CoverDefender),
			("DEF WingBack", PlayerPosition.DEF, PlayerRoleStyle.WingBack),
			("DEF BallPlay", PlayerPosition.DEF, PlayerRoleStyle.BallPlayingDef),
			("DEF Libero", PlayerPosition.DEF, PlayerRoleStyle.Libero),
			("MID Anchor", PlayerPosition.MID, PlayerRoleStyle.AnchorMid),
			("MID BoxToBox", PlayerPosition.MID, PlayerRoleStyle.BoxToBox),
			("MID Playmaker", PlayerPosition.MID, PlayerRoleStyle.DeepPlaymaker),
			("MID Destroyer", PlayerPosition.MID, PlayerRoleStyle.BallWinner),
			("MID AttMid", PlayerPosition.MID, PlayerRoleStyle.AttackingMid),
			("ATT Poacher", PlayerPosition.ATT, PlayerRoleStyle.Poacher),
			("ATT TargetMan", PlayerPosition.ATT, PlayerRoleStyle.TargetMan),
			("ATT FalseNine", PlayerPosition.ATT, PlayerRoleStyle.FalseNine),
			("ATT InsideFwd", PlayerPosition.ATT, PlayerRoleStyle.InsideForward),
			("ATT PressFwd", PlayerPosition.ATT, PlayerRoleStyle.PressingForward)
		};
		foreach (var rt in roleTests)
		{
			float sumX = 0f, sumStam = 0f;
			int shots = 0, passes = 0, tackles = 0, fouls = 0, samples = 0, playersCount = 0;
			for (int m = 0; m < 5; m++)
			{
				var eng = new MatchSimulationEngine();
				var f = MatchFormatConfig.GetFormationOrDefault(MatchFormat.SevenASide, "7_231");
				var hl = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
				var al = new System.Collections.Generic.List<(FiveASideFC.Characters.CharacterData, FormationSlot)>();
				for (int i = 0; i < f.Slots.Length; i++)
				{
					hl.Add((gen.GenerateById($"RL-H-{m}-{i}", f.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), f.Slots[i]));
					al.Add((gen.GenerateById($"RL-A-{m}-{i}", f.Slots[i].Position, FiveASideFC.Characters.PlayerRarity.Rare), f.Slots[i]));
				}
				eng.StartMatch($"ROLE-{rt.role}-{m}", "Home", hl, new TacticsConfig(), "Away", al, new TacticsConfig());
				foreach (var ag in eng.Agents)
					if (ag.IsHome && ag.SlotRole == rt.pos) eng.DebugSetAgentRole(ag.Player.PlayerId, rt.role);

				int step = 0;
				while (eng.IsRunning)
				{
					eng.Step(1f / 60f);
					if (++step % 20 == 0)
					{
						foreach (var ag in eng.Agents)
							if (ag.IsHome && ag.SlotRole == rt.pos) { sumX += ag.Position.X; samples++; }
					}
				}
				foreach (var ag in eng.Agents)
				{
					if (!ag.IsHome || ag.SlotRole != rt.pos) continue;
					playersCount++;
					sumStam += ag.Stamina;
					shots += ag.MatchShots;
					passes += ag.MatchPasses;
					tackles += ag.MatchTackles;
					fouls += ag.MatchFouls;
				}
			}
			float pc = System.Math.Max(1, playersCount);
			GD.Print($"[ROLE {rt.label,-13}] AvgX={sumX / System.Math.Max(1, samples),3:F0} | Stam={sumStam / pc,4:F1}% | Sho={shots / pc:F1} Pas={passes / pc:F1} Tkl={tackles / pc:F1} F={fouls / pc:F2}");
		}
	}

	public override void _ExitTree()
	{
		CollectionManager.Instance.Changed -= UpdateCurrencyHud;
		Resized -= UpdateResponsiveNav;
	}

	private void BuildLayout()
	{
		var bg = new ColorRect
		{
			Color = UiTheme.BgCanvas,
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		AddChild(bg);

		var rootVBox = new VBoxContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		rootVBox.AddThemeConstantOverride("separation", 0);
		AddChild(rootVBox);

		// Quiet 60px top bar on deepest dugout surface
		var navPanel = new PanelContainer
		{
			CustomMinimumSize = new Vector2(0, 60)
		};
		navPanel.AddThemeStyleboxOverride("panel", new StyleBoxFlat
		{
			BgColor = UiTheme.BgDeep,
			BorderColor = UiTheme.Hairline,
			BorderWidthBottom = 1,
			ContentMarginLeft = 20,
			ContentMarginRight = 20,
			ContentMarginTop = 10,
			ContentMarginBottom = 10
		});
		rootVBox.AddChild(navPanel);

		var navRow = new HBoxContainer();
		navRow.AddThemeConstantOverride("separation", 8);
		navPanel.AddChild(navRow);

		// Clickable Custom Club Badge + Club Name (opens Club Identity & Kit Designer)
		var brandBtn = new Button
		{
			Flat = true,
			MouseDefaultCursorShape = CursorShape.PointingHand,
			TooltipText = "Customize club name, badge & team kit",
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		var brandRow = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		brandRow.AddThemeConstantOverride("separation", 8);
		_topClubBadge = new ClubBadgeControl { CustomMinimumSize = new Vector2(30, 30), SizeFlagsVertical = SizeFlags.ShrinkCenter };
		brandRow.AddChild(_topClubBadge);

		_topClubName = new Label
		{
			Text = ClubIdentity.Instance.Data.ClubName,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		UiTheme.ApplyDisplayFont(_topClubName, 26);
		_topClubName.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		brandRow.AddChild(_topClubName);

		var brandWrap = new MarginContainer { SizeFlagsVertical = SizeFlags.ShrinkCenter };
		brandWrap.AddChild(brandRow);
		brandWrap.AddChild(brandBtn);
		brandBtn.Pressed += () => { _audio.PlayClick(); _clubDesigner.Open(); };
		navRow.AddChild(brandWrap);

		navRow.AddChild(new Control { CustomMinimumSize = new Vector2(12, 0) });

		// Desktop tab container (moves to bottom bar automatically on mobile < 920px)
		_topNavTabsHost = new HBoxContainer();
		_topNavTabsHost.AddThemeConstantOverride("separation", 4);
		navRow.AddChild(_topNavTabsHost);

		_packsTabBtn = MakeNavBtn("Open packs", "packs", 0);
		_collectionTabBtn = MakeNavBtn("My collection", "collection", 1);
		_squadTabBtn = MakeNavBtn("Squad & tactics", "squad", 2);
		_matchTabBtn = MakeNavBtn("Matchday", "matchday", 3);

		_topNavTabsHost.AddChild(_packsTabBtn);
		_topNavTabsHost.AddChild(_collectionTabBtn);
		_topNavTabsHost.AddChild(_squadTabBtn);
		_topNavTabsHost.AddChild(_matchTabBtn);

		navRow.AddChild(new Control { SizeFlagsHorizontal = SizeFlags.ExpandFill });

		// Framed club ledger pills with matching 16x16 pixel icons
		var (albumPill, ownedLbl) = MakeHudPill("album", "41/400", UiTheme.TextSecondary, UiTheme.TextMuted);
		_ownedLabel = ownedLbl;
		navRow.AddChild(albumPill);

		var (tokensPill, tokensLbl) = MakeHudPill("tokens", "145", Color.FromHtml("#67E8F9"), Color.FromHtml("#67E8F9"));
		_tokensLabel = tokensLbl;
		navRow.AddChild(tokensPill);

		var (coinsPill, coinsLbl) = MakeHudPill("coins", "2,420", Color.FromHtml("#F2B738"), UiTheme.TextPrimary);
		_coinsLabel = coinsLbl;
		navRow.AddChild(coinsPill);

		navRow.AddChild(new Control { CustomMinimumSize = new Vector2(4, 0) });

		_muteBtn = new Button
		{
			Text = "SFX",
			Icon = LoadIcon("sound_on"),
			CustomMinimumSize = new Vector2(72, 36)
		};
		UiTheme.StyleSecondaryButton(_muteBtn, height: 36);
		_muteBtn.Pressed += () =>
		{
			_audio.ToggleMute();
			_muteBtn.Icon = LoadIcon(_audio.IsMuted ? "sound_off" : "sound_on");
			_muteBtn.Text = _audio.IsMuted ? "Muted" : "SFX";
		};
		navRow.AddChild(_muteBtn);

		_devToggleBtn = new Button
		{
			Text = "Dev",
			Icon = LoadIcon("dev"),
			CustomMinimumSize = new Vector2(68, 36)
		};
		UiTheme.StyleSecondaryButton(_devToggleBtn, height: 36);
		_devToggleBtn.Pressed += () =>
		{
			_audio.PlayClick();
			_devBarPanel.Visible = !_devBarPanel.Visible;
		};
		navRow.AddChild(_devToggleBtn);

		// Collapsible Dev Tools Drawer (hidden by default so main bar stays clean for players!)
		_devBarPanel = new PanelContainer { Visible = false };
		_devBarPanel.AddThemeStyleboxOverride("panel", new StyleBoxFlat
		{
			BgColor = UiTheme.BgCard,
			BorderColor = UiTheme.Hairline,
			BorderWidthBottom = 1,
			ContentMarginLeft = 20,
			ContentMarginRight = 20,
			ContentMarginTop = 6,
			ContentMarginBottom = 6
		});
		rootVBox.AddChild(_devBarPanel);

		var devRow = new HBoxContainer();
		devRow.AddThemeConstantOverride("separation", 8);
		_devBarPanel.AddChild(devRow);

		var devTag = MakeMetaLabel("Developer tools", UiTheme.TextMuted);
		devRow.AddChild(devTag);
		devRow.AddChild(new Control { SizeFlagsHorizontal = SizeFlags.ExpandFill });

		var labBtn = new Button { Text = "Generator lab" };
		UiTheme.StyleSecondaryButton(labBtn, height: 34);
		labBtn.Pressed += () => { _audio.PlayClick(); ShowTab(4); };
		devRow.AddChild(labBtn);

		var devCoinsBtn = new Button { Text = "+500 coins" };
		UiTheme.StyleSecondaryButton(devCoinsBtn, height: 34);
		devCoinsBtn.Pressed += () => { _audio.PlayClick(); CollectionManager.Instance.AddCoins(500); };
		devRow.AddChild(devCoinsBtn);

		var devTokensBtn = new Button { Text = "+100 tokens" };
		UiTheme.StyleSecondaryButton(devTokensBtn, height: 34);
		devTokensBtn.Pressed += () => { _audio.PlayClick(); CollectionManager.Instance.AddTokens(100); };
		devRow.AddChild(devTokensBtn);

		// Main Content Area
		var contentMargin = new MarginContainer { SizeFlagsVertical = SizeFlags.ExpandFill };
		contentMargin.AddThemeConstantOverride("margin_left", 20);
		contentMargin.AddThemeConstantOverride("margin_right", 20);
		contentMargin.AddThemeConstantOverride("margin_top", 16);
		contentMargin.AddThemeConstantOverride("margin_bottom", 16);
		rootVBox.AddChild(contentMargin);

		var contentHost = new Control
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill
		};
		contentMargin.AddChild(contentHost);

		_packsView = new PackOpeningView { AnchorRight = 1f, AnchorBottom = 1f };
		contentHost.AddChild(_packsView);

		_collectionView = new CollectionView { AnchorRight = 1f, AnchorBottom = 1f };
		contentHost.AddChild(_collectionView);

		_squadView = new SquadTacticsView { AnchorRight = 1f, AnchorBottom = 1f };
		_squadView.OpenClubDesignerRequested += () => _clubDesigner.Open();
		contentHost.AddChild(_squadView);

		_matchView = new MatchView { AnchorRight = 1f, AnchorBottom = 1f };
		contentHost.AddChild(_matchView);

		var labScene = ResourceLoader.Load<PackedScene>(GeneratorPreviewScenePath);
		_labView = labScene.Instantiate<Control>();
		_labView.AnchorRight = 1f;
		_labView.AnchorBottom = 1f;
		contentHost.AddChild(_labView);

		// Mobile Bottom Tab Bar (shown automatically when viewport width < 920px)
		_bottomNavPanel = new PanelContainer { Visible = false, CustomMinimumSize = new Vector2(0, 56) };
		_bottomNavPanel.AddThemeStyleboxOverride("panel", new StyleBoxFlat
		{
			BgColor = UiTheme.BgDeep,
			BorderColor = UiTheme.Hairline,
			BorderWidthTop = 1,
			ContentMarginLeft = 12,
			ContentMarginRight = 12,
			ContentMarginTop = 6,
			ContentMarginBottom = 6
		});
		rootVBox.AddChild(_bottomNavPanel);

		_bottomNavTabsHost = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		_bottomNavTabsHost.AddThemeConstantOverride("separation", 6);
		_bottomNavPanel.AddChild(_bottomNavTabsHost);

		_clubDesigner = new ClubDesignerModal();
		AddChild(_clubDesigner);
	}

	private void UpdateClubBrandHud()
	{
		var data = ClubIdentity.Instance.Data;
		_topClubBadge.ApplyFromClub(data);
		_topClubName.Text = data.ClubName;
	}

	private static Texture2D LoadIcon(string name) =>
		ResourceLoader.Load<Texture2D>($"res://assets/icons/icon_{name}.png");

	private static (PanelContainer pill, Label valueLabel) MakeHudPill(string iconName, string initial, Color iconTint, Color textColor)
	{
		var pill = new PanelContainer { SizeFlagsVertical = SizeFlags.ShrinkCenter };
		pill.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 8, padH: 9, padV: 5, border: UiTheme.Hairline, borderWidth: 1));
		var row = new HBoxContainer();
		row.AddThemeConstantOverride("separation", 5);
		pill.AddChild(row);

		var ico = new TextureRect
		{
			Texture = LoadIcon(iconName),
			CustomMinimumSize = new Vector2(15, 15),
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			TextureFilter = TextureFilterEnum.Linear,
			Modulate = iconTint,
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		row.AddChild(ico);

		var lbl = new Label { Text = initial, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		lbl.AddThemeFontSizeOverride("font_size", 15);
		lbl.AddThemeColorOverride("font_color", textColor);
		row.AddChild(lbl);

		return (pill, lbl);
	}

	private Button MakeNavBtn(string text, string iconName, int tabIndex)
	{
		var btn = new Button
		{
			Text = text,
			Icon = LoadIcon(iconName)
		};
		btn.Pressed += () => { _audio.PlayClick(); ShowTab(tabIndex); };
		return btn;
	}

	private void UpdateResponsiveNav()
	{
		bool wantMobile = Size.X < 920f;
		if (wantMobile == _isMobileNav && _bottomNavPanel.Visible == wantMobile)
			return;

		_isMobileNav = wantMobile;
		var targetHost = wantMobile ? _bottomNavTabsHost : _topNavTabsHost;
		Button[] tabs = { _packsTabBtn, _collectionTabBtn, _squadTabBtn, _matchTabBtn };

		foreach (var btn in tabs)
		{
			btn.GetParent()?.RemoveChild(btn);
			btn.SizeFlagsHorizontal = wantMobile ? SizeFlags.ExpandFill : SizeFlags.ShrinkCenter;
			targetHost.AddChild(btn);
		}

		_topNavTabsHost.Visible = !wantMobile;
		_bottomNavPanel.Visible = wantMobile;
	}

	private static Label MakeMetaLabel(string text, Color color)
	{
		var lbl = new Label { Text = text, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		lbl.AddThemeFontSizeOverride("font_size", 16);
		lbl.AddThemeColorOverride("font_color", color);
		return lbl;
	}

	private static Label MakeDividerDot()
	{
		var dot = new Label { Text = "·", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		dot.AddThemeFontSizeOverride("font_size", 16);
		dot.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		return dot;
	}

	private void ShowTab(int index)
	{
		_currentTab = index;
		_packsView.Visible = index == 0;
		_collectionView.Visible = index == 1;
		_squadView.Visible = index == 2;
		_matchView.Visible = index == 3;
		_labView.Visible = index == 4;

		UiTheme.StyleNavTab(_packsTabBtn, index == 0);
		UiTheme.StyleNavTab(_collectionTabBtn, index == 1);
		UiTheme.StyleNavTab(_squadTabBtn, index == 2);
		UiTheme.StyleNavTab(_matchTabBtn, index == 3);

		if (index != 3)
			AudioManager.Instance?.SetMatchCrowdAmbience(false);

		if (index == 1)
			_collectionView.EnsureFresh();
		else if (index == 2)
			_squadView.EnsureFresh();
	}

	private void UpdateCurrencyHud()
	{
		var mgr = CollectionManager.Instance;
		_coinsLabel.Text = $"{mgr.Coins:N0}";
		_tokensLabel.Text = $"{mgr.Tokens:N0}";
		_ownedLabel.Text = $"{mgr.OwnedCount}/{PackManager.TotalCollectibleRoster}";
	}
}

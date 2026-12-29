using System;
using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Characters;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Match;

/// <summary>
/// Custom-drawn 2D pixel stadium goal net used in the interactive 5s Blind Penalty Duel screen.
/// </summary>
internal partial class PenaltyGoalBackdrop : Control
{
	public override void _Draw()
	{
		Vector2 sz = Size;
		// Night turf backdrop
		DrawRect(new Rect2(0, sz.Y * 0.72f, sz.X, sz.Y * 0.28f), Color.FromHtml("#1B4D30"));
		DrawLine(new Vector2(0, sz.Y * 0.72f), new Vector2(sz.X, sz.Y * 0.72f), new Color(0.95f, 0.97f, 0.95f, 0.45f), 2f);

		// Goal frame + net grid
		Rect2 goalRect = new(28, 18, sz.X - 56, sz.Y * 0.56f);
		DrawRect(goalRect, new Color(0.06f, 0.11f, 0.09f, 0.85f), filled: true);

		Color net = new(0.92f, 0.95f, 0.94f, 0.18f);
		for (float x = goalRect.Position.X + 18; x < goalRect.End.X; x += 18)
			DrawLine(new Vector2(x, goalRect.Position.Y), new Vector2(x, goalRect.End.Y), net, 1f);
		for (float y = goalRect.Position.Y + 18; y < goalRect.End.Y; y += 18)
			DrawLine(new Vector2(goalRect.Position.X, y), new Vector2(goalRect.End.X, y), net, 1f);

		// Posts & crossbar
		Color post = Color.FromHtml("#F8FAFC");
		DrawLine(goalRect.Position, new Vector2(goalRect.End.X, goalRect.Position.Y), post, 5f);
		DrawLine(goalRect.Position, new Vector2(goalRect.Position.X, goalRect.End.Y), post, 5f);
		DrawLine(new Vector2(goalRect.End.X, goalRect.Position.Y), goalRect.End, post, 5f);

		// Penalty spot
		DrawCircle(new Vector2(sz.X * 0.5f, sz.Y * 0.86f), 4f, new Color(0.95f, 0.97f, 0.95f, 0.75f));
	}
}

/// <summary>
/// Interactive 2D Broadcast Penalty Duel Overlay with pixel goal mouth, Card48 GK sprite,
/// 3 clickable target zones, 5s shrinking countdown bar, and animated dive/ball reveal.
/// </summary>
public partial class PenaltyGoalOverlay : PanelContainer
{
	public event Action<PenaltyZone>? ZoneSelected;

	private readonly PackedScene _rendererScene;
	private Label _titleLabel = null!;
	private Label _matchupLabel = null!;
	private ColorRect _timerFill = null!;
	private Label _timerText = null!;
	private Control _goalHost = null!;
	private Control _gkContainer = null!;
	private CharacterRenderer _gkRenderer = null!;
	private Panel _ballMarker = null!;
	private Label _resultLabel = null!;
	private readonly Button[] _zoneBtns = new Button[3];
	private bool _locked;

	public PenaltyGoalOverlay(PackedScene rendererScene)
	{
		_rendererScene = rendererScene;
		Visible = false;
		CustomMinimumSize = new Vector2(460, 0);
		AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(new Color(0.055f, 0.068f, 0.062f, 0.97f), radius: 16, padH: 18, padV: 14, border: Color.FromHtml("#FACC15"), borderWidth: 2));
		BuildUi();
	}

	private void BuildUi()
	{
		var vbox = new VBoxContainer();
		vbox.AddThemeConstantOverride("separation", 8);
		AddChild(vbox);

		_titleLabel = new Label { Text = "Penalty — aim your shot", HorizontalAlignment = HorizontalAlignment.Center };
		UiTheme.ApplyDisplayFont(_titleLabel, 28);
		_titleLabel.AddThemeColorOverride("font_color", Color.FromHtml("#FACC15"));
		vbox.AddChild(_titleLabel);

		_matchupLabel = new Label { Text = "", HorizontalAlignment = HorizontalAlignment.Center };
		_matchupLabel.AddThemeFontSizeOverride("font_size", 15);
		_matchupLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		vbox.AddChild(_matchupLabel);

		// Timer track
		var track = new ColorRect { Color = UiTheme.BgRaised, CustomMinimumSize = new Vector2(0, 6) };
		vbox.AddChild(track);
		_timerFill = new ColorRect { Color = Color.FromHtml("#FACC15"), AnchorRight = 1f, AnchorBottom = 1f };
		track.AddChild(_timerFill);

		_timerText = new Label { Text = "5s remaining", HorizontalAlignment = HorizontalAlignment.Center };
		_timerText.AddThemeFontSizeOverride("font_size", 13);
		_timerText.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		vbox.AddChild(_timerText);

		// Pixel Goal Mouth Stage
		_goalHost = new Control { CustomMinimumSize = new Vector2(424, 178), ClipContents = true };
		vbox.AddChild(_goalHost);

		var backdrop = new PenaltyGoalBackdrop { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		_goalHost.AddChild(backdrop);

		// Keeper Card48 portrait standing on the goal line
		_gkContainer = new Control { Position = new Vector2(180, 48), Size = new Vector2(64, 64), MouseFilter = MouseFilterEnum.Ignore };
		_goalHost.AddChild(_gkContainer);

		var vpc = new SubViewportContainer { CustomMinimumSize = new Vector2(64, 64), Stretch = false, TextureFilter = TextureFilterEnum.Nearest, MouseFilter = MouseFilterEnum.Ignore };
		_gkContainer.AddChild(vpc);
		var vp = new SubViewport { Size = new Vector2I(64, 64), TransparentBg = true, CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest, RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible };
		vpc.AddChild(vp);
		_gkRenderer = _rendererScene.Instantiate<CharacterRenderer>();
		_gkRenderer.ScaleMode = CharacterScaleMode.Card48;
		_gkRenderer.Position = new Vector2(32, 58);
		_gkRenderer.Scale = new Vector2(1.25f, 1.25f);
		_gkRenderer.EnableIdleAnimation = true;
		vp.AddChild(_gkRenderer);

		// 3 clickable target zones INSIDE the goal
		string[] labels = { "LEFT", "CENTER", "RIGHT" };
		float zoneX = 36f;
		float zoneW = 112f;
		for (int i = 0; i < 3; i++)
		{
			var zone = (PenaltyZone)i;
			var btn = new Button
			{
				Text = labels[i],
				Position = new Vector2(zoneX + i * (zoneW + 8f), 26),
				Size = new Vector2(zoneW, 84),
				MouseDefaultCursorShape = CursorShape.PointingHand
			};
			btn.AddThemeFontSizeOverride("font_size", 18);
			btn.AddThemeColorOverride("font_color", new Color(1f, 1f, 1f, 0.85f));
			btn.AddThemeStyleboxOverride("normal", UiTheme.MakePanel(new Color(0.10f, 0.14f, 0.12f, 0.25f), radius: 8, padH: 4, padV: 4, border: new Color(1f, 1f, 1f, 0.24f), borderWidth: 1));
			btn.AddThemeStyleboxOverride("hover", UiTheme.MakePanel(new Color(0.98f, 0.80f, 0.08f, 0.25f), radius: 8, padH: 4, padV: 4, border: Color.FromHtml("#FACC15"), borderWidth: 2));
			btn.AddThemeStyleboxOverride("pressed", UiTheme.MakePanel(new Color(0.20f, 0.70f, 0.43f, 0.35f), radius: 8, padH: 4, padV: 4, border: UiTheme.Accent, borderWidth: 2));
			btn.Pressed += () =>
			{
				if (_locked) return;
				_locked = true;
				foreach (var b in _zoneBtns) b.Disabled = true;
				ZoneSelected?.Invoke(zone);
			};
			_zoneBtns[i] = btn;
			_goalHost.AddChild(btn);
		}

		// Animated pixel ball marker
		_ballMarker = new Panel
		{
			Size = new Vector2(18, 18),
			Position = new Vector2(203, 144),
			Visible = true,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_ballMarker.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(Color.FromHtml("#F8FAFC"), radius: 9, padH: 0, padV: 0, border: Color.FromHtml("#181A2E"), borderWidth: 2));
		_goalHost.AddChild(_ballMarker);

		_resultLabel = new Label
		{
			Text = "",
			AnchorRight = 1f,
			Position = new Vector2(0, 62),
			HorizontalAlignment = HorizontalAlignment.Center,
			Visible = false
		};
		UiTheme.ApplyDisplayFont(_resultLabel, 38);
		_resultLabel.AddThemeColorOverride("font_outline_color", Colors.Black);
		_resultLabel.AddThemeConstantOverride("outline_size", 5);
		_goalHost.AddChild(_resultLabel);
	}

	public void Open(bool attackerHome, MatchAgent? shooter, MatchAgent? gk, AppearanceConfig gkKit)
	{
		_locked = false;
		_resultLabel.Visible = false;
		_titleLabel.Text = attackerHome ? "PENALTY! PICK YOUR SHOT" : "PENALTY! DIVE TO SAVE";
		_matchupLabel.Text = $"{shooter?.Player.DisplayName ?? "Shooter"} ({shooter?.Player.Shooting ?? 70} SHO)  vs  {gk?.Player.DisplayName ?? "GK"} ({gk?.Player.Reflexes ?? 68} REF)";
		_gkRenderer.ApplyAppearance(gkKit);
		_gkContainer.Position = new Vector2(180, 48);
		_gkContainer.Rotation = 0f;
		_ballMarker.Position = new Vector2(203, 144);
		foreach (var b in _zoneBtns) { b.Disabled = false; b.Visible = true; }
		_timerFill.AnchorRight = 1f;
		Visible = true;
	}

	public void UpdateTimer(float remaining, float total)
	{
		float frac = Mathf.Clamp(remaining / Math.Max(0.1f, total), 0f, 1f);
		_timerFill.AnchorRight = frac;
		_timerText.Text = $"{Mathf.CeilToInt(remaining)}s remaining (auto AI pick at 0)";
	}

	public void PlayResultAndHide(PenaltyZone aim, PenaltyZone dive, string outcome)
	{
		_locked = true;
		foreach (var b in _zoneBtns) b.Visible = false;

		float[] xs = { 76f, 203f, 330f };
		float gkTargetX = dive == PenaltyZone.Left ? 58f : dive == PenaltyZone.Right ? 302f : 180f;
		float gkRot = dive == PenaltyZone.Left ? -0.45f : dive == PenaltyZone.Right ? 0.45f : 0f;
		Vector2 ballTarget = new(xs[(int)aim] + (outcome == "WIDE" ? (aim == PenaltyZone.Left ? -48f : 48f) : 0f), 58f);

		var tw = CreateTween().SetParallel(true);
		tw.TweenProperty(_ballMarker, "position", ballTarget, 0.28f).SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
		tw.TweenProperty(_gkContainer, "position", new Vector2(gkTargetX, 54f), 0.28f).SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
		tw.TweenProperty(_gkContainer, "rotation", gkRot, 0.28f);

		_resultLabel.Text = outcome == "GOAL" ? "GOAL!" : outcome == "SAVED" ? "SAVED!" : "WIDE!";
		_resultLabel.AddThemeColorOverride("font_color", outcome == "GOAL" ? UiTheme.Positive : outcome == "SAVED" ? Color.FromHtml("#67E8F9") : UiTheme.TextPrimary);
		_resultLabel.Visible = true;

		var hideTw = CreateTween();
		hideTw.TweenInterval(0.95f);
		hideTw.TweenCallback(Callable.From(() => { Visible = false; }));
	}
}

/// <summary>
/// Elevated broadcast Goal Celebration card with Card48 portrait, scorer/assister,
/// live rating pill, scoreline, and pixel confetti burst.
/// </summary>
public partial class GoalBroadcastOverlay : PanelContainer
{
	private readonly PackedScene _rendererScene;
	private CharacterRenderer _portrait = null!;
	private Label _badgeLabel = null!;
	private Label _nameLabel = null!;
	private Label _metaLabel = null!;
	private Label _scorePill = null!;
	private CpuParticles2D _confetti = null!;

	public GoalBroadcastOverlay(PackedScene rendererScene)
	{
		_rendererScene = rendererScene;
		Visible = false;
		MouseFilter = MouseFilterEnum.Ignore;
		CustomMinimumSize = new Vector2(360, 0);
		BuildUi();
	}

	private void BuildUi()
	{
		_confetti = new CpuParticles2D
		{
			Position = new Vector2(180, 56),
			OneShot = true,
			Amount = 28,
			Lifetime = 0.85f,
			Explosiveness = 0.95f,
			Spread = 180f,
			InitialVelocityMin = 90f,
			InitialVelocityMax = 210f,
			Gravity = new Vector2(0, 260f),
			ScaleAmountMin = 4f,
			ScaleAmountMax = 6f,
			Emitting = false
		};
		AddChild(_confetti);

		var hbox = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		hbox.AddThemeConstantOverride("separation", 14);
		AddChild(hbox);

		var vpc = new SubViewportContainer { CustomMinimumSize = new Vector2(72, 72), Stretch = false, TextureFilter = TextureFilterEnum.Nearest, MouseFilter = MouseFilterEnum.Ignore };
		hbox.AddChild(vpc);
		var vp = new SubViewport { Size = new Vector2I(72, 72), TransparentBg = true, CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest, RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible };
		vpc.AddChild(vp);
		_portrait = _rendererScene.Instantiate<CharacterRenderer>();
		_portrait.ScaleMode = CharacterScaleMode.Card48;
		_portrait.Position = new Vector2(36, 66);
		_portrait.Scale = new Vector2(1.45f, 1.45f);
		_portrait.EnableIdleAnimation = true;
		vp.AddChild(_portrait);

		var col = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, MouseFilter = MouseFilterEnum.Ignore };
		col.AddThemeConstantOverride("separation", 2);
		hbox.AddChild(col);

		_badgeLabel = new Label { Text = "Goal" };
		UiTheme.ApplyDisplayFont(_badgeLabel, 34);
		col.AddChild(_badgeLabel);

		_nameLabel = new Label { Text = "" };
		_nameLabel.AddThemeFontSizeOverride("font_size", 20);
		_nameLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		col.AddChild(_nameLabel);

		_metaLabel = new Label { Text = "" };
		_metaLabel.AddThemeFontSizeOverride("font_size", 14);
		_metaLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		col.AddChild(_metaLabel);

		_scorePill = new Label { Text = "1 - 0", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(_scorePill, 32);
		_scorePill.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		hbox.AddChild(_scorePill);
	}

	public void ShowGoal(bool homeScored, MatchAgent scorer, MatchAgent? assister, AppearanceConfig kit, string clock, int homeG, int awayG, float liveRating)
	{
		Color accent = homeScored ? UiTheme.Positive : UiTheme.Negative;
		AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(new Color(0.05f, 0.065f, 0.058f, 0.96f), radius: 14, padH: 18, padV: 12, border: accent, borderWidth: 2));

		_portrait.ApplyAppearance(kit);
		_badgeLabel.Text = homeScored ? $"GOAL! · {clock}" : $"CONCEDED · {clock}";
		_badgeLabel.AddThemeColorOverride("font_color", accent);
		_nameLabel.Text = scorer.Player.DisplayName;
		string ast = assister != null ? $"ast. {assister.Player.DisplayName.Split(' ')[^1]}  ·  " : "";
		_metaLabel.Text = $"{ast}Live rating {liveRating:F1}";
		_scorePill.Text = $"{homeG} - {awayG}";

		_confetti.Color = accent;
		_confetti.Restart();
		_confetti.Emitting = homeScored;

		Scale = new Vector2(0.88f, 0.88f);
		PivotOffset = new Vector2(180, 48);
		Visible = true;
		var tw = CreateTween();
		tw.TweenProperty(this, "scale", Vector2.One, 0.18f).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
	}
}

/// <summary>
/// Full-Time Match Summary Overlay with full-screen dimmer, X Close, click-outside & Esc dismiss,
/// Victory/Draw/Defeat banner, Scorers & Assists summary, MOTM Card48 spotlight,
/// Match Stats, and Dynamic Starting 7 Ratings with color-coded Goal/Assist/Save/Card pills.
/// </summary>
public partial class FullTimeSummaryOverlay : Control
{
	public event Action? NextMatchPressed;

	private readonly PackedScene _rendererScene;
	private Label _resultBanner = null!;
	private Label _scoreLabel = null!;
	private Label _scorersLabel = null!;
	private Label _rewardLabel = null!;
	private CharacterRenderer _motmPortrait = null!;
	private Label _motmName = null!;
	private Label _motmMeta = null!;
	private Label _motmRating = null!;
	private RichTextLabel _statsGrid = null!;
	private VBoxContainer _ratingsList = null!;
	private MatchSimulationEngine? _lastEngine;
	private bool _showingHomeRatings = true;
	private Button _ftHomeTab = null!;
	private Button _ftAwayTab = null!;
	private Label _rHeadLabel = null!;

	public FullTimeSummaryOverlay(PackedScene rendererScene)
	{
		_rendererScene = rendererScene;
		Visible = false;
		AnchorRight = 1f;
		AnchorBottom = 1f;
		ZIndex = 130;
		BuildUi();
	}

	public override void _UnhandledKeyInput(InputEvent @event)
	{
		if (Visible && @event is InputEventKey ke && ke.Pressed && ke.Keycode == Key.Escape)
		{
			Visible = false;
			GetViewport().SetInputAsHandled();
		}
	}

	private void BuildUi()
	{
		var dim = new ColorRect { Color = new Color(0f, 0f, 0f, 0.62f), AnchorRight = 1f, AnchorBottom = 1f };
		dim.GuiInput += ev =>
		{
			if (ev is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left)
				Visible = false;
		};
		AddChild(dim);

		var center = new CenterContainer { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		AddChild(center);

		var modal = new PanelContainer { CustomMinimumSize = new Vector2(620, 0), MouseFilter = MouseFilterEnum.Stop };
		modal.AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(new Color(0.055f, 0.068f, 0.062f, 0.99f), radius: 16, padH: 22, padV: 16, border: UiTheme.Accent, borderWidth: 2));
		center.AddChild(modal);

		var vbox = new VBoxContainer();
		vbox.AddThemeConstantOverride("separation", 8);
		modal.AddChild(vbox);

		var topRow = new HBoxContainer();
		topRow.AddThemeConstantOverride("separation", 10);
		vbox.AddChild(topRow);

		_resultBanner = new Label { Text = "FULL TIME", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		UiTheme.ApplyDisplayFont(_resultBanner, 34);
		topRow.AddChild(_resultBanner);

		_rewardLabel = new Label { Text = "+250 coins", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		_rewardLabel.AddThemeFontSizeOverride("font_size", 18);
		_rewardLabel.AddThemeColorOverride("font_color", Color.FromHtml("#F2B738"));
		topRow.AddChild(_rewardLabel);

		var xBtn = new Button { Text = "X", CustomMinimumSize = new Vector2(36, 32) };
		UiTheme.StyleSecondaryButton(xBtn, height: 32);
		xBtn.Pressed += () => Visible = false;
		topRow.AddChild(xBtn);

		_scoreLabel = new Label { Text = "Touchline FC  2 - 1  Opponent", HorizontalAlignment = HorizontalAlignment.Center };
		UiTheme.ApplyDisplayFont(_scoreLabel, 30);
		_scoreLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		vbox.AddChild(_scoreLabel);

		_scorersLabel = new Label
		{
			Text = "",
			HorizontalAlignment = HorizontalAlignment.Center,
			AutowrapMode = TextServer.AutowrapMode.WordSmart
		};
		_scorersLabel.AddThemeFontSizeOverride("font_size", 14);
		_scorersLabel.AddThemeColorOverride("font_color", Color.FromHtml("#86EFAC"));
		vbox.AddChild(_scorersLabel);

		// MOTM Spotlight Card
		var motmCard = new PanelContainer();
		motmCard.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(new Color(0.14f, 0.12f, 0.07f, 0.95f), radius: 12, padH: 14, padV: 10, border: Color.FromHtml("#F2B738"), borderWidth: 2));
		vbox.AddChild(motmCard);

		var motmRow = new HBoxContainer();
		motmRow.AddThemeConstantOverride("separation", 12);
		motmCard.AddChild(motmRow);

		var vpc = new SubViewportContainer { CustomMinimumSize = new Vector2(58, 58), Stretch = false, TextureFilter = TextureFilterEnum.Nearest, MouseFilter = MouseFilterEnum.Ignore };
		motmRow.AddChild(vpc);
		var vp = new SubViewport { Size = new Vector2I(58, 58), TransparentBg = true, CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest, RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible };
		vpc.AddChild(vp);
		_motmPortrait = _rendererScene.Instantiate<CharacterRenderer>();
		_motmPortrait.ScaleMode = CharacterScaleMode.Card48;
		_motmPortrait.Position = new Vector2(29, 54);
		_motmPortrait.Scale = new Vector2(1.18f, 1.18f);
		vp.AddChild(_motmPortrait);

		var motmInfo = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		motmRow.AddChild(motmInfo);

		var motmTag = new Label { Text = "MAN OF THE MATCH" };
		motmTag.AddThemeFontSizeOverride("font_size", 13);
		motmTag.AddThemeColorOverride("font_color", Color.FromHtml("#F2B738"));
		motmInfo.AddChild(motmTag);

		_motmName = new Label { Text = "Player" };
		_motmName.AddThemeFontSizeOverride("font_size", 20);
		_motmName.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		motmInfo.AddChild(_motmName);

		_motmMeta = new Label { Text = "" };
		_motmMeta.AddThemeFontSizeOverride("font_size", 14);
		_motmMeta.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		motmInfo.AddChild(_motmMeta);

		_motmRating = new Label { Text = "8.8", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(_motmRating, 36);
		_motmRating.AddThemeColorOverride("font_color", Color.FromHtml("#F2B738"));
		motmRow.AddChild(_motmRating);

		// Compact Match Stats Summary
		_statsGrid = new RichTextLabel { BbcodeEnabled = true, FitContent = true, ScrollActive = false };
		_statsGrid.AddThemeFontSizeOverride("normal_font_size", 14);
		_statsGrid.AddThemeColorOverride("default_color", UiTheme.TextSecondary);
		vbox.AddChild(_statsGrid);

		vbox.AddChild(UiTheme.MakeChalkRule());

		// Dynamic Starting 7 Ratings List with Home / Away toggle
		var rHeadRow = new HBoxContainer();
		rHeadRow.AddThemeConstantOverride("separation", 8);
		vbox.AddChild(rHeadRow);

		_rHeadLabel = new Label { Text = "Player ratings (4.0 - 10.0)", SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		_rHeadLabel.AddThemeFontSizeOverride("font_size", 15);
		_rHeadLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		rHeadRow.AddChild(_rHeadLabel);

		_ftHomeTab = new Button { Text = "Home", CustomMinimumSize = new Vector2(72, 28) };
		_ftAwayTab = new Button { Text = "Away", CustomMinimumSize = new Vector2(72, 28) };
		_ftHomeTab.Pressed += () => { _showingHomeRatings = true; RenderRatingsRows(); };
		_ftAwayTab.Pressed += () => { _showingHomeRatings = false; RenderRatingsRows(); };
		rHeadRow.AddChild(_ftHomeTab);
		rHeadRow.AddChild(_ftAwayTab);

		_ratingsList = new VBoxContainer();
		_ratingsList.AddThemeConstantOverride("separation", 3);
		vbox.AddChild(_ratingsList);

		var btnRow = new HBoxContainer();
		btnRow.AddThemeConstantOverride("separation", 10);
		vbox.AddChild(btnRow);

		var closeBtn = new Button { Text = "Close", CustomMinimumSize = new Vector2(120, 40) };
		UiTheme.StyleSecondaryButton(closeBtn, height: 40);
		closeBtn.Pressed += () => Visible = false;
		btnRow.AddChild(closeBtn);

		var nextBtn = new Button { Text = "Play next match", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		UiTheme.StylePrimaryButton(nextBtn, height: 40);
		nextBtn.Pressed += () => { Visible = false; NextMatchPressed?.Invoke(); };
		btnRow.AddChild(nextBtn);
	}

	public void Open(MatchSimulationEngine engine, int coinReward, Func<MatchAgent, AppearanceConfig> kitBuilder)
	{
		var s = engine.Stats;
		bool draw = s.HomeGoals == s.AwayGoals;
		bool win = s.HomeGoals > s.AwayGoals;

		_resultBanner.Text = win ? "VICTORY" : draw ? "DRAW" : "DEFEAT";
		_resultBanner.AddThemeColorOverride("font_color", win ? UiTheme.Positive : draw ? Color.FromHtml("#FACC15") : UiTheme.Negative);
		_scoreLabel.Text = $"{engine.HomeClubName}  {s.HomeGoals} - {s.AwayGoals}  {engine.AwayClubName}";
		_rewardLabel.Text = $"+{coinReward} coins";

		// Goal scorers & assists line right under the final score
		var goalEvs = engine.TimelineEvents.Where(e => e.Kind == TimelineEventKind.Goal).ToList();
		if (goalEvs.Count == 0)
		{
			_scorersLabel.Text = "No goals scored";
			_scorersLabel.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		}
		else
		{
			_scorersLabel.Text = string.Join("   ·   ", goalEvs.Select(g => g.Label.Replace("GOAL! ", "")));
			_scorersLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		}

		var motm = engine.GetManOfTheMatch();
		if (motm != null)
		{
			bool motmWin = motm.IsHome ? win : (!win && !draw);
			float mRating = motm.ComputeRating(motmWin, draw);
			_motmPortrait.ApplyAppearance(kitBuilder(motm));
			_motmName.Text = $"{motm.Player.DisplayName} ({(motm.IsHome ? engine.HomeClubName : engine.AwayClubName)})";
			_motmMeta.Text = motm.SlotRole == PlayerPosition.GK
				? $"GK · {motm.MatchSaves} saves · {motm.MatchGoalsConceded} conceded"
				: $"{motm.SlotLabel} · {motm.MatchGoals}G {motm.MatchAssists}A · {motm.MatchTackles} Tkl · {motm.MatchInterceptions} Int";
			_motmRating.Text = $"{mRating:F1}";
		}

		int hp = s.HomePossessionPct;
		_statsGrid.Text =
			$"Poss: [color=#86EFAC]{hp}%[/color]-{100 - hp}%  ·  " +
			$"Shots: [color=#86EFAC]{s.HomeShots}[/color]-{s.AwayShots} (OnTgt {s.HomeShotsOnTarget}-{s.AwayShotsOnTarget})  ·  " +
			$"Saves: [color=#86EFAC]{s.HomeSaves}[/color]-{s.AwaySaves}  ·  " +
			$"Corners: [color=#86EFAC]{s.HomeCorners}[/color]-{s.AwayCorners}  ·  " +
			$"Throws: [color=#86EFAC]{s.HomeThrowIns}[/color]-{s.AwayThrowIns}  ·  " +
			$"FK: [color=#86EFAC]{s.HomeFreeKicks}[/color]-{s.AwayFreeKicks}";

		_lastEngine = engine;
		_showingHomeRatings = true;
		_ftHomeTab.Text = engine.HomeClubName.Split(' ')[0];
		_ftAwayTab.Text = engine.AwayClubName.Split(' ')[0];
		RenderRatingsRows();
	}

	private void RenderRatingsRows()
	{
		if (_lastEngine == null) return;
		var engine = _lastEngine;
		var s = engine.Stats;
		bool draw = s.HomeGoals == s.AwayGoals;
		bool homeWin = s.HomeGoals > s.AwayGoals;
		bool isTeamWin = _showingHomeRatings ? homeWin : (!homeWin && !draw);

		if (_showingHomeRatings)
		{
			UiTheme.StylePrimaryButton(_ftHomeTab, height: 28);
			UiTheme.StyleSecondaryButton(_ftAwayTab, height: 28);
			_rHeadLabel.Text = $"{engine.HomeClubName} ratings";
		}
		else
		{
			UiTheme.StyleSecondaryButton(_ftHomeTab, height: 28);
			UiTheme.StylePrimaryButton(_ftAwayTab, height: 28);
			_rHeadLabel.Text = $"{engine.AwayClubName} ratings";
		}

		foreach (Node child in _ratingsList.GetChildren())
			child.QueueFree();

		var sorted = engine.Agents
			.Where(a => a.IsHome == _showingHomeRatings)
			.OrderByDescending(a => a.ComputeRating(isTeamWin, draw))
			.ToList();

		foreach (var a in sorted)
		{
			float rating = a.ComputeRating(isTeamWin, draw);
			Color rCol = rating >= 8.0f ? Color.FromHtml("#F2B738")
				: rating >= 7.0f ? UiTheme.Positive
				: rating >= 6.0f ? UiTheme.TextPrimary
				: UiTheme.Negative;

			var row = new HBoxContainer();
			row.AddThemeConstantOverride("separation", 8);

			var posLbl = new Label { Text = $"{a.SlotLabel} #{(a.IsHome ? Squad.SquadManager.Instance.GetJerseyNumber(a.Player) : (a.Index % 7) + 1)}", CustomMinimumSize = new Vector2(58, 0) };
			posLbl.AddThemeFontSizeOverride("font_size", 14);
			posLbl.AddThemeColorOverride("font_color", UiTheme.TextMuted);
			row.AddChild(posLbl);

			var nameLbl = new Label { Text = a.Player.DisplayName, SizeFlagsHorizontal = SizeFlags.ExpandFill };
			nameLbl.AddThemeFontSizeOverride("font_size", 15);
			nameLbl.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
			row.AddChild(nameLbl);

			// Color-coded Goal, Assist, Save, and Card pills
			var badgesRow = new HBoxContainer();
			badgesRow.AddThemeConstantOverride("separation", 4);
			row.AddChild(badgesRow);

			if (a.MatchGoals > 0)
				badgesRow.AddChild(MakeStatPill("matchday", $"{a.MatchGoals}", new Color(0.08f, 0.30f, 0.16f, 1f), Color.FromHtml("#4ADE80")));
			if (a.MatchAssists > 0)
				badgesRow.AddChild(MakeStatPill("pass", $"{a.MatchAssists}", new Color(0.06f, 0.24f, 0.30f, 1f), Color.FromHtml("#67E8F9")));
			if (a.SlotRole == PlayerPosition.GK && a.MatchSaves > 0)
				badgesRow.AddChild(MakeStatPill("save", $"{a.MatchSaves}", new Color(0.28f, 0.21f, 0.06f, 1f), Color.FromHtml("#F2B738")));
			if (a.SlotRole != PlayerPosition.GK && a.MatchTackles > 0)
				badgesRow.AddChild(MakeStatPill("tackling", $"{a.MatchTackles}", UiTheme.BgRaised, UiTheme.TextSecondary));
			if (a.SentOff)
				badgesRow.AddChild(MakeStatPill("foul", "RC", new Color(0.32f, 0.10f, 0.12f, 1f), Color.FromHtml("#F87171")));
			else if (a.YellowCards > 0)
				badgesRow.AddChild(MakeStatPill("foul", "YC", new Color(0.28f, 0.24f, 0.06f, 1f), Color.FromHtml("#FACC15")));

			var rateLbl = new Label { Text = $"{rating:F1}", CustomMinimumSize = new Vector2(38, 0), HorizontalAlignment = HorizontalAlignment.Right };
			UiTheme.ApplyDisplayFont(rateLbl, 19);
			rateLbl.AddThemeColorOverride("font_color", rCol);
			row.AddChild(rateLbl);

			_ratingsList.AddChild(row);
		}

		Visible = true;
	}

	private static PanelContainer MakeStatPill(string iconName, string text, Color bg, Color fg)
	{
		var p = new PanelContainer { SizeFlagsVertical = SizeFlags.ShrinkCenter };
		p.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(bg, radius: 6, padH: 7, padV: 2, border: fg * new Color(1, 1, 1, 0.72f), borderWidth: 1));
		var row = new HBoxContainer();
		row.AddThemeConstantOverride("separation", 4);
		p.AddChild(row);
		if (!string.IsNullOrEmpty(iconName))
		{
			row.AddChild(new TextureRect
			{
				Texture = ResourceLoader.Load<Texture2D>($"res://assets/icons/icon_{iconName}.png"),
				CustomMinimumSize = new Vector2(13, 13),
				StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
				ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
				TextureFilter = TextureFilterEnum.Linear,
				Modulate = fg,
				SizeFlagsVertical = SizeFlags.ShrinkCenter
			});
		}
		var l = new Label { Text = text };
		l.AddThemeFontSizeOverride("font_size", 14);
		l.AddThemeColorOverride("font_color", fg);
		row.AddChild(l);
		return p;
	}
}

/// <summary>
/// 90-minute Match Timeline Bar pinned beneath the scoreboard.
/// Shows live emerald progress, HT notch at 45', and color-coded markers for Goals, Yellow/Red cards, and Subs.
/// </summary>
public partial class MatchTimelineBar : Control
{
	public MatchSimulationEngine? Engine { get; set; }

	public MatchTimelineBar()
	{
		CustomMinimumSize = new Vector2(0, 18);
		MouseFilter = MouseFilterEnum.Pass;
	}

	public override void _Draw()
	{
		Vector2 sz = Size;
		if (sz.X < 40) return;

		float barY = sz.Y * 0.5f - 2f;
		// Track
		DrawRect(new Rect2(0, barY, sz.X, 4f), new Color(0.16f, 0.19f, 0.18f, 1f));

		// HT notch at 45'
		float htX = sz.X * 0.5f;
		DrawLine(new Vector2(htX, 2f), new Vector2(htX, sz.Y - 2f), new Color(0.95f, 0.97f, 0.95f, 0.30f), 1.5f);

		if (Engine == null) return;

		float prog = Mathf.Clamp(Engine.MatchMinute / 90f, 0f, 1f);
		DrawRect(new Rect2(0, barY, sz.X * prog, 4f), UiTheme.Accent);

		// Pin every event icon
		foreach (var ev in Engine.TimelineEvents)
		{
			float ex = Mathf.Clamp((ev.Minute / 90f) * sz.X, 4f, sz.X - 4f);
			float ey = ev.IsHome ? 3f : sz.Y - 3f;
			switch (ev.Kind)
			{
				case TimelineEventKind.Goal:
					DrawCircle(new Vector2(ex, ey), 4f, ev.IsHome ? Color.FromHtml("#4ADE80") : Color.FromHtml("#FB7185"));
					break;
				case TimelineEventKind.YellowCard:
					DrawRect(new Rect2(ex - 2f, ey - 3f, 4f, 6f), Color.FromHtml("#FACC15"));
					break;
				case TimelineEventKind.RedCard:
					DrawRect(new Rect2(ex - 2.5f, ey - 3.5f, 5f, 7f), Color.FromHtml("#EF4444"));
					break;
				case TimelineEventKind.Substitution:
					DrawCircle(new Vector2(ex, sz.Y * 0.5f), 3.2f, Color.FromHtml("#67E8F9"));
					break;
			}
		}
	}
}

/// <summary>
/// Full-featured Squad & tactics-style Live Substitutions Modal with eFootball 2-column bust portrait cards,
/// drag-and-drop OR click-to-sub, color-coded stamina bars, live ratings, yellow cards, top-right (X) close,
/// click-outside dismiss, and Esc support. Compact height fits cleanly inside 1280x720 with zero clipping.
/// </summary>
internal partial class SubDragCard : PanelContainer
{
	public string PlayerId { get; set; } = string.Empty;
	public bool IsStarter { get; set; }
	public Action<string>? Clicked { get; set; }
	public Action<string, string>? DropSubOntoStarter { get; set; }
	public bool CanDrop { get; set; }
	public StyleBoxFlat? NormalStyle { get; set; }
	public StyleBoxFlat? HoverDropStyle { get; set; }
	private bool _wasDragged;
	private bool _hovering;

	public override void _GuiInput(InputEvent @event)
	{
		if (@event is InputEventMouseButton mb && mb.ButtonIndex == MouseButton.Left)
		{
			if (mb.Pressed) _wasDragged = false;
			else if (!_wasDragged && !GetViewport().GuiIsDragging()) Clicked?.Invoke(PlayerId);
		}
	}

	public override Variant _GetDragData(Vector2 atPosition)
	{
		if (IsStarter) return default;
		_wasDragged = true;
		var preview = new PanelContainer { MouseFilter = MouseFilterEnum.Ignore };
		preview.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgHover, radius: 10, padH: 10, padV: 6, border: Color.FromHtml("#67E8F9"), borderWidth: 2));
		var lbl = new Label { Text = "Drop onto starter", MouseFilter = MouseFilterEnum.Ignore };
		lbl.AddThemeFontSizeOverride("font_size", 14);
		lbl.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		preview.AddChild(lbl);
		SetDragPreview(preview);
		return PlayerId;
	}

	public override bool _CanDropData(Vector2 atPosition, Variant data)
	{
		bool ok = IsStarter && CanDrop && data.VariantType == Variant.Type.String && !string.IsNullOrEmpty(data.AsString());
		if (ok && !_hovering && HoverDropStyle != null)
		{
			_hovering = true;
			AddThemeStyleboxOverride("panel", HoverDropStyle);
		}
		return ok;
	}

	public override void _Process(double delta)
	{
		if (_hovering && (!GetViewport().GuiIsDragging() || !GetGlobalRect().HasPoint(GetGlobalMousePosition())))
		{
			_hovering = false;
			if (NormalStyle != null) AddThemeStyleboxOverride("panel", NormalStyle);
		}
	}

	public override void _Notification(int what)
	{
		if (what == NotificationDragEnd && _hovering)
		{
			_hovering = false;
			if (NormalStyle != null) AddThemeStyleboxOverride("panel", NormalStyle);
		}
	}

	public override void _DropData(Vector2 atPosition, Variant data)
	{
		_hovering = false;
		if (NormalStyle != null) AddThemeStyleboxOverride("panel", NormalStyle);
		string inId = data.AsString();
		if (IsStarter && !string.IsNullOrEmpty(inId))
			DropSubOntoStarter?.Invoke(PlayerId, inId);
	}
}

internal partial class MiniSubsPitchBackdrop : Control
{
	public override void _Draw()
	{
		Vector2 sz = Size;
		if (sz.X < 40 || sz.Y < 40) return;

		Color turfA = Color.FromHtml("#1F5A36");
		Color turfB = Color.FromHtml("#24663E");
		int stripes = 8;
		float sh = sz.Y / stripes;
		for (int i = 0; i < stripes; i++)
			DrawRect(new Rect2(0, i * sh, sz.X, sh + 1), i % 2 == 0 ? turfA : turfB);

		Color chalk = new(0.94f, 0.96f, 0.94f, 0.34f);
		float pad = 8f;
		DrawRect(new Rect2(pad, pad, sz.X - pad * 2, sz.Y - pad * 2), chalk, filled: false, width: 2f);
		DrawLine(new Vector2(pad, sz.Y * 0.5f), new Vector2(sz.X - pad, sz.Y * 0.5f), chalk, 2f);
		DrawArc(sz * 0.5f, Mathf.Min(sz.X, sz.Y) * 0.14f, 0f, Mathf.Tau, 32, chalk, 2f);
		DrawCircle(sz * 0.5f, 2.5f, chalk);

		float boxW = sz.X * 0.44f;
		float boxH = sz.Y * 0.16f;
		float boxX = (sz.X - boxW) * 0.5f;
		DrawRect(new Rect2(boxX, pad, boxW, boxH), chalk, filled: false, width: 2f);
		DrawRect(new Rect2(boxX, sz.Y - pad - boxH, boxW, boxH), chalk, filled: false, width: 2f);
	}
}

public partial class LiveSubsOverlay : Control
{
	public event Action<string, string>? SubstitutionRequested;
	public event Action? Closed;

	private static readonly Vector2 CardSize = new(106, 86);

	private readonly PackedScene _rendererScene;
	private readonly Func<CharacterData, bool, AppearanceConfig> _kitBuilder;
	private PanelContainer _modal = null!;
	private Label _quotaLabel = null!;
	private Label _hintLabel = null!;
	private Control _pitchCanvas = null!;
	private GridContainer _benchGrid = null!;
	private OptionButton _styleOpt = null!;
	private OptionButton _tacklingOpt = null!;
	private HSlider _mentalitySlider = null!;
	private Label _mentalityVal = null!;
	private HSlider _pressingSlider = null!;
	private Label _pressingVal = null!;
	private bool _suppressTactics;
	private readonly Dictionary<string, (Label ratingLbl, ColorRect stamFill, HBoxContainer badgesRow)> _liveStarterRefs = new();
	private string? _selectedOutId;
	private MatchSimulationEngine? _engine;

	public LiveSubsOverlay(PackedScene rendererScene, Func<CharacterData, bool, AppearanceConfig> kitBuilder)
	{
		_rendererScene = rendererScene;
		_kitBuilder = kitBuilder;
		Visible = false;
		AnchorRight = 1f;
		AnchorBottom = 1f;
		ZIndex = 120;
		BuildUi();
	}

	public override void _UnhandledKeyInput(InputEvent @event)
	{
		if (Visible && @event is InputEventKey ke && ke.Pressed && ke.Keycode == Key.Escape)
		{
			Close();
			GetViewport().SetInputAsHandled();
		}
	}

	private void BuildUi()
	{
		// Click-outside dimmed backdrop
		var dim = new ColorRect { Color = new Color(0f, 0f, 0f, 0.62f), AnchorRight = 1f, AnchorBottom = 1f };
		dim.GuiInput += ev =>
		{
			if (ev is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left)
				Close();
		};
		AddChild(dim);

		var center = new CenterContainer { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		AddChild(center);

		_modal = new PanelContainer { CustomMinimumSize = new Vector2(1020, 0), MouseFilter = MouseFilterEnum.Stop };
		_modal.AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(new Color(0.055f, 0.068f, 0.062f, 0.99f), radius: 16, padH: 20, padV: 16, border: Color.FromHtml("#67E8F9"), borderWidth: 2));
		center.AddChild(_modal);

		var vbox = new VBoxContainer();
		vbox.AddThemeConstantOverride("separation", 10);
		_modal.AddChild(vbox);

		// Header row with always-visible top-right Close button
		var head = new HBoxContainer();
		head.AddThemeConstantOverride("separation", 10);
		vbox.AddChild(head);

		head.AddChild(new TextureRect
		{
			Texture = ResourceLoader.Load<Texture2D>("res://assets/icons/icon_subs.png"),
			CustomMinimumSize = new Vector2(20, 20),
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			TextureFilter = TextureFilterEnum.Linear,
			Modulate = Color.FromHtml("#67E8F9"),
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		});

		var title = new Label { Text = "SUBSTITUTIONS", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		UiTheme.ApplyDisplayFont(title, 28);
		title.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		head.AddChild(title);

		var quotaPill = new PanelContainer { SizeFlagsVertical = SizeFlags.ShrinkCenter };
		quotaPill.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(new Color(0.08f, 0.20f, 0.24f, 1f), radius: 8, padH: 10, padV: 4, border: Color.FromHtml("#67E8F9"), borderWidth: 1));
		_quotaLabel = new Label { Text = "5 left" };
		_quotaLabel.AddThemeFontSizeOverride("font_size", 15);
		_quotaLabel.AddThemeColorOverride("font_color", Color.FromHtml("#67E8F9"));
		quotaPill.AddChild(_quotaLabel);
		head.AddChild(quotaPill);

		var xBtn = new Button { Text = "X  Close", CustomMinimumSize = new Vector2(88, 34) };
		UiTheme.StyleSecondaryButton(xBtn, height: 34);
		xBtn.Pressed += Close;
		head.AddChild(xBtn);

		_hintLabel = new Label { Text = "Click a starter then a sub — or drag any sub straight onto a starter card" };
		_hintLabel.AddThemeFontSizeOverride("font_size", 14);
		_hintLabel.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		vbox.AddChild(_hintLabel);

		vbox.AddChild(UiTheme.MakeChalkRule());

		// Consistent 3-section layout matching Squad & tactics: LEFT Subs | MIDDLE Pitch | RIGHT Live Tactics
		var cols = new HBoxContainer();
		cols.AddThemeConstantOverride("separation", 14);
		vbox.AddChild(cols);

		// ==================== LEFT: MATCHDAY SUBS (2-col grid) ====================
		var subsPanel = new PanelContainer
		{
			CustomMinimumSize = new Vector2(246, 434)
		};
		subsPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 12, padH: 10, padV: 10));
		cols.AddChild(subsPanel);

		var leftBox = new VBoxContainer();
		leftBox.AddThemeConstantOverride("separation", 8);
		subsPanel.AddChild(leftBox);

		var rHead = new Label { Text = "Matchday subs" };
		rHead.AddThemeFontSizeOverride("font_size", 16);
		rHead.AddThemeColorOverride("font_color", Color.FromHtml("#67E8F9"));
		leftBox.AddChild(rHead);

		_benchGrid = new GridContainer { Columns = 2 };
		_benchGrid.AddThemeConstantOverride("h_separation", 8);
		_benchGrid.AddThemeConstantOverride("v_separation", 8);
		leftBox.AddChild(_benchGrid);

		// ==================== MIDDLE: MOWED VERTICAL MINI-PITCH ====================
		var pitchFrame = new PanelContainer
		{
			CustomMinimumSize = new Vector2(468, 434),
			ClipContents = true
		};
		pitchFrame.AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(UiTheme.TurfBg, radius: 12, padH: 0, padV: 0, border: UiTheme.TurfLine, borderWidth: 1));
		cols.AddChild(pitchFrame);

		var pitchHost = new Control { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ExpandFill };
		pitchFrame.AddChild(pitchHost);

		var pitchBg = new MiniSubsPitchBackdrop { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		pitchHost.AddChild(pitchBg);

		_pitchCanvas = new Control { AnchorRight = 1f, AnchorBottom = 1f, ClipContents = true };
		pitchHost.AddChild(_pitchCanvas);

		// ==================== RIGHT: COMPACT LIVE TACTICS ====================
		var tacticsPanel = new PanelContainer
		{
			CustomMinimumSize = new Vector2(246, 434),
			SizeFlagsHorizontal = SizeFlags.ExpandFill
		};
		tacticsPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 12, padH: 14, padV: 12));
		cols.AddChild(tacticsPanel);

		var tBox = new VBoxContainer();
		tBox.AddThemeConstantOverride("separation", 8);
		tacticsPanel.AddChild(tBox);

		var tHead = new Label { Text = "Live tactics" };
		tHead.AddThemeFontSizeOverride("font_size", 18);
		tHead.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		tBox.AddChild(tHead);

		tBox.AddChild(UiTheme.MakeChalkRule());

		tBox.AddChild(MakeSmallLabel("Play style"));
		_styleOpt = new OptionButton { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		foreach (var s in new[] { "Passing game", "Counter attack", "Wing play", "Long ball", "Shoot on sight" })
			_styleOpt.AddItem(s);
		UiTheme.StyleDropdown(_styleOpt, height: 34);
		_styleOpt.ItemSelected += idx =>
		{
			if (_suppressTactics || _engine == null) return;
			_engine.HomeTactics.Style = (Squad.PlayStyle)idx;
		};
		tBox.AddChild(_styleOpt);

		tBox.AddChild(MakeSmallLabel("Tackling"));
		_tacklingOpt = new OptionButton { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		foreach (var s in new[] { "Careful", "Normal", "Aggressive", "Reckless" })
			_tacklingOpt.AddItem(s);
		UiTheme.StyleDropdown(_tacklingOpt, height: 32);
		_tacklingOpt.ItemSelected += idx =>
		{
			if (_suppressTactics || _engine == null) return;
			_engine.HomeTactics.Tackling = (Squad.TacklingIntensity)idx;
		};
		tBox.AddChild(_tacklingOpt);

		var mentRow = new HBoxContainer();
		mentRow.AddChild(MakeSmallLabel("Mentality"));
		_mentalityVal = new Label { Text = "55", SizeFlagsHorizontal = SizeFlags.ExpandFill, HorizontalAlignment = HorizontalAlignment.Right };
		_mentalityVal.AddThemeFontSizeOverride("font_size", 15);
		_mentalityVal.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		mentRow.AddChild(_mentalityVal);
		tBox.AddChild(mentRow);

		_mentalitySlider = new HSlider { MinValue = 0, MaxValue = 100, Step = 5 };
		_mentalitySlider.ValueChanged += v =>
		{
			if (_suppressTactics || _engine == null) return;
			_mentalityVal.Text = ((int)v).ToString();
			_engine.QueueCommand(new MatchCommand { IsHome = true, Type = MatchCommandType.SetMentality, IntValue = (int)v });
		};
		tBox.AddChild(_mentalitySlider);

		var pressRow = new HBoxContainer();
		pressRow.AddChild(MakeSmallLabel("Pressing"));
		_pressingVal = new Label { Text = "55", SizeFlagsHorizontal = SizeFlags.ExpandFill, HorizontalAlignment = HorizontalAlignment.Right };
		_pressingVal.AddThemeFontSizeOverride("font_size", 15);
		_pressingVal.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		pressRow.AddChild(_pressingVal);
		tBox.AddChild(pressRow);

		_pressingSlider = new HSlider { MinValue = 0, MaxValue = 100, Step = 5 };
		_pressingSlider.ValueChanged += v =>
		{
			if (_suppressTactics || _engine == null) return;
			_pressingVal.Text = ((int)v).ToString();
			_engine.QueueCommand(new MatchCommand { IsHome = true, Type = MatchCommandType.SetPressing, IntValue = (int)v });
		};
		tBox.AddChild(_pressingSlider);

		tBox.AddChild(new Control { SizeFlagsVertical = SizeFlags.ExpandFill });

		var doneBtn = new Button { Text = "Done", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		UiTheme.StylePrimaryButton(doneBtn, height: 38);
		doneBtn.Pressed += Close;
		tBox.AddChild(doneBtn);
	}

	private static Label MakeSmallLabel(string text)
	{
		var l = new Label { Text = text };
		l.AddThemeFontSizeOverride("font_size", 14);
		l.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		return l;
	}

	public void Open(MatchSimulationEngine engine)
	{
		_engine = engine;
		_selectedOutId = null;
		Refresh();
		Visible = true;
	}

	public void Close()
	{
		if (!Visible) return;
		Visible = false;
		Closed?.Invoke();
	}

	private SubDragCard MakeEfootballSubCard(
		CharacterData player,
		string posText,
		int ovrOrBlank,
		float? rating,
		float? staminaPct,
		int yellowCards,
		int goals,
		int assists,
		int saves,
		bool isStarter,
		bool selected,
		bool interactive,
		bool canDrop)
	{
		Color rarityCol = UiTheme.GetRarityAccent(player.Rarity);
		Color surfaceCol = selected ? new Color(0.11f, 0.25f, 0.18f, 1f) : UiTheme.GetRarityCardSurface(player.Rarity);

		var normalStyle = UiTheme.MakePanel(surfaceCol, radius: 12, padH: 0, padV: 0,
			border: selected ? UiTheme.Accent : rarityCol, borderWidth: selected ? 3 : 2);
		var dropStyle = UiTheme.MakePanel(new Color(0.08f, 0.22f, 0.26f, 1f), radius: 12, padH: 0, padV: 0,
			border: Color.FromHtml("#67E8F9"), borderWidth: 3);

		var card = new SubDragCard
		{
			PlayerId = player.PlayerId,
			IsStarter = isStarter,
			CanDrop = canDrop,
			NormalStyle = normalStyle,
			HoverDropStyle = dropStyle,
			CustomMinimumSize = CardSize,
			Size = CardSize,
			ClipContents = true,
			MouseDefaultCursorShape = interactive ? CursorShape.PointingHand : CursorShape.Arrow,
			Modulate = interactive || isStarter ? Colors.White : new Color(1f, 1f, 1f, 0.55f),
			TooltipText = $"{player.DisplayName} ({player.Position} · {player.Overall} OVR · {player.Rarity})"
		};
		card.AddThemeStyleboxOverride("panel", normalStyle);

		var root = new Control { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ExpandFill, MouseFilter = MouseFilterEnum.Ignore };
		card.AddChild(root);

		// 2-column body (Left rail + Right Card48 bust portrait) matching Squad & tactics!
		var body = new HBoxContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f,
			OffsetLeft = 6,
			OffsetTop = 3,
			OffsetRight = -2,
			OffsetBottom = -20,
			MouseFilter = MouseFilterEnum.Ignore
		};
		body.AddThemeConstantOverride("separation", 0);
		root.AddChild(body);

		var rail = new VBoxContainer
		{
			CustomMinimumSize = new Vector2(38, 0),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		rail.AddThemeConstantOverride("separation", -3);
		body.AddChild(rail);

		int shirtNum = Squad.SquadManager.Instance.GetJerseyNumber(player);
		var posLbl = new Label { Text = $"{posText} #{shirtNum}", HorizontalAlignment = HorizontalAlignment.Center, MouseFilter = MouseFilterEnum.Ignore };
		posLbl.AddThemeFontSizeOverride("font_size", 12);
		posLbl.AddThemeColorOverride("font_color", isStarter ? UiTheme.Accent : rarityCol.Lightened(0.22f));
		rail.AddChild(posLbl);

		var valLbl = new Label
		{
			Text = rating.HasValue ? $"{rating.Value:F1}" : ovrOrBlank.ToString(),
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		UiTheme.ApplyDisplayFont(valLbl, rating.HasValue ? 22 : 26);
		valLbl.AddThemeColorOverride("font_color", rating.HasValue
			? (rating.Value >= 8f ? Color.FromHtml("#F2B738") : rating.Value >= 7f ? UiTheme.Positive : rating.Value >= 6f ? UiTheme.TextPrimary : UiTheme.Negative)
			: UiTheme.TextPrimary);
		rail.AddChild(valLbl);

		var flagWrap = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
		flagWrap.AddChild(UiTheme.MakeFlagIcon(player.NationalityCode));
		rail.AddChild(flagWrap);

		var portraitWrap = new CenterContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ExpandFill, ClipContents = true, MouseFilter = MouseFilterEnum.Ignore };
		body.AddChild(portraitWrap);

		const int vpW = 60, vpH = 62;
		var vpc = new SubViewportContainer { CustomMinimumSize = new Vector2(vpW, vpH), Stretch = false, TextureFilter = TextureFilterEnum.Nearest, MouseFilter = MouseFilterEnum.Ignore };
		portraitWrap.AddChild(vpc);
		var vp = new SubViewport { Size = new Vector2I(vpW, vpH), TransparentBg = true, CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest, RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible };
		vpc.AddChild(vp);
		var rend = _rendererScene.Instantiate<CharacterRenderer>();
		rend.ScaleMode = CharacterScaleMode.Card48;
		rend.Position = new Vector2(vpW * 0.5f, 84f);
		rend.Scale = new Vector2(1.8f, 1.8f);
		rend.EnableIdleAnimation = false;
		vp.AddChild(rend);
		rend.ApplyAppearance(_kitBuilder(player, player.Position == PlayerPosition.GK));

		// Floating badge strip sits right ABOVE the top-right edge of each starter card (FotMob/Sofascore style!)
		var badgesRow = new HBoxContainer
		{
			MouseFilter = MouseFilterEnum.Ignore,
			Alignment = BoxContainer.AlignmentMode.End
		};
		badgesRow.AddThemeConstantOverride("separation", 4);

		ColorRect? stamFillRect = null;
		if (staminaPct.HasValue)
		{
			var sTrack = new ColorRect
			{
				Color = new Color(0f, 0f, 0f, 0.72f),
				AnchorTop = 1f,
				AnchorRight = 1f,
				AnchorBottom = 1f,
				OffsetLeft = 2,
				OffsetRight = -2,
				OffsetTop = -24,
				OffsetBottom = -20,
				MouseFilter = MouseFilterEnum.Ignore
			};
			root.AddChild(sTrack);
			float frac = Mathf.Clamp(staminaPct.Value / 100f, 0.04f, 1f);
			Color sCol = staminaPct.Value >= 70f ? UiTheme.Positive : staminaPct.Value >= 45f ? UiTheme.Warning : UiTheme.Negative;
			stamFillRect = new ColorRect { Color = sCol, AnchorRight = frac, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
			sTrack.AddChild(stamFillRect);
		}

		if (isStarter)
		{
			PopulateCardBadges(badgesRow, goals, assists, saves, yellowCards);
			_liveStarterRefs[player.PlayerId] = (valLbl, stamFillRect ?? new ColorRect(), badgesRow);
		}

		// Rounded bottom nameplate inset cleanly inside the 2px rarity border
		var nameBg = new Panel
		{
			AnchorTop = 1f,
			AnchorRight = 1f,
			AnchorBottom = 1f,
			OffsetLeft = 2,
			OffsetRight = -2,
			OffsetTop = -20,
			OffsetBottom = -2,
			MouseFilter = MouseFilterEnum.Ignore
		};
		nameBg.AddThemeStyleboxOverride("panel", new StyleBoxFlat
		{
			BgColor = new Color(0.04f, 0.047f, 0.043f, 0.90f),
			CornerRadiusBottomLeft = 10,
			CornerRadiusBottomRight = 10
		});
		root.AddChild(nameBg);

		var nameLbl = new Label
		{
			Text = player.DisplayName.Split(' ')[^1],
			AnchorTop = 1f,
			AnchorRight = 1f,
			AnchorBottom = 1f,
			OffsetLeft = 5,
			OffsetRight = -5,
			OffsetTop = -20,
			OffsetBottom = -2,
			HorizontalAlignment = HorizontalAlignment.Center,
			VerticalAlignment = VerticalAlignment.Center,
			ClipText = true,
			TextOverrunBehavior = TextServer.OverrunBehavior.TrimEllipsis,
			MouseFilter = MouseFilterEnum.Ignore
		};
		nameLbl.AddThemeFontSizeOverride("font_size", 14);
		nameLbl.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		root.AddChild(nameLbl);

		return card;
	}

	public void Refresh()
	{
		if (_engine == null) return;
		int left = MatchSimulationEngine.MaxSubsPerMatch - _engine.HomeSubsUsed;
		_quotaLabel.Text = $"{left} left";
		_hintLabel.Text = left <= 0
			? "All 5 substitutions used for this match."
			: string.IsNullOrEmpty(_selectedOutId)
				? "Drag any sub on the left onto a pitch position — or click starter then sub"
				: "Now click any Matchday sub on the left to complete the swap";

		// Sync live tactics controls
		_suppressTactics = true;
		_styleOpt.Selected = (int)_engine.HomeTactics.Style;
		_tacklingOpt.Selected = (int)_engine.HomeTactics.Tackling;
		_mentalitySlider.Value = _engine.HomeTactics.Mentality;
		_mentalityVal.Text = _engine.HomeTactics.Mentality.ToString();
		_pressingSlider.Value = _engine.HomeTactics.Pressing;
		_pressingVal.Text = _engine.HomeTactics.Pressing.ToString();
		_suppressTactics = false;

		foreach (Node c in _pitchCanvas.GetChildren()) c.QueueFree();
		foreach (Node c in _benchGrid.GetChildren()) c.QueueFree();
		_liveStarterRefs.Clear();

		bool draw = _engine.Stats.HomeGoals == _engine.Stats.AwayGoals;
		bool win = _engine.Stats.HomeGoals > _engine.Stats.AwayGoals;

		// Map each active starter onto their exact Squad & tactics formation coordinate!
		var activeSlots = Squad.SquadManager.Instance.GetActiveSlots();
		Vector2 pitchSz = new(468f, 428f);

		foreach (var a in _engine.Agents.Where(x => x.IsHome && !x.SentOff))
		{
			string pid = a.Player.PlayerId;
			Vector2 norm = a.Index >= 0 && a.Index < activeSlots.Length
				? activeSlots[a.Index].NormalizedPos
				: new Vector2(a.AnchorYRatio, 0.5f);

			float cx = Mathf.Clamp(norm.X * pitchSz.X, CardSize.X * 0.5f + 8f, pitchSz.X - CardSize.X * 0.5f - 8f);
			float cy = Mathf.Clamp(norm.Y * pitchSz.Y, CardSize.Y * 0.5f + 8f, pitchSz.Y - CardSize.Y * 0.5f - 8f);

			var card = MakeEfootballSubCard(
				a.Player,
				a.SlotLabel,
				a.Player.Overall,
				a.ComputeRating(win, draw),
				a.Stamina,
				a.YellowCards,
				a.MatchGoals,
				a.MatchAssists,
				a.SlotRole == PlayerPosition.GK ? a.MatchSaves : 0,
				isStarter: true,
				selected: _selectedOutId == pid,
				interactive: left > 0,
				canDrop: left > 0);
			card.Position = new Vector2(cx - CardSize.X * 0.5f, cy - CardSize.Y * 0.5f);
			card.Clicked = id => { _selectedOutId = _selectedOutId == id ? null : id; Refresh(); };
			card.DropSubOntoStarter = (outId, inId) =>
			{
				SubstitutionRequested?.Invoke(outId, inId);
				_selectedOutId = null;
				Close();
			};
			_pitchCanvas.AddChild(card);

			// Add the overhanging FotMob-style badge strip right above the card on _pitchCanvas so it's never clipped!
			if (_liveStarterRefs.TryGetValue(pid, out var refs))
			{
				refs.badgesRow.Size = new Vector2(CardSize.X + 8f, 22f);
				refs.badgesRow.Position = new Vector2(card.Position.X - 4f, card.Position.Y - 12f);
				refs.badgesRow.ZIndex = 10;
				_pitchCanvas.AddChild(refs.badgesRow);
			}
		}

		if (_engine.HomeBench.Count == 0)
		{
			var empty = new Label { Text = "No subs remaining" };
			empty.AddThemeFontSizeOverride("font_size", 14);
			empty.AddThemeColorOverride("font_color", UiTheme.TextMuted);
			_benchGrid.AddChild(empty);
			return;
		}

		foreach (var sub in _engine.HomeBench)
		{
			bool canPick = left > 0 && !string.IsNullOrEmpty(_selectedOutId);
			var card = MakeEfootballSubCard(
				sub,
				sub.Position.ToString(),
				sub.Overall,
				null,
				null,
				0,
				0,
				0,
				0,
				isStarter: false,
				selected: false,
				interactive: canPick,
				canDrop: false);
			card.Clicked = subId =>
			{
				if (!string.IsNullOrEmpty(_selectedOutId))
				{
					SubstitutionRequested?.Invoke(_selectedOutId, subId);
					_selectedOutId = null;
					Close();
				}
			};
			_benchGrid.AddChild(card);
		}
	}

	/// <summary>
	/// Updates live ratings, stamina bars, G/A/SV badges, and yellow cards IN-PLACE
	/// while the match continues running behind the Substitutions modal (zero flicker!).
	/// </summary>
	public void UpdateLiveStats()
	{
		if (!Visible || _engine == null) return;
		bool draw = _engine.Stats.HomeGoals == _engine.Stats.AwayGoals;
		bool win = _engine.Stats.HomeGoals > _engine.Stats.AwayGoals;

		foreach (var a in _engine.Agents.Where(x => x.IsHome && !x.SentOff))
		{
			if (!_liveStarterRefs.TryGetValue(a.Player.PlayerId, out var r)) continue;
			float rating = a.ComputeRating(win, draw);
			r.ratingLbl.Text = $"{rating:F1}";
			r.ratingLbl.AddThemeColorOverride("font_color",
				rating >= 8f ? Color.FromHtml("#F2B738") : rating >= 7f ? UiTheme.Positive : rating >= 6f ? UiTheme.TextPrimary : UiTheme.Negative);

			float frac = Mathf.Clamp(a.Stamina / 100f, 0.04f, 1f);
			r.stamFill.AnchorRight = frac;
			r.stamFill.Color = a.Stamina >= 70f ? UiTheme.Positive : a.Stamina >= 45f ? UiTheme.Warning : UiTheme.Negative;

			PopulateCardBadges(r.badgesRow, a.MatchGoals, a.MatchAssists, a.SlotRole == PlayerPosition.GK ? a.MatchSaves : 0, a.YellowCards);
		}
	}

	private static void PopulateCardBadges(HBoxContainer row, int goals, int assists, int saves, int yellowCards)
	{
		foreach (Node c in row.GetChildren()) c.QueueFree();
		if (goals > 0) row.AddChild(MakeIconBadge("matchday", $"{goals}", new Color(0.06f, 0.28f, 0.14f, 0.98f), Color.FromHtml("#4ADE80")));
		if (assists > 0) row.AddChild(MakeIconBadge("pass", $"{assists}", new Color(0.05f, 0.22f, 0.28f, 0.98f), Color.FromHtml("#67E8F9")));
		if (saves > 0) row.AddChild(MakeIconBadge("save", $"{saves}", new Color(0.28f, 0.20f, 0.05f, 0.98f), Color.FromHtml("#F2B738")));
		if (yellowCards > 0)
		{
			var ycWrap = new PanelContainer { SizeFlagsVertical = SizeFlags.ShrinkCenter, MouseFilter = MouseFilterEnum.Ignore };
			ycWrap.AddThemeStyleboxOverride("panel", new StyleBoxFlat
			{
				BgColor = Color.FromHtml("#FACC15"),
				BorderColor = Color.FromHtml("#181A2E"),
				BorderWidthTop = 1,
				BorderWidthBottom = 1,
				BorderWidthLeft = 1,
				BorderWidthRight = 1,
				CornerRadiusTopLeft = 3,
				CornerRadiusTopRight = 3,
				CornerRadiusBottomLeft = 3,
				CornerRadiusBottomRight = 3,
				ContentMarginLeft = 5,
				ContentMarginRight = 5,
				ContentMarginTop = 7,
				ContentMarginBottom = 7
			});
			row.AddChild(ycWrap);
		}
	}

	private static PanelContainer MakeIconBadge(string iconName, string countText, Color bg, Color fg)
	{
		var p = new PanelContainer { SizeFlagsVertical = SizeFlags.ShrinkCenter, MouseFilter = MouseFilterEnum.Ignore };
		p.AddThemeStyleboxOverride("panel", new StyleBoxFlat
		{
			BgColor = bg,
			BorderColor = fg,
			BorderWidthTop = 1,
			BorderWidthBottom = 1,
			BorderWidthLeft = 1,
			BorderWidthRight = 1,
			CornerRadiusTopLeft = 8,
			CornerRadiusTopRight = 8,
			CornerRadiusBottomLeft = 8,
			CornerRadiusBottomRight = 8,
			ContentMarginLeft = 5,
			ContentMarginRight = 6,
			ContentMarginTop = 2,
			ContentMarginBottom = 2
		});
		var h = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		h.AddThemeConstantOverride("separation", 3);
		p.AddChild(h);

		h.AddChild(new TextureRect
		{
			Texture = ResourceLoader.Load<Texture2D>($"res://assets/icons/icon_{iconName}.png"),
			CustomMinimumSize = new Vector2(14, 14),
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			TextureFilter = TextureFilterEnum.Linear,
			Modulate = fg,
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		});

		var l = new Label { Text = countText, MouseFilter = MouseFilterEnum.Ignore };
		l.AddThemeFontSizeOverride("font_size", 14);
		l.AddThemeColorOverride("font_color", Colors.White);
		h.AddChild(l);
		return p;
	}
}

/// <summary>
/// Classic FIFA / EA FC-style bottom-left (Home) / bottom-right (Away) live player HUD chip.
/// Displays miniature Card48 bust portrait, position, surname, stamina bar, and live match rating (4.0-10.0).
/// </summary>
public partial class FifaCornerPlayerHud : PanelContainer
{
	private readonly bool _isHome;
	private readonly CharacterRenderer _portrait;
	private readonly Label _posLabel;
	private readonly Label _nameLabel;
	private readonly Label _ratingLabel;
	private readonly ColorRect _staminaFill;
	private string _lastPlayerId = string.Empty;
	private string _lastRatingText = string.Empty;
	private string _lastNameText = string.Empty;
	private string _lastPosText = string.Empty;
	private int _lastShirtNum;

	private StyleBoxFlat _boxStyle = null!;

	public FifaCornerPlayerHud(PackedScene rendererScene, bool isHome)
	{
		_isHome = isHome;
		MouseFilter = MouseFilterEnum.Ignore;
		CustomMinimumSize = new Vector2(186, 48);

		Color accent = isHome ? Color.FromHtml("#4ADE80") : Color.FromHtml("#FB7185");
		_boxStyle = new StyleBoxFlat
		{
			BgColor = new Color(0.045f, 0.058f, 0.052f, 0.90f),
			BorderColor = accent,
			BorderWidthLeft = isHome ? 3 : 1,
			BorderWidthRight = isHome ? 1 : 3,
			BorderWidthTop = 1,
			BorderWidthBottom = 1,
			CornerRadiusTopLeft = 9,
			CornerRadiusTopRight = 9,
			CornerRadiusBottomLeft = 9,
			CornerRadiusBottomRight = 9,
			ContentMarginLeft = 8,
			ContentMarginRight = 8,
			ContentMarginTop = 5,
			ContentMarginBottom = 5
		};
		AddThemeStyleboxOverride("panel", _boxStyle);

		var row = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		row.AddThemeConstantOverride("separation", 8);
		AddChild(row);

		var vpc = new SubViewportContainer
		{
			CustomMinimumSize = new Vector2(36, 36),
			Stretch = false,
			TextureFilter = TextureFilterEnum.Nearest,
			MouseFilter = MouseFilterEnum.Ignore
		};
		var vp = new SubViewport
		{
			Size = new Vector2I(36, 36),
			TransparentBg = true,
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		vpc.AddChild(vp);
		_portrait = rendererScene.Instantiate<CharacterRenderer>();
		_portrait.ScaleMode = CharacterScaleMode.Card48;
		_portrait.Position = new Vector2(18, 48);
		_portrait.Scale = new Vector2(0.95f, 0.95f);
		_portrait.EnableIdleAnimation = false;
		vp.AddChild(_portrait);

		var infoCol = new VBoxContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		infoCol.AddThemeConstantOverride("separation", 2);

		var topLine = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		topLine.AddThemeConstantOverride("separation", 5);
		infoCol.AddChild(topLine);

		_posLabel = new Label { Text = "CM", MouseFilter = MouseFilterEnum.Ignore };
		_posLabel.AddThemeFontSizeOverride("font_size", 12);
		_posLabel.AddThemeColorOverride("font_color", accent);

		_nameLabel = new Label
		{
			Text = "—",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			ClipText = true,
			TextOverrunBehavior = TextServer.OverrunBehavior.TrimEllipsis,
			HorizontalAlignment = isHome ? HorizontalAlignment.Left : HorizontalAlignment.Right,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_nameLabel.AddThemeFontSizeOverride("font_size", 16);
		_nameLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);

		if (isHome) { topLine.AddChild(_posLabel); topLine.AddChild(_nameLabel); }
		else { topLine.AddChild(_nameLabel); topLine.AddChild(_posLabel); }

		var stamTrack = new ColorRect { Color = new Color(0f, 0f, 0f, 0.72f), CustomMinimumSize = new Vector2(0, 4), MouseFilter = MouseFilterEnum.Ignore };
		_staminaFill = new ColorRect { Color = UiTheme.Positive, AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		stamTrack.AddChild(_staminaFill);
		infoCol.AddChild(stamTrack);

		_ratingLabel = new Label
		{
			Text = "6.2",
			CustomMinimumSize = new Vector2(34, 0),
			HorizontalAlignment = HorizontalAlignment.Center,
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		UiTheme.ApplyDisplayFont(_ratingLabel, 22);
		_ratingLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);

		if (isHome)
		{
			row.AddChild(vpc);
			row.AddChild(infoCol);
			row.AddChild(_ratingLabel);
		}
		else
		{
			row.AddChild(_ratingLabel);
			row.AddChild(infoCol);
			row.AddChild(vpc);
		}
	}

	public void SetTeamAccent(Color accent)
	{
		_boxStyle.BorderColor = accent;
		_posLabel.AddThemeColorOverride("font_color", accent.Lightened(0.18f));
	}

	public void UpdateAgent(MatchAgent? agent, bool hasPossession, bool teamWin, bool isDraw, AppearanceConfig? kit)
	{
		if (agent == null)
		{
			Visible = false;
			return;
		}
		Visible = true;
		Modulate = hasPossession ? Colors.White : new Color(1f, 1f, 1f, 0.62f);

		bool changedPlayer = _lastPlayerId != agent.Player.PlayerId;
		if (changedPlayer && kit != null)
		{
			_lastPlayerId = agent.Player.PlayerId;
			_portrait.ApplyAppearance(kit);
		}

		int shirtNum = agent.IsHome ? Squad.SquadManager.Instance.GetJerseyNumber(agent.Player) : (agent.Index % 7) + 1;
		if (_lastPosText != agent.SlotLabel)
		{
			_lastPosText = agent.SlotLabel;
			_posLabel.Text = agent.SlotLabel;
		}
		if (changedPlayer || _lastShirtNum != shirtNum)
		{
			_lastShirtNum = shirtNum;
			string surname = agent.Player.DisplayName.Split(' ')[^1];
			string nameTxt = _isHome ? $"#{shirtNum} {surname}" : $"{surname} #{shirtNum}";
			if (_lastNameText != nameTxt)
			{
				_lastNameText = nameTxt;
				_nameLabel.Text = nameTxt;
			}
		}

		float rating = agent.ComputeRating(teamWin, isDraw);
		string rText = $"{rating:F1}";
		if (_lastRatingText != rText)
		{
			_lastRatingText = rText;
			_ratingLabel.Text = rText;
			_ratingLabel.AddThemeColorOverride("font_color",
				rating >= 8f ? Color.FromHtml("#F2B738") : rating >= 7f ? UiTheme.Positive : rating >= 6f ? UiTheme.TextPrimary : UiTheme.Negative);
		}

		float frac = Mathf.Clamp(agent.Stamina / 100f, 0.04f, 1f);
		_staminaFill.AnchorRight = frac;
		_staminaFill.Color = agent.Stamina >= 70f ? UiTheme.Positive : agent.Stamina >= 45f ? UiTheme.Warning : UiTheme.Negative;
	}
}

/// <summary>
/// Broadcast-style VAR Check overlay for borderline penalties & red cards.
/// Displays scanning progress bar and dramatic CONFIRMED / OVERTURNED reveal stamp.
/// </summary>
public partial class VarCheckOverlay : PanelContainer
{
	private Label _headerLabel = null!;
	private Label _detailLabel = null!;
	private Label _statusBadge = null!;
	private ColorRect _scanFill = null!;
	private float _hideTimer;

	public VarCheckOverlay()
	{
		Visible = false;
		CustomMinimumSize = new Vector2(400, 0);
		ZIndex = 65;
		MouseFilter = MouseFilterEnum.Ignore;
		AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(new Color(0.05f, 0.07f, 0.09f, 0.96f), radius: 14, padH: 20, padV: 14, border: Color.FromHtml("#38BDF8"), borderWidth: 2));

		var vbox = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		vbox.AddThemeConstantOverride("separation", 6);
		AddChild(vbox);

		var top = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		top.AddThemeConstantOverride("separation", 8);
		vbox.AddChild(top);

		var varTag = new PanelContainer { MouseFilter = MouseFilterEnum.Ignore };
		varTag.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(Color.FromHtml("#0EA5E9"), radius: 6, padH: 8, padV: 2));
		var vt = new Label { Text = "VAR" };
		UiTheme.ApplyDisplayFont(vt, 22);
		vt.AddThemeColorOverride("font_color", new Color(0.03f, 0.06f, 0.09f));
		varTag.AddChild(vt);
		top.AddChild(varTag);

		_headerLabel = new Label { Text = "Checking incident", SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(_headerLabel, 24);
		_headerLabel.AddThemeColorOverride("font_color", Color.FromHtml("#E0F2FE"));
		top.AddChild(_headerLabel);

		_detailLabel = new Label { Text = "", HorizontalAlignment = HorizontalAlignment.Center };
		_detailLabel.AddThemeFontSizeOverride("font_size", 16);
		_detailLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		vbox.AddChild(_detailLabel);

		var track = new ColorRect { Color = new Color(1f, 1f, 1f, 0.12f), CustomMinimumSize = new Vector2(0, 6), MouseFilter = MouseFilterEnum.Ignore };
		_scanFill = new ColorRect { Color = Color.FromHtml("#38BDF8"), AnchorRight = 0f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		track.AddChild(_scanFill);
		vbox.AddChild(track);

		_statusBadge = new Label { Text = "Reviewing footage", HorizontalAlignment = HorizontalAlignment.Center };
		UiTheme.ApplyDisplayFont(_statusBadge, 20);
		_statusBadge.AddThemeColorOverride("font_color", Color.FromHtml("#38BDF8"));
		vbox.AddChild(_statusBadge);
	}

	public override void _Process(double delta)
	{
		if (_hideTimer > 0f)
		{
			_hideTimer -= (float)delta;
			if (_hideTimer <= 0f)
				Visible = false;
		}
	}

	public void Open(VarReason reason, string subjectName)
	{
		_hideTimer = 0f;
		AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(new Color(0.05f, 0.07f, 0.09f, 0.96f), radius: 14, padH: 20, padV: 14, border: Color.FromHtml("#38BDF8"), borderWidth: 2));
		_headerLabel.Text = reason == VarReason.PossiblePenalty ? "POSSIBLE PENALTY" : "POSSIBLE RED CARD";
		_detailLabel.Text = subjectName;
		_statusBadge.Text = "Reviewing angles...";
		_statusBadge.AddThemeColorOverride("font_color", Color.FromHtml("#38BDF8"));
		_scanFill.Color = Color.FromHtml("#38BDF8");
		_scanFill.AnchorRight = 0f;
		Visible = true;
	}

	public void UpdateProgress(float remaining, float total)
	{
		float frac = 1f - Mathf.Clamp(remaining / MathF.Max(0.01f, total), 0f, 1f);
		_scanFill.AnchorRight = frac;
	}

	public void ShowOutcome(string outcomeLabel, bool overturned)
	{
		Color col = overturned ? Color.FromHtml("#F87171") : Color.FromHtml("#4ADE80");
		AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(new Color(0.05f, 0.065f, 0.075f, 0.97f), radius: 14, padH: 20, padV: 14, border: col, borderWidth: 2));
		_headerLabel.Text = "VAR DECISION";
		_statusBadge.Text = outcomeLabel;
		_statusBadge.AddThemeColorOverride("font_color", col);
		_scanFill.Color = col;
		_scanFill.AnchorRight = 1f;
		_hideTimer = 1.45f;
	}
}

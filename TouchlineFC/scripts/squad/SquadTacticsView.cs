using System;
using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Cards;
using FiveASideFC.Characters;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Squad;

/// <summary>
/// Custom-drawn 16-bit vertical tactical pitch backdrop (mowed stripes, chalk lines, center circle, penalty boxes).
/// </summary>
internal partial class TacticalPitchBackdrop : Control
{
	public override void _Draw()
	{
		Vector2 sz = Size;
		if (sz.X < 64 || sz.Y < 64) return;

		Color turfA = Color.FromHtml("#1F5A36");
		Color turfB = Color.FromHtml("#24663E");
		int stripes = 10;
		float sh = sz.Y / stripes;
		for (int i = 0; i < stripes; i++)
			DrawRect(new Rect2(0, i * sh, sz.X, sh + 1), i % 2 == 0 ? turfA : turfB);

		Color chalk = new(0.94f, 0.96f, 0.94f, 0.34f);
		float pad = 10f;
		DrawRect(new Rect2(pad, pad, sz.X - pad * 2, sz.Y - pad * 2), chalk, filled: false, width: 2f);
		DrawLine(new Vector2(pad, sz.Y * 0.5f), new Vector2(sz.X - pad, sz.Y * 0.5f), chalk, 2f);
		DrawArc(sz * 0.5f, Mathf.Min(sz.X, sz.Y) * 0.14f, 0f, Mathf.Tau, 36, chalk, 2f);
		DrawCircle(sz * 0.5f, 3f, chalk);

		float boxW = sz.X * 0.44f;
		float boxH = sz.Y * 0.16f;
		float boxX = (sz.X - boxW) * 0.5f;
		DrawRect(new Rect2(boxX, pad, boxW, boxH), chalk, filled: false, width: 2f);
		DrawRect(new Rect2(boxX, sz.Y - pad - boxH, boxW, boxH), chalk, filled: false, width: 2f);
	}
}

internal partial class BenchPlayerCard : PanelContainer
{
	public CharacterData Player { get; set; } = null!;
	public Func<CharacterData, Control>? BuildDragPreview { get; set; }
	public Action<CharacterData>? Clicked { get; set; }
	private bool _wasDragged;

	public override void _GuiInput(InputEvent @event)
	{
		if (@event is InputEventMouseButton mb && mb.ButtonIndex == MouseButton.Left)
		{
			if (mb.Pressed)
			{
				_wasDragged = false;
			}
			else if (!_wasDragged && !GetViewport().GuiIsDragging())
			{
				Clicked?.Invoke(Player);
			}
		}
	}

	public override Variant _GetDragData(Vector2 atPosition)
	{
		_wasDragged = true;
		if (BuildDragPreview != null)
		{
			var dragWrap = new Control { MouseFilter = MouseFilterEnum.Ignore };
			var previewCard = BuildDragPreview(Player);
			Vector2 sz = previewCard.CustomMinimumSize;
			if (sz == Vector2.Zero) sz = new Vector2(118, 98);
			previewCard.Size = sz;
			previewCard.Position = -sz * 0.5f;
			previewCard.Modulate = new Color(1f, 1f, 1f, 0.92f);
			dragWrap.AddChild(previewCard);
			SetDragPreview(dragWrap);
		}

		Modulate = new Color(1f, 1f, 1f, 0.35f);
		return Player.PlayerId;
	}

	public override void _Notification(int what)
	{
		if (what == NotificationDragEnd)
			Modulate = Colors.White;
	}
}

internal partial class PitchSlotChip : PanelContainer
{
	public int SlotIndex { get; set; }
	public StyleBoxFlat? NormalStyle { get; set; }
	public StyleBoxFlat? DropHoverStyle { get; set; }
	private bool _dropHovering;

	public override bool _CanDropData(Vector2 atPosition, Variant data)
	{
		bool valid = data.VariantType == Variant.Type.String && !string.IsNullOrEmpty(data.AsString());
		if (valid && !_dropHovering && DropHoverStyle != null)
		{
			_dropHovering = true;
			AddThemeStyleboxOverride("panel", DropHoverStyle);
		}
		return valid;
	}

	public override void _Process(double delta)
	{
		if (_dropHovering)
		{
			if (!GetViewport().GuiIsDragging() || !GetGlobalRect().HasPoint(GetGlobalMousePosition()))
				ClearDropHover();
		}
	}

	public override void _Notification(int what)
	{
		if (what == NotificationDragEnd)
			ClearDropHover();
	}

	private void ClearDropHover()
	{
		if (!_dropHovering) return;
		_dropHovering = false;
		if (NormalStyle != null)
			AddThemeStyleboxOverride("panel", NormalStyle);
	}

	public override void _DropData(Vector2 atPosition, Variant data)
	{
		ClearDropHover();
		string playerId = data.AsString();
		if (!string.IsNullOrEmpty(playerId))
			SquadManager.Instance.AssignPlayerToSlot(SlotIndex, playerId);
	}
}

internal partial class InfoPopoverBadge : CenterContainer
{
	public string Title { get; set; } = string.Empty;
	public string BodyBbcode { get; set; } = string.Empty;

	public override GodotObject _MakeCustomTooltip(string forText)
	{
		// Godot wraps _MakeCustomTooltip inside the global TooltipPanel (styled in MainShellController)
		var vbox = new VBoxContainer
		{
			CustomMinimumSize = new Vector2(272, 0),
			MouseFilter = MouseFilterEnum.Ignore
		};
		vbox.AddThemeConstantOverride("separation", 6);

		if (!string.IsNullOrEmpty(Title))
		{
			var titleLbl = new Label
			{
				Text = Title,
				MouseFilter = MouseFilterEnum.Ignore
			};
			titleLbl.AddThemeFontSizeOverride("font_size", 17);
			titleLbl.AddThemeColorOverride("font_color", UiTheme.Accent);
			vbox.AddChild(titleLbl);

			vbox.AddChild(UiTheme.MakeChalkRule());
		}

		var body = new RichTextLabel
		{
			BbcodeEnabled = true,
			FitContent = true,
			ScrollActive = false,
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			CustomMinimumSize = new Vector2(272, 0),
			MouseFilter = MouseFilterEnum.Ignore
		};
		body.AddThemeFontSizeOverride("normal_font_size", 15);
		body.AddThemeColorOverride("default_color", UiTheme.TextSecondary);
		body.AddThemeConstantOverride("line_separation", 4);
		body.Text = BodyBbcode;
		vbox.AddChild(body);

		return vbox;
	}
}

internal partial class BenchTabButton : Button
{
	public bool TargetReserves { get; set; }
	private bool _dropHovering;

	public override bool _CanDropData(Vector2 atPosition, Variant data)
	{
		bool valid = data.VariantType == Variant.Type.String && !string.IsNullOrEmpty(data.AsString());
		if (valid && !_dropHovering)
		{
			_dropHovering = true;
			Modulate = new Color(0.75f, 1.15f, 0.92f, 1f);
		}
		return valid;
	}

	public override void _Process(double delta)
	{
		if (_dropHovering && (!GetViewport().GuiIsDragging() || !GetGlobalRect().HasPoint(GetGlobalMousePosition())))
		{
			_dropHovering = false;
			Modulate = Colors.White;
		}
	}

	public override void _Notification(int what)
	{
		if (what == NotificationDragEnd && _dropHovering)
		{
			_dropHovering = false;
			Modulate = Colors.White;
		}
	}

	public override void _DropData(Vector2 atPosition, Variant data)
	{
		_dropHovering = false;
		Modulate = Colors.White;
		string playerId = data.AsString();
		if (string.IsNullOrEmpty(playerId)) return;
		bool isSub = SquadManager.Instance.SubPlayerIds.Contains(playerId);
		if (TargetReserves && isSub)
			SquadManager.Instance.ToggleSubReserve(playerId);
		else if (!TargetReserves && !isSub)
			SquadManager.Instance.ToggleSubReserve(playerId);
	}
}

/// <summary>
/// Milestone 3A: Interactive 7v7 Squad Builder on a mowed 16-bit pixel turf pitch
/// paired with the deep anti-meta OSM Tactical Clipboard (icons, hover info tooltips, touch steppers).
/// </summary>
public partial class SquadTacticsView : Control
{
	public event System.Action? OpenClubDesignerRequested;

	private const string RendererScenePath = "res://scenes/character_preview/CharacterRenderer.tscn";

	private PackedScene _rendererScene = null!;

	private OptionButton _formationSelect = null!;
	private Label _teamSummaryLabel = null!;
	private BoxContainer _split = null!;
	private Control _pitchCanvas = null!;
	private GridContainer _benchList = null!;
	private BenchTabButton _subsTabBtn = null!;
	private BenchTabButton _reservesTabBtn = null!;
	private bool _showingReserves;
	private const int ReservesPageSize = 8; // 2x4 clean cards per page with zero clipped 5th row
	private int _reservesPage;
	private int _reservesTotalPages = 1;
	private ScrollContainer _benchScroll = null!;
	private HBoxContainer _reservesPager = null!;
	private Button _resPrevBtn = null!;
	private Button _resNextBtn = null!;
	private Label _resPageLbl = null!;
	private PlayerDetailModal _playerModal = null!;

	private OptionButton _styleSelect = null!;
	private OptionButton _attLineSelect = null!;
	private OptionButton _midLineSelect = null!;
	private OptionButton _defLineSelect = null!;
	private OptionButton _markingSelect = null!;
	private OptionButton _tacklingSelect = null!;

	private HSlider _pressingSlider = null!;
	private Label _pressingVal = null!;
	private HSlider _mentalitySlider = null!;
	private Label _mentalityVal = null!;
	private HSlider _tempoSlider = null!;
	private Label _tempoVal = null!;
	private RichTextLabel _tradeOffBox = null!;

	private int _selectedSlotIndex = -1;
	private int _draggingSlotIndex = -1;
	private Control? _draggingChip;
	private Vector2 _dragPointerStart;
	private Vector2 _dragChipStart;
	private bool _dragMoved;
	private Button _resetShapeBtn = null!;
	private bool _suppressCallbacks;
	private bool _dirty = true;

	public override void _Ready()
	{
		_rendererScene = ResourceLoader.Load<PackedScene>(RendererScenePath);
		BuildLayout();

		SquadManager.Instance.Changed += OnSquadChanged;
		CollectionManager.Instance.ChangedDetailed += OnCollectionChanged;
		_dirty = true;
	}

	public override void _ExitTree()
	{
		SquadManager.Instance.Changed -= OnSquadChanged;
		CollectionManager.Instance.ChangedDetailed -= OnCollectionChanged;
	}

	private void OnSquadChanged()
	{
		_dirty = true;
		if (IsVisibleInTree())
			RefreshAll();
	}

	private void OnCollectionChanged(CollectionChangeKind kind)
	{
		if (kind != CollectionChangeKind.Roster)
			return; // Coins/tokens/match stats never invalidate squad cards

		SquadManager.Instance.EnsureValidLineup();
		_dirty = true;
		if (IsVisibleInTree())
			RefreshAll();
	}

	public void EnsureFresh()
	{
		if (_dirty)
			RefreshAll();
	}

	private void BuildLayout()
	{
		var rootVBox = new VBoxContainer { AnchorRight = 1f, AnchorBottom = 1f };
		rootVBox.AddThemeConstantOverride("separation", 12);
		AddChild(rootVBox);

		// Top Toolbar
		var topBar = new HBoxContainer();
		topBar.AddThemeConstantOverride("separation", 8);
		rootVBox.AddChild(topBar);

		var title = new Label { Text = "Squad & tactics", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(title, 32);
		title.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		topBar.AddChild(title);

		topBar.AddChild(new Control { CustomMinimumSize = new Vector2(12, 0) });

		_formationSelect = new OptionButton { CustomMinimumSize = new Vector2(216, 40) };
		UiTheme.StyleDropdown(_formationSelect);
		_formationSelect.ItemSelected += OnFormationSelected;
		topBar.AddChild(_formationSelect);

		var autoBtn = new Button { Text = "Auto-pick best" };
		UiTheme.StyleSecondaryButton(autoBtn, height: 40);
		autoBtn.Pressed += () => SquadManager.Instance.AutoPickBestLineup();
		topBar.AddChild(autoBtn);

		var kitBtn = new Button { Text = "Kit & badge", Icon = ResourceLoader.Load<Texture2D>("res://assets/icons/icon_squad.png") };
		UiTheme.StyleSecondaryButton(kitBtn, height: 40);
		kitBtn.Pressed += () => OpenClubDesignerRequested?.Invoke();
		topBar.AddChild(kitBtn);

		_resetShapeBtn = new Button { Text = "Reset shape", Visible = false };
		UiTheme.StyleSecondaryButton(_resetShapeBtn, height: 40);
		_resetShapeBtn.Pressed += () => SquadManager.Instance.ResetCustomFormation();
		topBar.AddChild(_resetShapeBtn);

		_teamSummaryLabel = new Label
		{
			Text = "Team OVR 0 · 0/7 natural fit",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			HorizontalAlignment = HorizontalAlignment.Right
		};
		_teamSummaryLabel.AddThemeFontSizeOverride("font_size", 18);
		_teamSummaryLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		topBar.AddChild(_teamSummaryLabel);

		// Main 3-Section Responsive Layout: Left Subs | Middle Pitch | Right Tactical Clipboard
		_split = new BoxContainer { SizeFlagsVertical = SizeFlags.ExpandFill };
		_split.AddThemeConstantOverride("separation", 14);
		rootVBox.AddChild(_split);
		Resized += () => { if (_split != null) _split.Vertical = Size.X < 980f; };

		// ==================== LEFT SECTION: SUBS & RESERVES ====================
		var subsPanel = new PanelContainer
		{
			CustomMinimumSize = new Vector2(264, 0),
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 0.85f
		};
		subsPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 16, padH: 12, padV: 14));
		_split.AddChild(subsPanel);

		var subsVBox = new VBoxContainer();
		subsVBox.AddThemeConstantOverride("separation", 8);
		subsPanel.AddChild(subsVBox);

		var subsHeadRow = new HBoxContainer();
		subsHeadRow.AddThemeConstantOverride("separation", 6);
		subsVBox.AddChild(subsHeadRow);

		_subsTabBtn = new BenchTabButton
		{
			TargetReserves = false,
			Text = "Subs",
			Icon = ResourceLoader.Load<Texture2D>("res://assets/icons/icon_subs.png"),
			SizeFlagsHorizontal = SizeFlags.ExpandFill
		};
		_subsTabBtn.Pressed += () => { _showingReserves = false; RefreshBench(); };
		subsHeadRow.AddChild(_subsTabBtn);

		_reservesTabBtn = new BenchTabButton
		{
			TargetReserves = true,
			Text = "Reserves",
			Icon = ResourceLoader.Load<Texture2D>("res://assets/icons/icon_reserves.png"),
			SizeFlagsHorizontal = SizeFlags.ExpandFill
		};
		_reservesTabBtn.Pressed += () => { _showingReserves = true; RefreshBench(); };
		subsHeadRow.AddChild(_reservesTabBtn);

		subsHeadRow.AddChild(MakeInfoIcon(
			"Squad & bench controls",
			"[color=#EEF1EF]Drag to pitch:[/color] Drop any Sub or Reserve onto a pitch slot to start them.\n" +
			"[color=#EEF1EF]Manage subs:[/color] Drag a player onto the [color=#4CC38A]Subs[/color] or [color=#4CC38A]Reserves[/color] tab to swap lists.\n" +
			"[color=#EEF1EF]Inspect player:[/color] Click any card to view full stats & live league record."));

		_benchScroll = new ScrollContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled
		};
		subsVBox.AddChild(_benchScroll);

		var subsMargin = new MarginContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		subsMargin.AddThemeConstantOverride("margin_right", 8);
		_benchScroll.AddChild(subsMargin);

		_benchList = new GridContainer { Columns = 2, SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_benchList.AddThemeConstantOverride("h_separation", 8);
		_benchList.AddThemeConstantOverride("v_separation", 8);
		subsMargin.AddChild(_benchList);

		// Compact pinned pagination bar for Reserves (hidden on Subs tab)
		_reservesPager = new HBoxContainer { Visible = false, Alignment = BoxContainer.AlignmentMode.Center };
		_reservesPager.AddThemeConstantOverride("separation", 8);
		subsVBox.AddChild(_reservesPager);

		_resPrevBtn = new Button { Text = "<", CustomMinimumSize = new Vector2(36, 30) };
		UiTheme.StyleSecondaryButton(_resPrevBtn, height: 30);
		_resPrevBtn.Pressed += () =>
		{
			if (_reservesPage > 0)
			{
				_reservesPage--;
				RefreshBench();
				_benchScroll.ScrollVertical = 0;
			}
		};
		_reservesPager.AddChild(_resPrevBtn);

		_resPageLbl = new Label
		{
			Text = "1 / 1",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			HorizontalAlignment = HorizontalAlignment.Center,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		_resPageLbl.AddThemeFontSizeOverride("font_size", 14);
		_resPageLbl.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		_reservesPager.AddChild(_resPageLbl);

		_resNextBtn = new Button { Text = ">", CustomMinimumSize = new Vector2(36, 30) };
		UiTheme.StyleSecondaryButton(_resNextBtn, height: 30);
		_resNextBtn.Pressed += () =>
		{
			if (_reservesPage < _reservesTotalPages - 1)
			{
				_reservesPage++;
				RefreshBench();
				_benchScroll.ScrollVertical = 0;
			}
		};
		_reservesPager.AddChild(_resNextBtn);

		// ==================== MIDDLE SECTION: FULL-HEIGHT 7v7 PITCH ====================
		var pitchFrame = new PanelContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 1.45f,
			ClipContents = true
		};
		pitchFrame.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.TurfBg, radius: 16, padH: 0, padV: 0, border: UiTheme.TurfLine, borderWidth: 1));
		_split.AddChild(pitchFrame);

		var pitchLayerHost = new Control
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill
		};
		pitchFrame.AddChild(pitchLayerHost);

		var backdrop = new TacticalPitchBackdrop
		{
			AnchorRight = 1f,
			AnchorBottom = 1f,
			MouseFilter = MouseFilterEnum.Ignore
		};
		pitchLayerHost.AddChild(backdrop);

		_pitchCanvas = new Control
		{
			AnchorRight = 1f,
			AnchorBottom = 1f,
			ClipContents = true
		};
		_pitchCanvas.Resized += () =>
		{
			backdrop.QueueRedraw();
			RefreshPitchNodes();
		};
		pitchLayerHost.AddChild(_pitchCanvas);

		// ==================== RIGHT SECTION: TACTICAL CLIPBOARD ====================
		var tacticsPanel = new PanelContainer
		{
			CustomMinimumSize = new Vector2(360, 0),
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 1.1f
		};
		tacticsPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 16, padH: 16, padV: 16));
		_split.AddChild(tacticsPanel);

		var tScroll = new ScrollContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled
		};
		tacticsPanel.AddChild(tScroll);

		// Clean right margin so scrollbar never crowds slider values
		var tMargin = new MarginContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		tMargin.AddThemeConstantOverride("margin_right", 12);
		tScroll.AddChild(tMargin);

		var tVBox = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		tVBox.AddThemeConstantOverride("separation", 6);
		tMargin.AddChild(tVBox);

		var tHeadRow = new HBoxContainer();
		tHeadRow.AddThemeConstantOverride("separation", 8);
		tVBox.AddChild(tHeadRow);

		var tHead = new Label { Text = "Tactical clipboard", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		tHead.AddThemeFontSizeOverride("font_size", 22);
		tHead.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		tHeadRow.AddChild(tHead);

		tHeadRow.AddChild(MakeInfoIcon(
			"Anti-meta tactics",
			"Every tactical lever has both a [color=#4CC38A]counter[/color] and a [color=#D9A441]physical trade-off[/color].\n\n" +
			"Scout your opponent and adjust before kick-off — there is no single unbeatable meta."));

		_styleSelect = AddDropdownRow(tVBox, "style", "Play style",
			new[] { "Passing game", "Counter attack", "Wing play", "Long ball", "Shoot on sight" },
			"[color=#EEF1EF]Passing game:[/color] Beats Deep blocks & Long ball.\n" +
			"[color=#EEF1EF]Counter attack:[/color] Punishes High lines & Wing play.\n" +
			"[color=#EEF1EF]Wing play:[/color] Stretches narrow central formations.\n" +
			"[color=#EEF1EF]Long ball:[/color] Bypasses High Pressing traps.\n" +
			"[color=#EEF1EF]Shoot on sight:[/color] Tests weaker GKs from range.");

		_attLineSelect = AddDropdownRow(tVBox, "attack", "Attack line",
			new[] { "Hold position", "Push forward", "Drop deep" },
			"Controls where forwards position out of possession.\n\n" +
			"[color=#4CC38A]Push forward:[/color] Higher goal threat on transitions.\n" +
			"[color=#D9A441]Drop deep:[/color] Helps midfield & stops counters, but drains extra stamina.");

		_midLineSelect = AddDropdownRow(tVBox, "midfield", "Midfield line",
			new[] { "Hold position", "Push forward", "Drop deep" },
			"[color=#4CC38A]Push forward:[/color] Supports attacks for more shots (+stamina drain).\n" +
			"[color=#4CC38A]Drop deep:[/color] Shields your defense against Counter Attack.");

		_defLineSelect = AddDropdownRow(tVBox, "defense", "Defense line",
			new[] { "Hold position", "Push forward", "Drop deep" },
			"[color=#4CC38A]Push forward:[/color] Creates midfield overloads & higher possession.\n" +
			"[color=#E5484D]Risk:[/color] Leaves big space behind for Counter Attack & Long Ball.");

		_markingSelect = AddDropdownRow(tVBox, "marking", "Marking",
			new[] { "Zonal marking", "Man marking" },
			"[color=#EEF1EF]Zonal marking:[/color] Keeps compact shape vs. Passing Game.\n" +
			"[color=#EEF1EF]Man marking:[/color] Shuts down a single Legendary star, but can be pulled out of shape by fluid passers.");

		_tacklingSelect = AddDropdownRow(tVBox, "tackling", "Tackling",
			new[] { "Careful", "Normal", "Aggressive", "Reckless" },
			"Higher tackling wins more challenges, but increases foul & yellow-card risk.\n\n" +
			"[color=#D9A441]Tip:[/color] Always check Match Referee Strictness (1–5) before kick-off.");

		tVBox.AddChild(UiTheme.MakeChalkRule());

		(_pressingSlider, _pressingVal) = AddSliderRow(tVBox, "pressing", "Pressing",
			"How aggressively defenders close down the ball carrier.\n\n" +
			"[color=#4CC38A]High:[/color] Wins turnovers early in dangerous areas.\n" +
			"[color=#E5484D]Trade-off:[/color] Drains team stamina fast across 90 minutes.");

		(_mentalitySlider, _mentalityVal) = AddSliderRow(tVBox, "mentality", "Mentality",
			"[color=#EEF1EF]0[/color] Park the bus · [color=#EEF1EF]50[/color] Balanced · [color=#EEF1EF]100[/color] All-out attack.\n\n" +
			"Higher mentality boosts shot volume at the direct cost of defensive cover.");

		(_tempoSlider, _tempoVal) = AddSliderRow(tVBox, "tempo", "Tempo",
			"Controls pass speed and transition urgency.\n\n" +
			"[color=#4CC38A]High:[/color] Faster attacks that catch defenses out.\n" +
			"[color=#D9A441]Trade-off:[/color] Slightly wider pass scatter & extra fatigue.");

		tVBox.AddChild(UiTheme.MakeChalkRule());

		var analyzerRow = new HBoxContainer();
		analyzerRow.AddThemeConstantOverride("separation", 6);
		tVBox.AddChild(analyzerRow);

		var analyzerTitle = new Label { Text = "Trade-off analyzer", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		analyzerTitle.AddThemeFontSizeOverride("font_size", 18);
		analyzerTitle.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		analyzerRow.AddChild(analyzerTitle);

		analyzerRow.AddChild(MakeInfoIcon(
			"Trade-off analyzer",
			"Live breakdown of your current tactical strengths, vulnerabilities, estimated match stamina drain, and disciplinary risk."));

		_tradeOffBox = new RichTextLabel
		{
			BbcodeEnabled = true,
			FitContent = true,
			ScrollActive = false
		};
		_tradeOffBox.AddThemeFontSizeOverride("normal_font_size", 16);
		_tradeOffBox.AddThemeColorOverride("default_color", UiTheme.TextSecondary);
		tVBox.AddChild(_tradeOffBox);

		// Modal player profile overlay
		_playerModal = new PlayerDetailModal();
		AddChild(_playerModal);
	}

	private static TextureRect MakeIcon(string iconName, Color tint, int size = 16)
	{
		return new TextureRect
		{
			Texture = ResourceLoader.Load<Texture2D>($"res://assets/icons/icon_{iconName}.png"),
			CustomMinimumSize = new Vector2(size, size),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			TextureFilter = TextureFilterEnum.Linear,
			Modulate = tint,
			MouseFilter = MouseFilterEnum.Ignore
		};
	}

	private static Control MakeInfoIcon(string title, string bodyBbcode)
	{
		var wrap = new InfoPopoverBadge
		{
			Title = title,
			BodyBbcode = bodyBbcode,
			CustomMinimumSize = new Vector2(20, 20),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			TooltipText = title, // Required non-empty to trigger _MakeCustomTooltip
			MouseFilter = MouseFilterEnum.Stop,
			MouseDefaultCursorShape = CursorShape.Help
		};
		var icon = MakeIcon("info", UiTheme.TextMuted, 14);
		wrap.AddChild(icon);

		wrap.MouseEntered += () => icon.Modulate = UiTheme.Accent;
		wrap.MouseExited += () => icon.Modulate = UiTheme.TextMuted;
		return wrap;
	}

	private OptionButton AddDropdownRow(VBoxContainer parent, string iconName, string label, string[] items, string tooltipBbcode)
	{
		var row = new HBoxContainer();
		row.AddThemeConstantOverride("separation", 8);
		parent.AddChild(row);

		row.AddChild(MakeIcon(iconName, UiTheme.TextSecondary, 16));

		var lbl = new Label
		{
			Text = label,
			CustomMinimumSize = new Vector2(96, 0),
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		lbl.AddThemeFontSizeOverride("font_size", 16);
		lbl.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		row.AddChild(lbl);

		row.AddChild(MakeInfoIcon(label, tooltipBbcode));

		var opt = new OptionButton { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		foreach (var item in items) opt.AddItem(item);
		UiTheme.StyleDropdown(opt, height: 32);
		opt.ItemSelected += _ => PushTacticsFromUi();
		row.AddChild(opt);
		return opt;
	}

	private (HSlider slider, Label valLabel) AddSliderRow(VBoxContainer parent, string iconName, string label, string tooltipBbcode)
	{
		var row = new HBoxContainer();
		row.AddThemeConstantOverride("separation", 6);
		parent.AddChild(row);

		row.AddChild(MakeIcon(iconName, UiTheme.TextSecondary, 16));

		var lbl = new Label
		{
			Text = label,
			CustomMinimumSize = new Vector2(72, 0),
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		lbl.AddThemeFontSizeOverride("font_size", 16);
		lbl.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		row.AddChild(lbl);

		row.AddChild(MakeInfoIcon(label, tooltipBbcode));

		var minusBtn = new Button { Text = "-", CustomMinimumSize = new Vector2(28, 28) };
		UiTheme.StyleSecondaryButton(minusBtn, height: 28);
		row.AddChild(minusBtn);

		var slider = new HSlider
		{
			MinValue = 0,
			MaxValue = 100,
			Step = 5,
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		slider.ValueChanged += _ => PushTacticsFromUi();
		row.AddChild(slider);

		var plusBtn = new Button { Text = "+", CustomMinimumSize = new Vector2(28, 28) };
		UiTheme.StyleSecondaryButton(plusBtn, height: 28);
		row.AddChild(plusBtn);

		minusBtn.Pressed += () => { slider.Value = Math.Max(0, slider.Value - 10); };
		plusBtn.Pressed += () => { slider.Value = Math.Min(100, slider.Value + 10); };

		var val = new Label
		{
			Text = "55",
			CustomMinimumSize = new Vector2(32, 0),
			HorizontalAlignment = HorizontalAlignment.Right,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		val.AddThemeFontSizeOverride("font_size", 16);
		val.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		row.AddChild(val);

		return (slider, val);
	}

	private void OnFormationSelected(long idx)
	{
		if (_suppressCallbacks) return;
		var formations = MatchFormatConfig.GetFormations();
		if (idx >= 0 && idx < formations.Count)
			SquadManager.Instance.SetFormation(formations[(int)idx].Id);
	}

	private void PushTacticsFromUi()
	{
		if (_suppressCallbacks) return;
		var t = SquadManager.Instance.Tactics;
		t.Style = (PlayStyle)_styleSelect.Selected;
		t.AttackLine = (LineInstruction)_attLineSelect.Selected;
		t.MidfieldLine = (LineInstruction)_midLineSelect.Selected;
		t.DefenseLine = (LineInstruction)_defLineSelect.Selected;
		t.Marking = (MarkingStyle)_markingSelect.Selected;
		t.Tackling = (TacklingIntensity)_tacklingSelect.Selected;
		t.Pressing = (int)_pressingSlider.Value;
		t.Mentality = (int)_mentalitySlider.Value;
		t.Tempo = (int)_tempoSlider.Value;
		SquadManager.Instance.NotifyTacticsChanged();
	}

	public void RefreshAll()
	{
		_dirty = false;
		var mgr = SquadManager.Instance;
		var t = mgr.Tactics;
		var form = mgr.CurrentFormation;

		_suppressCallbacks = true;

		_formationSelect.Clear();
		var formations = MatchFormatConfig.GetFormations();
		int formIdx = 0;
		for (int i = 0; i < formations.Count; i++)
		{
			_formationSelect.AddItem(formations[i].Name);
			if (formations[i].Id == form.Id) formIdx = i;
		}
		_formationSelect.Selected = formIdx;

		_styleSelect.Selected = (int)t.Style;
		_attLineSelect.Selected = (int)t.AttackLine;
		_midLineSelect.Selected = (int)t.MidfieldLine;
		_defLineSelect.Selected = (int)t.DefenseLine;
		_markingSelect.Selected = (int)t.Marking;
		_tacklingSelect.Selected = (int)t.Tackling;

		_pressingSlider.Value = t.Pressing;
		_mentalitySlider.Value = t.Mentality;
		_tempoSlider.Value = t.Tempo;
		_pressingVal.Text = t.Pressing.ToString();
		_mentalityVal.Text = t.Mentality.ToString();
		_tempoVal.Text = t.Tempo.ToString();

		_suppressCallbacks = false;

		var (teamOvr, filled, natural) = mgr.ComputeTeamSummary();
		var (minS, maxS, _) = MatchFormatConfig.GetSquadLimits(t.Format);
		string shapeTag = mgr.HasCustomShape ? "Custom" : form.Name;
		_resetShapeBtn.Visible = mgr.HasCustomShape;
		_teamSummaryLabel.Text = $"Team OVR {teamOvr} · {natural}/{form.Slots.Length} fit · {shapeTag}";

		var summary = t.EvaluateTradeOffs();
		_tradeOffBox.Text =
			$"[color=#4CC38A]Strong vs:[/color] {summary.StrongAgainst}\n" +
			$"[color=#E5484D]Vulnerable to:[/color] {summary.VulnerableTo}\n" +
			$"[color=#EEF1EF]Stamina drain:[/color] ~{summary.StaminaDrainPerMatch}% per match\n" +
			$"[color=#EEF1EF]Discipline:[/color] {summary.CardRiskLabel}\n\n" +
			$"[color=#A3ACA7]{summary.BalanceNote}[/color]";

		RefreshPitchNodes();
		RefreshBench();
	}

	private static readonly Vector2 SquadCardSize = new(118, 98);

	private Control CreateMiniCardDragPreview(CharacterData player)
	{
		Color rarityCol = UiTheme.GetRarityAccent(player.Rarity);
		Color surfaceCol = UiTheme.GetRarityCardSurface(player.Rarity);

		var preview = new PanelContainer
		{
			CustomMinimumSize = SquadCardSize,
			Size = SquadCardSize,
			ClipContents = true,
			MouseFilter = MouseFilterEnum.Ignore
		};
		preview.AddThemeStyleboxOverride("panel",
			UiTheme.MakePanel(surfaceCol, radius: 12, padH: 0, padV: 0, border: rarityCol, borderWidth: 2));

		PopulateEfootballCard(
			preview,
			player,
			player.Position.ToString(),
			player.Overall,
			rarityCol.Lightened(0.22f),
			outOfPosition: false,
			animateSprite: false);

		return preview;
	}

	/// <summary>
	/// eFootball / PES-inspired compact square squad card:
	/// Left rail (POS, big OVR, pixel national flag) + Right 2x Card48 bust portrait + rounded bottom surname strip.
	/// Shared identically across Starting 7 pitch cards, Subs/Reserves bench cards, and drag previews.
	/// </summary>
	private void PopulateEfootballCard(
		PanelContainer container,
		CharacterData? player,
		string posLabelText,
		int displayOvr,
		Color posColor,
		bool outOfPosition,
		bool animateSprite,
		PlayerRoleStyle? roleStyleBadge = null)
	{
		var root = new Control
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			MouseFilter = MouseFilterEnum.Ignore
		};
		container.AddChild(root);

		if (player == null)
		{
			var emptyLbl = new Label
			{
				Text = $"{posLabelText}\nEmpty",
				AnchorRight = 1f,
				AnchorBottom = 1f,
				HorizontalAlignment = HorizontalAlignment.Center,
				VerticalAlignment = VerticalAlignment.Center,
				MouseFilter = MouseFilterEnum.Ignore
			};
			emptyLbl.AddThemeFontSizeOverride("font_size", 15);
			emptyLbl.AddThemeColorOverride("font_color", UiTheme.TextMuted);
			root.AddChild(emptyLbl);
			return;
		}

		// Main 2-column body (Left rail + Right 2x Card48 bust portrait)
		var body = new HBoxContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f,
			OffsetLeft = 6,
			OffsetTop = 4,
			OffsetRight = -2,
			OffsetBottom = -19,
			MouseFilter = MouseFilterEnum.Ignore
		};
		body.AddThemeConstantOverride("separation", 0);
		root.AddChild(body);

		// LEFT RAIL: POS + big OVR + pixel national flag (just like eFootball)
		var rail = new VBoxContainer
		{
			CustomMinimumSize = new Vector2(38, 0),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		rail.AddThemeConstantOverride("separation", -3);
		body.AddChild(rail);

		int shirtNum = SquadManager.Instance.GetJerseyNumber(player);
		var posLbl = new Label
		{
			Text = $"{posLabelText} #{shirtNum}",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		posLbl.AddThemeFontSizeOverride("font_size", 13);
		posLbl.AddThemeColorOverride("font_color", posColor);
		rail.AddChild(posLbl);

		var ovrLbl = new Label
		{
			Text = displayOvr.ToString(),
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		UiTheme.ApplyDisplayFont(ovrLbl, 27);
		ovrLbl.AddThemeColorOverride("font_color", outOfPosition ? UiTheme.Warning : UiTheme.TextPrimary);
		rail.AddChild(ovrLbl);

		var flagWrap = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
		flagWrap.AddThemeConstantOverride("margin_top", 2);
		flagWrap.AddChild(UiTheme.MakeFlagIcon(player.NationalityCode));
		rail.AddChild(flagWrap);

		// RIGHT HERO PORTRAIT: 2x integer-scaled Card48 pixel bust (head, hair, face & jersey)
		var portraitWrap = new CenterContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			ClipContents = true,
			MouseFilter = MouseFilterEnum.Ignore
		};
		body.AddChild(portraitWrap);

		const int vpW = 68;
		const int vpH = 74;
		var vpc = new SubViewportContainer
		{
			CustomMinimumSize = new Vector2(vpW, vpH),
			Stretch = false,
			TextureFilter = TextureFilterEnum.Nearest,
			MouseFilter = MouseFilterEnum.Ignore
		};
		portraitWrap.AddChild(vpc);

		var vp = new SubViewport
		{
			Size = new Vector2I(vpW, vpH),
			TransparentBg = true,
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		vpc.AddChild(vp);

		var rend = _rendererScene.Instantiate<CharacterRenderer>();
		rend.ScaleMode = CharacterScaleMode.Card48;
		rend.Position = new Vector2(vpW * 0.5f, 96f);
		rend.Scale = new Vector2(2f, 2f);
		rend.EnableIdleAnimation = animateSprite;
		vp.AddChild(rend);
		rend.ApplyCharacter(player);

		// BOTTOM NAMEPLATE STRIP (inset inside the 2px rounded rarity border with matching bottom radius)
		var nameBg = new Panel
		{
			AnchorTop = 1f,
			AnchorRight = 1f,
			AnchorBottom = 1f,
			OffsetLeft = 2,
			OffsetRight = -2,
			OffsetTop = -21,
			OffsetBottom = -2,
			MouseFilter = MouseFilterEnum.Ignore
		};
		var nameStyle = new StyleBoxFlat
		{
			BgColor = new Color(0.04f, 0.047f, 0.043f, 0.88f),
			CornerRadiusTopLeft = 0,
			CornerRadiusTopRight = 0,
			CornerRadiusBottomLeft = 10,
			CornerRadiusBottomRight = 10
		};
		nameBg.AddThemeStyleboxOverride("panel", nameStyle);
		root.AddChild(nameBg);

		string surname = player.DisplayName.Split(' ')[^1];
		var nameLbl = new Label
		{
			Text = outOfPosition ? $"{surname} *" : surname,
			AnchorTop = 1f,
			AnchorRight = 1f,
			AnchorBottom = 1f,
			OffsetLeft = 6,
			OffsetRight = -6,
			OffsetTop = -21,
			OffsetBottom = -2,
			HorizontalAlignment = HorizontalAlignment.Center,
			VerticalAlignment = VerticalAlignment.Center,
			ClipText = true,
			TextOverrunBehavior = TextServer.OverrunBehavior.TrimEllipsis,
			MouseFilter = MouseFilterEnum.Ignore
		};
		nameLbl.AddThemeFontSizeOverride("font_size", 14);
		nameLbl.AddThemeColorOverride("font_color", outOfPosition ? UiTheme.Warning : UiTheme.TextPrimary);
		root.AddChild(nameLbl);

		if (roleStyleBadge.HasValue)
		{
			var rInfo = PlayerRoleCatalog.GetInfo(roleStyleBadge.Value);
			var rolePill = new PanelContainer
			{
				AnchorLeft = 1f,
				AnchorRight = 1f,
				OffsetLeft = -34,
				OffsetTop = 3,
				OffsetRight = -3,
				OffsetBottom = 18,
				MouseFilter = MouseFilterEnum.Ignore
			};
			rolePill.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(new Color(0.03f, 0.04f, 0.04f, 0.88f), radius: 4, padH: 3, padV: 0, border: Color.FromHtml(rInfo.AccentHex) * new Color(1f, 1f, 1f, 0.75f), borderWidth: 1));
			var rCodeLbl = new Label
			{
				Text = rInfo.ShortCode,
				HorizontalAlignment = HorizontalAlignment.Center,
				VerticalAlignment = VerticalAlignment.Center,
				MouseFilter = MouseFilterEnum.Ignore
			};
			rCodeLbl.AddThemeFontSizeOverride("font_size", 10);
			rCodeLbl.AddThemeColorOverride("font_color", Color.FromHtml(rInfo.AccentHex));
			rolePill.AddChild(rCodeLbl);
			root.AddChild(rolePill);
		}
	}

	private void RefreshPitchNodes()
	{
		foreach (Node child in _pitchCanvas.GetChildren())
			child.QueueFree();

		Vector2 sz = _pitchCanvas.Size;
		if (sz.X < 64 || sz.Y < 64)
			return;

		var activeSlots = SquadManager.Instance.GetActiveSlots();
		var ownedMap = CollectionManager.Instance.GetOwnedCharacters().ToDictionary(c => c.PlayerId);
		Vector2 chipSize = SquadCardSize;

		for (int i = 0; i < activeSlots.Length; i++)
		{
			int slotIndex = i;
			var slot = activeSlots[i];
			string playerId = i < SquadManager.Instance.StartingSlotPlayerIds.Count
				? SquadManager.Instance.StartingSlotPlayerIds[i]
				: string.Empty;
			ownedMap.TryGetValue(playerId, out var player);

			bool selected = _selectedSlotIndex == slotIndex;
			bool naturalFit = player != null && player.Position == slot.Position;
			Color rarityCol = player != null ? UiTheme.GetRarityAccent(player.Rarity) : UiTheme.TextMuted;
			Color surfaceCol = player != null ? UiTheme.GetRarityCardSurface(player.Rarity) : UiTheme.BgDeep;
			Color posCol = player == null
				? UiTheme.TextMuted
				: naturalFit
					? UiTheme.Accent
					: UiTheme.Warning;

			int effOvr = player != null ? SquadManager.GetEffectiveOvr(player, slot.Position) : 0;
			PlayerRoleStyle? slotRoleStyle = player?.RoleStyle;
			string roleHint = slotRoleStyle.HasValue ? $" · {PlayerRoleCatalog.GetInfo(slotRoleStyle.Value).Name}" : "";

			var normalStyle = UiTheme.MakePanel(
				selected ? UiTheme.BgHover : surfaceCol,
				radius: 12, padH: 0, padV: 0,
				border: selected ? UiTheme.TextPrimary : rarityCol,
				borderWidth: 2);

			var dropStyle = UiTheme.MakePanel(
				UiTheme.BgHover,
				radius: 12, padH: 0, padV: 0,
				border: UiTheme.Accent,
				borderWidth: 3);

			var chip = new PitchSlotChip
			{
				SlotIndex = slotIndex,
				NormalStyle = normalStyle,
				DropHoverStyle = dropStyle,
				CustomMinimumSize = chipSize,
				Size = chipSize,
				ClipContents = true,
				Position = new Vector2(
					slot.NormalizedPos.X * sz.X - chipSize.X * 0.5f,
					slot.NormalizedPos.Y * sz.Y - chipSize.Y * 0.5f
				),
				MouseDefaultCursorShape = CursorShape.PointingHand,
				TooltipText = player != null
					? $"{player.DisplayName} ({player.Position}{roleHint} · {player.Rarity} · Age {player.Age})\nEffective OVR in {slot.Label}: {effOvr}\nClick to inspect · Drag to reposition or swap"
					: $"Empty {slot.Label} slot — drag a player from Subs or Reserves here"
			};
			chip.AddThemeStyleboxOverride("panel", normalStyle);

			PopulateEfootballCard(
				chip,
				player,
				slot.Label,
				effOvr,
				posCol,
				outOfPosition: player != null && !naturalFit,
				animateSprite: true,
				roleStyleBadge: slotRoleStyle);

			chip.GuiInput += @event =>
			{
				if (@event is InputEventMouseButton mb && mb.ButtonIndex == MouseButton.Left)
				{
					if (mb.Pressed)
					{
						_draggingSlotIndex = slotIndex;
						_draggingChip = chip;
						_dragPointerStart = _pitchCanvas.GetLocalMousePosition();
						_dragChipStart = chip.Position;
						_dragMoved = false;
						chip.ZIndex = 10;
					}
					else if (_draggingSlotIndex == slotIndex)
					{
						FinishChipDrag(slotIndex, chip, chipSize, sz);
					}
				}
				else if (@event is InputEventMouseMotion && _draggingSlotIndex == slotIndex && _draggingChip == chip)
				{
					Vector2 delta = _pitchCanvas.GetLocalMousePosition() - _dragPointerStart;
					if (delta.Length() > 6f)
						_dragMoved = true;

					if (_dragMoved && slotIndex > 0) // GK stays anchored; outfielders freely drag!
					{
						Vector2 next = _dragChipStart + delta;
						chip.Position = new Vector2(
							Mathf.Clamp(next.X, sz.X * 0.12f - chipSize.X * 0.5f, sz.X * 0.88f - chipSize.X * 0.5f),
							Mathf.Clamp(next.Y, sz.Y * 0.16f - chipSize.Y * 0.5f, sz.Y * 0.76f - chipSize.Y * 0.5f)
						);
					}
				}
			};

			_pitchCanvas.AddChild(chip);
		}
	}

	private void FinishChipDrag(int slotIndex, Control chip, Vector2 chipSize, Vector2 pitchSize)
	{
		chip.ZIndex = 0;
		bool moved = _dragMoved;
		_draggingSlotIndex = -1;
		_draggingChip = null;
		_dragMoved = false;

		if (!moved)
		{
			// Clean click without dragging: open full player info modal
			if (slotIndex >= 0 && slotIndex < SquadManager.Instance.StartingSlotPlayerIds.Count)
			{
				string pid = SquadManager.Instance.StartingSlotPlayerIds[slotIndex];
				var clickedPlayer = CollectionManager.Instance.GetOwnedCharacters()
					.FirstOrDefault(c => c.PlayerId == pid);
				if (clickedPlayer != null)
					_playerModal.OpenForPlayer(clickedPlayer);
			}
			return;
		}

		// Check if dropped onto another slot -> swap players!
		Vector2 dropCenter = chip.Position + chipSize * 0.5f;
		var activeSlots = SquadManager.Instance.GetActiveSlots();
		for (int i = 0; i < activeSlots.Length; i++)
		{
			if (i == slotIndex) continue;
			Vector2 otherCenter = new(activeSlots[i].NormalizedPos.X * pitchSize.X, activeSlots[i].NormalizedPos.Y * pitchSize.Y);
			if (dropCenter.DistanceTo(otherCenter) < 46f)
			{
				SquadManager.Instance.SwapSlots(slotIndex, i);
				return;
			}
		}

		// Otherwise save custom eFootball/PES formation coordinates!
		if (slotIndex > 0 && pitchSize.X > 0 && pitchSize.Y > 0)
		{
			Vector2 norm = new(dropCenter.X / pitchSize.X, dropCenter.Y / pitchSize.Y);
			SquadManager.Instance.MoveSlotPosition(slotIndex, norm);
		}
	}

	private void RefreshBench()
	{
		foreach (Node child in _benchList.GetChildren())
			child.QueueFree();

		var starters = new HashSet<string>(SquadManager.Instance.StartingSlotPlayerIds);
		var subIdSet = new HashSet<string>(SquadManager.Instance.SubPlayerIds);
		var allNonStarters = CollectionManager.Instance.GetOwnedCharacters()
			.Where(c => !starters.Contains(c.PlayerId))
			.OrderByDescending(c => c.Overall)
			.ToList();

		var subsList = allNonStarters.Where(c => subIdSet.Contains(c.PlayerId)).ToList();
		var reservesList = allNonStarters.Where(c => !subIdSet.Contains(c.PlayerId)).ToList();

		_subsTabBtn.Text = $"Subs ({subsList.Count}/{SquadManager.MaxMatchdaySubs})";
		_reservesTabBtn.Text = $"Reserves ({reservesList.Count})";
		UiTheme.StyleNavTab(_subsTabBtn, !_showingReserves);
		UiTheme.StyleNavTab(_reservesTabBtn, _showingReserves);

		var benchPlayers = _showingReserves ? reservesList : subsList;

		if (_showingReserves && reservesList.Count > 0)
		{
			_reservesTotalPages = Math.Max(1, (reservesList.Count + ReservesPageSize - 1) / ReservesPageSize);
			_reservesPage = Math.Clamp(_reservesPage, 0, _reservesTotalPages - 1);
			int sIdx = _reservesPage * ReservesPageSize;
			int eIdx = Math.Min(reservesList.Count, sIdx + ReservesPageSize);
			benchPlayers = reservesList.GetRange(sIdx, eIdx - sIdx);
			_reservesPager.Visible = _reservesTotalPages > 1;
			_resPrevBtn.Disabled = _reservesPage <= 0;
			_resNextBtn.Disabled = _reservesPage >= _reservesTotalPages - 1;
			_resPageLbl.Text = $"Page {_reservesPage + 1} / {_reservesTotalPages} · {sIdx + 1}–{eIdx}";
		}
		else
		{
			_reservesPager.Visible = false;
		}

		if (benchPlayers.Count == 0)
		{
			var empty = new Label
			{
				Text = _showingReserves ? "No reserve players yet" : "No subs yet — open packs to add bench depth",
				AutowrapMode = TextServer.AutowrapMode.WordSmart
			};
			empty.AddThemeFontSizeOverride("font_size", 15);
			empty.AddThemeColorOverride("font_color", UiTheme.TextMuted);
			_benchList.AddChild(empty);
			return;
		}

		foreach (var p in benchPlayers)
		{
			var player = p;
			Color rarityCol = UiTheme.GetRarityAccent(player.Rarity);
			Color surfaceCol = UiTheme.GetRarityCardSurface(player.Rarity);

			var card = new BenchPlayerCard
			{
				Player = player,
				BuildDragPreview = CreateMiniCardDragPreview,
				Clicked = pClicked => _playerModal.OpenForPlayer(pClicked),
				CustomMinimumSize = SquadCardSize,
				SizeFlagsHorizontal = SizeFlags.ExpandFill,
				ClipContents = true,
				MouseDefaultCursorShape = CursorShape.PointingHand,
				TooltipText = $"{player.DisplayName} ({player.Position} · {player.Rarity} · Age {player.Age})\nClick to inspect · Drag onto a pitch slot or Subs/Reserves tab"
			};
			card.AddThemeStyleboxOverride("panel",
				UiTheme.MakePanel(surfaceCol, radius: 12, padH: 0, padV: 0, border: rarityCol, borderWidth: 2));

			PopulateEfootballCard(
				card,
				player,
				player.Position.ToString(),
				player.Overall,
				rarityCol.Lightened(0.22f),
				outOfPosition: false,
				animateSprite: false,
				roleStyleBadge: player.RoleStyle);

			_benchList.AddChild(card);
		}
	}
}

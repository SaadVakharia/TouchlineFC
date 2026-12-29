using System;
using System.Collections.Generic;
using FiveASideFC.Characters;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Squad;

/// <summary>
/// Club Identity & Kit Designer modal:
/// Customize Club Name, Team Crest/Badge (6 shapes × 6 emblems × colors),
/// uniform Home Outfield Kit (pattern + jersey/trim/shorts/socks colors), and GK Kit.
/// All previews update live with real dual-scale Card48 sprites.
/// </summary>
public partial class ClubDesignerModal : Control
{
	private const string RendererScenePath = "res://scenes/character_preview/CharacterRenderer.tscn";

	private ClubIdentityData _draft = new();
	private AppearanceConfig _sampleOutfieldBase = new();
	private AppearanceConfig _sampleGkBase = new();

	private ClubBadgeControl _previewBadge = null!;
	private Label _previewClubTitle = null!;
	private CharacterRenderer _previewOutfield = null!;
	private CharacterRenderer _previewGk = null!;
	private LineEdit _nameEdit = null!;

	private readonly Dictionary<string, Button> _patternBtns = new();
	private readonly Dictionary<BadgeShape, Button> _shapeBtns = new();
	private readonly Dictionary<BadgeEmblem, Button> _emblemBtns = new();

	public override void _Ready()
	{
		AnchorRight = 1f;
		AnchorBottom = 1f;
		ZIndex = 65;
		Visible = false;

		var gen = new CharacterGenerator();
		_sampleOutfieldBase = gen.GenerateById("FC-0007", PlayerPosition.ATT, PlayerRarity.Rare).Appearance;
		_sampleGkBase = gen.GenerateById("FC-0002", PlayerPosition.GK, PlayerRarity.Rare).Appearance;

		BuildLayout();
	}

	public override void _UnhandledKeyInput(InputEvent @event)
	{
		if (Visible && @event is InputEventKey key && key.Pressed && !key.Echo && key.Keycode == Key.Escape)
		{
			Visible = false;
			AcceptEvent();
		}
	}

	public void Open()
	{
		var cur = ClubIdentity.Instance.Data;
		_draft = new ClubIdentityData
		{
			ClubName = cur.ClubName,
			BadgeShape = cur.BadgeShape,
			BadgeEmblem = cur.BadgeEmblem,
			BadgePrimaryHex = cur.BadgePrimaryHex,
			BadgeSecondaryHex = cur.BadgeSecondaryHex,
			KitPrimaryHex = cur.KitPrimaryHex,
			KitSecondaryHex = cur.KitSecondaryHex,
			KitPatternId = cur.KitPatternId,
			ShortsHex = cur.ShortsHex,
			SocksHex = cur.SocksHex,
			GkPrimaryHex = cur.GkPrimaryHex,
			GkSecondaryHex = cur.GkSecondaryHex,
			GkShortsHex = cur.GkShortsHex,
			GkSocksHex = cur.GkSocksHex
		};
		_nameEdit.Text = _draft.ClubName;
		RefreshPreview();
		Visible = true;
	}

	private void BuildLayout()
	{
		var backdrop = new ColorRect
		{
			Color = new Color(0.03f, 0.04f, 0.035f, 0.80f),
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		backdrop.GuiInput += ev =>
		{
			if (ev is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left)
				Visible = false;
		};
		AddChild(backdrop);

		var center = new CenterContainer { AnchorRight = 1f, AnchorBottom = 1f, MouseFilter = MouseFilterEnum.Ignore };
		AddChild(center);

		var panel = new PanelContainer { CustomMinimumSize = new Vector2(880, 0) };
		panel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 16, padH: 22, padV: 18, border: UiTheme.HairlineStrong, borderWidth: 1));
		center.AddChild(panel);

		var root = new VBoxContainer();
		root.AddThemeConstantOverride("separation", 12);
		panel.AddChild(root);

		// Header
		var hdr = new HBoxContainer();
		hdr.AddThemeConstantOverride("separation", 10);
		root.AddChild(hdr);

		var title = new Label { Text = "Club identity & kit designer", SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(title, 28);
		title.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		hdr.AddChild(title);

		var closeBtn = new Button { Text = "X Close", CustomMinimumSize = new Vector2(88, 34) };
		UiTheme.StyleSecondaryButton(closeBtn, height: 34);
		closeBtn.Pressed += () => Visible = false;
		hdr.AddChild(closeBtn);

		// Split: Left Live Preview | Right Customizer
		var split = new HBoxContainer();
		split.AddThemeConstantOverride("separation", 18);
		root.AddChild(split);

		// LEFT LIVE PREVIEW
		var leftCard = new PanelContainer { CustomMinimumSize = new Vector2(290, 0) };
		leftCard.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 12, padH: 14, padV: 16, border: UiTheme.Hairline, borderWidth: 1));
		split.AddChild(leftCard);

		var lv = new VBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		lv.AddThemeConstantOverride("separation", 10);
		leftCard.AddChild(lv);

		var badgeCenter = new CenterContainer();
		_previewBadge = new ClubBadgeControl { CustomMinimumSize = new Vector2(96, 96) };
		badgeCenter.AddChild(_previewBadge);
		lv.AddChild(badgeCenter);

		_previewClubTitle = new Label { Text = "Touchline FC", HorizontalAlignment = HorizontalAlignment.Center };
		UiTheme.ApplyDisplayFont(_previewClubTitle, 26);
		_previewClubTitle.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		lv.AddChild(_previewClubTitle);

		var subNote = new Label { Text = "Live Matchday uniform", HorizontalAlignment = HorizontalAlignment.Center };
		subNote.AddThemeFontSizeOverride("font_size", 13);
		subNote.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		lv.AddChild(subNote);

		var rendererScene = ResourceLoader.Load<PackedScene>(RendererScenePath);
		var kitRow = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		kitRow.AddThemeConstantOverride("separation", 8);
		lv.AddChild(kitRow);

		kitRow.AddChild(BuildKitPreviewBox(rendererScene, "Outfield", out _previewOutfield));
		kitRow.AddChild(BuildKitPreviewBox(rendererScene, "Keeper", out _previewGk));

		// RIGHT CUSTOMIZER (scrollable)
		var scroll = new ScrollContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, CustomMinimumSize = new Vector2(0, 440), HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled };
		split.AddChild(scroll);

		var rv = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		rv.AddThemeConstantOverride("separation", 10);
		scroll.AddChild(rv);

		// Club name input
		rv.AddChild(MakeSecLabel("Club name"));
		_nameEdit = new LineEdit { MaxLength = 20, PlaceholderText = "Touchline FC", CustomMinimumSize = new Vector2(0, 36) };
		_nameEdit.TextChanged += txt => { _draft.ClubName = txt; _previewClubTitle.Text = string.IsNullOrWhiteSpace(txt) ? "Touchline FC" : txt; };
		rv.AddChild(_nameEdit);

		// Kit Pattern row
		rv.AddChild(MakeSecLabel("Jersey pattern"));
		var patFlow = new HFlowContainer();
		patFlow.AddThemeConstantOverride("h_separation", 6);
		patFlow.AddThemeConstantOverride("v_separation", 6);
		rv.AddChild(patFlow);
		foreach (var (id, lbl) in ClubIdentity.KitPatterns)
		{
			var b = new Button { Text = lbl, CustomMinimumSize = new Vector2(68, 30) };
			b.Pressed += () => { _draft.KitPatternId = id; RefreshPreview(); };
			_patternBtns[id] = b;
			patFlow.AddChild(b);
		}

		// Kit Colors
		rv.AddChild(MakeSwatchRow("Jersey primary", hex => { _draft.KitPrimaryHex = hex; RefreshPreview(); }));
		rv.AddChild(MakeSwatchRow("Pattern / trim", hex => { _draft.KitSecondaryHex = hex; RefreshPreview(); }));
		rv.AddChild(MakeSwatchRow("Shorts color", hex => { _draft.ShortsHex = hex; RefreshPreview(); }));
		rv.AddChild(MakeSwatchRow("Socks color", hex => { _draft.SocksHex = hex; RefreshPreview(); }));
		rv.AddChild(MakeSwatchRow("Keeper jersey", hex => { _draft.GkPrimaryHex = hex; _draft.GkSocksHex = hex; RefreshPreview(); }));

		rv.AddChild(UiTheme.MakeChalkRule());

		// Badge Shape
		rv.AddChild(MakeSecLabel("Badge shape"));
		var shFlow = new HFlowContainer();
		shFlow.AddThemeConstantOverride("h_separation", 6);
		shFlow.AddThemeConstantOverride("v_separation", 6);
		rv.AddChild(shFlow);
		foreach (BadgeShape sh in Enum.GetValues<BadgeShape>())
		{
			var b = new Button { Text = sh.ToString(), CustomMinimumSize = new Vector2(68, 30) };
			b.Pressed += () => { _draft.BadgeShape = sh; RefreshPreview(); };
			_shapeBtns[sh] = b;
			shFlow.AddChild(b);
		}

		// Badge Emblem
		rv.AddChild(MakeSecLabel("Badge emblem"));
		var emFlow = new HFlowContainer();
		emFlow.AddThemeConstantOverride("h_separation", 6);
		emFlow.AddThemeConstantOverride("v_separation", 6);
		rv.AddChild(emFlow);
		foreach (BadgeEmblem em in Enum.GetValues<BadgeEmblem>())
		{
			var b = new Button { Text = em.ToString(), CustomMinimumSize = new Vector2(68, 30) };
			b.Pressed += () => { _draft.BadgeEmblem = em; RefreshPreview(); };
			_emblemBtns[em] = b;
			emFlow.AddChild(b);
		}

		rv.AddChild(MakeSwatchRow("Badge primary", hex => { _draft.BadgePrimaryHex = hex; RefreshPreview(); }));
		rv.AddChild(MakeSwatchRow("Badge trim", hex => { _draft.BadgeSecondaryHex = hex; RefreshPreview(); }));

		// Footer buttons
		var footer = new HBoxContainer();
		footer.AddThemeConstantOverride("separation", 10);
		root.AddChild(footer);

		var cancelBtn = new Button { Text = "Cancel", CustomMinimumSize = new Vector2(110, 40) };
		UiTheme.StyleSecondaryButton(cancelBtn, height: 40);
		cancelBtn.Pressed += () => Visible = false;
		footer.AddChild(cancelBtn);

		var saveBtn = new Button { Text = "Save club kit & badge", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		UiTheme.StylePrimaryButton(saveBtn, height: 40);
		saveBtn.Pressed += () =>
		{
			ClubIdentity.Instance.UpdateAndSave(_draft);
			Visible = false;
		};
		footer.AddChild(saveBtn);
	}

	private static VBoxContainer BuildKitPreviewBox(PackedScene rendererScene, string caption, out CharacterRenderer renderer)
	{
		var box = new VBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		box.AddThemeConstantOverride("separation", 2);

		var frame = new PanelContainer { CustomMinimumSize = new Vector2(120, 148) };
		frame.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.TurfBg, radius: 10, padH: 2, padV: 2, border: UiTheme.TurfLine, borderWidth: 1));
		var vpc = new SubViewportContainer { CustomMinimumSize = new Vector2(116, 144), Stretch = false, TextureFilter = TextureFilterEnum.Nearest };
		var vp = new SubViewport
		{
			Size = new Vector2I(116, 144),
			TransparentBg = true,
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		renderer = rendererScene.Instantiate<CharacterRenderer>();
		renderer.ScaleMode = CharacterScaleMode.Card48;
		renderer.Position = new Vector2(58, 134);
		renderer.Scale = new Vector2(2.7f, 2.7f);
		renderer.EnableIdleAnimation = true;
		vp.AddChild(renderer);
		vpc.AddChild(vp);
		frame.AddChild(vpc);
		box.AddChild(frame);

		var lbl = new Label { Text = caption, HorizontalAlignment = HorizontalAlignment.Center };
		lbl.AddThemeFontSizeOverride("font_size", 13);
		lbl.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		box.AddChild(lbl);
		return box;
	}

	private static Label MakeSecLabel(string text)
	{
		var l = new Label { Text = text };
		l.AddThemeFontSizeOverride("font_size", 14);
		l.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		return l;
	}

	private static HBoxContainer MakeSwatchRow(string label, Action<string> onPick)
	{
		var row = new HBoxContainer();
		row.AddThemeConstantOverride("separation", 6);
		var lbl = new Label { Text = label, CustomMinimumSize = new Vector2(112, 0), SizeFlagsVertical = SizeFlags.ShrinkCenter };
		lbl.AddThemeFontSizeOverride("font_size", 13);
		lbl.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		row.AddChild(lbl);

		var swatches = new HBoxContainer();
		swatches.AddThemeConstantOverride("separation", 4);
		row.AddChild(swatches);

		foreach (string hex in ClubIdentity.KitPalette)
		{
			var sw = new Button { CustomMinimumSize = new Vector2(24, 24), TooltipText = hex };
			var sb = new StyleBoxFlat
			{
				BgColor = Color.FromHtml(hex),
				BorderColor = new Color(1f, 1f, 1f, 0.28f),
				BorderWidthTop = 1,
				BorderWidthBottom = 1,
				BorderWidthLeft = 1,
				BorderWidthRight = 1,
				CornerRadiusTopLeft = 5,
				CornerRadiusTopRight = 5,
				CornerRadiusBottomLeft = 5,
				CornerRadiusBottomRight = 5
			};
			sw.AddThemeStyleboxOverride("normal", sb);
			sw.AddThemeStyleboxOverride("hover", sb);
			sw.AddThemeStyleboxOverride("pressed", sb);
			sw.Pressed += () => onPick(hex);
			swatches.AddChild(sw);
		}
		return row;
	}

	private void RefreshPreview()
	{
		_previewBadge.ApplyFromClub(_draft);
		_previewClubTitle.Text = string.IsNullOrWhiteSpace(_draft.ClubName) ? "Touchline FC" : _draft.ClubName;

		var outKit = AppearanceConfig.FromDto(_sampleOutfieldBase.ToDto());
		outKit.JerseyPatternId = _draft.KitPatternId;
		outKit.CollarId = "crew";
		outKit.JerseyPrimaryHex = _draft.KitPrimaryHex;
		outKit.JerseySecondaryHex = _draft.KitSecondaryHex;
		outKit.ShortsColorHex = _draft.ShortsHex;
		outKit.SocksColorHex = _draft.SocksHex;
		_previewOutfield.ApplyAppearance(outKit);

		var gkKit = AppearanceConfig.FromDto(_sampleGkBase.ToDto());
		gkKit.JerseyPatternId = "solid";
		gkKit.CollarId = "crew";
		gkKit.JerseyPrimaryHex = _draft.GkPrimaryHex;
		gkKit.JerseySecondaryHex = _draft.GkSecondaryHex;
		gkKit.ShortsColorHex = _draft.GkShortsHex;
		gkKit.SocksColorHex = _draft.GkSocksHex;
		_previewGk.ApplyAppearance(gkKit);

		foreach (var (id, btn) in _patternBtns)
			StyleChip(btn, id == _draft.KitPatternId);
		foreach (var (sh, btn) in _shapeBtns)
			StyleChip(btn, sh == _draft.BadgeShape);
		foreach (var (em, btn) in _emblemBtns)
			StyleChip(btn, em == _draft.BadgeEmblem);
	}

	private static void StyleChip(Button btn, bool active)
	{
		if (active)
			UiTheme.StylePrimaryButton(btn, height: 30);
		else
			UiTheme.StyleSecondaryButton(btn, height: 30);
	}
}

using System;
using FiveASideFC.Characters;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Cards;

/// <summary>
/// Iconic 16-bit football trading card UI:
/// - Top zone: Left rating rail (big OVR, POS, flag, nation, Lv) + Hero 48x48 pixel footballer
/// - Middle zone: Tonal nameplate band (Player Name + Rarity · Age · Ability)
/// - Bottom zone: Classic 2-column stat split (3 left | vertical chalk divider | 3 right)
/// </summary>
public partial class CardView : PanelContainer
{
	public event Action<CardView>? Clicked;
	public event Action<CardView>? Revealed;

	public CharacterData? Character { get; private set; }
	public bool IsRevealed { get; private set; } = true;

	private StyleBoxFlat _frontStyle = null!;
	private StyleBoxFlat _selectedStyle = null!;
	private StyleBoxFlat _backStyle = null!;

	private Control _frontRoot = null!;
	private Control _backRoot = null!;
	private ColorRect? _shineOverlay;
	private Tween? _activeTween;
	private bool _isAnimating;

	private const string ShineShaderPath = "res://assets/shaders/card_shine.gdshader";
	private static Shader? _cachedShineShader;

	public void Setup(
		CharacterData character,
		PackedScene rendererScene,
		bool startFaceDown = false,
		string? statusBadgeText = null,
		Color? statusBadgeColor = null)
	{
		Character = character;
		IsRevealed = !startFaceDown;

		CustomMinimumSize = new Vector2(236, 324);
		PivotOffset = CustomMinimumSize * 0.5f;
		ClipContents = true;
		MouseDefaultCursorShape = CursorShape.PointingHand;

		Color rarityAccent = UiTheme.GetRarityAccent(character.Rarity);
		Color rarityBg = UiTheme.GetRarityCardSurface(character.Rarity);

		_frontStyle = UiTheme.MakeTopAccentCard(rarityBg, rarityAccent, radius: 12, padH: 0, padV: 0, selected: false);
		_selectedStyle = UiTheme.MakeTopAccentCard(rarityBg, rarityAccent, radius: 12, padH: 0, padV: 0, selected: true);
		_backStyle = UiTheme.MakePanel(UiTheme.BgDeep, radius: 12, padH: 16, padV: 16, border: rarityAccent, borderWidth: 1);

		BuildFront(character, rendererScene, rarityAccent, statusBadgeText, statusBadgeColor);
		BuildBack(character.Rarity, rarityAccent);
		BuildRarityShine(character);

		ApplyFaceState();
	}

	private void BuildRarityShine(CharacterData c)
	{
		if (c.Rarity == PlayerRarity.Common)
			return;

		_cachedShineShader ??= ResourceLoader.Load<Shader>(ShineShaderPath);
		if (_cachedShineShader == null)
			return;

		(Color col, float intensity, float speed, float width, bool doubleBand) = c.Rarity switch
		{
			PlayerRarity.Rare => (Color.FromHtml("#38BDF8"), 0.06f, 0.14f, 0.13f, false),
			PlayerRarity.Epic => (Color.FromHtml("#F472B6"), 0.11f, 0.18f, 0.14f, true),
			PlayerRarity.Legendary => (Color.FromHtml("#FDE047"), 0.16f, 0.22f, 0.16f, true),
			_ => (Colors.White, 0f, 0.15f, 0.12f, false)
		};

		var mat = new ShaderMaterial { Shader = _cachedShineShader };
		mat.SetShaderParameter("shine_color", col);
		mat.SetShaderParameter("intensity", intensity);
		mat.SetShaderParameter("speed", speed);
		mat.SetShaderParameter("band_width", width);
		mat.SetShaderParameter("double_band", doubleBand);
		mat.SetShaderParameter("phase_offset", (c.Seed % 100UL) * 0.01f);

		_shineOverlay = new ColorRect
		{
			Material = mat,
			MouseFilter = MouseFilterEnum.Ignore,
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill
		};
		AddChild(_shineOverlay);
	}

	private void BuildFront(
		CharacterData c,
		PackedScene rendererScene,
		Color rarityAccent,
		string? badgeText,
		Color? badgeColor)
	{
		var frontMargin = new MarginContainer { MouseFilter = MouseFilterEnum.Ignore };
		frontMargin.AddThemeConstantOverride("margin_left", 12);
		frontMargin.AddThemeConstantOverride("margin_right", 12);
		frontMargin.AddThemeConstantOverride("margin_top", 10);
		frontMargin.AddThemeConstantOverride("margin_bottom", 10);
		_frontRoot = frontMargin;
		AddChild(frontMargin);

		var vbox = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		vbox.AddThemeConstantOverride("separation", 6);
		frontMargin.AddChild(vbox);

		// Top 3px rarity accent bar
		var rarityStrip = new ColorRect
		{
			Color = rarityAccent,
			CustomMinimumSize = new Vector2(0, 3),
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			MouseFilter = MouseFilterEnum.Ignore
		};
		vbox.AddChild(rarityStrip);

		// Optional quiet pull status (New signing / Duplicate)
		if (!string.IsNullOrEmpty(badgeText))
		{
			var badge = new Label
			{
				Text = badgeText,
				HorizontalAlignment = HorizontalAlignment.Center,
				MouseFilter = MouseFilterEnum.Ignore
			};
			badge.AddThemeFontSizeOverride("font_size", 15);
			badge.AddThemeColorOverride("font_color", badgeColor ?? UiTheme.Positive);
			vbox.AddChild(badge);
		}

		// TOP HERO ZONE: Left Rating Rail + Right Hero Pixel Footballer
		var heroRow = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		heroRow.AddThemeConstantOverride("separation", 4);
		vbox.AddChild(heroRow);

		// Left rating rail (OVR, POS, chalk rule, pixel flag, code, level)
		var rail = new VBoxContainer
		{
			CustomMinimumSize = new Vector2(56, 0),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		rail.AddThemeConstantOverride("separation", 3);
		heroRow.AddChild(rail);

		var ovrLabel = new Label
		{
			Text = c.Overall.ToString(),
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		UiTheme.ApplyDisplayFont(ovrLabel, 40);
		ovrLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		rail.AddChild(ovrLabel);

		var posLabel = new Label
		{
			Text = c.Position.ToString(),
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		posLabel.AddThemeFontSizeOverride("font_size", 17);
		posLabel.AddThemeColorOverride("font_color", rarityAccent.Lightened(0.22f));
		rail.AddChild(posLabel);

		var railRule = new ColorRect
		{
			Color = UiTheme.HairlineStrong,
			CustomMinimumSize = new Vector2(28, 1),
			SizeFlagsHorizontal = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		rail.AddChild(railRule);

		var flagCenter = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
		flagCenter.AddChild(UiTheme.MakeFlagIcon(c.NationalityCode));
		rail.AddChild(flagCenter);

		var nationLabel = new Label
		{
			Text = $"{c.NationalityCode}",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		nationLabel.AddThemeFontSizeOverride("font_size", 15);
		nationLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		rail.AddChild(nationLabel);

		var lvLabel = new Label
		{
			Text = $"{c.Age}y · Lv.{c.Level}",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		lvLabel.AddThemeFontSizeOverride("font_size", 14);
		lvLabel.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		rail.AddChild(lvLabel);

		// Right hero 48x48 pixel footballer (3x integer scale = 144x144)
		var spriteCenter = new CenterContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			MouseFilter = MouseFilterEnum.Ignore
		};
		heroRow.AddChild(spriteCenter);

		var vpContainer = new SubViewportContainer
		{
			CustomMinimumSize = new Vector2(140, 140),
			Stretch = false,
			TextureFilter = TextureFilterEnum.Nearest,
			MouseFilter = MouseFilterEnum.Ignore
		};
		spriteCenter.AddChild(vpContainer);

		var viewport = new SubViewport
		{
			Size = new Vector2I(140, 140),
			TransparentBg = true,
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		vpContainer.AddChild(viewport);

		var renderer = rendererScene.Instantiate<CharacterRenderer>();
		renderer.ScaleMode = CharacterScaleMode.Card48;
		renderer.Position = new Vector2(70, 132);
		renderer.Scale = new Vector2(3f, 3f);
		renderer.EnableIdleAnimation = true;
		viewport.AddChild(renderer);
		renderer.ApplyCharacter(c);

		// MIDDLE ZONE: Tonal Nameplate Band (clean vertical breathing room so names never touch border)
		var roleInfo = Squad.PlayerRoleCatalog.GetInfo(c.RoleStyle);
		var nameplate = new PanelContainer { MouseFilter = MouseFilterEnum.Ignore };
		nameplate.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(
			new Color(0.055f, 0.063f, 0.059f, 0.62f),
			radius: 6,
			padH: 8,
			padV: 6,
			border: UiTheme.Hairline,
			borderWidth: 1));
		vbox.AddChild(nameplate);

		var nameVBox = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		nameVBox.AddThemeConstantOverride("separation", 3);
		nameplate.AddChild(nameVBox);

		var nameLabel = new Label
		{
			Text = c.DisplayName,
			HorizontalAlignment = HorizontalAlignment.Center,
			ClipText = true,
			TextOverrunBehavior = TextServer.OverrunBehavior.TrimEllipsis,
			MouseFilter = MouseFilterEnum.Ignore
		};
		UiTheme.ApplyDisplayFont(nameLabel, 20);
		nameLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		nameVBox.AddChild(nameLabel);

		var subLabel = new Label
		{
			Text = $"{roleInfo.Name} · {roleInfo.ShortCode}",
			HorizontalAlignment = HorizontalAlignment.Center,
			ClipText = true,
			MouseFilter = MouseFilterEnum.Ignore
		};
		subLabel.AddThemeFontSizeOverride("font_size", 14);
		subLabel.AddThemeColorOverride("font_color", Color.FromHtml(roleInfo.AccentHex));
		nameVBox.AddChild(subLabel);

		// BOTTOM ZONE: Clean centered 2-column stat sheet (no middle divider)
		var stats = c.GetDisplayStats();
		var statsCenter = new CenterContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			MouseFilter = MouseFilterEnum.Ignore
		};
		vbox.AddChild(statsCenter);

		var statsRow = new HBoxContainer
		{
			MouseFilter = MouseFilterEnum.Ignore
		};
		statsRow.AddThemeConstantOverride("separation", 28);
		statsCenter.AddChild(statsRow);

		var leftCol = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		leftCol.AddThemeConstantOverride("separation", 3);
		statsRow.AddChild(leftCol);

		var rightCol = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		rightCol.AddThemeConstantOverride("separation", 3);
		statsRow.AddChild(rightCol);

		for (int i = 0; i < 3 && i < stats.Length; i++)
			AddStatPair(leftCol, stats[i].label, stats[i].value);
		for (int i = 3; i < 6 && i < stats.Length; i++)
			AddStatPair(rightCol, stats[i].label, stats[i].value);
	}

	private static void AddStatPair(VBoxContainer col, string label, int value)
	{
		var row = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		row.AddThemeConstantOverride("separation", 6);
		col.AddChild(row);

		var valLbl = new Label
		{
			Text = value.ToString(),
			CustomMinimumSize = new Vector2(24, 0),
			HorizontalAlignment = HorizontalAlignment.Right,
			MouseFilter = MouseFilterEnum.Ignore
		};
		valLbl.AddThemeFontSizeOverride("font_size", 17);
		valLbl.AddThemeColorOverride("font_color", value >= 85 ? UiTheme.TextPrimary : UiTheme.TextSecondary);
		row.AddChild(valLbl);

		var keyLbl = new Label
		{
			Text = label,
			CustomMinimumSize = new Vector2(32, 0),
			HorizontalAlignment = HorizontalAlignment.Left,
			MouseFilter = MouseFilterEnum.Ignore
		};
		keyLbl.AddThemeFontSizeOverride("font_size", 16);
		keyLbl.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		row.AddChild(keyLbl);
	}

	private void BuildBack(PlayerRarity rarity, Color rarityAccent)
	{
		var center = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
		_backRoot = center;
		AddChild(center);

		var vbox = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		vbox.AddThemeConstantOverride("separation", 8);
		center.AddChild(vbox);

		var bar = new ColorRect
		{
			Color = rarityAccent,
			CustomMinimumSize = new Vector2(40, 3),
			SizeFlagsHorizontal = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		vbox.AddChild(bar);

		var rarityHint = new Label
		{
			Text = rarity.ToString(),
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		UiTheme.ApplyDisplayFont(rarityHint, 26);
		rarityHint.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		vbox.AddChild(rarityHint);

		var tapHint = new Label
		{
			Text = "Tap to reveal",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		tapHint.AddThemeFontSizeOverride("font_size", 16);
		tapHint.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		vbox.AddChild(tapHint);
	}

	public void SetSelected(bool selected)
	{
		if (!IsRevealed) return;
		AddThemeStyleboxOverride("panel", selected ? _selectedStyle : _frontStyle);
	}

	public void RevealAnimated(bool reduceMotion = false)
	{
		if (IsRevealed || _isAnimating)
			return;

		_isAnimating = true;
		PivotOffset = Size * 0.5f;
		_activeTween?.Kill();

		PlayerRarity rarity = Character?.Rarity ?? PlayerRarity.Common;
		float anticipation = (!reduceMotion && rarity == PlayerRarity.Legendary) ? 0.11f
			: (!reduceMotion && rarity == PlayerRarity.Epic) ? 0.06f
			: 0.0f;

		_activeTween = CreateTween();
		_activeTween.SetIgnoreTimeScale(true);

		// Brief anticipation squeeze for Epic/Legendary pulls
		if (anticipation > 0f)
		{
			_activeTween.TweenProperty(this, "scale", new Vector2(0.93f, 1.05f), anticipation)
				.SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.In);
		}

		// Crisp horizontal flip closed
		_activeTween.TweenProperty(this, "scale:x", 0.02f, 0.11f)
			.SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.In);

		// Swap face & fire reveal impact event at the exact flip moment
		_activeTween.TweenCallback(Callable.From(() =>
		{
			IsRevealed = true;
			ApplyFaceState();
			if (!reduceMotion && Character != null && Character.Rarity >= PlayerRarity.Rare)
				PlayRarityGleam(UiTheme.GetRarityAccent(Character.Rarity));
			Revealed?.Invoke(this);
		}));

		// Pop open with squash-and-stretch settle (proportional to rarity)
		if (reduceMotion)
		{
			_activeTween.TweenProperty(this, "scale", Vector2.One, 0.16f)
				.SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
		}
		else
		{
			float popX = rarity >= PlayerRarity.Legendary ? 1.10f : rarity >= PlayerRarity.Epic ? 1.07f : 1.04f;
			float popY = rarity >= PlayerRarity.Legendary ? 0.93f : 0.96f;
			_activeTween.TweenProperty(this, "scale", new Vector2(popX, popY), 0.12f)
				.SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
			_activeTween.TweenProperty(this, "scale", Vector2.One, 0.18f)
				.SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
		}

		_activeTween.TweenCallback(Callable.From(() =>
		{
			Scale = Vector2.One;
			_isAnimating = false;
		}));
	}

	private void PlayRarityGleam(Color accent)
	{
		var gleam = (StyleBoxFlat)_frontStyle.Duplicate();
		gleam.BorderColor = accent;
		gleam.BorderWidthTop = 2;
		gleam.BorderWidthBottom = 2;
		gleam.BorderWidthLeft = 2;
		gleam.BorderWidthRight = 2;
		AddThemeStyleboxOverride("panel", gleam);

		var t = CreateTween();
		t.TweenProperty(gleam, "border_color", UiTheme.Hairline, 0.36f)
			.SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
		t.TweenCallback(Callable.From(() => AddThemeStyleboxOverride("panel", _frontStyle)));
	}

	public void RevealImmediate()
	{
		if (IsRevealed) return;
		_activeTween?.Kill();
		_isAnimating = false;
		Scale = Vector2.One;
		IsRevealed = true;
		ApplyFaceState();
		Revealed?.Invoke(this);
	}

	public override void _ExitTree()
	{
		_activeTween?.Kill();
		Scale = Vector2.One;
	}

	private void ApplyFaceState()
	{
		_frontRoot.Visible = IsRevealed;
		_backRoot.Visible = !IsRevealed;
		if (_shineOverlay != null)
			_shineOverlay.Visible = IsRevealed && !ReduceMotion;
		AddThemeStyleboxOverride("panel", IsRevealed ? _frontStyle : _backStyle);
	}

	private bool _reduceMotion;
	public bool ReduceMotion
	{
		get => _reduceMotion;
		set
		{
			_reduceMotion = value;
			if (_shineOverlay != null)
				_shineOverlay.Visible = IsRevealed && !_reduceMotion;
		}
	}

	public override void _GuiInput(InputEvent @event)
	{
		bool pressed =
			(@event is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left) ||
			(@event is InputEventScreenTouch touch && touch.Pressed);

		if (!pressed) return;

		if (!IsRevealed)
			RevealAnimated(ReduceMotion);
		else
			Clicked?.Invoke(this);

		AcceptEvent();
	}
}

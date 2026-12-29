using FiveASideFC.Characters;
using Godot;

namespace FiveASideFC.UI;

/// <summary>
/// Centralized Unslop design system for Five-a-Side FC.
/// World: Floodlit night-match dugout & touchline clipboard.
/// Neutral stadium-slate graphite ramp + restrained pitch-emerald accent + 4px spacing grid.
/// </summary>
public static class UiTheme
{
	public const string DisplayFontPath = "res://assets/fonts/Jersey15-Regular.ttf";
	public const string BodyFontPath = "res://assets/fonts/Jersey15-Regular.ttf";

	private static Font? _displayFont;
	private static Font? _bodyFont;

	public static Font? DisplayFont => _displayFont ??= ResourceLoader.Load<Font>(DisplayFontPath);
	public static Font? BodyFont => _bodyFont ??= ResourceLoader.Load<Font>(BodyFontPath);

	public static void ApplyDisplayFont(Label label, int fontSize)
	{
		if (DisplayFont != null)
			label.AddThemeFontOverride("font", DisplayFont);
		label.AddThemeFontSizeOverride("font_size", fontSize);
	}

	// Neutral ramp (ultra-low saturation stadium-slate graphite)
	public static readonly Color BgDeep = Color.FromHtml("#0E100F");
	public static readonly Color BgCanvas = Color.FromHtml("#141716");
	public static readonly Color BgCard = Color.FromHtml("#1A1E1C");
	public static readonly Color BgRaised = Color.FromHtml("#232825");
	public static readonly Color BgHover = Color.FromHtml("#2B312E");

	public static readonly Color Hairline = new(0.933f, 0.945f, 0.937f, 0.08f);
	public static readonly Color HairlineStrong = new(0.933f, 0.945f, 0.937f, 0.18f);

	// Three text roles
	public static readonly Color TextPrimary = Color.FromHtml("#EEF1EF");
	public static readonly Color TextSecondary = Color.FromHtml("#A3ACA7");
	public static readonly Color TextMuted = Color.FromHtml("#76807B");

	// One restrained chrome accent + muted semantics
	public static readonly Color Accent = Color.FromHtml("#34B36E");
	public static readonly Color AccentDark = Color.FromHtml("#248550");
	public static readonly Color DarkInk = Color.FromHtml("#0E100F");
	public static readonly Color Positive = Color.FromHtml("#4CC38A");
	public static readonly Color Negative = Color.FromHtml("#E5484D");
	public static readonly Color Warning = Color.FromHtml("#D9A441");

	// Turf surface (for 24x24 pitch preview only)
	public static readonly Color TurfBg = Color.FromHtml("#1F4E32");
	public static readonly Color TurfLine = new(0.933f, 0.945f, 0.937f, 0.14f);

	// Distinct rarity palette (Common Slate · Rare Cyan · Epic Magenta · Legendary Gold)
	public static Color GetRarityAccent(PlayerRarity rarity) => rarity switch
	{
		PlayerRarity.Common => Color.FromHtml("#8A9490"),
		PlayerRarity.Rare => Color.FromHtml("#22D3EE"),
		PlayerRarity.Epic => Color.FromHtml("#E845A8"),
		PlayerRarity.Legendary => Color.FromHtml("#F2B738"),
		_ => Color.FromHtml("#8A9490")
	};

	public static Color GetRarityCardSurface(PlayerRarity rarity) => rarity switch
	{
		PlayerRarity.Common => Color.FromHtml("#1A1E1C"),
		PlayerRarity.Rare => Color.FromHtml("#132329"),
		PlayerRarity.Epic => Color.FromHtml("#281623"),
		PlayerRarity.Legendary => Color.FromHtml("#261F13"),
		_ => Color.FromHtml("#1A1E1C")
	};

	public static StyleBoxFlat MakePanel(
		Color bg,
		int radius = 12,
		int padH = 16,
		int padV = 16,
		Color? border = null,
		int borderWidth = 1)
	{
		var b = border ?? Hairline;
		return new StyleBoxFlat
		{
			BgColor = bg,
			BorderColor = b,
			BorderWidthTop = borderWidth,
			BorderWidthBottom = borderWidth,
			BorderWidthLeft = borderWidth,
			BorderWidthRight = borderWidth,
			CornerRadiusTopLeft = radius,
			CornerRadiusTopRight = radius,
			CornerRadiusBottomLeft = radius,
			CornerRadiusBottomRight = radius,
			ContentMarginLeft = padH,
			ContentMarginRight = padH,
			ContentMarginTop = padV,
			ContentMarginBottom = padV
		};
	}

	public static StyleBoxFlat MakeTopAccentCard(
		Color bg,
		Color topAccent,
		int radius = 12,
		int padH = 12,
		int padV = 12,
		bool selected = false)
	{
		return new StyleBoxFlat
		{
			BgColor = bg,
			BorderColor = selected ? Accent : Hairline,
			BorderWidthTop = selected ? 2 : 1,
			BorderWidthBottom = selected ? 2 : 1,
			BorderWidthLeft = selected ? 2 : 1,
			BorderWidthRight = selected ? 2 : 1,
			CornerRadiusTopLeft = radius,
			CornerRadiusTopRight = radius,
			CornerRadiusBottomLeft = radius,
			CornerRadiusBottomRight = radius,
			ContentMarginLeft = padH,
			ContentMarginRight = padH,
			ContentMarginTop = padV,
			ContentMarginBottom = padV
		};
	}

	public static void StylePrimaryButton(Button btn, int height = 44)
	{
		btn.CustomMinimumSize = new Vector2(btn.CustomMinimumSize.X, height);
		btn.MouseDefaultCursorShape = Control.CursorShape.PointingHand;
		btn.AddThemeConstantOverride("icon_max_width", 16);
		btn.TextureFilter = Control.TextureFilterEnum.Linear;
		btn.AddThemeFontSizeOverride("font_size", 18);
		btn.AddThemeColorOverride("font_color", DarkInk);
		btn.AddThemeColorOverride("font_hover_color", DarkInk);
		btn.AddThemeColorOverride("font_pressed_color", DarkInk);
		btn.AddThemeColorOverride("font_focus_color", DarkInk);
		btn.AddThemeColorOverride("font_disabled_color", TextMuted);

		btn.AddThemeStyleboxOverride("normal", MakePanel(TextPrimary, radius: 8, padH: 16, padV: 8, border: Colors.Transparent, borderWidth: 0));
		btn.AddThemeStyleboxOverride("hover", MakePanel(Color.FromHtml("#DCE2DF"), radius: 8, padH: 16, padV: 8, border: Colors.Transparent, borderWidth: 0));
		btn.AddThemeStyleboxOverride("pressed", MakePanel(Color.FromHtml("#C8D0CC"), radius: 8, padH: 16, padV: 8, border: Colors.Transparent, borderWidth: 0));
		btn.AddThemeStyleboxOverride("focus", MakePanel(TextPrimary, radius: 8, padH: 16, padV: 8, border: Accent, borderWidth: 2));
		btn.AddThemeStyleboxOverride("disabled", MakePanel(BgRaised, radius: 8, padH: 16, padV: 8, border: Hairline, borderWidth: 1));
	}

	public static void StyleSecondaryButton(Button btn, int height = 40)
	{
		btn.CustomMinimumSize = new Vector2(btn.CustomMinimumSize.X, height);
		btn.MouseDefaultCursorShape = Control.CursorShape.PointingHand;
		btn.AddThemeConstantOverride("icon_max_width", 16);
		btn.TextureFilter = Control.TextureFilterEnum.Linear;
		btn.AddThemeFontSizeOverride("font_size", 16);
		btn.AddThemeColorOverride("font_color", TextPrimary);
		btn.AddThemeColorOverride("font_hover_color", TextPrimary);
		btn.AddThemeColorOverride("font_pressed_color", TextPrimary);
		btn.AddThemeColorOverride("font_focus_color", TextPrimary);
		btn.AddThemeColorOverride("font_disabled_color", TextMuted);

		btn.AddThemeStyleboxOverride("normal", MakePanel(BgRaised, radius: 8, padH: 16, padV: 8, border: Hairline, borderWidth: 1));
		btn.AddThemeStyleboxOverride("hover", MakePanel(BgHover, radius: 8, padH: 16, padV: 8, border: HairlineStrong, borderWidth: 1));
		btn.AddThemeStyleboxOverride("pressed", MakePanel(BgCard, radius: 8, padH: 16, padV: 8, border: HairlineStrong, borderWidth: 1));
		btn.AddThemeStyleboxOverride("focus", MakePanel(BgRaised, radius: 8, padH: 16, padV: 8, border: Accent, borderWidth: 1));
		btn.AddThemeStyleboxOverride("disabled", MakePanel(BgCard, radius: 8, padH: 16, padV: 8, border: Hairline, borderWidth: 1));
	}

	public static void StyleNavTab(Button btn, bool active)
	{
		btn.CustomMinimumSize = new Vector2(btn.CustomMinimumSize.X, 40);
		btn.MouseDefaultCursorShape = Control.CursorShape.PointingHand;
		btn.AddThemeConstantOverride("icon_max_width", 16);
		btn.TextureFilter = Control.TextureFilterEnum.Linear;
		btn.AddThemeFontSizeOverride("font_size", 18);
		btn.AddThemeColorOverride("font_color", active ? TextPrimary : TextSecondary);
		btn.AddThemeColorOverride("font_hover_color", TextPrimary);
		btn.AddThemeColorOverride("font_pressed_color", TextPrimary);
		btn.AddThemeColorOverride("font_disabled_color", TextPrimary);

		var activeBox = new StyleBoxFlat
		{
			BgColor = BgRaised,
			BorderColor = Accent,
			BorderWidthBottom = 2,
			CornerRadiusTopLeft = 8,
			CornerRadiusTopRight = 8,
			CornerRadiusBottomLeft = 0,
			CornerRadiusBottomRight = 0,
			ContentMarginLeft = 16,
			ContentMarginRight = 16,
			ContentMarginTop = 8,
			ContentMarginBottom = 8
		};

		var idleBox = MakePanel(Colors.Transparent, radius: 8, padH: 16, padV: 8, border: Colors.Transparent, borderWidth: 0);
		var hoverBox = MakePanel(BgCard, radius: 8, padH: 16, padV: 8, border: Colors.Transparent, borderWidth: 0);

		btn.AddThemeStyleboxOverride("normal", active ? activeBox : idleBox);
		btn.AddThemeStyleboxOverride("hover", active ? activeBox : hoverBox);
		btn.AddThemeStyleboxOverride("pressed", activeBox);
		btn.AddThemeStyleboxOverride("disabled", activeBox);
		btn.AddThemeStyleboxOverride("focus", active ? activeBox : hoverBox);
	}

	public static void StyleInput(LineEdit input, int height = 40)
	{
		input.CustomMinimumSize = new Vector2(input.CustomMinimumSize.X, height);
		input.AddThemeFontSizeOverride("font_size", 16);
		input.AddThemeColorOverride("font_color", TextPrimary);
		input.AddThemeColorOverride("font_placeholder_color", TextMuted);
		input.AddThemeStyleboxOverride("normal", MakePanel(BgRaised, radius: 8, padH: 12, padV: 6, border: Hairline, borderWidth: 1));
		input.AddThemeStyleboxOverride("focus", MakePanel(BgRaised, radius: 8, padH: 12, padV: 6, border: Accent, borderWidth: 1));
	}

	public static void StyleDropdown(OptionButton opt, int height = 40)
	{
		opt.CustomMinimumSize = new Vector2(opt.CustomMinimumSize.X, height);
		opt.MouseDefaultCursorShape = Control.CursorShape.PointingHand;
		opt.AddThemeFontSizeOverride("font_size", 16);
		opt.AddThemeColorOverride("font_color", TextPrimary);
		opt.AddThemeColorOverride("font_hover_color", TextPrimary);
		opt.AddThemeColorOverride("font_pressed_color", TextPrimary);
		opt.AddThemeStyleboxOverride("normal", MakePanel(BgRaised, radius: 8, padH: 12, padV: 6, border: Hairline, borderWidth: 1));
		opt.AddThemeStyleboxOverride("hover", MakePanel(BgHover, radius: 8, padH: 12, padV: 6, border: HairlineStrong, borderWidth: 1));
		opt.AddThemeStyleboxOverride("pressed", MakePanel(BgCard, radius: 8, padH: 12, padV: 6, border: HairlineStrong, borderWidth: 1));
		opt.AddThemeStyleboxOverride("focus", MakePanel(BgRaised, radius: 8, padH: 12, padV: 6, border: Accent, borderWidth: 1));
	}

	public static ColorRect MakeChalkRule(Color? color = null, int thickness = 1)
	{
		return new ColorRect
		{
			Color = color ?? Hairline,
			CustomMinimumSize = new Vector2(0, thickness),
			SizeFlagsHorizontal = Control.SizeFlags.ExpandFill,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
	}

	/// <summary>
	/// Crisp 2x integer-scaled 12x8 pixel-art country flag (24x16) with a subtle hairline frame.
	/// </summary>
	public static PanelContainer MakeFlagIcon(string nationCode)
	{
		var frame = new PanelContainer
		{
			CustomMinimumSize = new Vector2(26, 18),
			SizeFlagsVertical = Control.SizeFlags.ShrinkCenter,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		frame.AddThemeStyleboxOverride("panel", MakePanel(BgDeep, radius: 2, padH: 1, padV: 1, border: HairlineStrong, borderWidth: 1));

		var texRect = new TextureRect
		{
			Texture = CharacterComponentLibrary.Instance.GetFlagTexture(nationCode),
			CustomMinimumSize = new Vector2(24, 16),
			StretchMode = TextureRect.StretchModeEnum.Scale,
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			TextureFilter = Control.TextureFilterEnum.Nearest,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		frame.AddChild(texRect);
		return frame;
	}
}

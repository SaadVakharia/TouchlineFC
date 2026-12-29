using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Characters;
using FiveASideFC.Systems;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Cards;

/// <summary>
/// Pack shop and skippable reveal stage with rarity-tiered game feel:
/// - Trauma-based decaying screen shake (real-time, summed sines)
/// - Crisp 16-bit pixel CpuParticles2D bursts (WebGL 2 & Android friendly)
/// - Restrained tonal flash on Epic/Legendary reveals
/// - Reduce-motion accessibility toggle
/// </summary>
public partial class PackOpeningView : Control
{
	private const string RendererScenePath = "res://scenes/character_preview/CharacterRenderer.tscn";

	private PackedScene _rendererScene = null!;
	private PackManager _packManager = null!;
	private ImageTexture _pixelSparkTex = null!;

	private Control _stageShakePivot = null!;
	private Node2D _particleLayer = null!;
	private ColorRect _stageFlash = null!;
	private HBoxContainer _revealRow = null!;
	private Label _statusLabel = null!;
	private Button _skipBtn = null!;
	private Button _reduceMotionBtn = null!;
	private readonly List<CardView> _activeCards = new();

	// Trauma-based screen shake state (real-time decay)
	private float _trauma;
	private float _shakeTime;
	private ulong _lastShakeUsec;
	private const float TraumaDecay = 2.4f;
	private static readonly Vector2 MaxShakeOffset = new(14f, 10f);
	private bool _reduceMotion;
	private Tween? _flashTween;

	public override void _Ready()
	{
		_rendererScene = ResourceLoader.Load<PackedScene>(RendererScenePath);
		_packManager = new PackManager();
		_pixelSparkTex = CreatePixelSquareTexture(6);
		BuildLayout();
	}

	public override void _Process(double delta)
	{
		if (_trauma <= 0f)
			return;

		ulong now = Time.GetTicksUsec();
		float dt = Mathf.Clamp((now - _lastShakeUsec) / 1_000_000f, 0f, 0.05f);
		_lastShakeUsec = now;

		_trauma = Mathf.Max(_trauma - TraumaDecay * dt, 0f);
		if (_trauma <= 0f)
		{
			_stageShakePivot.Position = Vector2.Zero;
			return;
		}

		float shake = _trauma * _trauma;
		_shakeTime += dt * 42f;
		_stageShakePivot.Position = new Vector2(
			Mathf.Sin(_shakeTime * 1.7f) * MaxShakeOffset.X * shake,
			Mathf.Sin(_shakeTime * 2.3f) * MaxShakeOffset.Y * shake
		);
	}

	public override void _ExitTree()
	{
		_trauma = 0f;
		_flashTween?.Kill();
		if (_stageShakePivot != null)
			_stageShakePivot.Position = Vector2.Zero;
	}

	private void BuildLayout()
	{
		var vbox = new VBoxContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		vbox.AddThemeConstantOverride("separation", 16);
		AddChild(vbox);

		var storeHeader = new Label { Text = "Scout packs" };
		UiTheme.ApplyDisplayFont(storeHeader, 32);
		storeHeader.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		vbox.AddChild(storeHeader);

		var packRow = new HBoxContainer();
		packRow.AddThemeConstantOverride("separation", 16);
		vbox.AddChild(packRow);

		foreach (var pack in PackManager.Packs)
			packRow.AddChild(BuildPackTile(pack));

		// Reveal header row + Reduce motion toggle + Reveal all
		var revealHeaderRow = new HBoxContainer();
		revealHeaderRow.AddThemeConstantOverride("separation", 8);
		vbox.AddChild(revealHeaderRow);

		_statusLabel = new Label
		{
			Text = "Select a pack to sign three footballers",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		_statusLabel.AddThemeFontSizeOverride("font_size", 17);
		_statusLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		revealHeaderRow.AddChild(_statusLabel);

		_reduceMotionBtn = new Button
		{
			Text = "Reduce motion: Off",
			CustomMinimumSize = new Vector2(152, 36)
		};
		UiTheme.StyleSecondaryButton(_reduceMotionBtn, height: 36);
		_reduceMotionBtn.Pressed += ToggleReduceMotion;
		revealHeaderRow.AddChild(_reduceMotionBtn);

		_skipBtn = new Button
		{
			Text = "Reveal all",
			CustomMinimumSize = new Vector2(120, 36),
			Disabled = true
		};
		UiTheme.StyleSecondaryButton(_skipBtn, height: 36);
		_skipBtn.Pressed += RevealAllCards;
		revealHeaderRow.AddChild(_skipBtn);

		// Reveal stage panel (clips shake & particles cleanly inside stage bounds)
		var stagePanel = new PanelContainer
		{
			SizeFlagsVertical = SizeFlags.ExpandFill,
			ClipContents = true
		};
		stagePanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 16, padH: 24, padV: 20));
		vbox.AddChild(stagePanel);

		var stageOverlayHost = new Control
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill
		};
		stagePanel.AddChild(stageOverlayHost);

		// Visual-only shake pivot
		_stageShakePivot = new Control
		{
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		stageOverlayHost.AddChild(_stageShakePivot);

		var centerStage = new CenterContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		_stageShakePivot.AddChild(centerStage);

		_revealRow = new HBoxContainer();
		_revealRow.AddThemeConstantOverride("separation", 24);
		centerStage.AddChild(_revealRow);

		// Three quiet card-slot silhouettes so the reveal stage feels composed before opening a pack
		for (int s = 0; s < 3; s++)
		{
			var slot = new PanelContainer
			{
				CustomMinimumSize = new Vector2(212, 292),
				MouseFilter = MouseFilterEnum.Ignore
			};
			slot.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(
				new Color(0.10f, 0.12f, 0.11f, 0.45f),
				radius: 12, padH: 16, padV: 16,
				border: UiTheme.HairlineStrong, borderWidth: 1));
			var numLbl = new Label
			{
				Text = $"{s + 1}",
				HorizontalAlignment = HorizontalAlignment.Center,
				VerticalAlignment = VerticalAlignment.Center,
				SizeFlagsHorizontal = SizeFlags.ExpandFill,
				SizeFlagsVertical = SizeFlags.ExpandFill
			};
			UiTheme.ApplyDisplayFont(numLbl, 36);
			numLbl.AddThemeColorOverride("font_color", new Color(0.93f, 0.95f, 0.94f, 0.12f));
			slot.AddChild(numLbl);
			_revealRow.AddChild(slot);
		}

		// Particle layer sits cleanly above cards inside the stage
		_particleLayer = new Node2D { ZIndex = 20 };
		stageOverlayHost.AddChild(_particleLayer);

		// Restrained tonal impact flash (WCAG-safe low opacity)
		_stageFlash = new ColorRect
		{
			Color = new Color(1f, 1f, 1f, 0f),
			AnchorRight = 1f,
			AnchorBottom = 1f,
			MouseFilter = MouseFilterEnum.Ignore
		};
		stageOverlayHost.AddChild(_stageFlash);
	}

	private PanelContainer BuildPackTile(PackDefinition pack)
	{
		Color tierTint = Color.FromHtml(pack.AccentHex);
		bool isFeatured = pack.Id == "gold";

		var panel = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		panel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 12, padH: 16, padV: 14));

		var outerHBox = new HBoxContainer();
		outerHBox.AddThemeConstantOverride("separation", 14);
		panel.AddChild(outerHBox);

		// Crisp 2x pixel foil pack sprite (64x88)
		var packTex = ResourceLoader.Load<Texture2D>($"res://assets/packs/pack_{pack.Id}.png");
		var packArt = new TextureRect
		{
			Texture = packTex,
			CustomMinimumSize = new Vector2(64, 88),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			TextureFilter = TextureFilterEnum.Nearest,
			PivotOffset = new Vector2(32, 44)
		};
		outerHBox.AddChild(packArt);

		var vbox = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		vbox.AddThemeConstantOverride("separation", 4);
		outerHBox.AddChild(vbox);

		var strip = new ColorRect
		{
			Color = tierTint,
			CustomMinimumSize = new Vector2(32, 3),
			SizeFlagsHorizontal = SizeFlags.ShrinkBegin
		};
		vbox.AddChild(strip);

		var title = new Label { Text = pack.Name };
		title.AddThemeFontSizeOverride("font_size", 22);
		title.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		vbox.AddChild(title);

		var sub = new Label
		{
			Text = pack.Subtitle,
			AutowrapMode = TextServer.AutowrapMode.WordSmart
		};
		sub.AddThemeFontSizeOverride("font_size", 16);
		sub.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		vbox.AddChild(sub);

		var odds = new Label
		{
			Text = $"Common {(int)(pack.CommonWeight * 100)}% · Rare {(int)(pack.RareWeight * 100)}% · Epic {(int)(pack.EpicWeight * 100)}% · Legendary {pack.LegendaryWeight * 100f:0.#}%"
		};
		odds.AddThemeFontSizeOverride("font_size", 14);
		odds.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		vbox.AddChild(odds);

		vbox.AddChild(new Control { SizeFlagsVertical = SizeFlags.ExpandFill, CustomMinimumSize = new Vector2(0, 4) });

		var btn = new Button { Text = $"Open · {pack.CostCoins} coins" };
		if (isFeatured)
			UiTheme.StylePrimaryButton(btn, height: 42);
		else
			UiTheme.StyleSecondaryButton(btn, height: 42);

		btn.Pressed += () =>
		{
			if (!_reduceMotion)
			{
				var t = packArt.CreateTween();
				t.TweenProperty(packArt, "scale", new Vector2(1.12f, 0.90f), 0.08f).SetTrans(Tween.TransitionType.Quad);
				t.TweenProperty(packArt, "scale", Vector2.One, 0.14f).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
			}
			OpenPack(pack);
		};
		vbox.AddChild(btn);

		return panel;
	}

	private void ToggleReduceMotion()
	{
		_reduceMotion = !_reduceMotion;
		_reduceMotionBtn.Text = _reduceMotion ? "Reduce motion: On" : "Reduce motion: Off";
		foreach (var card in _activeCards)
			card.ReduceMotion = _reduceMotion;

		if (_reduceMotion)
		{
			_trauma = 0f;
			_stageShakePivot.Position = Vector2.Zero;
		}
	}

	private void OpenPack(PackDefinition pack)
	{
		if (!_packManager.TryOpenPack(pack, out var results, out string error))
		{
			_statusLabel.AddThemeColorOverride("font_color", UiTheme.Negative);
			_statusLabel.Text = error.TrimEnd('!', '.');
			return;
		}

		foreach (Node child in _revealRow.GetChildren())
			child.QueueFree();
		_activeCards.Clear();

		// Small pack-drop thump + foil rip SFX
		AddTrauma(0.20f);
		AudioManager.Instance?.PlayPackRip();

		for (int i = 0; i < results.Count; i++)
		{
			var pull = results[i];
			var card = new CardView { ReduceMotion = _reduceMotion };
			string badge = pull.IsDuplicate
				? $"Duplicate · +{pull.TokensAwarded} tokens"
				: "New signing";
			Color badgeColor = pull.IsDuplicate ? UiTheme.Warning : UiTheme.Positive;

			card.Setup(pull.Player, _rendererScene, startFaceDown: true, statusBadgeText: badge, statusBadgeColor: badgeColor);
			card.Revealed += OnCardRevealed;
			card.Modulate = new Color(1f, 1f, 1f, 0f);
			_revealRow.AddChild(card);
			_activeCards.Add(card);

			// Staggered card entrance (45ms apart)
			var t = card.CreateTween();
			t.TweenInterval(i * 0.045f);
			t.TweenProperty(card, "modulate:a", 1.0f, 0.22f)
				.SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
		}

		_skipBtn.Disabled = false;
		_statusLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		_statusLabel.Text = $"{pack.Name} opened — tap a card to flip or choose Reveal all";
	}

	private void OnCardRevealed(CardView card)
	{
		if (card.Character != null)
		{
			PlayerRarity rarity = card.Character.Rarity;
			AudioManager.Instance?.PlayCardFlip(rarity);
			Color rarityColor = UiTheme.GetRarityAccent(rarity);
			// Compute visual center using the card's actual canvas transform (accurate even mid-flip when Scale.X == 0.02)
			Vector2 cardCenterCanvas = card.GetGlobalTransformWithCanvas() * (card.Size * 0.5f);
			Vector2 cardCenterLocal = _particleLayer.GetGlobalTransformWithCanvas().AffineInverse() * cardCenterCanvas;

			switch (rarity)
			{
				case PlayerRarity.Common:
					AddTrauma(0.14f);
					SpawnPixelBurst(cardCenterLocal, rarityColor, count: 8, speed: 150f);
					break;
				case PlayerRarity.Rare:
					AddTrauma(0.34f);
					SpawnPixelBurst(cardCenterLocal, rarityColor, count: 16, speed: 220f);
					break;
				case PlayerRarity.Epic:
					AddTrauma(0.58f);
					SpawnPixelBurst(cardCenterLocal, rarityColor, count: 26, speed: 280f);
					TriggerStageFlash(rarityColor, maxAlpha: 0.14f);
					break;
				case PlayerRarity.Legendary:
					AddTrauma(0.88f);
					SpawnPixelBurst(cardCenterLocal, rarityColor, count: 36, speed: 340f);
					SpawnPixelBurst(cardCenterLocal, UiTheme.TextPrimary, count: 16, speed: 200f);
					TriggerStageFlash(rarityColor, maxAlpha: 0.22f);
					break;
			}
		}

		UpdateSkipButtonState();
	}

	private void AddTrauma(float amount)
	{
		if (_reduceMotion || amount <= 0f)
			return;

		if (_trauma <= 0f)
			_lastShakeUsec = Time.GetTicksUsec();

		_trauma = Mathf.Min(_trauma + amount, 1.0f);
	}

	private void TriggerStageFlash(Color tint, float maxAlpha)
	{
		if (_reduceMotion)
			return;

		_flashTween?.Kill();
		_stageFlash.Color = new Color(tint.R, tint.G, tint.B, maxAlpha);
		_flashTween = CreateTween();
		_flashTween.TweenProperty(_stageFlash, "color:a", 0f, 0.28f)
			.SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
	}

	private void SpawnPixelBurst(Vector2 localPos, Color tint, int count, float speed)
	{
		var burst = new CpuParticles2D
		{
			Position = localPos,
			Texture = _pixelSparkTex,
			TextureFilter = TextureFilterEnum.Nearest,
			Emitting = true,
			OneShot = true,
			Explosiveness = 0.92f,
			Amount = count,
			Lifetime = 0.65f,
			Spread = 180f,
			Direction = Vector2.Up,
			InitialVelocityMin = speed * 0.45f,
			InitialVelocityMax = speed,
			Gravity = new Vector2(0f, 380f),
			DampingMin = 40f,
			DampingMax = 80f,
			ScaleAmountMin = 0.7f,
			ScaleAmountMax = 1.4f,
			Color = tint
		};

		var grad = new Gradient();
		grad.SetColor(0, new Color(1f, 1f, 1f, 1f));
		grad.SetColor(1, new Color(1f, 1f, 1f, 0f));
		burst.ColorRamp = grad;

		_particleLayer.AddChild(burst);

		// Cleanly free one-shot particles after lifetime completes
		var cleanupTimer = GetTree().CreateTimer(0.95f, processAlways: true, processInPhysics: false, ignoreTimeScale: true);
		cleanupTimer.Timeout += () =>
		{
			if (IsInstanceValid(burst))
				burst.QueueFree();
		};
	}

	private static ImageTexture CreatePixelSquareTexture(int size)
	{
		var img = Image.CreateEmpty(size, size, false, Image.Format.Rgba8);
		img.Fill(Colors.White);
		return ImageTexture.CreateFromImage(img);
	}

	private void RevealAllCards()
	{
		foreach (var card in _activeCards)
			card.RevealImmediate();
		UpdateSkipButtonState();
	}

	private void UpdateSkipButtonState()
	{
		bool anyHidden = _activeCards.Any(c => !c.IsRevealed);
		_skipBtn.Disabled = !anyHidden;
		if (!anyHidden && _activeCards.Count > 0)
		{
			_statusLabel.AddThemeColorOverride("font_color", UiTheme.Positive);
			_statusLabel.Text = "Signings added to your collection";
		}
	}
}

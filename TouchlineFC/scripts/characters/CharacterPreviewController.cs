using System.Collections.Generic;
using System.Linq;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Characters;

/// <summary>
/// Milestone 1 Generator Lab: displays 24 procedurally generated footballers,
/// dual-scale inspector, batch generation, and deterministic Player ID reproduction.
/// </summary>
public partial class CharacterPreviewController : Control
{
	private const string RendererScenePath = "res://scenes/character_preview/CharacterRenderer.tscn";
	private const int DefaultBatchSize = 24;

	private PackedScene _rendererScene = null!;
	private CharacterGenerator _generator = null!;

	private GridContainer _grid = null!;
	private CharacterRenderer _inspectorCardRenderer = null!;
	private CharacterRenderer _inspectorPitchRenderer = null!;
	private Label _inspectorName = null!;
	private Label _inspectorSubtitle = null!;
	private RichTextLabel _inspectorDetails = null!;
	private LineEdit _idInput = null!;
	private Label _statusLabel = null!;

	private readonly List<CharacterCardTile> _tiles = new();
	private int _batchCounter = 1;

	public override void _Ready()
	{
		_rendererScene = ResourceLoader.Load<PackedScene>(RendererScenePath);
		_generator = new CharacterGenerator(CharacterComponentLibrary.Instance);

		BuildLayout();
		LoadDefaultDeterministicRoster();
	}

	private void BuildLayout()
	{
		var mainVBox = new VBoxContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		mainVBox.AddThemeConstantOverride("separation", 12);
		AddChild(mainVBox);

		// Top Toolbar
		var toolbar = new HBoxContainer();
		toolbar.AddThemeConstantOverride("separation", 8);
		mainVBox.AddChild(toolbar);

		var titleLabel = new Label
		{
			Text = "Procedural footballer generator",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		titleLabel.AddThemeFontSizeOverride("font_size", 28);
		titleLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		toolbar.AddChild(titleLabel);

		var resetBtn = new Button { Text = "Default 24 (FC-0001–0024)" };
		UiTheme.StyleSecondaryButton(resetBtn, height: 36);
		resetBtn.Pressed += LoadDefaultDeterministicRoster;
		toolbar.AddChild(resetBtn);

		var newBatchBtn = new Button { Text = "Generate next 24" };
		UiTheme.StylePrimaryButton(newBatchBtn, height: 36);
		newBatchBtn.Pressed += GenerateNextBatch;
		toolbar.AddChild(newBatchBtn);

		// Deterministic ID Reproduction Bar
		var idBar = new HBoxContainer();
		idBar.AddThemeConstantOverride("separation", 8);
		mainVBox.AddChild(idBar);

		var idPrompt = new Label
		{
			Text = "Player ID",
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		idPrompt.AddThemeFontSizeOverride("font_size", 16);
		idPrompt.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		idBar.AddChild(idPrompt);

		_idInput = new LineEdit
		{
			PlaceholderText = "FC-0007",
			CustomMinimumSize = new Vector2(200, 36)
		};
		UiTheme.StyleInput(_idInput, height: 36);
		_idInput.TextSubmitted += _ => ReproduceEnteredId();
		idBar.AddChild(_idInput);

		var reproduceBtn = new Button { Text = "Reproduce" };
		UiTheme.StyleSecondaryButton(reproduceBtn, height: 36);
		reproduceBtn.Pressed += ReproduceEnteredId;
		idBar.AddChild(reproduceBtn);

		_statusLabel = new Label
		{
			Text = "Deterministic seed engine active",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			HorizontalAlignment = HorizontalAlignment.Right
		};
		_statusLabel.AddThemeFontSizeOverride("font_size", 15);
		_statusLabel.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		idBar.AddChild(_statusLabel);

		// Split body: Left Grid + Right Inspector
		var bodyHBox = new HBoxContainer { SizeFlagsVertical = SizeFlags.ExpandFill };
		bodyHBox.AddThemeConstantOverride("separation", 16);
		mainVBox.AddChild(bodyHBox);

		var scroll = new ScrollContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 1.85f,
			HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled
		};
		bodyHBox.AddChild(scroll);

		_grid = new GridContainer
		{
			Columns = 4,
			SizeFlagsHorizontal = SizeFlags.ExpandFill
		};
		_grid.AddThemeConstantOverride("h_separation", 12);
		_grid.AddThemeConstantOverride("v_separation", 12);
		scroll.AddChild(_grid);

		var inspectorPanel = new PanelContainer
		{
			CustomMinimumSize = new Vector2(360, 0),
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 1.0f
		};
		inspectorPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 16, padH: 16, padV: 16));
		bodyHBox.AddChild(inspectorPanel);

		var inspectorVBox = new VBoxContainer();
		inspectorVBox.AddThemeConstantOverride("separation", 12);
		inspectorPanel.AddChild(inspectorVBox);

		// Dual-scale centered preview row
		var previewRow = new HBoxContainer();
		previewRow.AddThemeConstantOverride("separation", 8);
		inspectorVBox.AddChild(previewRow);

		var cardFrame = BuildPreviewBox("Card · 48×48", UiTheme.BgDeep, UiTheme.Hairline, 192, 192, CharacterScaleMode.Card48, out _inspectorCardRenderer);
		cardFrame.SizeFlagsHorizontal = SizeFlags.ExpandFill;
		previewRow.AddChild(cardFrame);

		var pitchFrame = BuildPreviewBox("Pitch · 24×24", UiTheme.TurfBg, UiTheme.TurfLine, 112, 192, CharacterScaleMode.Pitch24, out _inspectorPitchRenderer);
		previewRow.AddChild(pitchFrame);

		_inspectorName = new Label
		{
			Text = "Select a footballer",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		_inspectorName.AddThemeFontSizeOverride("font_size", 26);
		_inspectorName.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		inspectorVBox.AddChild(_inspectorName);

		_inspectorSubtitle = new Label
		{
			Text = "",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		_inspectorSubtitle.AddThemeFontSizeOverride("font_size", 15);
		_inspectorSubtitle.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		inspectorVBox.AddChild(_inspectorSubtitle);

		inspectorVBox.AddChild(UiTheme.MakeChalkRule());

		_inspectorDetails = new RichTextLabel
		{
			BbcodeEnabled = true,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			ScrollActive = true
		};
		_inspectorDetails.AddThemeFontSizeOverride("normal_font_size", 16);
		_inspectorDetails.AddThemeColorOverride("default_color", UiTheme.TextSecondary);
		inspectorVBox.AddChild(_inspectorDetails);
	}

	private PanelContainer BuildPreviewBox(
		string header,
		Color bg,
		Color border,
		int vpWidth,
		int vpHeight,
		CharacterScaleMode mode,
		out CharacterRenderer renderer)
	{
		var panel = new PanelContainer();
		panel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(bg, radius: 8, padH: 4, padV: 8, border: border));

		var vbox = new VBoxContainer();
		vbox.AddThemeConstantOverride("separation", 4);
		panel.AddChild(vbox);

		var tag = new Label { Text = header, HorizontalAlignment = HorizontalAlignment.Center };
		tag.AddThemeFontSizeOverride("font_size", 15);
		tag.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		vbox.AddChild(tag);

		var center = new CenterContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill
		};
		vbox.AddChild(center);

		var vpContainer = new SubViewportContainer
		{
			CustomMinimumSize = new Vector2(vpWidth, vpHeight),
			Stretch = false,
			TextureFilter = TextureFilterEnum.Nearest
		};
		center.AddChild(vpContainer);

		var viewport = new SubViewport
		{
			Size = new Vector2I(vpWidth, vpHeight),
			TransparentBg = true,
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		vpContainer.AddChild(viewport);

		renderer = _rendererScene.Instantiate<CharacterRenderer>();
		renderer.ScaleMode = mode;
		renderer.Position = mode == CharacterScaleMode.Card48
			? new Vector2(vpWidth * 0.5f, vpHeight - 14f)
			: new Vector2(vpWidth * 0.5f, vpHeight * 0.70f);
		renderer.Scale = new Vector2(4f, 4f);
		renderer.EnableIdleAnimation = true;
		viewport.AddChild(renderer);

		return panel;
	}

	private void LoadDefaultDeterministicRoster()
	{
		var characters = new List<CharacterData>(DefaultBatchSize);
		for (int i = 1; i <= DefaultBatchSize; i++)
			characters.Add(_generator.GenerateById($"FC-{i:D4}"));

		PopulateGrid(characters);
		_statusLabel.Text = "Default roster FC-0001 to FC-0024";
	}

	private void GenerateNextBatch()
	{
		int start = _batchCounter * DefaultBatchSize + 1;
		_batchCounter++;

		var characters = new List<CharacterData>(DefaultBatchSize);
		for (int i = 0; i < DefaultBatchSize; i++)
			characters.Add(_generator.GenerateById($"FC-{start + i:D4}"));

		PopulateGrid(characters);
		_statusLabel.Text = $"Batch FC-{start:D4} to FC-{start + DefaultBatchSize - 1:D4}";
	}

	private void ReproduceEnteredId()
	{
		string id = _idInput.Text.Trim();
		if (string.IsNullOrEmpty(id))
		{
			_statusLabel.Text = "Enter a player ID such as FC-0007";
			return;
		}

		var reproduced = _generator.GenerateById(id);
		SelectCharacter(reproduced);
		_statusLabel.Text = $"Reproduced {id} · 0x{reproduced.Seed:X16}";
	}

	private void PopulateGrid(List<CharacterData> characters)
	{
		foreach (Node child in _grid.GetChildren())
			child.QueueFree();
		_tiles.Clear();

		foreach (var c in characters)
		{
			var tile = new CharacterCardTile();
			tile.Setup(c, _rendererScene);
			tile.Selected += SelectCharacter;
			_grid.AddChild(tile);
			_tiles.Add(tile);
		}

		if (characters.Count > 0)
			SelectCharacter(characters[0]);
	}

	private void SelectCharacter(CharacterData c)
	{
		foreach (var tile in _tiles)
			tile.SetSelected(tile.Character?.PlayerId == c.PlayerId);

		_inspectorCardRenderer.ApplyCharacter(c);
		_inspectorPitchRenderer.ApplyCharacter(c);
		_idInput.Text = c.PlayerId;

		_inspectorName.Text = c.DisplayName;
		_inspectorSubtitle.Text = $"{c.PlayerId} · {c.Position} · {c.Rarity} · {c.Nationality} ({c.NationalityCode}) · Age {c.Age} · OVR {c.Overall}";

		var a = c.Appearance;
		string statsLine = string.Join(" · ", c.GetDisplayStats().Select(s => $"{s.label} {s.value}"));
		_inspectorDetails.Text =
			$"[color=#76807B]Seed 0x{c.Seed:X16}[/color]\n" +
			$"{statsLine}\n\n" +
			$"[color=#EEF1EF]Physical appearance[/color]\n" +
			$"Build: {a.Build} ({a.HeightScale:F2}× height, {a.ShoulderScale:F2}× shoulders)\n" +
			$"Skin: {a.SkinToneHex} · Face: {a.FaceId}\n" +
			$"Eyes: {a.EyesId} · Brows: {a.EyebrowsId}\n" +
			$"Nose: {a.NoseId} · Mouth: {a.MouthId}\n" +
			$"Hair: {a.HairId} ({a.HairColorHex}) · Facial hair: {a.FacialHairId}\n\n" +
			$"[color=#EEF1EF]Kit and equipment[/color]\n" +
			$"Kit: {a.KitName} ({a.JerseyPrimaryHex} / {a.JerseySecondaryHex})\n" +
			$"Pattern: {a.JerseyPatternId} · Collar: {a.CollarId} · Sleeves: {a.SleevesId}\n" +
			$"Shorts: {a.ShortsId} · Socks: {a.SocksId} · Boots: {a.BootsId}\n" +
			$"Accessory: {a.AccessoryId}";
	}
}

using System;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Characters;

/// <summary>
/// Touch-friendly grid tile displaying one procedurally generated footballer using CharacterRenderer.
/// </summary>
public partial class CharacterCardTile : PanelContainer
{
	public event Action<CharacterData>? Selected;

	public CharacterData? Character { get; private set; }

	private StyleBoxFlat _normalStyle = null!;
	private StyleBoxFlat _selectedStyle = null!;
	private CharacterRenderer _renderer = null!;
	private Label _nameLabel = null!;
	private Label _metaLabel = null!;
	private Label _idLabel = null!;

	public void Setup(CharacterData character, PackedScene rendererScene)
	{
		Character = character;
		CustomMinimumSize = new Vector2(160, 212);
		SizeFlagsHorizontal = SizeFlags.ExpandFill;
		MouseDefaultCursorShape = CursorShape.PointingHand;

		Color rarityAccent = UiTheme.GetRarityAccent(character.Rarity);
		Color rarityBg = UiTheme.GetRarityCardSurface(character.Rarity);

		_normalStyle = UiTheme.MakeTopAccentCard(rarityBg, rarityAccent, radius: 12, padH: 12, padV: 8, selected: false);
		_selectedStyle = UiTheme.MakeTopAccentCard(rarityBg, rarityAccent, radius: 12, padH: 12, padV: 8, selected: true);
		AddThemeStyleboxOverride("panel", _normalStyle);

		var vbox = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		vbox.AddThemeConstantOverride("separation", 4);
		AddChild(vbox);

		var strip = new ColorRect
		{
			Color = rarityAccent,
			CustomMinimumSize = new Vector2(0, 2),
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			MouseFilter = MouseFilterEnum.Ignore
		};
		vbox.AddChild(strip);

		var topRow = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		topRow.AddThemeConstantOverride("separation", 6);
		vbox.AddChild(topRow);

		_metaLabel = new Label
		{
			Text = $"{character.Position} · OVR {character.Overall}",
			HorizontalAlignment = HorizontalAlignment.Left,
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_metaLabel.AddThemeFontSizeOverride("font_size", 16);
		_metaLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		topRow.AddChild(_metaLabel);

		topRow.AddChild(UiTheme.MakeFlagIcon(character.NationalityCode));

		var centerWrap = new CenterContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			MouseFilter = MouseFilterEnum.Ignore
		};
		vbox.AddChild(centerWrap);

		var vpContainer = new SubViewportContainer
		{
			CustomMinimumSize = new Vector2(144, 144),
			Stretch = false,
			TextureFilter = TextureFilterEnum.Nearest,
			MouseFilter = MouseFilterEnum.Ignore
		};
		centerWrap.AddChild(vpContainer);

		var viewport = new SubViewport
		{
			Size = new Vector2I(144, 144),
			TransparentBg = true,
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		vpContainer.AddChild(viewport);

		_renderer = rendererScene.Instantiate<CharacterRenderer>();
		_renderer.ScaleMode = CharacterScaleMode.Card48;
		_renderer.Position = new Vector2(72, 134);
		_renderer.Scale = new Vector2(3f, 3f);
		_renderer.EnableIdleAnimation = true;
		viewport.AddChild(_renderer);
		_renderer.ApplyCharacter(character);

		_nameLabel = new Label
		{
			Text = character.DisplayName,
			HorizontalAlignment = HorizontalAlignment.Center,
			ClipText = true,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_nameLabel.AddThemeFontSizeOverride("font_size", 18);
		_nameLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		vbox.AddChild(_nameLabel);

		_idLabel = new Label
		{
			Text = $"{character.PlayerId} · {character.Rarity}",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_idLabel.AddThemeFontSizeOverride("font_size", 15);
		_idLabel.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		vbox.AddChild(_idLabel);
	}

	public void SetSelected(bool selected)
	{
		AddThemeStyleboxOverride("panel", selected ? _selectedStyle : _normalStyle);
	}

	public override void _GuiInput(InputEvent @event)
	{
		if (@event is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left && Character != null)
		{
			Selected?.Invoke(Character);
			AcceptEvent();
		}
		else if (@event is InputEventScreenTouch touch && touch.Pressed && Character != null)
		{
			Selected?.Invoke(Character);
			AcceptEvent();
		}
	}
}

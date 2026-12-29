using System;
using System.Linq;
using FiveASideFC.Cards;
using FiveASideFC.Characters;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Squad;

/// <summary>
/// Modal player profile overlay showing a large 48x48 pixel portrait, full 6-stat breakdown,
/// special ability, live league/season stats (Matches, Goals, Assists, Saves, Cards), and quick training.
/// </summary>
public partial class PlayerDetailModal : Control
{
	private const string RendererScenePath = "res://scenes/character_preview/CharacterRenderer.tscn";

	private PackedScene _rendererScene = null!;
	private CharacterData? _player;

	private CharacterRenderer _portraitRenderer = null!;
	private Label _nameLabel = null!;
	private Label _metaLabel = null!;
	private HBoxContainer _flagHost = null!;
	private GridContainer _attrGrid = null!;
	private Label _abilityTitle = null!;
	private Label _abilityDesc = null!;
	private GridContainer _leagueStatsGrid = null!;
	private SpinBox _jerseySpin = null!;
	private Button _saveNumBtn = null!;
	private Button _trainBtn = null!;
	private Label _trainMsg = null!;
	private bool _readOnlyMode;
	private int _overrideShirtNum;

	public override void _Ready()
	{
		_rendererScene = ResourceLoader.Load<PackedScene>(RendererScenePath);
		AnchorRight = 1f;
		AnchorBottom = 1f;
		ZIndex = 50;
		Visible = false;
		BuildLayout();
	}

	private void BuildLayout()
	{
		// Dimmed backdrop (click outside modal to close)
		var backdrop = new ColorRect
		{
			Color = new Color(0.03f, 0.04f, 0.035f, 0.78f),
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		backdrop.GuiInput += @event =>
		{
			if (@event is InputEventMouseButton mb && mb.Pressed && mb.ButtonIndex == MouseButton.Left)
				Visible = false;
		};
		AddChild(backdrop);

		var center = new CenterContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f,
			MouseFilter = MouseFilterEnum.Ignore
		};
		AddChild(center);

		var card = new PanelContainer
		{
			CustomMinimumSize = new Vector2(560, 0)
		};
		card.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 16, padH: 20, padV: 18, border: UiTheme.HairlineStrong, borderWidth: 1));
		center.AddChild(card);

		var vbox = new VBoxContainer();
		vbox.AddThemeConstantOverride("separation", 12);
		card.AddChild(vbox);

		// Header Row
		var header = new HBoxContainer();
		header.AddThemeConstantOverride("separation", 10);
		vbox.AddChild(header);

		_flagHost = new HBoxContainer();
		_flagHost.AddThemeConstantOverride("separation", 8);
		header.AddChild(_flagHost);

		_nameLabel = new Label { Text = "Player Name", SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		UiTheme.ApplyDisplayFont(_nameLabel, 30);
		_nameLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		header.AddChild(_nameLabel);

		var closeBtn = new Button { Text = "Close", CustomMinimumSize = new Vector2(84, 36) };
		UiTheme.StyleSecondaryButton(closeBtn, height: 36);
		closeBtn.Pressed += () => Visible = false;
		header.AddChild(closeBtn);

		var metaRow = new HBoxContainer();
		metaRow.AddThemeConstantOverride("separation", 10);
		vbox.AddChild(metaRow);

		_metaLabel = new Label { Text = "", SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		_metaLabel.AddThemeFontSizeOverride("font_size", 15);
		_metaLabel.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		metaRow.AddChild(_metaLabel);

		// Jersey Number Editor (#1 - #99)
		var numTag = new Label { Text = "Shirt #", SizeFlagsVertical = SizeFlags.ShrinkCenter };
		numTag.AddThemeFontSizeOverride("font_size", 14);
		numTag.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		metaRow.AddChild(numTag);

		_jerseySpin = new SpinBox
		{
			MinValue = 1,
			MaxValue = 99,
			Step = 1,
			CustomMinimumSize = new Vector2(80, 32)
		};
		metaRow.AddChild(_jerseySpin);

		_saveNumBtn = new Button { Text = "Save #", CustomMinimumSize = new Vector2(68, 32) };
		UiTheme.StyleSecondaryButton(_saveNumBtn, height: 32);
		_saveNumBtn.Pressed += () =>
		{
			if (_player == null) return;
			int n = (int)_jerseySpin.Value;
			SquadManager.Instance.SetJerseyNumber(_player.PlayerId, n, out string note);
			_trainMsg.AddThemeColorOverride("font_color", UiTheme.Positive);
			_trainMsg.Text = note;
			RefreshDisplay();
		};
		metaRow.AddChild(_saveNumBtn);

		// Body Split: Left Big 48x48 Portrait + Right Attributes & Ability
		var bodyRow = new HBoxContainer();
		bodyRow.AddThemeConstantOverride("separation", 16);
		vbox.AddChild(bodyRow);

		var portraitPanel = new PanelContainer { CustomMinimumSize = new Vector2(200, 204) };
		portraitPanel.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 12, padH: 4, padV: 4));
		bodyRow.AddChild(portraitPanel);

		var pCenter = new CenterContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ExpandFill };
		portraitPanel.AddChild(pCenter);

		var vpc = new SubViewportContainer
		{
			CustomMinimumSize = new Vector2(192, 192),
			Stretch = false,
			TextureFilter = TextureFilterEnum.Nearest
		};
		pCenter.AddChild(vpc);

		var vp = new SubViewport
		{
			Size = new Vector2I(192, 192),
			TransparentBg = true,
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		vpc.AddChild(vp);

		_portraitRenderer = _rendererScene.Instantiate<CharacterRenderer>();
		_portraitRenderer.ScaleMode = CharacterScaleMode.Card48;
		_portraitRenderer.Position = new Vector2(96, 178);
		_portraitRenderer.Scale = new Vector2(4f, 4f);
		_portraitRenderer.EnableIdleAnimation = true;
		vp.AddChild(_portraitRenderer);

		// Right Attributes + Ability
		var rightCol = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		rightCol.AddThemeConstantOverride("separation", 8);
		bodyRow.AddChild(rightCol);

		var attrHead = new Label { Text = "Attributes" };
		attrHead.AddThemeFontSizeOverride("font_size", 18);
		attrHead.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		rightCol.AddChild(attrHead);

		_attrGrid = new GridContainer { Columns = 3, SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_attrGrid.AddThemeConstantOverride("h_separation", 8);
		_attrGrid.AddThemeConstantOverride("v_separation", 6);
		rightCol.AddChild(_attrGrid);

		rightCol.AddChild(UiTheme.MakeChalkRule());

		_abilityTitle = new Label { Text = "Special Ability" };
		_abilityTitle.AddThemeFontSizeOverride("font_size", 18);
		_abilityTitle.AddThemeColorOverride("font_color", UiTheme.Accent);
		rightCol.AddChild(_abilityTitle);

		_abilityDesc = new Label { Text = "", AutowrapMode = TextServer.AutowrapMode.WordSmart };
		_abilityDesc.AddThemeFontSizeOverride("font_size", 14);
		_abilityDesc.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		rightCol.AddChild(_abilityDesc);

		vbox.AddChild(UiTheme.MakeChalkRule());

		// Live League / Season Stats Section
		var leagueHead = new Label { Text = "Live league stats" };
		leagueHead.AddThemeFontSizeOverride("font_size", 20);
		leagueHead.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		vbox.AddChild(leagueHead);

		_leagueStatsGrid = new GridContainer { Columns = 5, SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_leagueStatsGrid.AddThemeConstantOverride("h_separation", 8);
		_leagueStatsGrid.AddThemeConstantOverride("v_separation", 4);
		vbox.AddChild(_leagueStatsGrid);

		// Quick Train Button
		var footerRow = new HBoxContainer();
		footerRow.AddThemeConstantOverride("separation", 12);
		vbox.AddChild(footerRow);

		_trainBtn = new Button { Text = "Train player", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		UiTheme.StylePrimaryButton(_trainBtn, height: 42);
		_trainBtn.Pressed += OnTrainClicked;
		footerRow.AddChild(_trainBtn);

		_trainMsg = new Label { Text = "", HorizontalAlignment = HorizontalAlignment.Center };
		_trainMsg.AddThemeFontSizeOverride("font_size", 15);
		_trainMsg.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		vbox.AddChild(_trainMsg);
	}

	public void OpenForPlayer(CharacterData player)
	{
		_readOnlyMode = false;
		_player = player;
		_trainMsg.Text = "";
		RefreshDisplay();
		Visible = true;
	}

	public void OpenForMatchScout(CharacterData player, int shirtNum, bool editableHome)
	{
		_readOnlyMode = !editableHome;
		_overrideShirtNum = shirtNum;
		_player = player;
		_trainMsg.Text = editableHome ? "" : "Opposition scouting report (read-only)";
		RefreshDisplay();
		Visible = true;
	}

	private void RefreshDisplay()
	{
		if (_player == null) return;
		var mgr = CollectionManager.Instance;
		var rec = _readOnlyMode ? null : mgr.GetRecord(_player.PlayerId);

		// Reload latest level from collection only for owned home players
		CharacterData fresh = _player;
		if (!_readOnlyMode && rec != null)
		{
			fresh = new CharacterGenerator().GenerateById(_player.PlayerId);
			fresh.ApplyLevelBoost(rec.Level);
		}
		_player = fresh;

		int shirtNum = _readOnlyMode ? _overrideShirtNum : SquadManager.Instance.GetJerseyNumber(fresh);
		_jerseySpin.Editable = !_readOnlyMode;
		_saveNumBtn.Disabled = _readOnlyMode;
		_portraitRenderer.ApplyCharacter(fresh);
		_nameLabel.Text = $"#{shirtNum}  {fresh.DisplayName}";
		_jerseySpin.Value = shirtNum;
		_metaLabel.Text = $"{fresh.Position} · OVR {fresh.Overall} · {fresh.Rarity} · {fresh.Nationality} ({fresh.NationalityCode}) · Age {fresh.Age} ({fresh.GetAgeGrowthLabel()}) · Lv.{fresh.Level}";

		foreach (Node n in _flagHost.GetChildren()) n.QueueFree();
		_flagHost.AddChild(UiTheme.MakeFlagIcon(fresh.NationalityCode));

		// Attributes
		foreach (Node n in _attrGrid.GetChildren()) n.QueueFree();
		foreach (var (lbl, val) in fresh.GetDisplayStats())
		{
			var pill = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
			pill.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 8, padH: 8, padV: 6));
			var pLabel = new Label
			{
				Text = $"{lbl}  {val}",
				HorizontalAlignment = HorizontalAlignment.Center
			};
			pLabel.AddThemeFontSizeOverride("font_size", 17);
			pLabel.AddThemeColorOverride("font_color", val >= 85 ? UiTheme.TextPrimary : UiTheme.TextSecondary);
			pill.AddChild(pLabel);
			_attrGrid.AddChild(pill);
		}

		var roleInfo = PlayerRoleCatalog.GetInfo(fresh.RoleStyle);
		_abilityTitle.Text = $"{roleInfo.Name} [{roleInfo.ShortCode}]";
		_abilityTitle.AddThemeColorOverride("font_color", Color.FromHtml(roleInfo.AccentHex));
		string plusPrefix = roleInfo.Strength.StartsWith('+') ? "" : "+ ";
		_abilityDesc.Text = $"{plusPrefix}{roleInfo.Strength}\n− {roleInfo.TradeOff}";

		// Live League Stats
		foreach (Node n in _leagueStatsGrid.GetChildren()) n.QueueFree();
		AddLeagueStatTile("Matches", rec?.MatchesPlayed ?? 0);
		AddLeagueStatTile("Goals", rec?.Goals ?? 0);
		AddLeagueStatTile("Assists", rec?.Assists ?? 0);
		AddLeagueStatTile("Saves", rec?.Saves ?? 0);
		AddLeagueStatTile("Cards", rec?.YellowCards ?? 0);

		// Train Button
		if (_readOnlyMode)
		{
			_trainBtn.Disabled = true;
			_trainBtn.Text = "Opposition player (scouting)";
		}
		else if (fresh.Level >= CollectionManager.MaxPlayerLevel)
		{
			_trainBtn.Disabled = true;
			_trainBtn.Text = "Max level reached (Lv.10)";
		}
		else
		{
			var (coins, tokens) = CollectionManager.GetUpgradeCost(fresh.Level, fresh.Rarity, fresh.Age);
			bool canAfford = mgr.Coins >= coins && mgr.Tokens >= tokens;
			_trainBtn.Disabled = !canAfford;
			_trainBtn.Text = $"Train to Lv.{fresh.Level + 1} · {coins} coins, {tokens} tokens";
		}
	}

	private void AddLeagueStatTile(string title, int val)
	{
		var box = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		box.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgDeep, radius: 8, padH: 6, padV: 8));
		var v = new VBoxContainer();
		v.AddThemeConstantOverride("separation", 2);
		box.AddChild(v);

		var num = new Label { Text = val.ToString(), HorizontalAlignment = HorizontalAlignment.Center };
		UiTheme.ApplyDisplayFont(num, 26);
		num.AddThemeColorOverride("font_color", val > 0 ? UiTheme.TextPrimary : UiTheme.TextMuted);
		v.AddChild(num);

		var lbl = new Label { Text = title, HorizontalAlignment = HorizontalAlignment.Center };
		lbl.AddThemeFontSizeOverride("font_size", 14);
		lbl.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		v.AddChild(lbl);

		_leagueStatsGrid.AddChild(box);
	}

	private void OnTrainClicked()
	{
		if (_player == null) return;
		bool ok = CollectionManager.Instance.TryTrainPlayer(_player.PlayerId, out string msg);
		_trainMsg.AddThemeColorOverride("font_color", ok ? UiTheme.Positive : UiTheme.Negative);
		_trainMsg.Text = msg.TrimEnd('!', '.');
		RefreshDisplay();
	}
}

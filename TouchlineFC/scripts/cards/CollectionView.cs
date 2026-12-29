using System;
using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Characters;
using FiveASideFC.UI;
using Godot;

namespace FiveASideFC.Cards;

/// <summary>
/// Club Collection Screen: browse owned cards, filter/sort, inspect dual-scale sprites, and train players.
/// </summary>
public partial class CollectionView : Control
{
	private const string RendererScenePath = "res://scenes/character_preview/CharacterRenderer.tscn";

	private PackedScene _rendererScene = null!;

	private OptionButton _posFilter = null!;
	private OptionButton _rarityFilter = null!;
	private OptionButton _sortSelect = null!;
	private Label _countLabel = null!;
	private GridContainer _grid = null!;

	private CharacterRenderer _inspectorCard = null!;
	private CharacterRenderer _inspectorPitch = null!;
	private Label _inspectorName = null!;
	private Label _inspectorMeta = null!;
	private RichTextLabel _inspectorStats = null!;
	private Button _trainBtn = null!;
	private Label _trainFeedback = null!;

	private readonly List<CardView> _cards = new();
	private string? _selectedPlayerId;
	private bool _dirty = true;
	private const int PageSize = 6; // 3x2 crisp cards per page (tiny GPU footprint on Web/Android!)
	private int _currentPage;
	private int _totalPages = 1;
	private HBoxContainer _paginationBar = null!;
	private Button _prevPageBtn = null!;
	private Button _nextPageBtn = null!;
	private Label _pageInfoLabel = null!;
	private ScrollContainer _gridScroll = null!;

	private void AddCardToGrid(CharacterData c)
	{
		var card = new CardView();
		card.Setup(c, _rendererScene, startFaceDown: false);
		card.Clicked += OnCardClicked;
		card.SetSelected(c.PlayerId == _selectedPlayerId);
		_grid.AddChild(card);
		_cards.Add(card);
	}

	public override void _Ready()
	{
		_rendererScene = ResourceLoader.Load<PackedScene>(RendererScenePath);
		BuildLayout();
		CollectionManager.Instance.ChangedDetailed += OnCollectionChanged;
		_dirty = true;
	}

	public override void _ExitTree()
	{
		CollectionManager.Instance.ChangedDetailed -= OnCollectionChanged;
	}

	private void OnCollectionChanged(CollectionChangeKind kind)
	{
		if (kind == CollectionChangeKind.Currency)
			return; // Top HUD updates coins/tokens; album cards don't need rebuilding

		_dirty = true;
		if (IsVisibleInTree())
			RefreshCollection();
	}

	public void EnsureFresh()
	{
		if (_dirty)
			RefreshCollection();
	}

	private void BuildLayout()
	{
		var rootVBox = new VBoxContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		rootVBox.AddThemeConstantOverride("separation", 16);
		AddChild(rootVBox);

		// Filter & Sort Bar (strict 36px control height, 8px gap)
		var filterBar = new HBoxContainer();
		filterBar.AddThemeConstantOverride("separation", 8);
		rootVBox.AddChild(filterBar);

		_countLabel = new Label
		{
			Text = $"Club album · 0 / {PackManager.TotalCollectibleRoster}",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		UiTheme.ApplyDisplayFont(_countLabel, 32);
		_countLabel.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		filterBar.AddChild(_countLabel);

		_posFilter = new OptionButton { CustomMinimumSize = new Vector2(124, 36) };
		_posFilter.AddItem("All positions");
		_posFilter.AddItem("GK");
		_posFilter.AddItem("DEF");
		_posFilter.AddItem("MID");
		_posFilter.AddItem("ATT");
		UiTheme.StyleDropdown(_posFilter);
		_posFilter.ItemSelected += _ => { _currentPage = 0; RefreshCollection(); };
		filterBar.AddChild(_posFilter);

		_rarityFilter = new OptionButton { CustomMinimumSize = new Vector2(132, 36) };
		_rarityFilter.AddItem("All rarities");
		_rarityFilter.AddItem("Common");
		_rarityFilter.AddItem("Rare");
		_rarityFilter.AddItem("Epic");
		_rarityFilter.AddItem("Legendary");
		UiTheme.StyleDropdown(_rarityFilter);
		_rarityFilter.ItemSelected += _ => { _currentPage = 0; RefreshCollection(); };
		filterBar.AddChild(_rarityFilter);

		_sortSelect = new OptionButton { CustomMinimumSize = new Vector2(148, 36) };
		_sortSelect.AddItem("Sort: OVR");
		_sortSelect.AddItem("Sort: Rarity");
		_sortSelect.AddItem("Sort: Level");
		_sortSelect.AddItem("Sort: Name");
		UiTheme.StyleDropdown(_sortSelect);
		_sortSelect.ItemSelected += _ => { _currentPage = 0; RefreshCollection(); };
		filterBar.AddChild(_sortSelect);

		// Responsive Split: Side-by-side on Desktop/Web, Stacked on Mobile (< 920px)
		var bodySplit = new BoxContainer { SizeFlagsVertical = SizeFlags.ExpandFill };
		bodySplit.AddThemeConstantOverride("separation", 16);
		rootVBox.AddChild(bodySplit);
		Resized += () =>
		{
			bodySplit.Vertical = Size.X < 920f;
			_grid.Columns = Size.X < 620f ? 2 : 3;
		};

		var leftCol = new VBoxContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 1.95f
		};
		leftCol.AddThemeConstantOverride("separation", 10);
		bodySplit.AddChild(leftCol);

		_gridScroll = new ScrollContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled
		};
		leftCol.AddChild(_gridScroll);

		_grid = new GridContainer
		{
			Columns = 3,
			SizeFlagsHorizontal = SizeFlags.ExpandFill
		};
		_grid.AddThemeConstantOverride("h_separation", 12);
		_grid.AddThemeConstantOverride("v_separation", 12);
		_gridScroll.AddChild(_grid);

		// Clean Pinned Pagination Bar
		_paginationBar = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		_paginationBar.AddThemeConstantOverride("separation", 12);
		leftCol.AddChild(_paginationBar);

		_prevPageBtn = new Button { Text = "Prev", CustomMinimumSize = new Vector2(84, 34) };
		UiTheme.StyleSecondaryButton(_prevPageBtn, height: 34);
		_prevPageBtn.Pressed += () =>
		{
			if (_currentPage > 0)
			{
				_currentPage--;
				RefreshCollection();
				_gridScroll.ScrollVertical = 0;
			}
		};
		_paginationBar.AddChild(_prevPageBtn);

		_pageInfoLabel = new Label
		{
			Text = "Page 1 / 1",
			CustomMinimumSize = new Vector2(148, 0),
			HorizontalAlignment = HorizontalAlignment.Center,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		_pageInfoLabel.AddThemeFontSizeOverride("font_size", 16);
		_pageInfoLabel.AddThemeColorOverride("font_color", UiTheme.TextSecondary);
		_paginationBar.AddChild(_pageInfoLabel);

		_nextPageBtn = new Button { Text = "Next", CustomMinimumSize = new Vector2(84, 34) };
		UiTheme.StyleSecondaryButton(_nextPageBtn, height: 34);
		_nextPageBtn.Pressed += () =>
		{
			if (_currentPage < _totalPages - 1)
			{
				_currentPage++;
				RefreshCollection();
				_gridScroll.ScrollVertical = 0;
			}
		};
		_paginationBar.AddChild(_nextPageBtn);

		// Right Inspector Panel (16px radius, 16px padding, nested 8px inner frames)
		var inspector = new PanelContainer
		{
			CustomMinimumSize = new Vector2(360, 0),
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			SizeFlagsStretchRatio = 1.0f
		};
		inspector.AddThemeStyleboxOverride("panel", UiTheme.MakePanel(UiTheme.BgCard, radius: 16, padH: 16, padV: 16));
		bodySplit.AddChild(inspector);

		var ivbox = new VBoxContainer();
		ivbox.AddThemeConstantOverride("separation", 8);
		inspector.AddChild(ivbox);

		// Dual-scale centered preview row (sized cleanly so no inspector scrollbar appears on 1280x720)
		var previewRow = new HBoxContainer();
		previewRow.AddThemeConstantOverride("separation", 8);
		ivbox.AddChild(previewRow);

		var cardFrame = BuildPreviewBox("Card · 48×48", UiTheme.BgDeep, UiTheme.Hairline, 168, 164, CharacterScaleMode.Card48, out _inspectorCard);
		cardFrame.SizeFlagsHorizontal = SizeFlags.ExpandFill;
		previewRow.AddChild(cardFrame);

		var pitchFrame = BuildPreviewBox("Pitch · 24×24", UiTheme.TurfBg, UiTheme.TurfLine, 104, 164, CharacterScaleMode.Pitch24, out _inspectorPitch);
		previewRow.AddChild(pitchFrame);

		_inspectorName = new Label
		{
			Text = "No player selected",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		UiTheme.ApplyDisplayFont(_inspectorName, 28);
		_inspectorName.AddThemeColorOverride("font_color", UiTheme.TextPrimary);
		ivbox.AddChild(_inspectorName);

		_inspectorMeta = new Label
		{
			Text = "",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		_inspectorMeta.AddThemeFontSizeOverride("font_size", 16);
		_inspectorMeta.AddThemeColorOverride("font_color", UiTheme.TextMuted);
		ivbox.AddChild(_inspectorMeta);

		ivbox.AddChild(UiTheme.MakeChalkRule());

		_inspectorStats = new RichTextLabel
		{
			BbcodeEnabled = true,
			SizeFlagsVertical = SizeFlags.ExpandFill,
			ScrollActive = false
		};
		_inspectorStats.AddThemeFontSizeOverride("normal_font_size", 16);
		_inspectorStats.AddThemeColorOverride("default_color", UiTheme.TextSecondary);
		ivbox.AddChild(_inspectorStats);

		_trainBtn = new Button
		{
			Text = "Train player",
			Disabled = true
		};
		UiTheme.StylePrimaryButton(_trainBtn, height: 40);
		_trainBtn.Pressed += OnTrainPressed;
		ivbox.AddChild(_trainBtn);

		_trainFeedback = new Label
		{
			Text = "",
			HorizontalAlignment = HorizontalAlignment.Center,
			AutowrapMode = TextServer.AutowrapMode.WordSmart
		};
		_trainFeedback.AddThemeFontSizeOverride("font_size", 15);
		_trainFeedback.AddThemeColorOverride("font_color", UiTheme.Positive);
		ivbox.AddChild(_trainFeedback);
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

		var vp = new SubViewport
		{
			Size = new Vector2I(vpWidth, vpHeight),
			TransparentBg = true,
			CanvasItemDefaultTextureFilter = Viewport.DefaultCanvasItemTextureFilter.Nearest,
			RenderTargetUpdateMode = SubViewport.UpdateMode.WhenParentVisible
		};
		vpContainer.AddChild(vp);

		renderer = _rendererScene.Instantiate<CharacterRenderer>();
		renderer.ScaleMode = mode;
		renderer.Position = mode == CharacterScaleMode.Card48
			? new Vector2(vpWidth * 0.5f, vpHeight - 14f)
			: new Vector2(vpWidth * 0.5f, vpHeight * 0.72f);
		renderer.Scale = new Vector2(3.5f, 3.5f);
		renderer.EnableIdleAnimation = true;
		vp.AddChild(renderer);

		return panel;
	}

	public void RefreshCollection()
	{
		_dirty = false;
		var mgr = CollectionManager.Instance;
		var allOwned = mgr.GetOwnedCharacters();
		_countLabel.Text = $"Club album · {allOwned.Count} / {PackManager.TotalCollectibleRoster}";

		IEnumerable<CharacterData> query = allOwned;
		if (_posFilter.Selected > 0)
		{
			var pos = (PlayerPosition)(_posFilter.Selected - 1);
			query = query.Where(c => c.Position == pos);
		}
		if (_rarityFilter.Selected > 0)
		{
			var rarity = (PlayerRarity)(_rarityFilter.Selected - 1);
			query = query.Where(c => c.Rarity == rarity);
		}

		query = _sortSelect.Selected switch
		{
			0 => query.OrderByDescending(c => c.Overall).ThenByDescending(c => c.Rarity),
			1 => query.OrderByDescending(c => c.Rarity).ThenByDescending(c => c.Overall),
			2 => query.OrderByDescending(c => c.Level).ThenByDescending(c => c.Overall),
			3 => query.OrderBy(c => c.DisplayName, StringComparer.OrdinalIgnoreCase),
			_ => query.OrderByDescending(c => c.Overall)
		};

		var list = query.ToList();

		foreach (Node child in _grid.GetChildren())
			child.QueueFree();
		_cards.Clear();

		if (list.Count == 0)
		{
			_totalPages = 1;
			_currentPage = 0;
			_paginationBar.Visible = false;
			_selectedPlayerId = null;
			_inspectorName.Text = allOwned.Count == 0 ? "No players signed yet" : "No matching players";
			_inspectorMeta.Text = allOwned.Count == 0 ? "Open a pack to build your first squad" : "Clear filters to view your album";
			_inspectorStats.Text = "";
			_trainBtn.Disabled = true;
			_trainBtn.Text = "Train player";
			return;
		}

		_totalPages = Math.Max(1, (list.Count + PageSize - 1) / PageSize);
		_currentPage = Math.Clamp(_currentPage, 0, _totalPages - 1);
		int startIdx = _currentPage * PageSize;
		int endIdx = Math.Min(list.Count, startIdx + PageSize);

		var selected = list.FirstOrDefault(c => c.PlayerId == _selectedPlayerId) ?? list[startIdx];
		_selectedPlayerId = selected.PlayerId;

		for (int i = startIdx; i < endIdx; i++)
			AddCardToGrid(list[i]);

		_paginationBar.Visible = _totalPages > 1;
		_prevPageBtn.Disabled = _currentPage <= 0;
		_nextPageBtn.Disabled = _currentPage >= _totalPages - 1;
		_pageInfoLabel.Text = $"Page {_currentPage + 1} / {_totalPages}  ·  {startIdx + 1}–{endIdx} of {list.Count}";

		SelectPlayer(selected);
	}

	private void OnCardClicked(CardView card)
	{
		if (card.Character != null)
			SelectPlayer(card.Character);
	}

	private void SelectPlayer(CharacterData c)
	{
		_selectedPlayerId = c.PlayerId;
		foreach (var card in _cards)
			card.SetSelected(card.Character?.PlayerId == c.PlayerId);

		_inspectorCard.ApplyCharacter(c);
		_inspectorPitch.ApplyCharacter(c);

		_inspectorName.Text = c.DisplayName;
		_inspectorMeta.Text = $"{c.PlayerId} · {c.Position} · {c.Rarity} · {c.Nationality} ({c.NationalityCode}) · Age {c.Age} · Lv.{c.Level}";

		var rec = CollectionManager.Instance.GetRecord(c.PlayerId);
		int dupes = rec?.DuplicatesPulled ?? 0;

		string statsLine = string.Join("  ·  ", c.GetDisplayStats().Select(s => $"{s.label} {s.value}"));

		var roleInfo = Squad.PlayerRoleCatalog.GetInfo(c.RoleStyle);
		string plusPrefix = roleInfo.Strength.StartsWith('+') ? "" : "+ ";
		string patLabel = FormatSentence(c.Appearance.JerseyPatternId);
		string buildLabel = FormatSentence(c.Appearance.Build.ToString());
		_inspectorStats.Text =
			$"[color=#EEF1EF]OVR {c.Overall}[/color]  ·  Lv.{c.Level}/{CollectionManager.MaxPlayerLevel}  ·  {c.GetAgeGrowthLabel()}\n" +
			$"{statsLine}\n\n" +
			$"[color={roleInfo.AccentHex}]{roleInfo.Name} ({roleInfo.ShortCode})[/color]\n" +
			$"[color=#86EFAC]{plusPrefix}{roleInfo.Strength}[/color]\n" +
			$"[color=#FCA5A5]− {roleInfo.TradeOff}[/color]\n\n" +
			$"[color=#76807B]Duplicates {dupes} · Kit: {c.Appearance.KitName} ({patLabel}) · Build: {buildLabel}[/color]";

		if (c.Level >= CollectionManager.MaxPlayerLevel)
		{
			_trainBtn.Disabled = true;
			_trainBtn.Text = "Max level reached (Lv.10)";
			_trainFeedback.AddThemeColorOverride("font_color", UiTheme.TextMuted);
			_trainFeedback.Text = "Player is at maximum training level";
		}
		else
		{
			var (coinCost, tokenCost) = CollectionManager.GetUpgradeCost(c.Level, c.Rarity, c.Age);
			int missingCoins = Math.Max(0, coinCost - CollectionManager.Instance.Coins);
			int missingTokens = Math.Max(0, tokenCost - CollectionManager.Instance.Tokens);
			bool canAfford = missingCoins == 0 && missingTokens == 0;
			_trainBtn.Disabled = !canAfford;
			_trainBtn.Text = $"Train to Lv.{c.Level + 1} · {coinCost} coins, {tokenCost} tokens";

			if (!canAfford)
			{
				var parts = new List<string>();
				if (missingCoins > 0) parts.Add($"{missingCoins} coins");
				if (missingTokens > 0) parts.Add($"{missingTokens} tokens");
				_trainFeedback.AddThemeColorOverride("font_color", UiTheme.TextMuted);
				_trainFeedback.Text = $"Need {string.Join(" and ", parts)} more (tokens come from duplicate pulls)";
			}
			else if (_trainFeedback.Text.StartsWith("Need "))
			{
				_trainFeedback.Text = "";
			}
		}
	}

	private static string FormatSentence(string raw)
	{
		if (string.IsNullOrWhiteSpace(raw)) return string.Empty;
		string spaced = raw.Replace('_', ' ').Trim();
		return char.ToUpperInvariant(spaced[0]) + spaced[1..];
	}

	private void OnTrainPressed()
	{
		if (string.IsNullOrEmpty(_selectedPlayerId))
			return;

		bool ok = CollectionManager.Instance.TryTrainPlayer(_selectedPlayerId, out string msg);
		_trainFeedback.AddThemeColorOverride("font_color", ok ? UiTheme.Positive : UiTheme.Negative);
		_trainFeedback.Text = msg.TrimEnd('!', '.');
	}
}

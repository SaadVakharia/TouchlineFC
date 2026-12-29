using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using FiveASideFC.Characters;
using Godot;

namespace FiveASideFC.Cards;

public sealed class OwnedPlayerRecord
{
	public string PlayerId { get; set; } = string.Empty;
	public int Level { get; set; } = 1;
	public int DuplicatesPulled { get; set; }
	public string AcquiredAtUtc { get; set; } = string.Empty;

	// Live League / Season Career Stats
	public int MatchesPlayed { get; set; }
	public int Goals { get; set; }
	public int Assists { get; set; }
	public int Saves { get; set; }
	public int YellowCards { get; set; }
}

public sealed class CollectionSaveDto
{
	public int Coins { get; set; } = 1000;
	public int Tokens { get; set; } = 50;
	public List<OwnedPlayerRecord> OwnedPlayers { get; set; } = new();
}

public enum CollectionChangeKind
{
	Currency,
	Stats,
	Roster
}

/// <summary>
/// Manages owned footballers, currency (Coins & Collection Tokens), duplicate conversion,
/// OSM-style player training/upgrades, and cross-platform local persistence (user://fiveaside_save.json).
/// </summary>
public sealed class CollectionManager
{
	public const string SavePath = "user://fiveaside_save.json";
	public const int MaxPlayerLevel = 10;

	private static CollectionManager? _instance;
	public static CollectionManager Instance => _instance ??= new CollectionManager();

	public event Action? Changed;
	public event Action<CollectionChangeKind>? ChangedDetailed;

	private static readonly JsonSerializerOptions SaveJsonOpts = new() { WriteIndented = false };

	private readonly Dictionary<string, OwnedPlayerRecord> _owned = new();
	private readonly CharacterGenerator _generator = new();
	private List<CharacterData>? _ownedCache;
	private int _batchDepth;
	private bool _batchDirtySave;
	private CollectionChangeKind? _batchMaxKind;

	public int Coins { get; private set; } = 1000;
	public int Tokens { get; private set; } = 50;
	public int OwnedCount => _owned.Count;

	private CollectionManager()
	{
		Load();
		EnsureStarterSquad();
	}

	/// <summary>
	/// Grants a 12-player Common starter squad for 7v7 (1-2 GK max, randomized 3-4 per outfield line totaling 12)
	/// on a brand-new club so the manager has 2 immediately tradable slots above the 10-player minimum.
	/// </summary>
	private void EnsureStarterSquad()
	{
		if (_owned.Count > 0)
			return;

		var rng = new DeterministicRandom("STARTER-SQUAD-7V7-V1");
		int gkCount = rng.NextInt(1, 3); // 1 or 2 GK (max 2)
		int remaining = 12 - gkCount;    // 10 or 11 outfielders across DEF, MID, ATT (3-4 each)

		int defCount = 3;
		int midCount = 3;
		int attCount = 3;
		int extras = remaining - 9;      // 1 or 2 extra outfielders distributed (each capped at 4)
		var lines = new List<int> { 0, 1, 2 };
		while (extras > 0 && lines.Count > 0)
		{
			int idx = rng.NextInt(0, lines.Count);
			int line = lines[idx];
			lines.RemoveAt(idx);
			if (line == 0) defCount++;
			else if (line == 1) midCount++;
			else attCount++;
			extras--;
		}

		var needed = new List<PlayerPosition>(12);
		for (int i = 0; i < gkCount; i++) needed.Add(PlayerPosition.GK);
		for (int i = 0; i < defCount; i++) needed.Add(PlayerPosition.DEF);
		for (int i = 0; i < midCount; i++) needed.Add(PlayerPosition.MID);
		for (int i = 0; i < attCount; i++) needed.Add(PlayerPosition.ATT);

		int cursor = 1;
		foreach (var neededPos in needed)
		{
			while (cursor <= 400)
			{
				string candidateId = $"FC-{cursor:D4}";
				cursor++;
				if (_owned.ContainsKey(candidateId))
					continue;

				var c = _generator.GenerateById(candidateId);
				if (c.Rarity == PlayerRarity.Common && c.Position == neededPos)
				{
					_owned[candidateId] = new OwnedPlayerRecord
					{
						PlayerId = candidateId,
						Level = 1,
						DuplicatesPulled = 0,
						AcquiredAtUtc = DateTime.UtcNow.ToString("O")
					};
					break;
				}
			}
		}

		Save();
	}

	public static int GetDuplicateTokenValue(PlayerRarity rarity) => rarity switch
	{
		PlayerRarity.Common => 15,
		PlayerRarity.Rare => 35,
		PlayerRarity.Epic => 80,
		PlayerRarity.Legendary => 200,
		_ => 15
	};

	public static (int coinCost, int tokenCost) GetUpgradeCost(int currentLevel, PlayerRarity rarity, int age = 24)
	{
		int rarityMult = rarity switch
		{
			PlayerRarity.Common => 1,
			PlayerRarity.Rare => 2,
			PlayerRarity.Epic => 3,
			PlayerRarity.Legendary => 4,
			_ => 1
		};

		float ageMult = age <= 21 ? 0.70f : age >= 29 ? 1.25f : 1.0f;
		int coinCost = Math.Max(20, (int)Math.Round(50 * currentLevel * rarityMult * ageMult));
		int tokenCost = Math.Max(5, (int)Math.Round(10 * currentLevel * rarityMult * ageMult));
		return (coinCost, tokenCost);
	}

	public void BeginBatch() => _batchDepth++;

	public void EndBatch()
	{
		if (_batchDepth <= 0) return;
		_batchDepth--;
		if (_batchDepth == 0)
		{
			if (_batchDirtySave)
			{
				_batchDirtySave = false;
				WriteSaveFile();
			}
			if (_batchMaxKind.HasValue)
			{
				var k = _batchMaxKind.Value;
				_batchMaxKind = null;
				ChangedDetailed?.Invoke(k);
				Changed?.Invoke();
			}
		}
	}

	private void CommitChange(CollectionChangeKind kind, bool invalidateRosterCache = false)
	{
		if (invalidateRosterCache)
			_ownedCache = null;

		if (_batchDepth > 0)
		{
			_batchDirtySave = true;
			if (!_batchMaxKind.HasValue || kind > _batchMaxKind.Value)
				_batchMaxKind = kind;
			return;
		}

		WriteSaveFile();
		ChangedDetailed?.Invoke(kind);
		Changed?.Invoke();
	}

	public void RecordMatchAppearance(IEnumerable<string> playerIds)
	{
		bool dirty = false;
		foreach (var id in playerIds)
		{
			if (_owned.TryGetValue(id, out var rec))
			{
				rec.MatchesPlayed++;
				dirty = true;
			}
		}
		if (dirty) CommitChange(CollectionChangeKind.Stats);
	}

	public void RecordGoal(string scorerId, string? assisterId = null)
	{
		bool dirty = false;
		if (_owned.TryGetValue(scorerId, out var scorer)) { scorer.Goals++; dirty = true; }
		if (!string.IsNullOrEmpty(assisterId) && assisterId != scorerId && _owned.TryGetValue(assisterId, out var assister))
		{
			assister.Assists++;
			dirty = true;
		}
		if (dirty) CommitChange(CollectionChangeKind.Stats);
	}

	public void RecordSave(string gkId)
	{
		if (_owned.TryGetValue(gkId, out var rec)) { rec.Saves++; CommitChange(CollectionChangeKind.Stats); }
	}

	public void RecordYellowCard(string playerId)
	{
		if (_owned.TryGetValue(playerId, out var rec)) { rec.YellowCards++; CommitChange(CollectionChangeKind.Stats); }
	}

	public bool HasPlayer(string playerId) => _owned.ContainsKey(playerId);

	public OwnedPlayerRecord? GetRecord(string playerId) =>
		_owned.TryGetValue(playerId, out var rec) ? rec : null;

	public bool SpendCoins(int amount)
	{
		if (amount <= 0 || Coins < amount)
			return false;

		Coins -= amount;
		CommitChange(CollectionChangeKind.Currency);
		return true;
	}

	public void AddCoins(int amount)
	{
		if (amount <= 0) return;
		Coins += amount;
		CommitChange(CollectionChangeKind.Currency);
	}

	public void AddTokens(int amount)
	{
		if (amount <= 0) return;
		Tokens += amount;
		CommitChange(CollectionChangeKind.Currency);
	}

	/// <summary>
	/// Registers a pulled player. If already owned, converts into Collection Tokens.
	/// </summary>
	public (bool isDuplicate, int tokensAwarded) RegisterPull(CharacterData player)
	{
		if (_owned.TryGetValue(player.PlayerId, out var existing))
		{
			int tokens = GetDuplicateTokenValue(player.Rarity);
			existing.DuplicatesPulled++;
			Tokens += tokens;
			CommitChange(CollectionChangeKind.Currency);
			return (true, tokens);
		}

		_owned[player.PlayerId] = new OwnedPlayerRecord
		{
			PlayerId = player.PlayerId,
			Level = 1,
			DuplicatesPulled = 0,
			AcquiredAtUtc = DateTime.UtcNow.ToString("O")
		};
		CommitChange(CollectionChangeKind.Roster, invalidateRosterCache: true);
		return (false, 0);
	}

	public bool TryTrainPlayer(string playerId, out string message)
	{
		if (!_owned.TryGetValue(playerId, out var rec))
		{
			message = "Player not in collection.";
			return false;
		}

		if (rec.Level >= MaxPlayerLevel)
		{
			message = "Already at max training level (Lv.10)!";
			return false;
		}

		var data = _generator.GenerateById(playerId);
		var (coinCost, tokenCost) = GetUpgradeCost(rec.Level, data.Rarity, data.Age);

		if (Coins < coinCost || Tokens < tokenCost)
		{
			message = $"Need {coinCost} Coins & {tokenCost} Tokens to train.";
			return false;
		}

		Coins -= coinCost;
		Tokens -= tokenCost;
		rec.Level++;
		CommitChange(CollectionChangeKind.Roster, invalidateRosterCache: true);
		message = $"Trained {data.DisplayName} to Lv.{rec.Level}! (+1 all stats)";
		return true;
	}

	public List<CharacterData> GetOwnedCharacters()
	{
		if (_ownedCache != null)
			return _ownedCache;

		var list = new List<CharacterData>(_owned.Count);
		foreach (var rec in _owned.Values)
		{
			var c = _generator.GenerateById(rec.PlayerId);
			c.ApplyLevelBoost(rec.Level);
			list.Add(c);
		}
		_ownedCache = list;
		return list;
	}

	public void Save()
	{
		if (_batchDepth > 0)
		{
			_batchDirtySave = true;
			return;
		}
		WriteSaveFile();
	}

	private void WriteSaveFile()
	{
		var dto = new CollectionSaveDto
		{
			Coins = Coins,
			Tokens = Tokens,
			OwnedPlayers = _owned.Values.ToList()
		};

		string json = JsonSerializer.Serialize(dto, SaveJsonOpts);
		using var file = FileAccess.Open(SavePath, FileAccess.ModeFlags.Write);
		if (file == null)
		{
			GD.PushError($"[CollectionManager] Failed to save {SavePath}: {FileAccess.GetOpenError()}");
			return;
		}
		file.StoreString(json);
	}

	public void Load()
	{
		_owned.Clear();
		_ownedCache = null;
		if (!FileAccess.FileExists(SavePath))
			return;

		using var file = FileAccess.Open(SavePath, FileAccess.ModeFlags.Read);
		if (file == null)
			return;

		try
		{
			var dto = JsonSerializer.Deserialize<CollectionSaveDto>(file.GetAsText());
			if (dto == null) return;

			Coins = dto.Coins;
			Tokens = dto.Tokens;
			foreach (var rec in dto.OwnedPlayers)
			{
				if (!string.IsNullOrEmpty(rec.PlayerId))
					_owned[rec.PlayerId] = rec;
			}
		}
		catch (Exception ex)
		{
			GD.PushWarning($"[CollectionManager] Failed to parse save file: {ex.Message}");
		}
	}
}

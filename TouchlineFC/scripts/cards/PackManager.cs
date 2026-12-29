using System;
using System.Collections.Generic;
using FiveASideFC.Characters;

namespace FiveASideFC.Cards;

public sealed class PackDefinition
{
	public string Id { get; init; } = string.Empty;
	public string Name { get; init; } = string.Empty;
	public string Subtitle { get; init; } = string.Empty;
	public int CostCoins { get; init; }
	public int CardCount { get; init; } = 3;
	public PlayerRarity? GuaranteedMinRarity { get; init; }
	public string AccentHex { get; init; } = "#CD7F32";
	public float CommonWeight { get; init; }
	public float RareWeight { get; init; }
	public float EpicWeight { get; init; }
	public float LegendaryWeight { get; init; }
}

public sealed class PackPullResult
{
	public CharacterData Player { get; init; } = null!;
	public bool IsDuplicate { get; init; }
	public int TokensAwarded { get; init; }
}

/// <summary>
/// Manages pack definitions, rarity odds, deterministic roster indexing (FC-0001..FC-0400),
/// and pack opening results.
/// </summary>
public sealed class PackManager
{
	public const int TotalCollectibleRoster = 400;

	public static readonly IReadOnlyList<PackDefinition> Packs = new[]
	{
		new PackDefinition
		{
			Id = "bronze",
			Name = "Bronze pack",
			Subtitle = "3 cards · Standard scout odds",
			CostCoins = 100,
			CardCount = 3,
			GuaranteedMinRarity = null,
			AccentHex = "#CD7F32",
			CommonWeight = 0.72f,
			RareWeight = 0.23f,
			EpicWeight = 0.045f,
			LegendaryWeight = 0.005f
		},
		new PackDefinition
		{
			Id = "silver",
			Name = "Silver pack",
			Subtitle = "3 cards · 1 guaranteed Rare+",
			CostCoins = 250,
			CardCount = 3,
			GuaranteedMinRarity = PlayerRarity.Rare,
			AccentHex = "#94A3B8",
			CommonWeight = 0.40f,
			RareWeight = 0.42f,
			EpicWeight = 0.15f,
			LegendaryWeight = 0.03f
		},
		new PackDefinition
		{
			Id = "gold",
			Name = "Gold pack",
			Subtitle = "3 cards · 1 guaranteed Epic+",
			CostCoins = 500,
			CardCount = 3,
			GuaranteedMinRarity = PlayerRarity.Epic,
			AccentHex = "#F59E0B",
			CommonWeight = 0.15f,
			RareWeight = 0.40f,
			EpicWeight = 0.33f,
			LegendaryWeight = 0.12f
		}
	};

	private static readonly Dictionary<string, Dictionary<PlayerRarity, List<string>>> _rosterCache = new();
	private readonly CharacterGenerator _generator = new();
	private readonly Dictionary<PlayerRarity, List<string>> _idsByRarity;
	private readonly Random _rng = new();

	public string LeagueId { get; }

	public PackManager(string leagueId = "L1")
	{
		LeagueId = string.IsNullOrWhiteSpace(leagueId) ? "L1" : leagueId.Trim();
		if (!_rosterCache.TryGetValue(LeagueId, out var cached))
		{
			cached = BuildRosterIndex(LeagueId, _generator);
			_rosterCache[LeagueId] = cached;
		}
		_idsByRarity = cached;
	}

	private static Dictionary<PlayerRarity, List<string>> BuildRosterIndex(string leagueId, CharacterGenerator generator)
	{
		var map = new Dictionary<PlayerRarity, List<string>>();
		foreach (PlayerRarity r in Enum.GetValues<PlayerRarity>())
			map[r] = new List<string>();

		// Deterministic league-scoped album: each league generates its own unique 400-player roster
		for (int i = 1; i <= TotalCollectibleRoster; i++)
		{
			string id = leagueId == "L1" ? $"FC-{i:D4}" : $"{leagueId}-FC-{i:D4}";
			var c = generator.GenerateById(id);
			map[c.Rarity].Add(id);
		}
		return map;
	}

	public bool TryOpenPack(PackDefinition pack, out List<PackPullResult> results, out string error)
	{
		results = new List<PackPullResult>();
		error = string.Empty;

		var collection = CollectionManager.Instance;
		if (collection.Coins < pack.CostCoins)
		{
			error = $"Not enough coins! Need {pack.CostCoins} Coins.";
			return false;
		}

		collection.BeginBatch();
		try
		{
			collection.SpendCoins(pack.CostCoins);

			for (int i = 0; i < pack.CardCount; i++)
			{
				PlayerRarity rolled = RollRarity(pack);
				if (i == pack.CardCount - 1 && pack.GuaranteedMinRarity.HasValue && rolled < pack.GuaranteedMinRarity.Value)
					rolled = pack.GuaranteedMinRarity.Value;

				string playerId = PickRandomIdForRarity(rolled);
				var character = _generator.GenerateById(playerId);
				var (isDuplicate, tokens) = collection.RegisterPull(character);

				// If owned already, display their current trained level
				var rec = collection.GetRecord(playerId);
				if (rec != null)
					character.ApplyLevelBoost(rec.Level);

				results.Add(new PackPullResult
				{
					Player = character,
					IsDuplicate = isDuplicate,
					TokensAwarded = tokens
				});
			}
		}
		finally
		{
			collection.EndBatch();
		}

		return true;
	}

	private PlayerRarity RollRarity(PackDefinition pack)
	{
		float roll = (float)_rng.NextDouble();
		if (roll < pack.CommonWeight) return PlayerRarity.Common;
		roll -= pack.CommonWeight;
		if (roll < pack.RareWeight) return PlayerRarity.Rare;
		roll -= pack.RareWeight;
		if (roll < pack.EpicWeight) return PlayerRarity.Epic;
		return PlayerRarity.Legendary;
	}

	private string PickRandomIdForRarity(PlayerRarity rarity)
	{
		var bucket = _idsByRarity[rarity];
		if (bucket.Count == 0)
			return $"FC-{_rng.Next(1, TotalCollectibleRoster + 1):D4}";

		return bucket[_rng.Next(bucket.Count)];
	}
}

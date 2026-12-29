using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;
using Godot;

namespace FiveASideFC.Characters;

public sealed class ComponentEntry
{
	[JsonPropertyName("id")] public string Id { get; set; } = string.Empty;
	[JsonPropertyName("texture")] public string Texture { get; set; } = string.Empty;
	[JsonPropertyName("backTexture")] public string? BackTexture { get; set; }
	[JsonPropertyName("pitchTexture")] public string? PitchTexture { get; set; }
	[JsonPropertyName("minRarity")] public string MinRarity { get; set; } = "Common";
	[JsonPropertyName("tags")] public List<string> Tags { get; set; } = new();

	public PlayerRarity ParsedMinRarity =>
		Enum.TryParse<PlayerRarity>(MinRarity, true, out var r) ? r : PlayerRarity.Common;

	public bool HasTag(string tag) => Tags != null && Tags.Contains(tag);
}

public sealed class KitPaletteEntry
{
	[JsonPropertyName("name")] public string Name { get; set; } = string.Empty;
	[JsonPropertyName("primary")] public string Primary { get; set; } = "#2563EB";
	[JsonPropertyName("secondary")] public string Secondary { get; set; } = "#FFFFFF";
	[JsonPropertyName("shorts")] public string Shorts { get; set; } = "#0F172A";
	[JsonPropertyName("socks")] public string Socks { get; set; } = "#2563EB";
}

public sealed class ComponentCategories
{
	[JsonPropertyName("faces")] public List<ComponentEntry> Faces { get; set; } = new();
	[JsonPropertyName("eyes")] public List<ComponentEntry> Eyes { get; set; } = new();
	[JsonPropertyName("eyebrows")] public List<ComponentEntry> Eyebrows { get; set; } = new();
	[JsonPropertyName("noses")] public List<ComponentEntry> Noses { get; set; } = new();
	[JsonPropertyName("mouths")] public List<ComponentEntry> Mouths { get; set; } = new();
	[JsonPropertyName("hairstyles")] public List<ComponentEntry> Hairstyles { get; set; } = new();
	[JsonPropertyName("facialHair")] public List<ComponentEntry> FacialHair { get; set; } = new();
	[JsonPropertyName("jerseyPatterns")] public List<ComponentEntry> JerseyPatterns { get; set; } = new();
	[JsonPropertyName("collars")] public List<ComponentEntry> Collars { get; set; } = new();
	[JsonPropertyName("sleeves")] public List<ComponentEntry> Sleeves { get; set; } = new();
	[JsonPropertyName("shorts")] public List<ComponentEntry> Shorts { get; set; } = new();
	[JsonPropertyName("socks")] public List<ComponentEntry> Socks { get; set; } = new();
	[JsonPropertyName("boots")] public List<ComponentEntry> Boots { get; set; } = new();
	[JsonPropertyName("accessories")] public List<ComponentEntry> Accessories { get; set; } = new();
}

public sealed class ComponentLibraryData
{
	[JsonPropertyName("skinTones")] public List<string> SkinTones { get; set; } = new();
	[JsonPropertyName("hairColors")] public List<string> HairColors { get; set; } = new();
	[JsonPropertyName("commonHairColorCount")] public int CommonHairColorCount { get; set; } = 7;
	[JsonPropertyName("kitPalettes")] public List<KitPaletteEntry> KitPalettes { get; set; } = new();
	[JsonPropertyName("gkKitPalettes")] public List<KitPaletteEntry> GkKitPalettes { get; set; } = new();
	[JsonPropertyName("bootColors")] public List<string> BootColors { get; set; } = new();
	[JsonPropertyName("accessoryColors")] public List<string> AccessoryColors { get; set; } = new();
	[JsonPropertyName("components")] public ComponentCategories Components { get; set; } = new();
	[JsonPropertyName("fictionalFirstNames")] public List<string> FictionalFirstNames { get; set; } = new();
	[JsonPropertyName("fictionalLastNames")] public List<string> FictionalLastNames { get; set; } = new();
	[JsonPropertyName("fictionalNations")] public List<string> FictionalNations { get; set; } = new();
}

public sealed class NationNameBank
{
	[JsonPropertyName("name")] public string Name { get; set; } = string.Empty;
	[JsonPropertyName("code")] public string Code { get; set; } = string.Empty;
	[JsonPropertyName("talentTier")] public int TalentTier { get; set; } = 3;
	[JsonPropertyName("firstNames")] public List<string> FirstNames { get; set; } = new();
	[JsonPropertyName("lastNames")] public List<string> LastNames { get; set; } = new();
}

public sealed class NameLibraryData
{
	[JsonPropertyName("tierRarityMultipliers")]
	public Dictionary<string, Dictionary<string, float>> TierRarityMultipliers { get; set; } = new();

	[JsonPropertyName("nations")]
	public List<NationNameBank> Nations { get; set; } = new();
}

/// <summary>
/// Data-driven catalog and texture cache for all reusable character components and name banks.
/// Adding new hairstyles, faces, kits, nations, or names only requires editing JSON + adding assets.
/// </summary>
public sealed class CharacterComponentLibrary
{
	public const string DefaultLibraryPath = "res://data/character_components/component_library.json";
	public const string DefaultNamesPath = "res://data/character_components/names.json";

	private static CharacterComponentLibrary? _instance;
	public static CharacterComponentLibrary Instance => _instance ??= Load(DefaultLibraryPath, DefaultNamesPath);

	public ComponentLibraryData Data { get; }
	public NameLibraryData Names { get; }
	private readonly Dictionary<string, Texture2D?> _textureCache = new();

	private CharacterComponentLibrary(ComponentLibraryData data, NameLibraryData names)
	{
		Data = data;
		Names = names;
	}

	public static CharacterComponentLibrary Load(string resourcePath, string namesPath = DefaultNamesPath)
	{
		ComponentLibraryData data;
		using (var file = FileAccess.Open(resourcePath, FileAccess.ModeFlags.Read))
		{
			if (file == null)
			{
				GD.PushError($"[CharacterComponentLibrary] Failed to open {resourcePath}: {FileAccess.GetOpenError()}");
				data = new ComponentLibraryData();
			}
			else
			{
				data = JsonSerializer.Deserialize<ComponentLibraryData>(file.GetAsText()) ?? new ComponentLibraryData();
			}
		}

		NameLibraryData names;
		using (var nfile = FileAccess.Open(namesPath, FileAccess.ModeFlags.Read))
		{
			if (nfile == null)
			{
				GD.PushWarning($"[CharacterComponentLibrary] Failed to open {namesPath}: {FileAccess.GetOpenError()}");
				names = new NameLibraryData();
			}
			else
			{
				names = JsonSerializer.Deserialize<NameLibraryData>(nfile.GetAsText()) ?? new NameLibraryData();
			}
		}

		return new CharacterComponentLibrary(data, names);
	}

	public Texture2D? GetTexture(string? resourcePath)
	{
		if (string.IsNullOrEmpty(resourcePath))
			return null;

		if (_textureCache.TryGetValue(resourcePath, out var cached))
			return cached;

		var tex = ResourceLoader.Load<Texture2D>(resourcePath);
		if (tex == null)
			GD.PushWarning($"[CharacterComponentLibrary] Missing texture: {resourcePath}");

		_textureCache[resourcePath] = tex;
		return tex;
	}

	public Texture2D? GetFlagTexture(string? nationCode)
	{
		if (string.IsNullOrWhiteSpace(nationCode))
			return null;

		return GetTexture($"res://assets/flags/{nationCode.Trim().ToUpperInvariant()}.png");
	}

	public ComponentEntry? FindById(IReadOnlyList<ComponentEntry> list, string id)
	{
		for (int i = 0; i < list.Count; i++)
		{
			if (list[i].Id == id)
				return list[i];
		}
		return list.Count > 0 ? list[0] : null;
	}

	public List<ComponentEntry> FilterByRarity(IReadOnlyList<ComponentEntry> list, PlayerRarity rarity)
	{
		var filtered = list.Where(e => e.ParsedMinRarity <= rarity).ToList();
		return filtered.Count > 0 ? filtered : list.ToList();
	}

	/// <summary>
	/// Picks a nation deterministically using data-driven talentTier × rarity weights.
	/// Football powerhouses (Tier 1) dominate Epic/Legendary odds, while emerging nations
	/// (Tier 4, e.g. India) produce rare ~1-in-1000 Legendary wonderkids.
	/// </summary>
	public NationNameBank PickWeightedNation(DeterministicRandom rng, PlayerRarity rarity)
	{
		var nations = Names.Nations;
		string rarityKey = rarity.ToString();

		float totalWeight = 0f;
		var weights = new float[nations.Count];
		for (int i = 0; i < nations.Count; i++)
		{
			float w = GetNationWeight(nations[i].TalentTier, rarityKey);
			weights[i] = w;
			totalWeight += w;
		}

		float roll = rng.NextFloat() * totalWeight;
		float acc = 0f;
		for (int i = 0; i < nations.Count; i++)
		{
			acc += weights[i];
			if (roll <= acc)
				return nations[i];
		}
		return nations[^1];
	}

	private float GetNationWeight(int tier, string rarityKey)
	{
		string tierKey = tier.ToString();
		if (Names.TierRarityMultipliers.TryGetValue(tierKey, out var rarityMap) &&
			rarityMap.TryGetValue(rarityKey, out float w))
		{
			return w;
		}
		return 1.0f;
	}
}

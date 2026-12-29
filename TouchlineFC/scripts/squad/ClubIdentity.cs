using System;
using System.Text.Json;
using FiveASideFC.Characters;
using Godot;

namespace FiveASideFC.Squad;

public enum BadgeShape
{
	Shield,
	Circle,
	Diamond,
	Crest,
	Banner,
	Hex
}

public enum BadgeEmblem
{
	Star,
	Ball,
	Crown,
	Bolt,
	Stripes,
	Chevron
}

public sealed class ClubIdentityData
{
	public string ClubName { get; set; } = "Touchline FC";

	// Badge / Crest
	public BadgeShape BadgeShape { get; set; } = BadgeShape.Shield;
	public BadgeEmblem BadgeEmblem { get; set; } = BadgeEmblem.Star;
	public string BadgePrimaryHex { get; set; } = "#1FA968";
	public string BadgeSecondaryHex { get; set; } = "#F8FAFC";

	// Outfield Team Kit (applied uniformly to ALL home outfielders on Matchday!)
	public string KitPrimaryHex { get; set; } = "#1FA968";
	public string KitSecondaryHex { get; set; } = "#F8FAFC";
	public string KitPatternId { get; set; } = "stripes";
	public string ShortsHex { get; set; } = "#0F291E";
	public string SocksHex { get; set; } = "#1FA968";

	// Goalkeeper Kit
	public string GkPrimaryHex { get; set; } = "#F2B738";
	public string GkSecondaryHex { get; set; } = "#181A2E";
	public string GkShortsHex { get; set; } = "#1E293B";
	public string GkSocksHex { get; set; } = "#F2B738";
}

/// <summary>
/// Persistent Club Identity manager (user://fiveaside_club.json):
/// Stores club name, custom badge/crest, and uniform Home & GK jersey kits (colors + patterns).
/// </summary>
public sealed class ClubIdentity
{
	public const string SavePath = "user://fiveaside_club.json";

	public static readonly string[] KitPalette =
	{
		"#1FA968", "#0EA5E9", "#2563EB", "#6366F1",
		"#9333EA", "#E1424A", "#F97316", "#F2B738",
		"#F8FAFC", "#64748B", "#1E293B", "#0F291E"
	};

	public static readonly (string id, string label)[] KitPatterns =
	{
		("solid", "Solid"),
		("stripes", "Stripes"),
		("hoops", "Hoops"),
		("chest_band", "Band"),
		("halves", "Halves"),
		("sash", "Sash"),
		("chevron", "Chevron")
	};

	private static ClubIdentity? _instance;
	public static ClubIdentity Instance => _instance ??= new ClubIdentity();

	public event Action? Changed;

	public ClubIdentityData Data { get; private set; } = new();

	private ClubIdentity()
	{
		Load();
	}

	public void UpdateAndSave(ClubIdentityData updated)
	{
		updated.ClubName = string.IsNullOrWhiteSpace(updated.ClubName)
			? "Touchline FC"
			: updated.ClubName.Trim();
		if (updated.ClubName.Length > 20)
			updated.ClubName = updated.ClubName[..20];
		Data = updated;
		Save();
		Changed?.Invoke();
	}

	/// <summary>
	/// Applies the club's uniform kit (colors, shorts, socks, AND jersey pattern)
	/// so every player on the pitch wears the exact same matching kit.
	/// </summary>
	public AppearanceConfig ApplyHomeKit(AppearanceConfig src, bool isGk)
	{
		var kit = AppearanceConfig.FromDto(src.ToDto());
		kit.JerseyPatternId = isGk ? "solid" : Data.KitPatternId;
		kit.CollarId = "crew";
		if (isGk)
		{
			kit.JerseyPrimaryHex = Data.GkPrimaryHex;
			kit.JerseySecondaryHex = Data.GkSecondaryHex;
			kit.ShortsColorHex = Data.GkShortsHex;
			kit.SocksColorHex = Data.GkSocksHex;
		}
		else
		{
			kit.JerseyPrimaryHex = Data.KitPrimaryHex;
			kit.JerseySecondaryHex = Data.KitSecondaryHex;
			kit.ShortsColorHex = Data.ShortsHex;
			kit.SocksColorHex = Data.SocksHex;
		}
		return kit;
	}

	/// <summary>
	/// Builds a uniform rival Away kit (auto-avoids clashing with the player's Home primary color).
	/// </summary>
	public AppearanceConfig ApplyAwayKit(AppearanceConfig src, bool isGk, string awayPrimaryHex = "#E1424A", string awayPattern = "solid")
	{
		var kit = AppearanceConfig.FromDto(src.ToDto());
		Color homeCol = Color.FromHtml(Data.KitPrimaryHex);
		Color awayCol = Color.FromHtml(awayPrimaryHex);
		// Auto-clash guard: if Away looks too close to Home, flip Away to classic Royal Blue or White!
		float colorDist = MathF.Abs(homeCol.R - awayCol.R) + MathF.Abs(homeCol.G - awayCol.G) + MathF.Abs(homeCol.B - awayCol.B);
		if (!isGk && colorDist < 0.55f)
			awayPrimaryHex = homeCol.Luminance > 0.55f ? "#1E293B" : "#F8FAFC";

		string awaySecHex = Color.FromHtml(awayPrimaryHex).Luminance > 0.65f ? "#181A2E" : "#F8FAFC";

		kit.JerseyPatternId = isGk ? "solid" : awayPattern;
		kit.CollarId = "crew";
		if (isGk)
		{
			kit.JerseyPrimaryHex = "#22D3EE";
			kit.JerseySecondaryHex = "#0F172A";
			kit.ShortsColorHex = "#0F172A";
			kit.SocksColorHex = "#22D3EE";
		}
		else
		{
			kit.JerseyPrimaryHex = awayPrimaryHex;
			kit.JerseySecondaryHex = awaySecHex;
			kit.ShortsColorHex = awayPrimaryHex == "#F8FAFC" ? "#1E293B" : "#2D1216";
			kit.SocksColorHex = awayPrimaryHex;
		}
		return kit;
	}

	public void Save()
	{
		string json = JsonSerializer.Serialize(Data);
		using var file = FileAccess.Open(SavePath, FileAccess.ModeFlags.Write);
		if (file != null)
			file.StoreString(json);
	}

	public void Load()
	{
		if (!FileAccess.FileExists(SavePath))
			return;
		using var file = FileAccess.Open(SavePath, FileAccess.ModeFlags.Read);
		if (file == null)
			return;
		try
		{
			var parsed = JsonSerializer.Deserialize<ClubIdentityData>(file.GetAsText());
			if (parsed != null)
				Data = parsed;
		}
		catch (Exception ex)
		{
			GD.PushWarning($"[ClubIdentity] Failed to load club identity: {ex.Message}");
		}
	}
}

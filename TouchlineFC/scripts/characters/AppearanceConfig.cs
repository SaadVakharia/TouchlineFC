using System.Text.Json;
using Godot;

namespace FiveASideFC.Characters;

/// <summary>
/// Serializable appearance configuration for a single footballer.
/// Stores only lightweight component IDs, colors, and proportions—never image data.
/// </summary>
[GlobalClass]
public partial class AppearanceConfig : Resource
{
	[Export] public string SkinToneHex { get; set; } = "#E5AC80";
	[Export] public string FaceId { get; set; } = "oval";
	[Export] public string EyesId { get; set; } = "cheerful";
	[Export] public string EyebrowsId { get; set; } = "natural";
	[Export] public string NoseId { get; set; } = "classic";
	[Export] public string MouthId { get; set; } = "smile";

	[Export] public string HairId { get; set; } = "short_crop";
	[Export] public string HairColorHex { get; set; } = "#3B2A20";
	[Export] public string FacialHairId { get; set; } = "none";

	[Export] public BodyBuild Build { get; set; } = BodyBuild.Athletic;
	[Export] public float HeightScale { get; set; } = 1.0f;
	[Export] public float ShoulderScale { get; set; } = 1.0f;

	[Export] public string KitName { get; set; } = "Cobalt Strike";
	[Export] public string JerseyPatternId { get; set; } = "stripes";
	[Export] public string JerseyPrimaryHex { get; set; } = "#2563EB";
	[Export] public string JerseySecondaryHex { get; set; } = "#FFFFFF";
	[Export] public string CollarId { get; set; } = "crew";
	[Export] public string SleevesId { get; set; } = "short";

	[Export] public string ShortsId { get; set; } = "classic";
	[Export] public string ShortsColorHex { get; set; } = "#0F172A";
	[Export] public string SocksId { get; set; } = "high";
	[Export] public string SocksColorHex { get; set; } = "#2563EB";
	[Export] public string BootsId { get; set; } = "classic";
	[Export] public string BootsColorHex { get; set; } = "#1E293B";

	[Export] public string AccessoryId { get; set; } = "none";
	[Export] public string AccessoryColorHex { get; set; } = "#FFFFFF";

	public AppearanceDto ToDto() => new()
	{
		SkinToneHex = SkinToneHex,
		FaceId = FaceId,
		EyesId = EyesId,
		EyebrowsId = EyebrowsId,
		NoseId = NoseId,
		MouthId = MouthId,
		HairId = HairId,
		HairColorHex = HairColorHex,
		FacialHairId = FacialHairId,
		Build = Build.ToString(),
		HeightScale = HeightScale,
		ShoulderScale = ShoulderScale,
		KitName = KitName,
		JerseyPatternId = JerseyPatternId,
		JerseyPrimaryHex = JerseyPrimaryHex,
		JerseySecondaryHex = JerseySecondaryHex,
		CollarId = CollarId,
		SleevesId = SleevesId,
		ShortsId = ShortsId,
		ShortsColorHex = ShortsColorHex,
		SocksId = SocksId,
		SocksColorHex = SocksColorHex,
		BootsId = BootsId,
		BootsColorHex = BootsColorHex,
		AccessoryId = AccessoryId,
		AccessoryColorHex = AccessoryColorHex
	};

	public string ToJson(bool indented = true)
	{
		return JsonSerializer.Serialize(ToDto(), new JsonSerializerOptions { WriteIndented = indented });
	}

	public static AppearanceConfig FromJson(string json)
	{
		var dto = JsonSerializer.Deserialize<AppearanceDto>(json) ?? new AppearanceDto();
		return FromDto(dto);
	}

	public static AppearanceConfig FromDto(AppearanceDto dto)
	{
		System.Enum.TryParse<BodyBuild>(dto.Build, out var build);
		return new AppearanceConfig
		{
			SkinToneHex = dto.SkinToneHex,
			FaceId = dto.FaceId,
			EyesId = dto.EyesId,
			EyebrowsId = dto.EyebrowsId,
			NoseId = dto.NoseId,
			MouthId = dto.MouthId,
			HairId = dto.HairId,
			HairColorHex = dto.HairColorHex,
			FacialHairId = dto.FacialHairId,
			Build = build,
			HeightScale = dto.HeightScale,
			ShoulderScale = dto.ShoulderScale,
			KitName = dto.KitName,
			JerseyPatternId = dto.JerseyPatternId,
			JerseyPrimaryHex = dto.JerseyPrimaryHex,
			JerseySecondaryHex = dto.JerseySecondaryHex,
			CollarId = dto.CollarId,
			SleevesId = dto.SleevesId,
			ShortsId = dto.ShortsId,
			ShortsColorHex = dto.ShortsColorHex,
			SocksId = dto.SocksId,
			SocksColorHex = dto.SocksColorHex,
			BootsId = dto.BootsId,
			BootsColorHex = dto.BootsColorHex,
			AccessoryId = dto.AccessoryId,
			AccessoryColorHex = dto.AccessoryColorHex
		};
	}
}

public sealed class AppearanceDto
{
	public string SkinToneHex { get; set; } = "#E5AC80";
	public string FaceId { get; set; } = "oval";
	public string EyesId { get; set; } = "cheerful";
	public string EyebrowsId { get; set; } = "natural";
	public string NoseId { get; set; } = "classic";
	public string MouthId { get; set; } = "smile";
	public string HairId { get; set; } = "short_crop";
	public string HairColorHex { get; set; } = "#3B2A20";
	public string FacialHairId { get; set; } = "none";
	public string Build { get; set; } = "Athletic";
	public float HeightScale { get; set; } = 1.0f;
	public float ShoulderScale { get; set; } = 1.0f;
	public string KitName { get; set; } = "Cobalt Strike";
	public string JerseyPatternId { get; set; } = "stripes";
	public string JerseyPrimaryHex { get; set; } = "#2563EB";
	public string JerseySecondaryHex { get; set; } = "#FFFFFF";
	public string CollarId { get; set; } = "crew";
	public string SleevesId { get; set; } = "short";
	public string ShortsId { get; set; } = "classic";
	public string ShortsColorHex { get; set; } = "#0F172A";
	public string SocksId { get; set; } = "high";
	public string SocksColorHex { get; set; } = "#2563EB";
	public string BootsId { get; set; } = "classic";
	public string BootsColorHex { get; set; } = "#1E293B";
	public string AccessoryId { get; set; } = "none";
	public string AccessoryColorHex { get; set; } = "#FFFFFF";
}

using FiveASideFC.Squad;
using Godot;

namespace FiveASideFC.Characters;

/// <summary>
/// Full data record for a generated footballer (reusable across preview, cards, squad, and match).
/// </summary>
[GlobalClass]
public partial class CharacterData : Resource
{
	[Export] public string PlayerId { get; set; } = "PLR-0001";
	[Export] public ulong Seed { get; set; }
	[Export] public string DisplayName { get; set; } = "Gabriel Silva";
	[Export] public string Nationality { get; set; } = "Brazil";
	[Export] public string NationalityCode { get; set; } = "BRA";
	[Export] public PlayerPosition Position { get; set; } = PlayerPosition.MID;
	[Export] public PlayerRarity Rarity { get; set; } = PlayerRarity.Common;
	[Export] public int Age { get; set; } = 22;

	[Export] public int Overall { get; set; } = 70;
	// Outfield: PAC / SHO / PAS / DRI / DEF / PHY
	// Goalkeeper: DIV / HAN / KIC / REF / SPD / POS (mapped to the same 6 slots for clean serialization)
	[Export] public int Pace { get; set; } = 70;
	[Export] public int Shooting { get; set; } = 68;
	[Export] public int Passing { get; set; } = 72;
	[Export] public int Dribbling { get; set; } = 71;
	[Export] public int Defending { get; set; } = 62;
	[Export] public int Physical { get; set; } = 67;
	[Export] public int Level { get; set; } = 1;
	/// <summary>
	/// Permanent, non-changeable play style assigned when the player card is generated (replaces Special Ability).
	/// </summary>
	public PlayerRoleStyle RoleStyle { get; set; } = PlayerRoleStyle.BoxToBox;

	[Export] public AppearanceConfig Appearance { get; set; } = new();

	// Goalkeeper-friendly aliases (FIFA-style DIV, HAN, KIC, REF, SPD, POS)
	public int Diving => Pace;
	public int Handling => Shooting;
	public int Kicking => Passing;
	public int Reflexes => Dribbling;
	public int GkSpeed => Defending;
	public int Positioning => Physical;

	/// <summary>
	/// OSM-style growth curve: young prospects (17-21) train 30% cheaper, veterans (29-34) cost 25% more.
	/// </summary>
	public float GetTrainingCostMultiplier() => Age <= 21 ? 0.70f : Age >= 29 ? 1.25f : 1.0f;

	public string GetAgeGrowthLabel() => Age <= 21
		? "Prospect (-30% train cost)"
		: Age >= 29
			? "Veteran (+25% train cost)"
			: "Prime";

	public (string label, int value)[] GetDisplayStats()
	{
		if (Position == PlayerPosition.GK)
		{
			return new[]
			{
				("DIV", Diving),
				("HAN", Handling),
				("KIC", Kicking),
				("REF", Reflexes),
				("SPD", GkSpeed),
				("POS", Positioning)
			};
		}

		return new[]
		{
			("PAC", Pace),
			("SHO", Shooting),
			("PAS", Passing),
			("DRI", Dribbling),
			("DEF", Defending),
			("PHY", Physical)
		};
	}

	public void RecalculateOverall()
	{
		float weighted = Position switch
		{
			PlayerPosition.GK =>
				Diving * 0.22f + Handling * 0.20f + Kicking * 0.10f +
				Reflexes * 0.24f + GkSpeed * 0.04f + Positioning * 0.20f,
			PlayerPosition.DEF =>
				Pace * 0.14f + Shooting * 0.04f + Passing * 0.14f +
				Dribbling * 0.10f + Defending * 0.34f + Physical * 0.24f,
			PlayerPosition.MID =>
				Pace * 0.14f + Shooting * 0.12f + Passing * 0.28f +
				Dribbling * 0.24f + Defending * 0.12f + Physical * 0.10f,
			PlayerPosition.ATT =>
				Pace * 0.22f + Shooting * 0.30f + Passing * 0.12f +
				Dribbling * 0.24f + Defending * 0.02f + Physical * 0.10f,
			_ => (Pace + Shooting + Passing + Dribbling + Defending + Physical) / 6f
		};

		Overall = System.Math.Clamp((int)System.Math.Round(weighted), 40, 99);
	}

	public void ApplyLevelBoost(int level)
	{
		int clamped = System.Math.Clamp(level, 1, 10);
		int delta = clamped - Level;
		if (delta == 0)
			return;

		Level = clamped;
		Pace = System.Math.Clamp(Pace + delta, 40, 99);
		Shooting = System.Math.Clamp(Shooting + delta, 40, 99);
		Passing = System.Math.Clamp(Passing + delta, 40, 99);
		Dribbling = System.Math.Clamp(Dribbling + delta, 40, 99);
		Defending = System.Math.Clamp(Defending + delta, 40, 99);
		Physical = System.Math.Clamp(Physical + delta, 40, 99);
		RecalculateOverall();
	}
}

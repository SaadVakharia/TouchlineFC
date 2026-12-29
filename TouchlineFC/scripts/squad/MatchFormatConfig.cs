using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Characters;
using Godot;

namespace FiveASideFC.Squad;

public enum MatchFormat
{
	SevenASide = 7
}

public sealed class FormationSlot
{
	public string Label { get; init; } = string.Empty;
	public PlayerPosition Position { get; init; }
	/// <summary>Normalized vertical pitch position for Squad UI: X in [0..1] left-to-right, Y in [0..1] top (attack) to bottom (own goal).</summary>
	public Vector2 NormalizedPos { get; init; }
}

public sealed class FormationDefinition
{
	public string Id { get; init; } = string.Empty;
	public string Name { get; init; } = string.Empty;
	public FormationSlot[] Slots { get; init; } = System.Array.Empty<FormationSlot>();
}

/// <summary>
/// 7v7 formation library and squad limits for Touchline FC (min 10, max 20, 12-player starter squad).
/// </summary>
public static class MatchFormatConfig
{
	public const int StarterCount = 7;
	public const int MinSquadSize = 10;
	public const int MaxSquadSize = 20;
	public const int InitialStarterSquadSize = 12;

	public static (int minSquad, int maxSquad, int starterSquad) GetSquadLimits(MatchFormat _ = MatchFormat.SevenASide) =>
		(MinSquadSize, MaxSquadSize, InitialStarterSquadSize);

	public static readonly IReadOnlyList<FormationDefinition> AllFormations = new[]
	{
		new FormationDefinition
		{
			Id = "7_231", Name = "2-3-1 Control",
			Slots = new[]
			{
				S("GK",  PlayerPosition.GK,  0.50f, 0.89f),
				S("LD",  PlayerPosition.DEF, 0.30f, 0.70f),
				S("RD",  PlayerPosition.DEF, 0.70f, 0.70f),
				S("LM",  PlayerPosition.MID, 0.17f, 0.46f),
				S("CM",  PlayerPosition.MID, 0.50f, 0.49f),
				S("RM",  PlayerPosition.MID, 0.83f, 0.46f),
				S("ST",  PlayerPosition.ATT, 0.50f, 0.20f)
			}
		},
		new FormationDefinition
		{
			Id = "7_321", Name = "3-2-1 Christmas Tree",
			Slots = new[]
			{
				S("GK",  PlayerPosition.GK,  0.50f, 0.89f),
				S("LD",  PlayerPosition.DEF, 0.19f, 0.70f),
				S("CD",  PlayerPosition.DEF, 0.50f, 0.72f),
				S("RD",  PlayerPosition.DEF, 0.81f, 0.70f),
				S("LCM", PlayerPosition.MID, 0.33f, 0.46f),
				S("RCM", PlayerPosition.MID, 0.67f, 0.46f),
				S("ST",  PlayerPosition.ATT, 0.50f, 0.20f)
			}
		},
		new FormationDefinition
		{
			Id = "7_222", Name = "2-2-2 Twin Strikers",
			Slots = new[]
			{
				S("GK",  PlayerPosition.GK,  0.50f, 0.89f),
				S("LD",  PlayerPosition.DEF, 0.30f, 0.70f),
				S("RD",  PlayerPosition.DEF, 0.70f, 0.70f),
				S("LCM", PlayerPosition.MID, 0.30f, 0.47f),
				S("RCM", PlayerPosition.MID, 0.70f, 0.47f),
				S("LS",  PlayerPosition.ATT, 0.32f, 0.21f),
				S("RS",  PlayerPosition.ATT, 0.68f, 0.21f)
			}
		},
		new FormationDefinition
		{
			Id = "7_312", Name = "3-1-2 Counter",
			Slots = new[]
			{
				S("GK",  PlayerPosition.GK,  0.50f, 0.89f),
				S("LD",  PlayerPosition.DEF, 0.19f, 0.70f),
				S("CD",  PlayerPosition.DEF, 0.50f, 0.72f),
				S("RD",  PlayerPosition.DEF, 0.81f, 0.70f),
				S("CM",  PlayerPosition.MID, 0.50f, 0.48f),
				S("LS",  PlayerPosition.ATT, 0.32f, 0.21f),
				S("RS",  PlayerPosition.ATT, 0.68f, 0.21f)
			}
		},
		new FormationDefinition
		{
			Id = "7_132", Name = "1-3-2 All-Out Blitz",
			Slots = new[]
			{
				S("GK",  PlayerPosition.GK,  0.50f, 0.89f),
				S("CB",  PlayerPosition.DEF, 0.50f, 0.71f),
				S("LM",  PlayerPosition.MID, 0.18f, 0.48f),
				S("CM",  PlayerPosition.MID, 0.50f, 0.51f),
				S("RM",  PlayerPosition.MID, 0.82f, 0.48f),
				S("LS",  PlayerPosition.ATT, 0.33f, 0.21f),
				S("RS",  PlayerPosition.ATT, 0.67f, 0.21f)
			}
		}
	};

	public static List<FormationDefinition> GetFormations(MatchFormat _ = MatchFormat.SevenASide) =>
		AllFormations.ToList();

	public static FormationDefinition GetFormationOrDefault(MatchFormat _ , string formationId) =>
		AllFormations.FirstOrDefault(f => f.Id == formationId) ?? AllFormations[0];

	private static FormationSlot S(string label, PlayerPosition pos, float x, float y) =>
		new() { Label = label, Position = pos, NormalizedPos = new Vector2(x, y) };
}

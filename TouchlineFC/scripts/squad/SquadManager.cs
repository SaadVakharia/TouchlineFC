using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using FiveASideFC.Cards;
using FiveASideFC.Characters;
using Godot;

namespace FiveASideFC.Squad;

public sealed class SlotPosDto
{
	public float X { get; set; }
	public float Y { get; set; }
}

public sealed class SquadSaveDto
{
	public string Format { get; set; } = "SevenASide";
	public string FormationId { get; set; } = "7_231";
	public List<string> StartingSlotPlayerIds { get; set; } = new();
	public List<string> SubPlayerIds { get; set; } = new();
	public List<SlotPosDto> CustomSlotPositions { get; set; } = new();
	public Dictionary<string, int> JerseyNumbers { get; set; } = new();
	public TacticsConfig Tactics { get; set; } = new();
}

/// <summary>
/// Manages active Starting Lineup (5v5 / 7v7 / 11v11), out-of-position role-fit penalties,
/// team rating, and OSM tactics persistence (user://fiveaside_squad.json).
/// </summary>
public sealed class SquadManager
{
	public const string SavePath = "user://fiveaside_squad.json";

	private static SquadManager? _instance;
	public static SquadManager Instance => _instance ??= new SquadManager();

	public event Action? Changed;

	public const int MaxMatchdaySubs = 5;

	public TacticsConfig Tactics { get; private set; } = new();
	public List<string> StartingSlotPlayerIds { get; private set; } = new();
	public List<string> SubPlayerIds { get; private set; } = new();
	public List<Vector2> CustomSlotPositions { get; private set; } = new();
	public Dictionary<string, int> JerseyNumbers { get; private set; } = new();
	public bool HasCustomShape => CustomSlotPositions.Count == CurrentFormation.Slots.Length;

	private SquadManager()
	{
		Load();
		EnsureValidLineup();
	}

	public FormationDefinition CurrentFormation =>
		MatchFormatConfig.GetFormationOrDefault(Tactics.Format, Tactics.FormationId);

	public void SetFormat(MatchFormat format)
	{
		if (Tactics.Format == format) return;
		Tactics.Format = format;
		Tactics.FormationId = MatchFormatConfig.GetFormations(format)[0].Id;
		AutoPickBestLineup();
	}

	public void SetFormation(string formationId)
	{
		var def = MatchFormatConfig.GetFormationOrDefault(Tactics.Format, formationId);
		Tactics.FormationId = def.Id;
		CustomSlotPositions.Clear(); // Reset to preset shape
		EnsureValidLineup();
		Save();
		Changed?.Invoke();
	}

	public void ResetCustomFormation()
	{
		CustomSlotPositions.Clear();
		Save();
		Changed?.Invoke();
	}

	/// <summary>
	/// Returns active slots with any custom eFootball/PES dragged positions & inferred DEF/MID/ATT roles applied.
	/// </summary>
	public FormationSlot[] GetActiveSlots()
	{
		var preset = CurrentFormation.Slots;
		if (CustomSlotPositions.Count != preset.Length)
			return preset;

		var result = new FormationSlot[preset.Length];
		for (int i = 0; i < preset.Length; i++)
		{
			if (i == 0)
			{
				result[i] = preset[i]; // GK stays anchored in goal area
				continue;
			}

			Vector2 p = CustomSlotPositions[i];
			PlayerPosition inferredRole = InferRoleFromPitchY(p.Y);
			string label = InferLabelFromPitchPos(p, inferredRole);
			result[i] = new FormationSlot { Label = label, Position = inferredRole, NormalizedPos = p };
		}
		return result;
	}

	public void MoveSlotPosition(int slotIndex, Vector2 normalizedPos)
	{
		var preset = CurrentFormation.Slots;
		if (slotIndex <= 0 || slotIndex >= preset.Length)
			return; // GK stays in box

		if (CustomSlotPositions.Count != preset.Length)
			CustomSlotPositions = preset.Select(s => s.NormalizedPos).ToList();

		CustomSlotPositions[slotIndex] = new Vector2(
			Mathf.Clamp(normalizedPos.X, 0.12f, 0.88f),
			Mathf.Clamp(normalizedPos.Y, 0.16f, 0.76f)
		);
		Save();
		Changed?.Invoke();
	}

	public void SwapSlots(int indexA, int indexB)
	{
		var form = CurrentFormation;
		if (indexA < 0 || indexB < 0 || indexA >= form.Slots.Length || indexB >= form.Slots.Length || indexA == indexB)
			return;

		EnsureSlotListSize(form.Slots.Length);
		(StartingSlotPlayerIds[indexA], StartingSlotPlayerIds[indexB]) = (StartingSlotPlayerIds[indexB], StartingSlotPlayerIds[indexA]);
		Save();
		Changed?.Invoke();
	}

	private static PlayerPosition InferRoleFromPitchY(float y) =>
		y < 0.34f ? PlayerPosition.ATT : y > 0.60f ? PlayerPosition.DEF : PlayerPosition.MID;

	private static string InferLabelFromPitchPos(Vector2 p, PlayerPosition role)
	{
		string side = p.X < 0.34f ? "L" : p.X > 0.66f ? "R" : "C";
		return role switch
		{
			PlayerPosition.ATT => side == "C" ? "ST" : $"{side}W",
			PlayerPosition.MID => $"{side}M",
			PlayerPosition.DEF => side == "C" ? "CB" : $"{side}B",
			_ => "GK"
		};
	}

	public void NotifyTacticsChanged()
	{
		Save();
		Changed?.Invoke();
	}

	public PlayerRoleStyle GetRoleStyle(CharacterData player) => player.RoleStyle;

	/// <summary>
	/// Ensures the active Starting 7 always receives priority for classic #1–#11 shirts
	/// when initializing jersey numbers (GK -> #1, DEF -> #2-#5, MID -> #6/#8/#10, ATT -> #7/#9/#11).
	/// </summary>
	public void PrioritizeStarterJerseyNumbers(bool forceReset = false)
	{
		if (!forceReset && JerseyNumbers.Count > 0)
			return;

		var ownedMap = CollectionManager.Instance.GetOwnedCharacters().ToDictionary(c => c.PlayerId);
		if (forceReset)
			JerseyNumbers.Clear();

		var used = new HashSet<int>(JerseyNumbers.Values);
		int[] AssignList(PlayerPosition pos) => pos switch
		{
			PlayerPosition.GK => new[] { 1, 13, 23, 30, 12, 22, 25 },
			PlayerPosition.DEF => new[] { 4, 5, 2, 3, 6, 15, 16, 17, 18, 24 },
			PlayerPosition.MID => new[] { 8, 10, 6, 14, 16, 18, 20, 21, 26, 28 },
			PlayerPosition.ATT => new[] { 9, 7, 11, 10, 19, 17, 27, 29, 31, 33 },
			_ => new[] { 10, 8, 9, 7 }
		};

		// 1) Active Starting 7 FIRST (so starting GK gets #1, defenders #2-#5, etc.)
		foreach (var id in StartingSlotPlayerIds)
		{
			if (!ownedMap.TryGetValue(id, out var p) || JerseyNumbers.ContainsKey(id)) continue;
			int pick = AssignList(p.Position).FirstOrDefault(n => !used.Contains(n));
			if (pick == 0) pick = FindNextFreeJerseyNumber(0);
			JerseyNumbers[id] = pick;
			used.Add(pick);
		}
		// 2) Active 5 matchday subs next
		foreach (var id in SubPlayerIds)
		{
			if (!ownedMap.TryGetValue(id, out var p) || JerseyNumbers.ContainsKey(id)) continue;
			int pick = AssignList(p.Position).FirstOrDefault(n => !used.Contains(n));
			if (pick == 0) pick = FindNextFreeJerseyNumber(0);
			JerseyNumbers[id] = pick;
			used.Add(pick);
		}
		// 3) Remaining reserves
		foreach (var p in ownedMap.Values)
		{
			if (JerseyNumbers.ContainsKey(p.PlayerId)) continue;
			int pick = AssignList(p.Position).FirstOrDefault(n => !used.Contains(n));
			if (pick == 0) pick = FindNextFreeJerseyNumber(0);
			JerseyNumbers[p.PlayerId] = pick;
			used.Add(pick);
		}

		Save();
		Changed?.Invoke();
	}

	/// <summary>
	/// Returns a persistent squad shirt number (1-99) for a player, auto-assigning a realistic
	/// unused number by position if none is saved yet.
	/// </summary>
	public int GetJerseyNumber(CharacterData player)
	{
		if (JerseyNumbers.TryGetValue(player.PlayerId, out int existing) && existing is >= 1 and <= 99)
			return existing;

		var used = new HashSet<int>(JerseyNumbers.Values);
		int[] prefs = player.Position switch
		{
			PlayerPosition.GK => new[] { 1, 13, 23, 30, 12, 22, 25 },
			PlayerPosition.DEF => new[] { 4, 5, 2, 3, 6, 15, 16, 17, 18, 24 },
			PlayerPosition.MID => new[] { 8, 10, 6, 14, 16, 18, 20, 21, 26, 28 },
			PlayerPosition.ATT => new[] { 9, 7, 11, 10, 19, 17, 27, 29, 31, 33 },
			_ => new[] { 10, 8, 9, 7 }
		};

		int chosen = 0;
		foreach (int p in prefs)
		{
			if (!used.Contains(p))
			{
				chosen = p;
				break;
			}
		}

		if (chosen == 0)
		{
			for (int n = 1; n <= 99; n++)
			{
				if (!used.Contains(n))
				{
					chosen = n;
					break;
				}
			}
		}

		if (chosen == 0) chosen = 1 + (Math.Abs(player.PlayerId.GetHashCode()) % 99);
		JerseyNumbers[player.PlayerId] = chosen;
		Save();
		return chosen;
	}

	/// <summary>
	/// Updates a player's jersey number (clamped 1..99). If another squad member already wears
	/// that number, swaps both numbers cleanly so there are never duplicate shirts.
	/// </summary>
	public bool SetJerseyNumber(string playerId, int newNumber, out string note)
	{
		newNumber = Math.Clamp(newNumber, 1, 99);
		int oldNumber = JerseyNumbers.TryGetValue(playerId, out int cur) && cur is >= 1 and <= 99 ? cur : 0;
		if (oldNumber == newNumber)
		{
			note = $"Already wearing #{newNumber}";
			return true;
		}

		string? conflictId = null;
		foreach (var kv in JerseyNumbers)
		{
			if (kv.Key != playerId && kv.Value == newNumber)
			{
				conflictId = kv.Key;
				break;
			}
		}

		if (conflictId != null)
		{
			int swapTo = oldNumber > 0 ? oldNumber : FindNextFreeJerseyNumber(newNumber);
			JerseyNumbers[conflictId] = swapTo;
			JerseyNumbers[playerId] = newNumber;
			Save();
			Changed?.Invoke();

			var other = CollectionManager.Instance.GetOwnedCharacters().FirstOrDefault(c => c.PlayerId == conflictId);
			string otherName = other != null ? other.DisplayName.Split(' ')[^1] : "teammate";
			note = $"Saved #{newNumber} (swapped with {otherName} -> #{swapTo})";
			return true;
		}

		JerseyNumbers[playerId] = newNumber;
		Save();
		Changed?.Invoke();
		note = $"Shirt number updated to #{newNumber}";
		return true;
	}

	private int FindNextFreeJerseyNumber(int excluding)
	{
		var used = new HashSet<int>(JerseyNumbers.Values) { excluding };
		for (int n = 1; n <= 99; n++)
		{
			if (!used.Contains(n)) return n;
		}
		return 99;
	}

	/// <summary>
	/// Out-of-position role-fit multiplier (prevents OVR cheesing by stuffing strikers in defense/GK).
	/// </summary>
	public static float GetRoleFitMultiplier(PlayerPosition playerPos, PlayerPosition slotPos)
	{
		if (playerPos == slotPos) return 1.00f;
		if (playerPos == PlayerPosition.GK || slotPos == PlayerPosition.GK) return 0.48f;
		if (Math.Abs((int)playerPos - (int)slotPos) == 1) return 0.88f; // DEF<->MID or MID<->ATT
		return 0.74f; // DEF<->ATT
	}

	public static int GetEffectiveOvr(CharacterData player, PlayerPosition slotPos) =>
		Math.Clamp((int)Math.Round(player.Overall * GetRoleFitMultiplier(player.Position, slotPos)), 25, 99);

	public void AssignPlayerToSlot(int slotIndex, string playerId)
	{
		var form = CurrentFormation;
		if (slotIndex < 0 || slotIndex >= form.Slots.Length)
			return;

		EnsureSlotListSize(form.Slots.Length);

		// If player is already in another starting slot, swap them cleanly
		int existingIndex = StartingSlotPlayerIds.IndexOf(playerId);
		string displacedId = StartingSlotPlayerIds[slotIndex];
		if (existingIndex >= 0 && existingIndex != slotIndex)
		{
			StartingSlotPlayerIds[existingIndex] = displacedId;
		}
		else
		{
			// If incoming player came from Subs, put displaced starter into their Sub slot
			int subIdx = SubPlayerIds.IndexOf(playerId);
			if (subIdx >= 0)
			{
				if (!string.IsNullOrEmpty(displacedId))
					SubPlayerIds[subIdx] = displacedId;
				else
					SubPlayerIds.RemoveAt(subIdx);
			}
			else if (!string.IsNullOrEmpty(displacedId) && !SubPlayerIds.Contains(displacedId) && SubPlayerIds.Count < MaxMatchdaySubs)
			{
				SubPlayerIds.Add(displacedId);
			}
		}

		StartingSlotPlayerIds[slotIndex] = playerId;
		EnsureValidSubs();
		Save();
		Changed?.Invoke();
	}

	public void ToggleSubReserve(string playerId)
	{
		if (StartingSlotPlayerIds.Contains(playerId)) return;
		if (SubPlayerIds.Contains(playerId))
		{
			SubPlayerIds.Remove(playerId);
		}
		else
		{
			if (SubPlayerIds.Count >= MaxMatchdaySubs)
				SubPlayerIds.RemoveAt(SubPlayerIds.Count - 1);
			SubPlayerIds.Add(playerId);
		}
		Save();
		Changed?.Invoke();
	}

	public void EnsureValidSubs()
	{
		var starters = new HashSet<string>(StartingSlotPlayerIds);
		var owned = CollectionManager.Instance.GetOwnedCharacters()
			.OrderByDescending(c => c.Overall)
			.ToList();
		var ownedIds = new HashSet<string>(owned.Select(c => c.PlayerId));

		SubPlayerIds = SubPlayerIds
			.Where(id => ownedIds.Contains(id) && !starters.Contains(id))
			.Distinct()
			.Take(MaxMatchdaySubs)
			.ToList();

		foreach (var c in owned)
		{
			if (SubPlayerIds.Count >= MaxMatchdaySubs) break;
			if (!starters.Contains(c.PlayerId) && !SubPlayerIds.Contains(c.PlayerId))
				SubPlayerIds.Add(c.PlayerId);
		}
	}

	public void AutoPickBestLineup()
	{
		var form = CurrentFormation;
		var owned = CollectionManager.Instance.GetOwnedCharacters();
		var used = new HashSet<string>();
		var picked = new List<string>(form.Slots.Length);

		for (int i = 0; i < form.Slots.Length; i++)
		{
			var slotPos = form.Slots[i].Position;
			var best = owned
				.Where(p => !used.Contains(p.PlayerId))
				.OrderByDescending(p => GetEffectiveOvr(p, slotPos))
				.ThenByDescending(p => p.Overall)
				.FirstOrDefault();

			if (best != null)
			{
				picked.Add(best.PlayerId);
				used.Add(best.PlayerId);
			}
			else
			{
				picked.Add(string.Empty);
			}
		}

		StartingSlotPlayerIds = picked;
		EnsureValidSubs();
		Save();
		Changed?.Invoke();
	}

	public void EnsureValidLineup()
	{
		Tactics.Format = MatchFormat.SevenASide;
		var form = CurrentFormation;
		var ownedMap = CollectionManager.Instance.GetOwnedCharacters().ToDictionary(c => c.PlayerId);

		EnsureSlotListSize(form.Slots.Length);
		var seen = new HashSet<string>();
		bool needsAutoFill = false;

		for (int i = 0; i < form.Slots.Length; i++)
		{
			string id = StartingSlotPlayerIds[i];
			if (string.IsNullOrEmpty(id) || !ownedMap.ContainsKey(id) || !seen.Add(id))
			{
				StartingSlotPlayerIds[i] = string.Empty;
				needsAutoFill = true;
			}
		}

		if (needsAutoFill && ownedMap.Count > 0)
			AutoPickBestLineup();
		else
			EnsureValidSubs();

		// First-time assignment: ensure Starting 7 gets priority for #1-#11 before bench/reserves!
		if (JerseyNumbers.Count == 0 && StartingSlotPlayerIds.Any(id => !string.IsNullOrEmpty(id)))
			PrioritizeStarterJerseyNumbers(forceReset: false);
	}

	public (int teamOvr, int filledSlots, int naturalFits) ComputeTeamSummary()
	{
		var slots = GetActiveSlots();
		var ownedMap = CollectionManager.Instance.GetOwnedCharacters().ToDictionary(c => c.PlayerId);
		int sum = 0;
		int filled = 0;
		int natural = 0;

		for (int i = 0; i < slots.Length && i < StartingSlotPlayerIds.Count; i++)
		{
			string id = StartingSlotPlayerIds[i];
			if (ownedMap.TryGetValue(id, out var player))
			{
				sum += GetEffectiveOvr(player, slots[i].Position);
				filled++;
				if (player.Position == slots[i].Position)
					natural++;
			}
		}

		int avg = filled > 0 ? (int)Math.Round(sum / (float)filled) : 0;
		return (avg, filled, natural);
	}

	private void EnsureSlotListSize(int count)
	{
		while (StartingSlotPlayerIds.Count < count)
			StartingSlotPlayerIds.Add(string.Empty);
		if (StartingSlotPlayerIds.Count > count)
			StartingSlotPlayerIds.RemoveRange(count, StartingSlotPlayerIds.Count - count);
	}

	public void Save()
	{
		var dto = new SquadSaveDto
		{
			Format = Tactics.Format.ToString(),
			FormationId = Tactics.FormationId,
			StartingSlotPlayerIds = StartingSlotPlayerIds,
			SubPlayerIds = SubPlayerIds,
			CustomSlotPositions = CustomSlotPositions.Select(p => new SlotPosDto { X = p.X, Y = p.Y }).ToList(),
			JerseyNumbers = JerseyNumbers,
			Tactics = Tactics
		};

		string json = JsonSerializer.Serialize(dto);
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
			var dto = JsonSerializer.Deserialize<SquadSaveDto>(file.GetAsText());
			if (dto == null) return;

			if (dto.Tactics != null)
				Tactics = dto.Tactics;
			if (Enum.TryParse<MatchFormat>(dto.Format, out var fmt))
				Tactics.Format = fmt;
			if (!string.IsNullOrEmpty(dto.FormationId))
				Tactics.FormationId = dto.FormationId;

			StartingSlotPlayerIds = dto.StartingSlotPlayerIds ?? new List<string>();
			SubPlayerIds = dto.SubPlayerIds ?? new List<string>();
			CustomSlotPositions = dto.CustomSlotPositions?.Select(p => new Vector2(p.X, p.Y)).ToList() ?? new List<Vector2>();
			JerseyNumbers = dto.JerseyNumbers != null
				? new Dictionary<string, int>(dto.JerseyNumbers)
				: new Dictionary<string, int>();
		}
		catch (Exception ex)
		{
			GD.PushWarning($"[SquadManager] Failed to load squad: {ex.Message}");
		}
	}
}

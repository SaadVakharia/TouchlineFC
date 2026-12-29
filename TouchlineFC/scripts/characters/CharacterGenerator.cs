using System;
using System.Collections.Generic;
using System.Linq;
using FiveASideFC.Squad;

namespace FiveASideFC.Characters;

/// <summary>
/// Deterministic procedural footballer generator with rarity gating and visual compatibility rules.
/// Same PlayerId (or same ulong Seed) always reproduces the exact same character across sessions and platforms.
/// </summary>
public sealed class CharacterGenerator
{
	private readonly CharacterComponentLibrary _library;

	public CharacterGenerator(CharacterComponentLibrary? library = null)
	{
		_library = library ?? CharacterComponentLibrary.Instance;
	}

	public CharacterData GenerateById(
		string playerId,
		PlayerPosition? forcedPosition = null,
		PlayerRarity? forcedRarity = null)
	{
		ulong seed = DeterministicRandom.HashIdToSeed(playerId);
		return GenerateFromSeed(playerId, seed, forcedPosition, forcedRarity);
	}

	/// <summary>
	/// Generates a league-unique footballer. Every league has its own LeagueId salt so
	/// no two leagues share the same player pool, while remaining 100% deterministic for all managers in that league.
	/// </summary>
	public CharacterData GenerateForLeague(
		string leagueId,
		string slotId,
		PlayerPosition? forcedPosition = null,
		PlayerRarity? forcedRarity = null)
	{
		string scopedId = $"{leagueId}-{slotId}";
		return GenerateById(scopedId, forcedPosition, forcedRarity);
	}

	public CharacterData GenerateFromSeed(
		string playerId,
		ulong seed,
		PlayerPosition? forcedPosition = null,
		PlayerRarity? forcedRarity = null)
	{
		var rng = new DeterministicRandom(seed);
		var data = _library.Data;

		PlayerRarity rarity = forcedRarity ?? RollRarity(rng);
		PlayerPosition position = forcedPosition ?? RollPosition(rng);

		string firstName;
		string lastName;
		string nation;
		string nationCode;

		if (_library.Names.Nations.Count > 0)
		{
			var nationBank = _library.PickWeightedNation(rng, rarity);
			nation = nationBank.Name;
			nationCode = nationBank.Code;
			firstName = rng.Pick(nationBank.FirstNames);
			lastName = rng.Pick(nationBank.LastNames);
		}
		else
		{
			firstName = rng.Pick(data.FictionalFirstNames);
			lastName = rng.Pick(data.FictionalLastNames);
			nation = rng.Pick(data.FictionalNations);
			nationCode = nation.Length >= 3 ? nation[..3].ToUpperInvariant() : nation.ToUpperInvariant();
		}

		int age = rng.NextInt(17, 35);
		var appearance = GenerateAppearance(rng, position, rarity);
		var character = new CharacterData
		{
			PlayerId = playerId,
			Seed = seed,
			DisplayName = $"{firstName} {lastName}",
			Nationality = nation,
			NationalityCode = nationCode,
			Position = position,
			Rarity = rarity,
			Age = age,
			Appearance = appearance
		};

		PopulatePreviewStats(rng, character);
		AssignPermanentPlayStyle(rng, character);
		return character;
	}

	private static void AssignPermanentPlayStyle(DeterministicRandom rng, CharacterData c)
	{
		// Permanent intrinsic role (3 GK / 5 DEF / 5 MID / 5 ATT), weighted toward player's strongest stats
		// while preserving real variety across pack pulls and the transfer market!
		var options = PlayerRoleCatalog.GetForPosition(c.Position);
		var smart = PlayerRoleCatalog.PickSmartDefault(c, c.Position);
		if (rng.Chance(0.38f))
		{
			c.RoleStyle = smart;
			return;
		}
		c.RoleStyle = options[rng.NextInt(0, options.Count)].Style;
	}

	private AppearanceConfig GenerateAppearance(DeterministicRandom rng, PlayerPosition position, PlayerRarity rarity)
	{
		var data = _library.Data;
		var comp = data.Components;

		// 1. Physical appearance
		string skinTone = rng.Pick(data.SkinTones);
		var face = rng.Pick(_library.FilterByRarity(comp.Faces, rarity));
		var eyes = rng.Pick(_library.FilterByRarity(comp.Eyes, rarity));
		var eyebrows = rng.Pick(_library.FilterByRarity(comp.Eyebrows, rarity));
		var nose = rng.Pick(_library.FilterByRarity(comp.Noses, rarity));
		var mouth = rng.Pick(_library.FilterByRarity(comp.Mouths, rarity));

		// Hair & color (Epic/Legendary unlock stylized vibrant hair colors)
		var hair = rng.Pick(_library.FilterByRarity(comp.Hairstyles, rarity));
		int maxHairColorIndex = rarity >= PlayerRarity.Epic
			? data.HairColors.Count
			: Math.Min(data.CommonHairColorCount, data.HairColors.Count);
		string hairColor = data.HairColors[rng.NextInt(0, maxHairColorIndex)];

		// Compatibility Rule: Facial hair compatibility & probability
		var facialCandidates = _library.FilterByRarity(comp.FacialHair, rarity);
		var facialHair = PickCompatibleFacialHair(rng, hair, rarity, facialCandidates);

		// Body proportions biased by position
		var build = PickBuildForPosition(rng, position);
		(float heightScale, float shoulderScale) = GetBuildScales(rng, build);

		// 2. Football kit (Goalkeepers get high-contrast GK palettes)
		var palette = position == PlayerPosition.GK
			? rng.Pick(data.GkKitPalettes)
			: rng.Pick(data.KitPalettes);

		var pattern = rng.Pick(_library.FilterByRarity(comp.JerseyPatterns, rarity));
		var collar = rng.Pick(_library.FilterByRarity(comp.Collars, rarity));
		var sleeves = position == PlayerPosition.GK && rng.Chance(0.65f)
			? _library.FindById(comp.Sleeves, "long")!
			: rng.Pick(_library.FilterByRarity(comp.Sleeves, rarity));
		var shorts = rng.Pick(_library.FilterByRarity(comp.Shorts, rarity));
		var socks = rng.Pick(_library.FilterByRarity(comp.Socks, rarity));
		var boots = rng.Pick(_library.FilterByRarity(comp.Boots, rarity));
		string bootColor = rng.Pick(data.BootColors);

		// 3. Accessories with strict compatibility rules
		var accessory = PickCompatibleAccessory(rng, hair, position, rarity, comp.Accessories);
		string accessoryColor = accessory.Id == "captain_armband"
			? "#FACC15"
			: accessory.Id == "gk_gloves"
				? palette.Secondary
				: rng.Pick(data.AccessoryColors);

		return new AppearanceConfig
		{
			SkinToneHex = skinTone,
			FaceId = face.Id,
			EyesId = eyes.Id,
			EyebrowsId = eyebrows.Id,
			NoseId = nose.Id,
			MouthId = mouth.Id,
			HairId = hair.Id,
			HairColorHex = hairColor,
			FacialHairId = facialHair.Id,
			Build = build,
			HeightScale = heightScale,
			ShoulderScale = shoulderScale,
			KitName = palette.Name,
			JerseyPatternId = pattern.Id,
			JerseyPrimaryHex = palette.Primary,
			JerseySecondaryHex = palette.Secondary,
			CollarId = collar.Id,
			SleevesId = sleeves.Id,
			ShortsId = shorts.Id,
			ShortsColorHex = palette.Shorts,
			SocksId = socks.Id,
			SocksColorHex = palette.Socks,
			BootsId = boots.Id,
			BootsColorHex = bootColor,
			AccessoryId = accessory.Id,
			AccessoryColorHex = accessoryColor
		};
	}

	private ComponentEntry PickCompatibleFacialHair(
		DeterministicRandom rng,
		ComponentEntry hair,
		PlayerRarity rarity,
		List<ComponentEntry> candidates)
	{
		// Keep ~48% clean-shaven so characters have natural variety
		float beardChance = hair.HasTag("no_hair") ? 0.65f : 0.48f;
		if (!rng.Chance(beardChance))
			return _library.FindById(candidates, "none")!;

		var filtered = candidates.Where(c => c.Id != "none").ToList();
		// Compatibility rule: youthful tall spiky hair at Common tier avoids full beard
		if (hair.Id == "spiky" && rarity == PlayerRarity.Common)
			filtered = filtered.Where(c => c.Id != "full_beard").ToList();

		return filtered.Count > 0 ? rng.Pick(filtered) : _library.FindById(candidates, "none")!;
	}

	private ComponentEntry PickCompatibleAccessory(
		DeterministicRandom rng,
		ComponentEntry hair,
		PlayerPosition position,
		PlayerRarity rarity,
		List<ComponentEntry> allAccessories)
	{
		// Goalkeepers always get goalkeeper gloves so they're instantly readable on the pitch
		if (position == PlayerPosition.GK)
			return _library.FindById(allAccessories, "gk_gloves")!;

		// Higher rarities are more likely to carry a signature accessory
		float accChance = rarity switch
		{
			PlayerRarity.Common => 0.28f,
			PlayerRarity.Rare => 0.45f,
			PlayerRarity.Epic => 0.65f,
			PlayerRarity.Legendary => 0.80f,
			_ => 0.30f
		};

		if (!rng.Chance(accChance))
			return _library.FindById(allAccessories, "none")!;

		var valid = allAccessories
			.Where(a => a.Id != "none")
			.Where(a => a.ParsedMinRarity <= rarity)
			.Where(a => !a.HasTag("gk_only"))
			.Where(a => !(a.HasTag("requires_headband_space") && hair.HasTag("blocks_headband")))
			.ToList();

		return valid.Count > 0 ? rng.Pick(valid) : _library.FindById(allAccessories, "none")!;
	}

	private static BodyBuild PickBuildForPosition(DeterministicRandom rng, PlayerPosition position)
	{
		float roll = rng.NextFloat();
		return position switch
		{
			PlayerPosition.GK => roll < 0.55f ? BodyBuild.Tall : roll < 0.85f ? BodyBuild.Athletic : BodyBuild.Stocky,
			PlayerPosition.DEF => roll < 0.40f ? BodyBuild.Stocky : roll < 0.75f ? BodyBuild.Tall : BodyBuild.Athletic,
			PlayerPosition.MID => roll < 0.55f ? BodyBuild.Athletic : roll < 0.85f ? BodyBuild.Lean : BodyBuild.Stocky,
			PlayerPosition.ATT => roll < 0.50f ? BodyBuild.Lean : roll < 0.85f ? BodyBuild.Athletic : BodyBuild.Tall,
			_ => BodyBuild.Athletic
		};
	}

	private static (float height, float shoulder) GetBuildScales(DeterministicRandom rng, BodyBuild build)
	{
		return build switch
		{
			BodyBuild.Lean => (rng.NextRange(0.95f, 1.03f), rng.NextRange(0.91f, 0.96f)),
			BodyBuild.Athletic => (rng.NextRange(0.97f, 1.03f), rng.NextRange(0.98f, 1.04f)),
			BodyBuild.Stocky => (rng.NextRange(0.92f, 0.98f), rng.NextRange(1.05f, 1.11f)),
			BodyBuild.Tall => (rng.NextRange(1.04f, 1.09f), rng.NextRange(0.97f, 1.03f)),
			_ => (1.0f, 1.0f)
		};
	}

	private static PlayerRarity RollRarity(DeterministicRandom rng)
	{
		float roll = rng.NextFloat();
		if (roll < 0.50f) return PlayerRarity.Common;
		if (roll < 0.78f) return PlayerRarity.Rare;
		if (roll < 0.93f) return PlayerRarity.Epic;
		return PlayerRarity.Legendary;
	}

	private static PlayerPosition RollPosition(DeterministicRandom rng)
	{
		int roll = rng.NextInt(0, 10);
		if (roll < 2) return PlayerPosition.GK;
		if (roll < 5) return PlayerPosition.DEF;
		if (roll < 8) return PlayerPosition.MID;
		return PlayerPosition.ATT;
	}

	private static void PopulatePreviewStats(DeterministicRandom rng, CharacterData c)
	{
		int baseStat = c.Rarity switch
		{
			PlayerRarity.Common => 60,
			PlayerRarity.Rare => 70,
			PlayerRarity.Epic => 80,
			PlayerRarity.Legendary => 88,
			_ => 60
		};

		// OSM age curve: prospects start slightly rawer (-2), veterans start sharper (+2)
		int ageOffset = c.Age <= 21 ? -2 : c.Age >= 29 ? 2 : 0;
		int Stat(int bonus) => Math.Clamp(baseStat + ageOffset + bonus + rng.NextInt(-6, 8), 40, 99);

		if (c.Position == PlayerPosition.GK)
		{
			// GK slots: DIV, HAN, KIC, REF, SPD, POS
			c.Pace = Stat(3);        // DIV (Diving)
			c.Shooting = Stat(2);    // HAN (Handling)
			c.Passing = Stat(-2);    // KIC (Kicking)
			c.Dribbling = Stat(4);   // REF (Reflexes)
			c.Defending = Stat(-14); // SPD (GK Speed)
			c.Physical = Stat(3);    // POS (Positioning)
		}
		else
		{
			c.Pace = Stat(c.Position == PlayerPosition.ATT ? 6 : 0);
			c.Shooting = Stat(c.Position == PlayerPosition.ATT ? 8 : c.Position == PlayerPosition.DEF ? -14 : 0);
			c.Passing = Stat(c.Position == PlayerPosition.MID ? 8 : 0);
			c.Dribbling = Stat(c.Position is PlayerPosition.ATT or PlayerPosition.MID ? 5 : -6);
			c.Defending = Stat(c.Position == PlayerPosition.DEF ? 8 : c.Position == PlayerPosition.ATT ? -18 : -4);
			c.Physical = Stat(c.Position == PlayerPosition.DEF ? 6 : 0);
		}

		c.RecalculateOverall();
	}
}

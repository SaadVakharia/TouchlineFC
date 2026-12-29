using System;
using System.Collections.Generic;
using System.Text;

namespace FiveASideFC.Characters;

/// <summary>
/// Cross-platform deterministic PRNG (FNV-1a 64-bit hashing + SplitMix64).
/// Avoids .NET string.GetHashCode(), which is randomized per process.
/// </summary>
public sealed class DeterministicRandom
{
	private ulong _state;

	public ulong InitialSeed { get; }

	public DeterministicRandom(ulong seed)
	{
		InitialSeed = seed == 0 ? 0x9E3779B97F4A7C15UL : seed;
		_state = InitialSeed;
	}

	public DeterministicRandom(string id) : this(HashIdToSeed(id))
	{
	}

	public static ulong HashIdToSeed(string id)
	{
		const ulong fnvOffset = 14695981039346656037UL;
		const ulong fnvPrime = 1099511628211UL;

		ulong hash = fnvOffset;
		byte[] bytes = Encoding.UTF8.GetBytes(id ?? string.Empty);
		foreach (byte b in bytes)
		{
			hash ^= b;
			hash *= fnvPrime;
		}
		return hash == 0 ? 0x9E3779B97F4A7C15UL : hash;
	}

	public ulong NextUInt64()
	{
		ulong z = (_state += 0x9E3779B97F4A7C15UL);
		z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
		z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
		return z ^ (z >> 31);
	}

	public int NextInt(int minInclusive, int maxExclusive)
	{
		if (maxExclusive <= minInclusive)
			return minInclusive;

		ulong range = (ulong)(maxExclusive - minInclusive);
		return minInclusive + (int)(NextUInt64() % range);
	}

	public float NextFloat()
	{
		return (NextUInt64() >> 40) / (float)(1UL << 24);
	}

	public float NextRange(float min, float max)
	{
		return min + (max - min) * NextFloat();
	}

	public bool Chance(float probability)
	{
		return NextFloat() < probability;
	}

	public T Pick<T>(IReadOnlyList<T> items)
	{
		if (items == null || items.Count == 0)
			throw new InvalidOperationException("Cannot pick from an empty list.");

		return items[NextInt(0, items.Count)];
	}
}

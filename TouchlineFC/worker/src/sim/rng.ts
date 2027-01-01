/**
 * Exact 64-bit SplitMix64 + FNV-1a deterministic PRNG matching GDScript DeterministicRandom.
 */
const MASK64 = 0xffffffffffffffffn;
const GOLDEN = 0x9e3779b97f4a7c15n;
const MIX_A = 0xbf58476d1ce4e5b9n;
const MIX_B = 0x94d049bb133111ebn;
const FNV_OFFSET = 0xcbf29ce484222325n;
const FNV_PRIME = 0x00000100000001b3n;

export class DeterministicRandom {
  private state: bigint;

  constructor(seed: number | bigint = 0) {
    const s = typeof seed === 'bigint' ? seed & MASK64 : BigInt(Math.trunc(seed)) & MASK64;
    this.state = s === 0n ? GOLDEN : s;
  }

  static hashIdToSeed(id: string): bigint {
    let h = FNV_OFFSET;
    const bytes = new TextEncoder().encode(id);
    for (let i = 0; i < bytes.length; i++) {
      h = ((h ^ BigInt(bytes[i])) * FNV_PRIME) & MASK64;
    }
    return h === 0n ? GOLDEN : h;
  }

  static fromId(id: string): DeterministicRandom {
    return new DeterministicRandom(DeterministicRandom.hashIdToSeed(id));
  }

  nextUint64(): bigint {
    this.state = (this.state + GOLDEN) & MASK64;
    let z = this.state;
    z = ((z ^ (z >> 30n)) * MIX_A) & MASK64;
    z = ((z ^ (z >> 27n)) * MIX_B) & MASK64;
    return (z ^ (z >> 31n)) & MASK64;
  }

  nextInt(minInclusive: number, maxExclusive: number): number {
    if (maxExclusive <= minInclusive) return minInclusive;
    const range = BigInt(maxExclusive - minInclusive);
    return minInclusive + Number(this.nextUint64() % range);
  }

  nextFloat(): number {
    const top24 = Number((this.nextUint64() >> 40n) & 0xffffffn);
    return top24 / 16777216.0;
  }

  nextRange(minVal: number, maxVal: number): number {
    return minVal + (maxVal - minVal) * this.nextFloat();
  }

  chance(probability: number): boolean {
    return this.nextFloat() < probability;
  }

  pick<T>(items: readonly T[]): T {
    return items[this.nextInt(0, items.length)];
  }
}

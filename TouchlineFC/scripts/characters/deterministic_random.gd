class_name DeterministicRandom
extends RefCounted

## Cross-platform deterministic PRNG (FNV-1a 64-bit hashing + SplitMix64).
## Uses exact signed 64-bit two's-complement math matching C# ulong bit-for-bit.

const _GOLDEN: int = -7046029254386353131      # 0x9E3779B97F4A7C15
const _MIX_A: int = -4658895280553007687       # 0xBF58476D1CE4E5B9
const _MIX_B: int = -7723592293110705685       # 0x94D049BB133111EB
const _FNV_OFFSET: int = -3750763034362895579  # 0xCBF29CE484222325
const _FNV_PRIME: int = 1099511628211          # 0x00000100000001B3

var initial_seed: int = _GOLDEN
var _state: int = _GOLDEN


func _init(seed_val: int = 0) -> void:
	initial_seed = _GOLDEN if seed_val == 0 else seed_val
	_state = initial_seed


static func from_id(id: String) -> DeterministicRandom:
	return DeterministicRandom.new(hash_id_to_seed(id))


static func hash_id_to_seed(id: String) -> int:
	var h: int = _FNV_OFFSET
	var bytes: PackedByteArray = id.to_utf8_buffer()
	for i in range(bytes.size()):
		h = (h ^ int(bytes[i])) * _FNV_PRIME
	return _GOLDEN if h == 0 else h


static func _shr_u64(v: int, mask_after_shift: int, shift: int) -> int:
	return (v >> shift) & mask_after_shift


func next_uint64() -> int:
	_state += _GOLDEN
	var z: int = _state
	z = (z ^ _shr_u64(z, 0x3FFFFFFFF, 30)) * _MIX_A
	z = (z ^ _shr_u64(z, 0x1FFFFFFFFF, 27)) * _MIX_B
	return z ^ _shr_u64(z, 0x1FFFFFFFF, 31)


func next_int(min_inclusive: int, max_exclusive: int) -> int:
	if max_exclusive <= min_inclusive:
		return min_inclusive
	var range_val: int = max_exclusive - min_inclusive
	var u: int = next_uint64()
	if u >= 0:
		return min_inclusive + (u % range_val)
	# Exact unsigned 64-bit modulo for negative two's-complement bit patterns
	var mag: int = u & 0x7FFFFFFFFFFFFFFF
	var bias: int = ((0x7FFFFFFFFFFFFFFF % range_val) + 1) % range_val
	return min_inclusive + ((mag % range_val + bias) % range_val)


func next_float() -> float:
	var top24: int = _shr_u64(next_uint64(), 0xFFFFFF, 40)
	return float(top24) / 16777216.0


func next_range(min_val: float, max_val: float) -> float:
	return min_val + (max_val - min_val) * next_float()


func chance(probability: float) -> bool:
	return next_float() < probability


func pick(items: Array) -> Variant:
	if items.is_empty():
		push_error("[DeterministicRandom] Cannot pick from an empty array.")
		return null
	return items[next_int(0, items.size())]

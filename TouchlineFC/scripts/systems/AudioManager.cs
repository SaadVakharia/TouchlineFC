using System;
using FiveASideFC.Characters;
using Godot;

namespace FiveASideFC.Systems;

/// <summary>
/// Lightweight procedural 16-bit retro SFX & adaptive stadium audio manager (zero external audio asset bloat).
/// Synthesizes crisp AudioStreamWav tones, pitch foley, and seamless crowd ambience at startup —
/// 100% WebGL 2 & Android safe with pooled polyphony and randomized pitch/volume variation.
/// </summary>
public partial class AudioManager : Node
{
	private const int SampleRate = 22050;
	private const int SfxPoolSize = 5;

	public static AudioManager? Instance { get; private set; }

	public bool IsMuted { get; private set; }

	private AudioStreamPlayer[] _sfxPool = null!;
	private int _poolCursor;

	private AudioStreamPlayer _crowdLoopPlayer = null!;
	private AudioStreamPlayer _crowdSwellPlayer = null!;
	private float _crowdTargetDb = -80f;
	private float _crowdCurrentDb = -80f;
	private float _crowdSwellFadeTimer;
	private float _crowdSwellFadeDur;
	private float _crowdSwellStartDb = -10f;
	private bool _crowdActive;

	private readonly Random _varyRng = new(2026);

	// UI & Card SFX
	private AudioStreamWav _sfxClick = null!;
	private AudioStreamWav _sfxPackRip = null!;
	private AudioStreamWav _sfxFlipCommon = null!;
	private AudioStreamWav _sfxFlipRare = null!;
	private AudioStreamWav _sfxFlipEpic = null!;
	private AudioStreamWav _sfxFlipLegendary = null!;

	// Matchday Broadcast & Pitch Foley SFX
	private AudioStreamWav _sfxGoal = null!;
	private AudioStreamWav _sfxWhistle = null!;
	private AudioStreamWav _sfxPassKick = null!;
	private AudioStreamWav _sfxLongKick = null!;
	private AudioStreamWav _sfxShotKick = null!;
	private AudioStreamWav _sfxPostClang = null!;
	private AudioStreamWav _sfxGkSave = null!;
	private AudioStreamWav _sfxTackle = null!;
	private AudioStreamWav _sfxCrowdLoop = null!;
	private AudioStreamWav _sfxCrowdRoar = null!;
	private AudioStreamWav _sfxCrowdOoh = null!;

	public override void _Ready()
	{
		Instance = this;

		_sfxPool = new AudioStreamPlayer[SfxPoolSize];
		for (int i = 0; i < SfxPoolSize; i++)
		{
			var p = new AudioStreamPlayer { VolumeDb = -8f };
			AddChild(p);
			_sfxPool[i] = p;
		}

		_crowdLoopPlayer = new AudioStreamPlayer { VolumeDb = -80f };
		AddChild(_crowdLoopPlayer);

		_crowdSwellPlayer = new AudioStreamPlayer { VolumeDb = -10f };
		AddChild(_crowdSwellPlayer);

		// UI & pack sounds
		_sfxClick = BuildToneSequence(new[] { (520f, 0.035f, 0.25f) }, square: true);
		_sfxPackRip = BuildNoiseSweep(0.16f, 0.35f);
		_sfxFlipCommon = BuildToneSequence(new[] { (392f, 0.06f, 0.28f) }, square: false);
		_sfxFlipRare = BuildToneSequence(new[] { (523.25f, 0.06f, 0.30f), (659.25f, 0.11f, 0.32f) }, square: false);
		_sfxFlipEpic = BuildToneSequence(new[] { (523.25f, 0.06f, 0.30f), (659.25f, 0.06f, 0.32f), (783.99f, 0.16f, 0.36f) }, square: false);
		_sfxFlipLegendary = BuildToneSequence(new[]
		{
			(523.25f, 0.06f, 0.32f),
			(659.25f, 0.06f, 0.34f),
			(783.99f, 0.07f, 0.36f),
			(1046.50f, 0.26f, 0.42f)
		}, square: false);

		// Matchday sounds
		_sfxGoal = BuildToneSequence(new[]
		{
			(440f, 0.08f, 0.34f),
			(554.37f, 0.08f, 0.34f),
			(659.25f, 0.10f, 0.36f),
			(880f, 0.28f, 0.38f)
		}, square: true);
		_sfxWhistle = BuildRefWhistle(0.24f, 0.26f);
		_sfxPassKick = BuildBallKick(0.07f, 185f, 72f, 0.38f, snapAmt: 0.18f);
		_sfxLongKick = BuildBallKick(0.115f, 145f, 52f, 0.44f, snapAmt: 0.28f);
		_sfxShotKick = BuildBallKick(0.105f, 225f, 58f, 0.50f, snapAmt: 0.36f);
		_sfxPostClang = BuildPostClang(0.36f, 0.42f);
		_sfxGkSave = BuildGkSave(0.12f, 0.40f);
		_sfxTackle = BuildTackleScuff(0.085f, 0.30f);

		_sfxCrowdLoop = BuildStadiumCrowdLoop(4.0f, 0.40f);
		_sfxCrowdRoar = BuildCrowdSwell(1.65f, 0.52f, isRoar: true);
		_sfxCrowdOoh = BuildCrowdSwell(0.75f, 0.38f, isRoar: false);

		_crowdLoopPlayer.Stream = _sfxCrowdLoop;
	}

	public override void _Process(double delta)
	{
		float dt = (float)delta;
		float desiredDb = (IsMuted || !_crowdActive) ? -80f : _crowdTargetDb;
		float lerpSpeed = desiredDb > _crowdCurrentDb ? 3.5f : 1.8f;
		_crowdCurrentDb = Mathf.Lerp(_crowdCurrentDb, desiredDb, Mathf.Clamp(dt * lerpSpeed, 0f, 1f));
		_crowdLoopPlayer.VolumeDb = _crowdCurrentDb;

		if (_crowdSwellFadeTimer > 0f)
		{
			_crowdSwellFadeTimer = Mathf.Max(0f, _crowdSwellFadeTimer - dt);
			float t = 1f - (_crowdSwellFadeTimer / Mathf.Max(0.05f, _crowdSwellFadeDur));
			_crowdSwellPlayer.VolumeDb = Mathf.Lerp(_crowdSwellStartDb, -60f, t);
			if (_crowdSwellFadeTimer <= 0f)
				_crowdSwellPlayer.Stop();
		}

		if (_crowdActive && !IsMuted)
		{
			if (!_crowdLoopPlayer.Playing)
				_crowdLoopPlayer.Play();
		}
		else if (_crowdCurrentDb < -72f && _crowdLoopPlayer.Playing)
		{
			_crowdLoopPlayer.Stop();
		}
	}

	public void ToggleMute()
	{
		IsMuted = !IsMuted;
		if (IsMuted)
		{
			_crowdSwellPlayer.Stop();
			foreach (var p in _sfxPool) p.Stop();
		}
	}

	/// <summary>
	/// Controls the adaptive stadium crowd ambience bed.
	/// intensity01: 0.0 = quiet halftime murmur, 0.45 = normal match hum, 1.0 = final-third tension.
	/// </summary>
	public void SetMatchCrowdAmbience(bool active, float intensity01 = 0.45f)
	{
		_crowdActive = active;
		if (active)
			_crowdTargetDb = Mathf.Lerp(-28f, -17.5f, Mathf.Clamp(intensity01, 0f, 1f));
		else
			_crowdTargetDb = -80f;
	}

	// UI & Card SFX
	public void PlayClick() => Play(_sfxClick, baseDb: -9f, pitchVar: 0.04f);
	public void PlayPackRip() => Play(_sfxPackRip, baseDb: -7f, pitchVar: 0.06f);
	public void PlayGoal()
	{
		Play(_sfxGoal, baseDb: -8.5f, pitchVar: 0f);
		PlayCrowdSwell(_sfxCrowdRoar, baseDb: -8f);
	}
	public void PlayWhistle() => Play(_sfxWhistle, baseDb: -11.5f, pitchVar: 0.03f);

	// Matchday Pitch Foley SFX (varied pitch & volume to avoid repetitive "machine-gun" clicks)
	public void PlayPass() => Play(_sfxPassKick, baseDb: -10.5f, pitchVar: 0.11f, dbVar: 1.8f);
	public void PlayLongKick() => Play(_sfxLongKick, baseDb: -8.5f, pitchVar: 0.08f, dbVar: 1.5f);
	public void PlayShot() => Play(_sfxShotKick, baseDb: -6.5f, pitchVar: 0.07f, dbVar: 1.2f);
	public void PlayTackle() => Play(_sfxTackle, baseDb: -11.5f, pitchVar: 0.12f, dbVar: 2.0f);
	public void PlayPostClang()
	{
		Play(_sfxPostClang, baseDb: -6.5f, pitchVar: 0.03f);
		PlayCrowdSwell(_sfxCrowdOoh, baseDb: -10f);
	}
	public void PlaySave(bool parried)
	{
		Play(_sfxGkSave, baseDb: -7.5f, pitchVar: 0.08f);
		if (parried)
			PlayCrowdSwell(_sfxCrowdOoh, baseDb: -12f);
	}
	public void PlayCrowdOoh() => PlayCrowdSwell(_sfxCrowdOoh, baseDb: -13f);
	public void PlayCrowdRoar() => PlayCrowdSwell(_sfxCrowdRoar, baseDb: -9.5f);

	public void PlayCardFlip(PlayerRarity rarity)
	{
		var sfx = rarity switch
		{
			PlayerRarity.Rare => _sfxFlipRare,
			PlayerRarity.Epic => _sfxFlipEpic,
			PlayerRarity.Legendary => _sfxFlipLegendary,
			_ => _sfxFlipCommon
		};
		Play(sfx, baseDb: -8f, pitchVar: 0f);
	}

	private void Play(AudioStreamWav stream, float baseDb = -8f, float pitchVar = 0.06f, float dbVar = 1.0f)
	{
		if (IsMuted || stream == null) return;
		var target = _sfxPool[_poolCursor];
		_poolCursor = (_poolCursor + 1) % _sfxPool.Length;

		float pitchJitter = pitchVar > 0f ? (float)(_varyRng.NextDouble() * 2.0 - 1.0) * pitchVar : 0f;
		float dbJitter = dbVar > 0f ? (float)(_varyRng.NextDouble() * 2.0 - 1.0) * dbVar : 0f;
		target.Stream = stream;
		target.PitchScale = 1.0f + pitchJitter;
		target.VolumeDb = baseDb + dbJitter;
		target.Play();
	}

	private void PlayCrowdSwell(AudioStreamWav stream, float baseDb)
	{
		if (IsMuted || stream == null) return;
		_crowdSwellFadeTimer = 0f;
		_crowdSwellStartDb = baseDb;
		_crowdSwellPlayer.Stream = stream;
		_crowdSwellPlayer.VolumeDb = baseDb;
		_crowdSwellPlayer.PitchScale = 0.96f + (float)_varyRng.NextDouble() * 0.08f;
		_crowdSwellPlayer.Play();
	}

	public void FadeOutCrowdSwell(float duration = 0.85f)
	{
		if (!_crowdSwellPlayer.Playing) return;
		_crowdSwellStartDb = _crowdSwellPlayer.VolumeDb;
		_crowdSwellFadeDur = MathF.Max(0.15f, duration);
		_crowdSwellFadeTimer = _crowdSwellFadeDur;
	}

	private static AudioStreamWav MakeWav(byte[] pcm, bool loop = false) => new()
	{
		Data = pcm,
		Format = AudioStreamWav.FormatEnum.Format16Bits,
		MixRate = SampleRate,
		Stereo = false,
		LoopMode = loop ? AudioStreamWav.LoopModeEnum.Forward : AudioStreamWav.LoopModeEnum.Disabled,
		LoopBegin = 0,
		LoopEnd = loop ? pcm.Length / 2 : 0
	};

	private static AudioStreamWav BuildToneSequence((float freq, float dur, float amp)[] notes, bool square)
	{
		int totalSamples = 0;
		foreach (var n in notes) totalSamples += (int)(SampleRate * n.dur);
		byte[] pcm = new byte[totalSamples * 2];

		int cursor = 0;
		foreach (var (freq, dur, amp) in notes)
		{
			int count = (int)(SampleRate * dur);
			for (int i = 0; i < count; i++)
			{
				float t = i / (float)SampleRate;
				float env = 1f - (i / (float)count);
				float raw = MathF.Sin(MathF.Tau * freq * t);
				float wave = square ? MathF.Sign(raw) * 0.65f : raw;
				short sample = (short)Math.Clamp(wave * amp * env * 32767f, -32767f, 32767f);
				pcm[cursor++] = (byte)(sample & 0xFF);
				pcm[cursor++] = (byte)((sample >> 8) & 0xFF);
			}
		}

		return MakeWav(pcm);
	}

	private static AudioStreamWav BuildNoiseSweep(float duration, float amp)
	{
		int count = (int)(SampleRate * duration);
		byte[] pcm = new byte[count * 2];
		var rng = new Random(1337);
		float prev = 0f;

		for (int i = 0; i < count; i++)
		{
			float env = MathF.Sin((i / (float)count) * MathF.PI);
			float white = (float)(rng.NextDouble() * 2.0 - 1.0);
			float smooth = prev * 0.55f + white * 0.45f;
			prev = smooth;
			short sample = (short)Math.Clamp(smooth * amp * env * 32767f, -32767f, 32767f);
			pcm[i * 2] = (byte)(sample & 0xFF);
			pcm[i * 2 + 1] = (byte)((sample >> 8) & 0xFF);
		}

		return MakeWav(pcm);
	}

	// Authentic trilled pea-whistle (FM modulated around 2.55 kHz)
	private static AudioStreamWav BuildRefWhistle(float duration, float amp)
	{
		int count = (int)(SampleRate * duration);
		byte[] pcm = new byte[count * 2];
		float phase = 0f;

		for (int i = 0; i < count; i++)
		{
			float t = i / (float)SampleRate;
			float norm = i / (float)count;
			float env = norm < 0.08f ? norm / 0.08f : norm > 0.85f ? (1f - norm) / 0.15f : 1f;
			float trill = MathF.Sin(MathF.Tau * 34f * t);
			float freq = 2560f + trill * 140f;
			phase += MathF.Tau * freq / SampleRate;
			float am = 0.72f + 0.28f * trill;
			float sig = MathF.Sin(phase) * am;
			short sample = (short)Math.Clamp(sig * amp * env * 32767f, -32767f, 32767f);
			pcm[i * 2] = (byte)(sample & 0xFF);
			pcm[i * 2 + 1] = (byte)((sample >> 8) & 0xFF);
		}

		return MakeWav(pcm);
	}

	// Punchy leather football kick: downward pitch-swept sine + crisp filtered noise transient
	private static AudioStreamWav BuildBallKick(float duration, float startHz, float endHz, float amp, float snapAmt)
	{
		int count = (int)(SampleRate * duration);
		byte[] pcm = new byte[count * 2];
		var rng = new Random((int)(startHz * 17));
		float phase = 0f;
		float lp = 0f;

		for (int i = 0; i < count; i++)
		{
			float norm = i / (float)count;
			float freq = Mathf.Lerp(startHz, endHz, MathF.Pow(norm, 0.45f));
			phase += MathF.Tau * freq / SampleRate;
			float bodyEnv = MathF.Exp(-norm * 6.5f);
			float body = MathF.Sin(phase) * bodyEnv;

			float white = (float)(rng.NextDouble() * 2.0 - 1.0);
			lp = lp * 0.45f + white * 0.55f;
			float snapEnv = MathF.Exp(-norm * 28f);
			float snap = lp * snapEnv * snapAmt;

			short sample = (short)Math.Clamp((body + snap) * amp * 32767f, -32767f, 32767f);
			pcm[i * 2] = (byte)(sample & 0xFF);
			pcm[i * 2 + 1] = (byte)((sample >> 8) & 0xFF);
		}

		return MakeWav(pcm);
	}

	// Metallic goalpost clang (dual inharmonic partials + fast click)
	private static AudioStreamWav BuildPostClang(float duration, float amp)
	{
		int count = (int)(SampleRate * duration);
		byte[] pcm = new byte[count * 2];
		var rng = new Random(909);

		for (int i = 0; i < count; i++)
		{
			float t = i / (float)SampleRate;
			float norm = i / (float)count;
			float env = MathF.Exp(-norm * 6.2f);
			float ring = MathF.Sin(MathF.Tau * 815f * t) * 0.55f
				+ MathF.Sin(MathF.Tau * 1295f * t) * 0.35f
				+ MathF.Sin(MathF.Tau * 1940f * t) * 0.16f;
			float knock = ((float)(rng.NextDouble() * 2.0 - 1.0)) * MathF.Exp(-norm * 40f) * 0.45f;
			short sample = (short)Math.Clamp((ring * env + knock) * amp * 32767f, -32767f, 32767f);
			pcm[i * 2] = (byte)(sample & 0xFF);
			pcm[i * 2 + 1] = (byte)((sample >> 8) & 0xFF);
		}

		return MakeWav(pcm);
	}

	// Goalkeeper padded glove slap + muted ball thump
	private static AudioStreamWav BuildGkSave(float duration, float amp)
	{
		int count = (int)(SampleRate * duration);
		byte[] pcm = new byte[count * 2];
		var rng = new Random(444);
		float phase = 0f;
		float lp = 0f;

		for (int i = 0; i < count; i++)
		{
			float norm = i / (float)count;
			float freq = Mathf.Lerp(160f, 65f, norm);
			phase += MathF.Tau * freq / SampleRate;
			float thump = MathF.Sin(phase) * MathF.Exp(-norm * 7.5f) * 0.68f;
			float white = (float)(rng.NextDouble() * 2.0 - 1.0);
			lp = lp * 0.62f + white * 0.38f;
			float slap = lp * MathF.Exp(-norm * 14f) * 0.62f;
			short sample = (short)Math.Clamp((thump + slap) * amp * 32767f, -32767f, 32767f);
			pcm[i * 2] = (byte)(sample & 0xFF);
			pcm[i * 2 + 1] = (byte)((sample >> 8) & 0xFF);
		}

		return MakeWav(pcm);
	}

	// Soft grass tackle scuff + subtle boot tap
	private static AudioStreamWav BuildTackleScuff(float duration, float amp)
	{
		int count = (int)(SampleRate * duration);
		byte[] pcm = new byte[count * 2];
		var rng = new Random(777);
		float lp = 0f;

		for (int i = 0; i < count; i++)
		{
			float norm = i / (float)count;
			float env = MathF.Sin(norm * MathF.PI) * (1f - norm * 0.35f);
			float white = (float)(rng.NextDouble() * 2.0 - 1.0);
			lp = lp * 0.72f + white * 0.28f;
			short sample = (short)Math.Clamp(lp * env * amp * 32767f, -32767f, 32767f);
			pcm[i * 2] = (byte)(sample & 0xFF);
			pcm[i * 2 + 1] = (byte)((sample >> 8) & 0xFF);
		}

		return MakeWav(pcm);
	}

	// Warm seamless stadium crowd bed (~300-900 Hz bandpass murmur with minimal airy hiss)
	private static AudioStreamWav BuildStadiumCrowdLoop(float duration, float amp)
	{
		int count = (int)(SampleRate * duration);
		float[] raw = new float[count];
		var rng = new Random(5551);
		float b0 = 0f, b1 = 0f, b2 = 0f;
		float hpPrev = 0f, hpOut = 0f;
		float lpOut = 0f;

		for (int i = 0; i < count; i++)
		{
			float white = (float)(rng.NextDouble() * 2.0 - 1.0);
			// Warm pink-noise bed without raw white-noise ocean/wind hiss
			b0 = 0.997f * b0 + white * 0.032f;
			b1 = 0.985f * b1 + white * 0.036f;
			b2 = 0.950f * b2 + white * 0.044f;
			float pink = (b0 + b1 + b2) * 2.4f;

			// High-pass ~260 Hz to trim sub-rumble
			hpOut = 0.928f * (hpOut + pink - hpPrev);
			hpPrev = pink;

			// Low-pass ~900 Hz so crowd sounds warm and distant rather than airy hiss
			lpOut = lpOut * 0.78f + hpOut * 0.22f;

			float t = i / (float)SampleRate;
			// Slow natural stadium swell wave (seamless period = duration)
			float wave = 0.80f + 0.14f * MathF.Sin(MathF.Tau * t / duration) + 0.06f * MathF.Sin(MathF.Tau * 3f * t / duration);
			raw[i] = lpOut * wave;
		}

		// Crossfade tail into head over 0.35s for a 100% click-free seamless loop
		int fade = Math.Min(count / 8, (int)(SampleRate * 0.35f));
		byte[] pcm = new byte[count * 2];
		for (int i = 0; i < count; i++)
		{
			float v = raw[i];
			if (i < fade)
			{
				float a = i / (float)fade;
				v = raw[i] * a + raw[count - fade + i] * (1f - a);
			}
			short sample = (short)Math.Clamp(v * amp * 32767f, -32767f, 32767f);
			pcm[i * 2] = (byte)(sample & 0xFF);
			pcm[i * 2 + 1] = (byte)((sample >> 8) & 0xFF);
		}

		return MakeWav(pcm, loop: true);
	}

	// Stadium roar (goal/corner cheer) or gasp (post/near-miss ooh)
	private static AudioStreamWav BuildCrowdSwell(float duration, float amp, bool isRoar)
	{
		int count = (int)(SampleRate * duration);
		byte[] pcm = new byte[count * 2];
		var rng = new Random(isRoar ? 8881 : 3331);
		float b0 = 0f, b1 = 0f, b2 = 0f;

		for (int i = 0; i < count; i++)
		{
			float norm = i / (float)count;
			float env = isRoar
				? (norm < 0.12f ? norm / 0.12f : MathF.Pow(1f - (norm - 0.12f) / 0.88f, 1.35f))
				: MathF.Sin(MathF.Pow(norm, 0.72f) * MathF.PI);

			float white = (float)(rng.NextDouble() * 2.0 - 1.0);
			b0 = 0.992f * b0 + white * 0.055f;
			b1 = 0.960f * b1 + white * 0.075f;
			b2 = 0.880f * b2 + white * (isRoar ? 0.14f : 0.09f);
			float crowd = (b0 + b1 + b2) * (isRoar ? 1.85f : 1.45f);

			short sample = (short)Math.Clamp(crowd * env * amp * 32767f, -32767f, 32767f);
			pcm[i * 2] = (byte)(sample & 0xFF);
			pcm[i * 2 + 1] = (byte)((sample >> 8) & 0xFF);
		}

		return MakeWav(pcm);
	}
}

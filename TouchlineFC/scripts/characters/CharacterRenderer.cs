using Godot;

namespace FiveASideFC.Characters;

/// <summary>
/// Dual-scale 16-bit pixel-art character renderer.
/// Supports both Card48 (48x48 expressive arcade sprite) and Pitch24 (24x24 compact 5v5 pitch sprite)
/// from the exact same AppearanceConfig.
/// </summary>
public partial class CharacterRenderer : Node2D
{
	private const string PaletteShaderPath = "res://assets/shaders/pixel_palette.gdshader";

	[Export] public CharacterScaleMode ScaleMode { get; set; } = CharacterScaleMode.Card48;
	[Export] public bool EnableIdleAnimation { get; set; } = true;

	public static readonly Color DefaultInk = new(0.095f, 0.102f, 0.18f, 1.0f);
	private static Shader? _cachedPaletteShader;
	private static readonly System.Collections.Generic.Dictionary<uint, ShaderMaterial> _sharedMaterials = new();

	private float _animTime;
	private float _animPhaseOffset;

	private Node2D _rigRoot = null!;
	private Node2D _lowerBodyPivot = null!;
	private Node2D _torsoPivot = null!;
	private Node2D _headPivot = null!;

	private Sprite2D _shadow = null!;
	private Sprite2D _boots = null!;
	private Sprite2D _legsSkin = null!;
	private Sprite2D _socks = null!;
	private Sprite2D _shorts = null!;
	private Sprite2D _jerseyBase = null!;
	private Sprite2D _jerseyPattern = null!;
	private Sprite2D _collar = null!;
	private Sprite2D _armsSkin = null!;
	private Sprite2D _sleeves = null!;
	private Sprite2D _neck = null!;
	private Sprite2D _hairBack = null!;
	private Sprite2D _face = null!;
	private Sprite2D _eyes = null!;
	private Sprite2D _eyebrows = null!;
	private Sprite2D _nose = null!;
	private Sprite2D _mouth = null!;
	private Sprite2D _hairFront = null!;
	private Sprite2D _facialHair = null!;
	private Sprite2D _accessory = null!;

	private bool _initialized;
	private AppearanceConfig? _pendingAppearance;
	private bool _inMatchMotion;
	private Vector2 _matchVel;
	private bool _matchKicking;
	private bool _matchCelebrating;
	private bool _matchGkDiving;

	public AppearanceConfig? CurrentAppearance { get; private set; }

	public override void _Ready()
	{
		TextureFilter = TextureFilterEnum.Nearest;
		EnsureInitialized();
		if (_pendingAppearance != null)
		{
			ApplyAppearance(_pendingAppearance);
			_pendingAppearance = null;
		}
	}

	public void SetMatchMotion(Vector2 velocity, bool kicking, bool celebrating, bool gkDiving)
	{
		_inMatchMotion = true;
		_matchVel = velocity;
		_matchKicking = kicking;
		_matchCelebrating = celebrating;
		_matchGkDiving = gkDiving;
	}

	public override void _Process(double delta)
	{
		if (!_initialized)
			return;

		_animTime += (float)delta;
		if (_inMatchMotion)
		{
			float speed = _matchVel.Length();
			float t = (_animTime + _animPhaseOffset);
			if (_matchCelebrating)
			{
				float jump = -Mathf.Abs(Mathf.Sin(t * 9.5f)) * 5.0f;
				_rigRoot.Position = new Vector2(0f, jump);
				_rigRoot.Rotation = Mathf.Sin(t * 8.0f) * 0.08f;
				_torsoPivot.Position = Vector2.Zero;
				_headPivot.Position = Vector2.Zero;
			}
			else if (_matchGkDiving)
			{
				float dir = _matchVel.Y >= 0f ? 1f : -1f;
				_rigRoot.Position = new Vector2(0f, -1f);
				_rigRoot.Rotation = dir * 0.42f;
			}
			else if (_matchKicking)
			{
				float dir = _matchVel.X >= 0f ? 1f : -1f;
				_rigRoot.Position = new Vector2(dir * 1.2f, -1.5f);
				_rigRoot.Rotation = dir * 0.22f;
			}
			else if (speed > 20f)
			{
				float strideRate = Mathf.Clamp(speed * 0.085f, 8f, 16f);
				float hop = -Mathf.Abs(Mathf.Sin(t * strideRate)) * 2.2f;
				float lean = Mathf.Clamp(_matchVel.X / 240f, -1f, 1f) * 0.08f + Mathf.Sin(t * strideRate) * 0.07f;
				_rigRoot.Position = new Vector2(0f, hop);
				_rigRoot.Rotation = lean;
				_torsoPivot.Position = new Vector2(0f, hop * 0.25f);
				_headPivot.Position = new Vector2(0f, hop * 0.25f);
			}
			else
			{
				float phase = Mathf.Sin(t * 4.2f);
				float pixelBob = phase > 0.35f ? -1f : 0f;
				_rigRoot.Position = Vector2.Zero;
				_rigRoot.Rotation = 0f;
				_torsoPivot.Position = new Vector2(0f, pixelBob);
				_headPivot.Position = new Vector2(0f, pixelBob);
			}
			return;
		}

		if (!EnableIdleAnimation)
			return;

		// Crisp 2-frame 16-bit pixel idle bob (snapped to whole pixels!)
		float idlePhase = Mathf.Sin((_animTime + _animPhaseOffset) * 4.2f);
		float idleBob = idlePhase > 0.35f ? -1f : 0f;
		_torsoPivot.Position = new Vector2(0f, idleBob);
		_headPivot.Position = new Vector2(0f, idleBob);
	}

	public void ApplyCharacter(CharacterData character)
	{
		_animPhaseOffset = (character.Seed % 1000UL) * 0.01f;
		ApplyAppearance(character.Appearance);
	}

	public void ApplyAppearance(AppearanceConfig config)
	{
		CurrentAppearance = config;
		if (!_initialized)
		{
			_pendingAppearance = config;
			return;
		}

		if (ScaleMode == CharacterScaleMode.Pitch24)
			ApplyPitch24(config);
		else
			ApplyCard48(config);
	}

	private void ApplyCard48(AppearanceConfig config)
	{
		UpdateSpriteOffsets(new Vector2(0f, -22f));

		var lib = CharacterComponentLibrary.Instance;
		var comp = lib.Data.Components;

		Color skinColor = Color.FromHtml(config.SkinToneHex);
		Color hairColor = Color.FromHtml(config.HairColorHex);
		Color jerseyPrimary = Color.FromHtml(config.JerseyPrimaryHex);
		Color jerseySecondary = Color.FromHtml(config.JerseySecondaryHex);
		Color shortsColor = Color.FromHtml(config.ShortsColorHex);
		Color socksColor = Color.FromHtml(config.SocksColorHex);
		Color bootsColor = Color.FromHtml(config.BootsColorHex);
		Color accColor = Color.FromHtml(config.AccessoryColorHex);

		// Subtle build proportions (kept close to 1.0 to preserve crisp pixel feel)
		_rigRoot.Scale = new Vector2(1.0f, config.HeightScale);
		_torsoPivot.Scale = new Vector2(config.ShoulderScale, 1.0f);
		_headPivot.Scale = Vector2.One;

		// Layer 1: Shadow
		_shadow.Texture = lib.GetTexture("res://assets/characters/pixel48/body_parts/shadow.png");

		// Layer 2: Boots
		SetTintedSprite(_boots, lib.GetTexture(lib.FindById(comp.Boots, config.BootsId)?.Texture), bootsColor);

		// Layer 3: Legs & Socks
		SetTintedSprite(_legsSkin, lib.GetTexture("res://assets/characters/pixel48/body_parts/legs_skin.png"), skinColor);
		SetTintedSprite(_socks, lib.GetTexture(lib.FindById(comp.Socks, config.SocksId)?.Texture), socksColor);

		// Layer 4: Shorts
		SetTintedSprite(_shorts, lib.GetTexture(lib.FindById(comp.Shorts, config.ShortsId)?.Texture), shortsColor);

		// Layer 5: Body & Jersey
		SetTintedSprite(_jerseyBase, lib.GetTexture("res://assets/characters/pixel48/kits/jersey_base.png"), jerseyPrimary);
		_jerseyPattern.Texture = lib.GetTexture(lib.FindById(comp.JerseyPatterns, config.JerseyPatternId)?.Texture);
		_jerseyPattern.SelfModulate = jerseySecondary;
		SetTintedSprite(_collar, lib.GetTexture(lib.FindById(comp.Collars, config.CollarId)?.Texture), jerseySecondary);

		// Layer 6: Arms & Sleeves
		SetTintedSprite(_armsSkin, lib.GetTexture("res://assets/characters/pixel48/body_parts/arms_skin.png"), skinColor);
		SetTintedSprite(_sleeves, lib.GetTexture(lib.FindById(comp.Sleeves, config.SleevesId)?.Texture), jerseyPrimary);

		// Layer 7: Neck & Back Hair
		SetTintedSprite(_neck, lib.GetTexture("res://assets/characters/pixel48/body_parts/neck.png"), skinColor);
		var hairEntry = lib.FindById(comp.Hairstyles, config.HairId);
		SetTintedSprite(_hairBack, lib.GetTexture(hairEntry?.BackTexture), hairColor);

		// Layer 8: Face
		SetTintedSprite(_face, lib.GetTexture(lib.FindById(comp.Faces, config.FaceId)?.Texture), skinColor);

		// Layer 9: Eyes, Eyebrows, Nose, Mouth
		Color naturalFacialColor = hairColor.S > 0.55f ? Color.FromHtml("#3A2B22") : hairColor.Darkened(0.10f);
		_eyes.Texture = lib.GetTexture(lib.FindById(comp.Eyes, config.EyesId)?.Texture);
		SetTintedSprite(_eyebrows, lib.GetTexture(lib.FindById(comp.Eyebrows, config.EyebrowsId)?.Texture), naturalFacialColor);
		_nose.Texture = lib.GetTexture(lib.FindById(comp.Noses, config.NoseId)?.Texture);
		_mouth.Texture = lib.GetTexture(lib.FindById(comp.Mouths, config.MouthId)?.Texture);

		// Layer 10: Hair Front
		SetTintedSprite(_hairFront, lib.GetTexture(hairEntry?.Texture), hairColor);

		// Layer 11: Facial Hair (stays natural dark/brown even on dyed pink/blue/green hairstyles)
		SetTintedSprite(_facialHair, lib.GetTexture(lib.FindById(comp.FacialHair, config.FacialHairId)?.Texture), naturalFacialColor);

		// Layer 12: Accessories
		var accEntry = lib.FindById(comp.Accessories, config.AccessoryId);
		var accTex = lib.GetTexture(accEntry?.Texture);
		if (accEntry != null && accEntry.HasTag("untinted"))
		{
			_accessory.Material = null;
			_accessory.Texture = accTex;
		}
		else
		{
			SetTintedSprite(_accessory, accTex, accColor);
		}

		ReparentAccessory(config.AccessoryId);
	}

	private void ApplyPitch24(AppearanceConfig config)
	{
		UpdateSpriteOffsets(new Vector2(0f, -10f));

		var lib = CharacterComponentLibrary.Instance;
		var comp = lib.Data.Components;

		Color skinColor = Color.FromHtml(config.SkinToneHex);
		Color hairColor = Color.FromHtml(config.HairColorHex);
		Color jerseyPrimary = Color.FromHtml(config.JerseyPrimaryHex);
		Color jerseySecondary = Color.FromHtml(config.JerseySecondaryHex);
		Color shortsColor = Color.FromHtml(config.ShortsColorHex);
		Color socksColor = Color.FromHtml(config.SocksColorHex);
		Color bootsColor = Color.FromHtml(config.BootsColorHex);
		Color accColor = Color.FromHtml(config.AccessoryColorHex);

		_rigRoot.Scale = Vector2.One;
		_torsoPivot.Scale = Vector2.One;
		_headPivot.Scale = Vector2.One;

		_shadow.Texture = lib.GetTexture("res://assets/characters/pixel24/body_parts/shadow.png");
		SetTintedSprite(_boots, lib.GetTexture("res://assets/characters/pixel24/body_parts/boots.png"), bootsColor);
		_legsSkin.Texture = null;
		SetTintedSprite(_socks, lib.GetTexture("res://assets/characters/pixel24/body_parts/socks.png"), socksColor);
		SetTintedSprite(_shorts, lib.GetTexture("res://assets/characters/pixel24/kits/shorts.png"), shortsColor);

		SetTintedSprite(_jerseyBase, lib.GetTexture("res://assets/characters/pixel24/kits/jersey_base.png"), jerseyPrimary);
		_jerseyPattern.Texture = lib.GetTexture(lib.FindById(comp.JerseyPatterns, config.JerseyPatternId)?.PitchTexture);
		_jerseyPattern.SelfModulate = jerseySecondary;

		_collar.Texture = null;
		_armsSkin.Texture = null;
		_sleeves.Texture = null;
		_neck.Texture = null;
		_hairBack.Texture = null;

		SetTintedSprite(_face, lib.GetTexture("res://assets/characters/pixel24/faces/head.png"), skinColor);
		_eyes.Texture = lib.GetTexture("res://assets/characters/pixel24/facial_features/eyes.png");
		_eyebrows.Texture = null;
		_nose.Texture = null;
		_mouth.Texture = null;

		var hairEntry = lib.FindById(comp.Hairstyles, config.HairId);
		SetTintedSprite(_hairFront, lib.GetTexture(hairEntry?.PitchTexture), hairColor);

		var facialEntry = lib.FindById(comp.FacialHair, config.FacialHairId);
		Color naturalFacialColor = hairColor.S > 0.55f ? Color.FromHtml("#3A2B22") : hairColor.Darkened(0.10f);
		SetTintedSprite(_facialHair, lib.GetTexture(facialEntry?.PitchTexture), naturalFacialColor);

		var accEntry = lib.FindById(comp.Accessories, config.AccessoryId);
		var accTex = lib.GetTexture(accEntry?.PitchTexture);
		if (accEntry != null && accEntry.HasTag("untinted"))
		{
			_accessory.Material = null;
			_accessory.Texture = accTex;
		}
		else
		{
			SetTintedSprite(_accessory, accTex, accColor);
		}

		ReparentAccessory(config.AccessoryId);
	}

	private void ReparentAccessory(string accessoryId)
	{
		bool bodyAccessory = accessoryId is "wristbands" or "captain_armband" or "gk_gloves";
		Node targetParent = bodyAccessory ? _torsoPivot : _headPivot;
		if (_accessory.GetParent() != targetParent)
		{
			_accessory.GetParent()?.RemoveChild(_accessory);
			targetParent.AddChild(_accessory);
		}
	}

	private void UpdateSpriteOffsets(Vector2 offset)
	{
		_shadow.Offset = offset;
		_boots.Offset = offset;
		_legsSkin.Offset = offset;
		_socks.Offset = offset;
		_shorts.Offset = offset;
		_jerseyBase.Offset = offset;
		_jerseyPattern.Offset = offset;
		_collar.Offset = offset;
		_armsSkin.Offset = offset;
		_sleeves.Offset = offset;
		_neck.Offset = offset;
		_hairBack.Offset = offset;
		_face.Offset = offset;
		_eyes.Offset = offset;
		_eyebrows.Offset = offset;
		_nose.Offset = offset;
		_mouth.Offset = offset;
		_hairFront.Offset = offset;
		_facialHair.Offset = offset;
		_accessory.Offset = offset;
	}

	private void EnsureInitialized()
	{
		if (_initialized)
			return;

		_cachedPaletteShader ??= ResourceLoader.Load<Shader>(PaletteShaderPath);

		_rigRoot = GetOrCreatePivot(this, "RigRoot");
		_lowerBodyPivot = GetOrCreatePivot(_rigRoot, "LowerBodyPivot");
		_torsoPivot = GetOrCreatePivot(_rigRoot, "TorsoPivot");
		_headPivot = GetOrCreatePivot(_rigRoot, "HeadPivot");

		_shadow = CreateLayerSprite(_rigRoot, "Shadow", 1);
		_boots = CreateLayerSprite(_lowerBodyPivot, "Boots", 2);
		_legsSkin = CreateLayerSprite(_lowerBodyPivot, "LegsSkin", 3);
		_socks = CreateLayerSprite(_lowerBodyPivot, "Socks", 3);
		_shorts = CreateLayerSprite(_lowerBodyPivot, "Shorts", 4);

		_jerseyBase = CreateLayerSprite(_torsoPivot, "JerseyBase", 5);
		_jerseyPattern = CreateLayerSprite(_torsoPivot, "JerseyPattern", 5);
		_collar = CreateLayerSprite(_torsoPivot, "Collar", 5);
		_armsSkin = CreateLayerSprite(_torsoPivot, "ArmsSkin", 6);
		_sleeves = CreateLayerSprite(_torsoPivot, "Sleeves", 6);

		_hairBack = CreateLayerSprite(_headPivot, "HairBack", 7);
		_neck = CreateLayerSprite(_headPivot, "Neck", 7);
		_face = CreateLayerSprite(_headPivot, "Face", 8);
		_eyes = CreateLayerSprite(_headPivot, "Eyes", 9);
		_eyebrows = CreateLayerSprite(_headPivot, "Eyebrows", 9);
		_nose = CreateLayerSprite(_headPivot, "Nose", 9);
		_mouth = CreateLayerSprite(_headPivot, "Mouth", 9);
		_hairFront = CreateLayerSprite(_headPivot, "HairFront", 10);
		_facialHair = CreateLayerSprite(_headPivot, "FacialHair", 11);
		_accessory = CreateLayerSprite(_headPivot, "Accessory", 12);

		_initialized = true;
	}

	private static Node2D GetOrCreatePivot(Node parent, string name)
	{
		var existing = parent.GetNodeOrNull<Node2D>(name);
		if (existing != null)
			return existing;

		var node = new Node2D { Name = name };
		parent.AddChild(node);
		return node;
	}

	private static Sprite2D CreateLayerSprite(Node parent, string name, int zIndex)
	{
		var existing = parent.GetNodeOrNull<Sprite2D>(name);
		if (existing != null)
		{
			existing.ZIndex = zIndex;
			existing.TextureFilter = TextureFilterEnum.Nearest;
			return existing;
		}

		var sprite = new Sprite2D
		{
			Name = name,
			ZIndex = zIndex,
			Centered = true,
			TextureFilter = TextureFilterEnum.Nearest
		};
		parent.AddChild(sprite);
		return sprite;
	}

	private void SetTintedSprite(Sprite2D sprite, Texture2D? texture, Color tintColor)
	{
		sprite.Texture = texture;
		if (texture == null || _cachedPaletteShader == null)
			return;

		// Share immutable ShaderMaterials by color across ALL sprites (cuts ~2,000+ material allocations to ~45)
		uint key = tintColor.ToRgba32();
		if (!_sharedMaterials.TryGetValue(key, out var mat))
		{
			mat = new ShaderMaterial { Shader = _cachedPaletteShader };
			mat.SetShaderParameter("tint_color", tintColor);
			_sharedMaterials[key] = mat;
		}
		sprite.Material = mat;
	}
}

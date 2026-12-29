using System;
using FiveASideFC.Squad;
using Godot;

namespace FiveASideFC.UI;

/// <summary>
/// Crisp custom-drawn team crest / badge control (6 shapes × 6 emblems × 2 custom colors).
/// Zero extra PNG bloat; scales razor-sharp across top bar (26px), scoreboard (28px), and designer (96px).
/// </summary>
public partial class ClubBadgeControl : Control
{
	private BadgeShape _shape = BadgeShape.Shield;
	private BadgeEmblem _emblem = BadgeEmblem.Star;
	private Color _primary = Color.FromHtml("#1FA968");
	private Color _secondary = Color.FromHtml("#F8FAFC");

	public ClubBadgeControl()
	{
		MouseFilter = MouseFilterEnum.Ignore;
		CustomMinimumSize = new Vector2(28, 28);
	}

	public void Apply(BadgeShape shape, BadgeEmblem emblem, string primaryHex, string secondaryHex)
	{
		_shape = shape;
		_emblem = emblem;
		_primary = Color.FromHtml(primaryHex);
		_secondary = Color.FromHtml(secondaryHex);
		QueueRedraw();
	}

	public void ApplyFromClub(ClubIdentityData data) =>
		Apply(data.BadgeShape, data.BadgeEmblem, data.BadgePrimaryHex, data.BadgeSecondaryHex);

	public override void _Draw()
	{
		float s = Mathf.Min(Size.X, Size.Y);
		if (s <= 4f) return;
		Vector2 c = Size * 0.5f;
		float r = s * 0.44f;
		Color ink = new(0.06f, 0.07f, 0.10f, 0.96f);
		float borderW = Mathf.Max(1.4f, s * 0.07f);

		// Draw outer shield / crest shape
		Vector2[] poly = BuildShapePolygon(c, r, _shape);
		if (_shape == BadgeShape.Circle)
		{
			DrawCircle(c, r, _primary);
			DrawArc(c, r, 0f, Mathf.Tau, 24, _secondary, borderW);
			DrawArc(c, r + borderW * 0.4f, 0f, Mathf.Tau, 24, ink, Mathf.Max(1f, s * 0.035f));
		}
		else
		{
			DrawColoredPolygon(poly, _primary);
			DrawPolylineClose(poly, _secondary, borderW);
			DrawPolylineClose(BuildShapePolygon(c, r + borderW * 0.35f, _shape), ink, Mathf.Max(1f, s * 0.035f));
		}

		// Draw centered inner emblem
		float er = r * 0.48f;
		switch (_emblem)
		{
			case BadgeEmblem.Star:
			{
				var pts = new Vector2[10];
				for (int i = 0; i < 10; i++)
				{
					float ang = -Mathf.Pi * 0.5f + i * Mathf.Pi / 5f;
					float rad = (i % 2 == 0) ? er * 1.12f : er * 0.48f;
					pts[i] = c + new Vector2(Mathf.Cos(ang) * rad, Mathf.Sin(ang) * rad);
				}
				DrawColoredPolygon(pts, _secondary);
				break;
			}
			case BadgeEmblem.Ball:
			{
				DrawCircle(c, er * 0.90f, _secondary);
				DrawArc(c, er * 0.90f, 0f, Mathf.Tau, 16, ink, Mathf.Max(1f, s * 0.04f));
				DrawCircle(c, er * 0.32f, ink);
				break;
			}
			case BadgeEmblem.Crown:
			{
				Vector2[] cr =
				{
					c + new Vector2(-er * 0.95f, er * 0.55f),
					c + new Vector2(-er * 0.95f, -er * 0.35f),
					c + new Vector2(-er * 0.38f, er * 0.08f),
					c + new Vector2(0f, -er * 0.62f),
					c + new Vector2(er * 0.38f, er * 0.08f),
					c + new Vector2(er * 0.95f, -er * 0.35f),
					c + new Vector2(er * 0.95f, er * 0.55f)
				};
				DrawColoredPolygon(cr, _secondary);
				break;
			}
			case BadgeEmblem.Bolt:
			{
				Vector2[] bt =
				{
					c + new Vector2(er * 0.18f, -er * 0.95f),
					c + new Vector2(-er * 0.62f, er * 0.08f),
					c + new Vector2(-er * 0.02f, er * 0.08f),
					c + new Vector2(-er * 0.24f, er * 0.95f),
					c + new Vector2(er * 0.62f, -er * 0.14f),
					c + new Vector2(er * 0.04f, -er * 0.14f)
				};
				DrawColoredPolygon(bt, _secondary);
				break;
			}
			case BadgeEmblem.Stripes:
			{
				float w = er * 0.30f;
				DrawRect(new Rect2(c.X - er * 0.68f, c.Y - er * 0.80f, w, er * 1.60f), _secondary);
				DrawRect(new Rect2(c.X - w * 0.5f, c.Y - er * 0.92f, w, er * 1.84f), _secondary);
				DrawRect(new Rect2(c.X + er * 0.68f - w, c.Y - er * 0.80f, w, er * 1.60f), _secondary);
				break;
			}
			case BadgeEmblem.Chevron:
			{
				Vector2[] ch =
				{
					c + new Vector2(-er * 0.88f, er * 0.15f),
					c + new Vector2(0f, -er * 0.62f),
					c + new Vector2(er * 0.88f, er * 0.15f)
				};
				DrawPolyline(ch, _secondary, Mathf.Max(2f, s * 0.11f));
				Vector2[] ch2 =
				{
					c + new Vector2(-er * 0.68f, er * 0.62f),
					c + new Vector2(0f, 0f),
					c + new Vector2(er * 0.68f, er * 0.62f)
				};
				DrawPolyline(ch2, _secondary, Mathf.Max(1.6f, s * 0.085f));
				break;
			}
		}
	}

	private void DrawPolylineClose(Vector2[] pts, Color col, float width)
	{
		for (int i = 0; i < pts.Length; i++)
			DrawLine(pts[i], pts[(i + 1) % pts.Length], col, width);
	}

	private static Vector2[] BuildShapePolygon(Vector2 c, float r, BadgeShape shape) => shape switch
	{
		BadgeShape.Diamond => new[]
		{
			c + new Vector2(0f, -r * 1.05f),
			c + new Vector2(r * 0.92f, 0f),
			c + new Vector2(0f, r * 1.05f),
			c + new Vector2(-r * 0.92f, 0f)
		},
		BadgeShape.Hex => new[]
		{
			c + new Vector2(0f, -r),
			c + new Vector2(r * 0.90f, -r * 0.48f),
			c + new Vector2(r * 0.90f, r * 0.48f),
			c + new Vector2(0f, r),
			c + new Vector2(-r * 0.90f, r * 0.48f),
			c + new Vector2(-r * 0.90f, -r * 0.48f)
		},
		BadgeShape.Banner => new[]
		{
			c + new Vector2(-r * 0.85f, -r * 0.95f),
			c + new Vector2(r * 0.85f, -r * 0.95f),
			c + new Vector2(r * 0.85f, r * 0.42f),
			c + new Vector2(0f, r * 1.05f),
			c + new Vector2(-r * 0.85f, r * 0.42f)
		},
		BadgeShape.Crest => new[]
		{
			c + new Vector2(-r * 0.90f, -r * 0.72f),
			c + new Vector2(-r * 0.35f, -r * 1.02f),
			c + new Vector2(r * 0.35f, -r * 1.02f),
			c + new Vector2(r * 0.90f, -r * 0.72f),
			c + new Vector2(r * 0.76f, r * 0.40f),
			c + new Vector2(0f, r * 1.04f),
			c + new Vector2(-r * 0.76f, r * 0.40f)
		},
		_ => new[] // Shield
		{
			c + new Vector2(-r * 0.88f, -r * 0.88f),
			c + new Vector2(r * 0.88f, -r * 0.88f),
			c + new Vector2(r * 0.82f, r * 0.22f),
			c + new Vector2(0f, r * 1.04f),
			c + new Vector2(-r * 0.82f, r * 0.22f)
		}
	};
}

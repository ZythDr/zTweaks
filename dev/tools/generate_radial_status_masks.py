#!/usr/bin/env python3
"""Generate Classic Glow and Modern Satin textures for zTweaks' radial bars."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image

SIZE = 512
REFERENCE_INNER_RADIUS = 73  # 150px Minimap radius, with the default -2px inset.
OUTER_RADIUS_RATIO = 0.498  # Leave two texture pixels for a fully transparent antialias edge.
ALPHA_STOPS = ((0.00, 1.00), (0.30, 1.00), (0.50, 0.85), (0.75, 0.45), (1.00, 0.00))
GLOW_SPARK_ALPHA_STOPS = (
    (0.00, 1.00), (0.20, 1.00), (0.35, 0.90), (0.50, 0.65),
    (0.70, 0.25), (0.90, 0.04), (1.00, 0.00),
)
GLOW_SPARK_EDGE_FEATHER = .15  # Fraction of the tangential width, per side.
OUTPUT = Path(__file__).resolve().parents[2] / 'Media'


def smooth_profile(position, stops):
    """Interpolate alpha or brightness keyframes with a smooth curve per interval."""
    result = np.zeros_like(position)
    for (start, start_alpha), (end, end_alpha) in zip(stops, stops[1:]):
        in_segment = (position >= start) & (position <= end)
        amount = np.clip((position - start) / (end - start), 0, 1)
        smooth = amount * amount * (3 - 2 * amount)
        result[in_segment] = start_alpha + (end_alpha - start_alpha) * smooth[in_segment]
    result[position >= stops[-1][0]] = stops[-1][1]
    return result


def save_taper(alpha, texture_step, side=None):
    """Write a full ring or a strict left/right half-ring using the same geometry."""
    masked_alpha = alpha.copy()
    if side == 'left':
        masked_alpha[:, SIZE // 2:] = 0
    elif side == 'right':
        masked_alpha[:, :SIZE // 2] = 0

    white = Image.new('L', (SIZE, SIZE), 255)
    alpha_image = Image.fromarray(masked_alpha, 'L')
    suffix = '' if side is None else side.title()
    Image.merge('RGBA', (white, white, white, alpha_image)).save(
        OUTPUT / f'RadialStatusTaper{texture_step:02d}{suffix}.tga')

def generate_glow_spark():
    width, height = 32, 128
    # The top of the unrotated texture faces outward at twelve o'clock.
    radial = np.linspace(1, 0, height)
    tangent = np.linspace(0, 1, width)
    edge_distance = np.minimum(tangent, 1 - tangent)
    edge_alpha = np.clip(edge_distance / GLOW_SPARK_EDGE_FEATHER, 0, 1)
    alpha = smooth_profile(radial, GLOW_SPARK_ALPHA_STOPS)[:, None] * edge_alpha
    spark = Image.new('RGBA', (width, height), 'white')
    spark.putalpha(Image.fromarray(np.rint(alpha * 255).astype(np.uint8)))
    spark.save(OUTPUT / 'RadialStatusGlowSpark.tga', compression='tga_rle')


def generate_classic():
    axis = (np.arange(SIZE * 4, dtype=np.float32) + 0.5) / 4.0 - SIZE / 2
    x, y = np.meshgrid(axis, axis)
    radius = np.sqrt(x * x + y * y) / SIZE
    side_strength = np.divide(np.abs(x), np.sqrt(x * x + y * y), out=np.zeros_like(radius), where=radius > 0)

    for texture_step in range(1, 11):
        band_width_pixels = texture_step * 2
        outer_reference = REFERENCE_INNER_RADIUS + band_width_pixels
        inner_ratio = OUTER_RADIUS_RATIO * REFERENCE_INNER_RADIUS / outer_reference
        max_width = OUTER_RADIUS_RATIO - inner_ratio
        min_width = min(max_width, max(1.4, band_width_pixels * 0.24) / (2 * outer_reference))
        band_width = min_width + (max_width - min_width) * side_strength
        along_band = np.clip((radius - inner_ratio) / np.maximum(band_width, 1e-8), 0, 1)
        inside = (radius >= inner_ratio) & (radius <= inner_ratio + band_width)
        fade = smooth_profile(along_band, ALPHA_STOPS)
        alpha = np.where(inside, fade, 0)
        alpha8 = np.clip(np.rint(alpha * 255), 0, 255).astype(np.uint8)
        alpha_image = Image.fromarray(alpha8, 'L').resize((SIZE, SIZE), Image.Resampling.LANCZOS)
        final_axis = (np.arange(SIZE, dtype=np.float32) + 0.5) - SIZE / 2
        final_x, final_y = np.meshgrid(final_axis, final_axis)
        final_radius = np.sqrt(final_x * final_x + final_y * final_y) / SIZE
        alpha_final = np.asarray(alpha_image).copy()
        alpha_final[(final_radius < inner_ratio) | (final_radius >= OUTER_RADIUS_RATIO)] = 0
        save_taper(alpha_final, texture_step)
        save_taper(alpha_final, texture_step, 'left')
        save_taper(alpha_final, texture_step, 'right')

        # Give the halo its own canvas so its soft tail extends beyond the core.
        halo_width = 3 + band_width_pixels * .35
        distance = radius * (outer_reference + halo_width) / OUTER_RADIUS_RATIO - REFERENCE_INNER_RADIUS
        tip = max(1.4, band_width_pixels * .24)
        core_width = tip + (band_width_pixels - tip) * side_strength
        falloff = np.maximum(distance - core_width * .45, 0) / (core_width * .55 + halo_width)
        intensity = np.where(distance >= 0, np.maximum(1 - falloff, 0) ** 2, 0)
        halo = Image.fromarray(np.rint(intensity * 255).astype(np.uint8)).resize(
            (SIZE, SIZE), Image.Resampling.LANCZOS)
        for side, bounds in (('Left', (0, 0, SIZE // 2, SIZE)), ('Right', (SIZE // 2, 0, SIZE, SIZE))):
            alpha = Image.new('L', halo.size)
            alpha.paste(halo.crop(bounds), bounds)
            image = Image.new('RGBA', halo.size, 'white')
            image.putalpha(alpha)
            image.save(OUTPUT / f'RadialStatusHalo{texture_step:02d}{side}.tga', compression='tga_rle')


    SPARK_SIZE = 64
    spark_axis = (np.arange(SPARK_SIZE, dtype=np.float32) + 0.5) / (SPARK_SIZE / 2) - 1
    spark_x, spark_y = np.meshgrid(spark_axis, spark_axis)
    spark_radius = np.sqrt(spark_x * spark_x + spark_y * spark_y)
    spark_alpha = 0.55 * np.exp(-3 * (spark_radius / 0.42) ** 2)
    spark_alpha[spark_radius >= 0.72] = 0
    spark_alpha8 = np.clip(np.rint(spark_alpha * 255), 0, 255).astype(np.uint8)
    spark_channel = Image.fromarray(np.full((SPARK_SIZE, SPARK_SIZE), 255, dtype=np.uint8), 'L')
    spark_alpha_channel = Image.fromarray(spark_alpha8, 'L')
    Image.merge('RGBA', (spark_channel, spark_channel, spark_channel, spark_alpha_channel)).save(
        OUTPUT / 'RadialStatusSpark.tga')


# Match MODERN_TEXTURE_* in StatusBarSatin.lua. RGB is the surface; alpha is geometry.
SATIN_OUTER_RADIUS_RATIO = .492
SATIN_REFERENCE_RADIUS = 100
SATIN_MAX_WIDTH = 32
SATIN_RIM_WIDTH_RATIO = .0045
SATIN_BRIGHTNESS_STOPS = ((0, .65), (.15, .80), (.50, .95), (.80, 1), (1, .89))
SATIN_SEPARATOR_REACH = 7.0
SATIN_SEPARATOR_ALPHA_STOPS = (
    (0, .95), (.5, .80), (1, .65), (2, .42), (3, .25), (4, .13),
    (5, .06), (6, .02), (7, 0),
)


def save_satin_halves(name, shade, alpha):
    rgba = np.repeat(shade[:, :, None], 4, axis=2)
    rgba[:, :, 3] = alpha
    rgba[alpha == 0] = 0
    rgba[:, SIZE // 2:] = 0
    for side, pixels in (("Left", rgba), ("Right", rgba[:, ::-1])):
        Image.fromarray(pixels).save(OUTPUT / f"RadialSatin{name}{side}.tga", compression="tga_rle")


def generate_satin():
    axis = np.arange(SIZE, dtype=np.float32) + .5 - SIZE / 2
    x, y = np.meshgrid(axis, axis)
    radius = np.hypot(x, y)
    outer = SIZE * SATIN_OUTER_RADIUS_RATIO

    def band(inner):
        # A one-texel coverage ramp gives a crisp edge without fading the core.
        coverage = np.clip(np.minimum(radius - inner, outer - radius) + .5, 0, 1)
        return np.rint(coverage * 255).astype(np.uint8)

    for width in range(1, SATIN_MAX_WIDTH + 1):
        inner = outer * SATIN_REFERENCE_RADIUS / (SATIN_REFERENCE_RADIUS + width)
        profile = np.clip((radius - inner) / (outer - inner), 0, 1)
        shade = np.rint(smooth_profile(profile, SATIN_BRIGHTNESS_STOPS) * 255).astype(np.uint8)
        save_satin_halves(f"{width:02d}", shade, band(inner))

    save_satin_halves("Border", np.full_like(radius, 255, dtype=np.uint8),
                      band(outer - SIZE * SATIN_RIM_WIDTH_RATIO))
    # The segmented renderer samples this same shading across each radial slice.
    profile = (np.arange(64, dtype=np.float32) + .5) / 64
    shade = np.rint(smooth_profile(profile, SATIN_BRIGHTNESS_STOPS) * 255).astype(np.uint8)
    strip = np.broadcast_to(shade[::-1, None, None], (64, 16, 4)).copy()
    strip[:, :, 3] = 255
    strip[[0, -1], :, 3] = 128
    Image.fromarray(strip).save(OUTPUT / "RadialSatinStrip.tga", compression="tga_rle")


def generate_satin_separator():
    """Generate full annular masks with mirrored soft shadows at north and south."""
    supersampling = 4
    axis = (np.arange(SIZE * supersampling, dtype=np.float32) + .5) / supersampling - SIZE / 2
    x, y = np.meshgrid(axis, axis)
    radius = np.hypot(x, y)
    outer = SIZE * SATIN_OUTER_RADIUS_RATIO

    for width in range(1, SATIN_MAX_WIDTH + 1):
        inner = outer * SATIN_REFERENCE_RADIUS / (SATIN_REFERENCE_RADIUS + width)
        coverage = np.clip(np.minimum(radius - inner, outer - radius) * supersampling + .5, 0, 1)
        reference_radius = radius * SATIN_REFERENCE_RADIUS / outer
        angle_from_endpoint = np.arctan2(np.abs(x), np.abs(y))
        distance = angle_from_endpoint * reference_radius
        alpha = smooth_profile(distance / SATIN_SEPARATOR_REACH,
                               tuple((position / SATIN_SEPARATOR_REACH, value)
                                     for position, value in SATIN_SEPARATOR_ALPHA_STOPS))
        alpha = np.clip(alpha * coverage, 0, 1)
        alpha8 = np.rint(alpha * 255).astype(np.uint8)
        alpha_image = Image.fromarray(alpha8, 'L').resize(
            (SIZE, SIZE), Image.Resampling.LANCZOS)
        final_axis = np.arange(SIZE, dtype=np.float32) + .5 - SIZE / 2
        final_x, final_y = np.meshgrid(final_axis, final_axis)
        final_radius = np.hypot(final_x, final_y)
        final_inner = outer * SATIN_REFERENCE_RADIUS / (SATIN_REFERENCE_RADIUS + width)
        final_alpha = np.asarray(alpha_image).copy()
        final_alpha[(final_radius < final_inner) | (final_radius >= outer)] = 0
        image = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
        image.putalpha(Image.fromarray(final_alpha, 'L'))
        image.save(OUTPUT / f'RadialSatinShadow{width:02d}.tga', compression='tga_rle')


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--style", choices=("classic", "satin", "satin-shadow", "all"), default="all")
    style = parser.parse_args().style
    if style in ("classic", "all"):
        generate_classic()
        generate_glow_spark()
    if style in ("satin", "all"):
        generate_satin()
    if style in ("satin-shadow", "all"):
        generate_satin_separator()

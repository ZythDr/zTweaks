import unittest
from pathlib import Path

from PIL import Image, ImageChops


MEDIA = Path(__file__).resolve().parents[2] / "Media"


class RadialMaskTests(unittest.TestCase):
    def test_glow_spark_has_an_opaque_inward_edge_and_a_directional_falloff(self):
        with Image.open(MEDIA / "RadialStatusGlowSpark.tga") as spark:
            self.assertEqual(spark.mode, "RGBA")
            self.assertEqual(spark.getchannel("R").getextrema(), (255, 255))
            alpha = spark.getchannel("A")
            center = alpha.width // 2
            for position, opacity in ((0, 1), (.20, 1), (.35, .90), (.50, .65),
                                      (.70, .25), (.90, .04), (1, 0)):
                row = round((1 - position) * (alpha.height - 1))
                self.assertAlmostEqual(alpha.getpixel((center, row)) / 255, opacity, delta=.025)
            self.assertEqual(alpha.getpixel((0, alpha.height - 1)), 0)
            self.assertEqual(alpha.getpixel((alpha.width - 1, alpha.height - 1)), 0)

    def test_side_masks_confine_alpha_to_the_requested_semicircle(self):
        for index in range(1, 11):
            with self.subTest(index=index):
                left_path = MEDIA / f"RadialStatusTaper{index:02d}Left.tga"
                right_path = MEDIA / f"RadialStatusTaper{index:02d}Right.tga"
                with Image.open(left_path) as source:
                    self.assertEqual(source.format, "TGA")
                    self.assertEqual(source.mode, "RGBA")
                    self.assertEqual(source.size, (512, 512))
                    left = source.convert("RGBA")
                    left_alpha = left.getchannel("A")
                    self.assertIsNone(left_alpha.crop((256, 0, 512, 512)).getbbox(),
                        "left mask must be completely transparent on the right half")
                    self.assertGreater(left_alpha.histogram()[255], 0,
                        "the left-side mask should retain a fully opaque inner core")
                with Image.open(right_path) as source:
                    self.assertEqual(source.format, "TGA")
                    self.assertEqual(source.mode, "RGBA")
                    self.assertEqual(source.size, (512, 512))
                    right = source.convert("RGBA")
                    right_alpha = right.getchannel("A")
                    self.assertIsNone(right_alpha.crop((0, 0, 256, 512)).getbbox(),
                        "right mask must be completely transparent on the left half")

                self.assertIsNone(ImageChops.difference(
                    left_alpha.crop((0, 0, 256, 512)),
                    right_alpha.crop((256, 0, 512, 512)).transpose(Image.Transpose.FLIP_LEFT_RIGHT),
                ).getbbox(), "left and right tapered masks should mirror exactly")
                self.assertGreater(sum(left_alpha.histogram()[1:255]), 100,
                    "the side mask should retain its antialiased alpha gradient")

                for path in (left_path, right_path):
                    header = path.read_bytes()[:18]
                    self.assertEqual(header[16], 32, "side masks must be valid 32-bit RGBA TGAs")
                    self.assertEqual(header[17] & 0x0F, 8, "side masks must declare eight alpha bits")

    def test_endpoint_spark_is_a_small_soft_white_rgba_texture(self):
        path = MEDIA / "RadialStatusSpark.tga"
        with Image.open(path) as source:
            self.assertEqual(source.format, "TGA")
            self.assertEqual(source.mode, "RGBA")
            self.assertEqual(source.size, (64, 64))
            rgba = source.convert("RGBA")
            alpha = rgba.getchannel("A")
            self.assertGreater(alpha.getpixel((32, 32)), 100,
                "the center of the endpoint spark must glow")
            self.assertTrue(all(alpha.getpixel(point) == 0 for point in ((0, 0), (63, 0), (0, 63), (63, 63))),
                "the endpoint spark must fade fully transparent at each corner")
            self.assertGreater(sum(alpha.histogram()[1:255]), 100,
                "the endpoint spark must contain intermediate alpha values")
            rgb = rgba.convert("RGB")
            self.assertEqual(rgb.getcolors(64 * 64), [(64 * 64, (255, 255, 255))],
                "the spark should be neutral white so the StatusBar tint can color it")

        header = path.read_bytes()[:18]
        self.assertEqual(header[16], 32)
        self.assertEqual(header[17] & 0x0F, 8)

    def test_taper_masks_keep_a_narrow_core_then_fade_outward(self):
        widths = []
        for index in range(1, 11):
            path = MEDIA / f"RadialStatusTaper{index:02d}.tga"
            with Image.open(path) as source:
                self.assertEqual(source.format, "TGA")
                self.assertEqual(source.mode, "RGBA")
                self.assertEqual(source.size, (512, 512))
                alpha = source.convert("RGBA").getchannel("A")
                rgb = source.convert("RGB")
                self.assertEqual(rgb.getcolors(512 * 512), [(512 * 512, (255, 255, 255))],
                    "the radial mask should be neutral white with color stored only in alpha")

            header = path.read_bytes()[:18]
            self.assertEqual(header[16], 32, "the TGA must store 32-bit RGBA pixels")
            self.assertEqual(header[17] & 0x0F, 8, "the TGA descriptor must declare eight alpha bits")
            histogram = alpha.histogram()
            self.assertGreater(histogram[0], 0, "the outside of the glow must be transparent")
            self.assertGreater(histogram[255], 0, "the inner edge must include fully opaque pixels")
            self.assertGreater(sum(histogram[1:255]), 100,
                "the radial fade must contain many intermediate alpha values")

            profile = [alpha.getpixel((x, 256)) for x in range(64)]
            peak_index = max(range(len(profile)), key=profile.__getitem__)
            self.assertEqual(profile[0], 0, "the exterior must fade to transparency")
            self.assertGreaterEqual(profile[peak_index], 250, "the inner rim should retain a narrow solid strip")
            outward = profile[: peak_index + 1][::-1]
            self.assertTrue(
                all(left + 4 >= right for left, right in zip(outward, outward[1:])),
                "alpha should fade smoothly from the inner rim toward the outer edge",
            )
            widths.append(sum(value > 0 for value in profile))

        self.assertTrue(all(left < right for left, right in zip(widths, widths[1:])))

    def test_default_fill_matches_the_specified_inner_to_outer_alpha_profile(self):
        with Image.open(MEDIA / "RadialStatusTaper02.tga") as source:
            alpha = source.convert("RGBA").getchannel("A")

        # Sample horizontally, where the tapered channel is at its widest.
        # For Taper02 the inner-to-outer edge spans about 13 source pixels.
        samples = {
            "15%": alpha.getpixel((499, 256)),
            "25%": alpha.getpixel((501, 256)),
            "50%": alpha.getpixel((504, 256)),
            "75%": alpha.getpixel((507, 256)),
            "100%": alpha.getpixel((510, 256)),
        }
        self.assertGreaterEqual(samples["15%"], 245,
            "the inner edge should remain fully opaque through the first 15%")
        self.assertTrue(samples["25%"] >= 245,
            "the inner quarter should remain opaque")
        self.assertTrue(200 <= samples["50%"] <= 230,
            "the alpha near 50% should be close to the specified 85% opacity")
        self.assertTrue(100 <= samples["75%"] <= 130,
            "the alpha near 75% should be close to the specified 45% opacity")
        self.assertLessEqual(samples["100%"], 10,
            "the last antialiased texel should be nearly transparent")


if __name__ == "__main__":
    unittest.main()

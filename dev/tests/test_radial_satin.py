import unittest
from pathlib import Path

import numpy as np
from PIL import Image


MEDIA = Path(__file__).resolve().parents[2] / "Media"
SIZE = 512


class RadialSatinTests(unittest.TestCase):
    def read(self, name):
        path = MEDIA / f"RadialSatin{name}.tga"
        header = path.read_bytes()[:18]
        self.assertEqual(header[16], 32)
        self.assertEqual(header[17] & 15, 8)
        with Image.open(path) as image:
            self.assertEqual((image.format, image.mode, image.size), ("TGA", "RGBA", (SIZE, SIZE)))
            return np.asarray(image).copy()

    def test_satin_halves_meet_and_have_constant_width(self):
        axis = np.arange(SIZE) + .5 - SIZE / 2
        x, y = np.meshgrid(axis, axis)
        radius = np.hypot(x, y)
        outer = .492 * SIZE
        for width in range(1, 33):
            with self.subTest(width=width):
                left, right = (self.read(f"{width:02d}{side}") for side in ("Left", "Right"))
                np.testing.assert_array_equal(left, right[:, ::-1])
                self.assertFalse(left[:, SIZE // 2:, 3].any())
                self.assertFalse(right[:, :SIZE // 2, 3].any())
                ring = left + right
                alpha = ring[:, :, 3]
                inner = outer * 100 / (100 + width)
                core = (radius >= inner + .85) & (radius <= outer - .85)
                outside = (radius <= inner - .85) | (radius >= outer + .85)
                self.assertTrue((alpha[core] >= 245).all())
                self.assertFalse(alpha[outside].any())
                self.assertTrue(((alpha > 0) & (alpha < 245)).any())
                np.testing.assert_array_equal(ring[:, :, 0], ring[:, :, 1])
                np.testing.assert_array_equal(ring[:, :, 1], ring[:, :, 2])
                seam = (radius[:, SIZE // 2] > inner + .85) & (radius[:, SIZE // 2] < outer - .85) & (axis > 0)
                self.assertTrue(seam.any())
                self.assertTrue((alpha[seam, SIZE // 2 - 1:SIZE // 2 + 1] >= 245).all())

    def test_shading_and_independent_outer_border(self):
        surface = self.read("12Left")
        self.assertGreater(np.ptp(surface[:, :, 0][surface[:, :, 3] == 255]), 30)
        left, right = (self.read(f"Border{side}") for side in ("Left", "Right"))
        np.testing.assert_array_equal(left, right[:, ::-1])
        self.assertFalse(left[:, SIZE // 2:, 3].any())
        axis = np.arange(SIZE) + .5 - SIZE / 2
        x, y = np.meshgrid(axis, axis)
        radius = np.hypot(x, y)
        self.assertFalse(left[:, :, 3][radius < .480 * SIZE].any())
        self.assertTrue((left[:, :, 3] == 255).any())

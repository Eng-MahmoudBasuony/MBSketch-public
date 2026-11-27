import unittest
from pathlib import Path
from PIL import Image
from compare_pixels import frame_path, measure


class PixelComparisonTest(unittest.TestCase):
    def test_equal_alpha_ignores_transparent_rgb(self):
        self.assertEqual(measure(Image.new('RGBA', (2, 2), (0, 0, 0, 0)),
                                 Image.new('RGBA', (2, 2), (255, 0, 0, 0)))['alphaChangedPixels'], 0)

    def test_reports_actual_silhouette_difference(self):
        a = Image.new('RGBA', (2, 2))
        b = a.copy()
        b.putpixel((1, 0), (0, 0, 0, 255))
        result = measure(a, b)
        self.assertEqual(result['alphaChangedPixels'], 1)
        self.assertEqual(result['alphaAbsoluteError'], 255)
        self.assertEqual(result['silhouetteChangedPixelsAbove16'], 1)
        self.assertEqual(result['alphaDifferenceBox'], (1, 0, 2, 1))

    def test_rejects_size_mismatch(self):
        with self.assertRaises(ValueError):
            measure(Image.new('RGBA', (2, 2)), Image.new('RGBA', (3, 2)))

    def test_rejects_escaping_frame(self):
        with self.assertRaises(ValueError):
            frame_path(Path('/tmp/capture/results.json'), {'frameFile': '../outside.png'})


if __name__ == '__main__':
    unittest.main()

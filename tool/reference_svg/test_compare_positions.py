import unittest
from compare_positions import sampled_figures


class PositionTest(unittest.TestCase):
    def row(self, closed=False):
        return {'flattenedTransform': [2,0,0,1,10,20], 'figures': [
            {'start': [0,0], 'segments': [[[1,0],[1,0],[1,2]]], 'closed': closed}]}

    def test_affine_and_repeated_points(self):
        self.assertEqual(sampled_figures(self.row(), 5),
                         [[[10,20],[11,20],[12,20],[12,21],[12,22]]])

    def test_closed_returns_to_start(self):
        points = sampled_figures(self.row(True))[0]
        self.assertEqual(len(points), 101)
        self.assertEqual(points[0], points[-1])

    def test_degenerate_and_invalid(self):
        row = self.row()
        row['figures'][0]['segments'] = []
        self.assertEqual(sampled_figures(row), [[]])
        row['flattenedTransform'][0] = float('nan')
        with self.assertRaises(ValueError):
            sampled_figures(row)

    def test_comparison_measures_error_and_rejects_missing_samples(self):
        import copy
        from compare_positions import compare_positions
        original = {'schema': 1, 'runtime': 'test', 'inputSha256': 'same', 'cases': [dict(
            self.row(), id='line', paintBounds=[0,0,20,30])]}
        actual = copy.deepcopy(original)
        actual['cases'][0]['contourSamples'] = sampled_figures(self.row())
        self.assertEqual(compare_positions(original, actual)['cases'][0]['maxDistance'], 0)
        actual['cases'][0]['contourSamples'][0][50][0] += 3
        self.assertEqual(compare_positions(original, actual)['cases'][0]['maxDistance'], 3)
        actual['cases'][0]['contourSamples'][0].pop()
        with self.assertRaises(ValueError):
            compare_positions(original, actual)

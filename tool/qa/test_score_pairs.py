import io
import json
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

from score_pairs import summarize


class BlindScores(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root/'case').mkdir()
        self.write('case/report.json', {
            'expected': 'textOverlap', 'frames': 90,
            'before': {'issues': [{'code': 'textOverlap'}]},
            'after': {'issues': []},
        })
        self.write('key.json', {
            '1': {'1': ['case', 'B']},
            '2': {'1': ['case', 'A']},
        })
        self.ballots = {
            '1': {'1': ['B', [1, 2, 3], [4, 5, 4]]},
            '2': {'1': ['tie', [4, 4, 4], [4, 4, 4]]},
        }

    def write(self, name, data):
        (self.root/name).write_text(json.dumps(data))

    def result(self):
        self.write('ballots.json', self.ballots)
        with redirect_stdout(io.StringIO()) as output:
            summarize(self.root)
        return json.loads(output.getvalue())

    def test_flips_ratings_and_counts_ties(self):
        result = self.result()
        self.assertEqual(result['votes'], {'draft': 1, 'tie': 1})
        self.assertEqual(result['averages']['draft'], [4, 4.5, 4])
        self.assertEqual(result['averages']['original'], [2.5, 3, 3.5])

    def test_rejects_partial_panel(self):
        self.ballots.pop('2')
        with self.assertRaises(ValueError):
            self.result()

    def test_rejects_missing_pair(self):
        self.ballots['1'].clear()
        with self.assertRaises(ValueError):
            self.result()

    def test_rejects_invalid_rating(self):
        self.ballots['2']['1'][1][0] = 6
        with self.assertRaises(ValueError):
            self.result()


if __name__ == '__main__':
    unittest.main()

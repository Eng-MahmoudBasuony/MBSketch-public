import copy
import unittest
from analyze_joins import analyze


class JoinAnalysisValidation(unittest.TestCase):
    def setUp(self):
        self.capture = {'schema': 1, 'inputSha256': 'same', 'runtime': 'test', 'cases': [
            {'id': f'identity-{shape}-butt-bevel-4',
             'paintBounds': [0, 0, 10, 10], 'pixelBounds': [0, 0, 10, 10],
             'pens': [{'limit': 1}]} for shape in ['plain', 'repeat']]}

    def test_counts_reference_only_change(self):
        reference = copy.deepcopy(self.capture)
        reference['cases'][1]['paintBounds'][1] = -3
        reference['cases'][1]['pixelBounds'][1] = -3.25
        result = analyze(reference, self.capture)
        self.assertEqual(result['wpf']['changedPaintBounds'], 1)
        self.assertEqual(result['wpf']['changedPixelBounds'], 1)
        self.assertEqual(result['flutter']['changedPaintBounds'], 0)
        self.assertEqual(result['wpfPens'][0]['requestedMiterLimit'], 4)
        self.assertEqual(result['wpfPens'][0]['capturedPens'][0]['limit'], 1)

    def test_missing_partner_rejected(self):
        self.capture['cases'].pop()
        with self.assertRaises(ValueError):
            analyze(self.capture, self.capture)

    def test_input_mismatch_rejected(self):
        other = copy.deepcopy(self.capture)
        other['inputSha256'] = 'different'
        with self.assertRaises(ValueError):
            analyze(self.capture, other)

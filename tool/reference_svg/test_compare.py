import copy
import unittest
from compare import compare


class CaptureValidation(unittest.TestCase):
    def setUp(self):
        self.capture = {'schema': 1, 'inputSha256': 'same-input', 'runtime': 'test',
                        'cases': [{'id': 'a', 'paintBounds': [0, 0, 10, 10]}]}

    def test_enclosure_does_not_claim_equality(self):
        actual = copy.deepcopy(self.capture)
        actual['cases'][0]['paintBounds'] = [-1, -1, 11, 11]
        row = compare(self.capture, actual)['cases'][0]
        self.assertTrue(row['containsReferenceWithin1e-6'])
        self.assertFalse(row['equalWithin1e-6'])

    def test_crop_is_detected(self):
        actual = copy.deepcopy(self.capture)
        actual['cases'][0]['paintBounds'] = [1, 0, 10, 10]
        self.assertFalse(compare(self.capture, actual)['cases'][0]
                         ['containsReferenceWithin1e-6'])

    def test_different_inputs_are_rejected(self):
        actual = copy.deepcopy(self.capture)
        actual['inputSha256'] = 'different-input'
        with self.assertRaises(ValueError):
            compare(self.capture, actual)

    def test_missing_and_duplicate_cases_are_rejected(self):
        for cases in [[], self.capture['cases'] * 2]:
            actual = copy.deepcopy(self.capture)
            actual['cases'] = cases
            with self.assertRaises(ValueError):
                compare(self.capture, actual)


if __name__ == '__main__':
    unittest.main()

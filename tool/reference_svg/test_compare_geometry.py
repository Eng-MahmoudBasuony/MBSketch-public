import math
import unittest
from compare_geometry import flattened_length


class FlattenedLengthTest(unittest.TestCase):
    def test_affine_transform_and_closed_edge_are_counted_once(self):
        row = {'flattenedTransform': [2,0,0,3,10,20],
               'figures': [{'start':[0,0], 'segments':[[[3,4],[3,4]]], 'closed':True}]}
        self.assertAlmostEqual(flattened_length(row),2*math.hypot(6,12))
        row['figures'][0]['closed']=False
        self.assertAlmostEqual(flattened_length(row),math.hypot(6,12))

    def test_nonfinite_transform_is_rejected(self):
        with self.assertRaises(ValueError):
            flattened_length({'flattenedTransform':[1,0,0,1,0,float('nan')], 'figures':[]})

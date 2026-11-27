"""Protect the PCM acceptance metric against delayed sound and gain drift."""
import unittest
import numpy as np
from score_drawing_audio import score


class DrawingAudioScoreTest(unittest.TestCase):
    def setUp(self):
        self.rate = 48000
        self.source = np.full((self.rate * 2, 2), .01)
        self.mix = np.zeros_like(self.source)
        self.mix[self.rate // 2:self.rate] = .0018

    def test_accepts_bounded_pcm_quantization(self):
        self.mix[self.rate // 2:self.rate] += 1 / 32768
        # A biased count on a very quiet signal is measurable gain drift.
        self.assertFalse(score(self.mix, self.source, self.rate, [(.5, 1)], .18)['passed'])
        self.mix[self.rate // 2:self.rate:2] -= 2 / 32768
        self.assertTrue(score(self.mix, self.source, self.rate, [(.5, 1)], .18)['passed'])

    def test_rejects_decoder_packet_tail(self):
        self.mix[self.rate:round(self.rate * 1.055)] = .0018
        self.assertFalse(score(self.mix, self.source, self.rate, [(.5, 1)], .18)['passed'])

    def test_rejects_gain_drift(self):
        self.mix *= .9
        self.assertFalse(score(self.mix, self.source, self.rate, [(.5, 1)], .18)['passed'])


if __name__ == '__main__':
    unittest.main()

"""Unblind completed ballots. Keep votes separate from technical findings."""
import json
import sys
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean


def scores(values):
    if len(values) != 3 or any(type(n) is not int or not 1 <= n <= 5 for n in values):
        raise ValueError('Expected composition, legibility and motion scores from 1 to 5')
    return values


def summarize(root):
    key = json.loads((root/'key.json').read_text())
    ballots = json.loads((root/'ballots.json').read_text())
    if ballots.keys() != key.keys() or len(key) < 2:
        raise ValueError('Incomplete panel')
    votes = defaultdict(Counter)
    ratings = defaultdict(lambda: defaultdict(list))
    for judge, pairs in key.items():
        if pairs.keys() != ballots[judge].keys():
            raise ValueError(f'Incomplete ballot {judge}')
        for index, (case, side) in pairs.items():
            pick, a, b = ballots[judge][index]
            if pick not in ('A', 'B', 'tie') or side not in ('A', 'B'):
                raise ValueError('Invalid selection')
            result = 'tie' if pick == 'tie' else 'draft' if pick == side else 'original'
            votes[case][result] += 1
            for letter, values in [('A', a), ('B', b)]:
                variant = 'draft' if letter == side else 'original'
                ratings[case][variant].append(scores(values))
    for case, counts in sorted(votes.items()):
        report = json.loads((root/case/'report.json').read_text())
        expected = report['expected']
        before = [i['code'] for i in report['before']['issues']]
        after = [i['code'] for i in report['after']['issues']]
        print(json.dumps({
            'case': case, 'expected': expected, 'before': before, 'after': after,
            'votes': counts, 'frames': report['frames'],
            'averages': {k: [round(mean(column), 2) for column in zip(*v)]
                         for k, v in ratings[case].items()},
        }))


if __name__ == '__main__':
    summarize(Path(sys.argv[1]))

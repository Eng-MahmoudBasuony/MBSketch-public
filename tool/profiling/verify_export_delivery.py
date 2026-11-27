"""Verify a sandboxed picker probe's saved output from the external host.

Usage: python3 tool/profiling/verify_export_delivery.py PROBE_JSON OUTPUT_JSON
The app deliberately releases its selected-file lease after native delivery.
This host-side check needs no extra production entitlement or persistent grant.
"""
import hashlib
import json
import pathlib
import re
import sys


def verify(report):
    if not (
        report.get('releaseMode') is True
        and report.get('nativeSaveCompleted') is True
        and report.get('requiresHostVerification') is True
        and report.get('ownedFixtureCleanup') is True
        and report.get('cancelled') is False
    ):
        raise ValueError('Probe did not complete the required native Release save.')
    expected = report.get('sourceSha256', '')
    if not re.fullmatch(r'[0-9a-f]{64}', expected):
        raise ValueError('Probe source digest is missing or invalid.')
    destination = pathlib.Path(report['savedFile'])
    digest = hashlib.sha256()
    with destination.open('rb') as source:
        for chunk in iter(lambda: source.read(256 * 1024), b''):
            digest.update(chunk)
    size = destination.stat().st_size
    if digest.hexdigest() != expected or size != report['sourceBytes']:
        raise ValueError('Saved output does not match the encoded source.')
    return {
        **report,
        'deliveredSha256': digest.hexdigest(),
        'deliveredBytes': size,
        'hashesMatch': True,
        'passed': True,
        'status': 'verifiedByHost',
        'qualification': 'Independent host digest after native sandbox lease release; no additional production file grant.',
    }


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    report = verify(json.loads(pathlib.Path(sys.argv[1]).read_text()))
    pathlib.Path(sys.argv[2]).write_text(json.dumps(report, indent=2) + '\n')
    print('Verified saved output: SHA-256 and byte count match the encoded source.')


if __name__ == '__main__':
    main()

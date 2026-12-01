"""Qualification shared by the bounded runner and release preparation."""

import re


def flutter_suite_completed(last_line):
    return re.fullmatch(
        r"\d{2,}:\d{2}(?::\d{2})? \+[1-9]\d*(?: ~\d+)?: All tests passed!",
        last_line.strip(),
    ) is not None

#!/usr/bin/env python3
"""Flag common credentials and private infrastructure identifiers without printing values."""
import argparse
from pathlib import Path
import re
import subprocess
import sys

RULES = {
    "private key": r"-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY-----",
    "credential": r"\b(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_\w{20,}|AKIA[A-Z0-9]{16}|sk-[\w-]{24,}|xox[baprs]-[\w-]{12,})\b",
    "embedded password": r"https?://[^/\s:]+:[^@\s]+@",
    "literal secret": r"""(?i)\b(?:[\w-]*?(?:password|passwd|token|api[_-]?key|secret))["']?\s*[:=]\s*["']?[\w+/.-]{8,}""",
    "private address": r"(?<![\d.])(?:10\.\d{1,3}|192\.168|172\.(?:1[6-9]|2\d|3[01]))\.\d{1,3}\.\d{1,3}(?![\d.])",
    "local hostname": r"(?i)\b[a-z0-9-]+\.(?:lan|local|home\.arpa)\b",
    "email": r"(?i)\b(?!noreply@github\.com\b|git@github\.com:)[\w.+-]+@(?![\w.-]*noreply\.github\.com\b)[\w.-]+\.[a-z]{2,}\b",
}
PATTERNS = {label: re.compile(rule) for label, rule in RULES.items()}


def git(*args):
    return subprocess.check_output(["git", *args])


def scan(name, data):
    bad = False
    for index, line in enumerate(data.decode(errors="replace").splitlines(), 1):
        for label, pattern in PATTERNS.items():
            if pattern.search(line):
                print(f"{name}:{index} possible {label}", file=sys.stderr)
                bad = True
    return bad


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--history", action="store_true")
    parser.add_argument("base", nargs="?")
    args = parser.parse_args()
    bad = False
    for raw in git("ls-files", "-z", "--cached", "--others", "--exclude-standard").split(b"\0"):
        if not raw:
            continue
        path = Path(raw.decode())
        if path.is_symlink() or re.search(r"(^|/)(\.env(\..*)?|id_(rsa|ed25519)|.*\.(pem|p12|key))$", str(path)):
            print(f"Review sensitive file or link: {path}", file=sys.stderr)
            bad = True
        elif path.is_file():
            bad |= scan(path, path.read_bytes())
    if args.history:
        rev = "HEAD"
        if args.base:
            if not re.fullmatch("[a-f0-9]{40}", args.base):
                sys.exit("Expected a full base SHA")
            rev = args.base + "..HEAD"
        diff = git("log", "--format=%ae%n%ce%n%B", "--no-ext-diff", "--no-textconv",
                   "--diff-merges=first-parent", "-p", "-U0", rev)
        bad |= scan("commit history", diff)
    if bad:
        sys.exit("Review flagged values before publishing. Rotate any exposed credentials.")
    print("Sensitive data checks passed.")


if __name__ == "__main__":
    main()

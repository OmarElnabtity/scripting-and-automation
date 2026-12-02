#!/usr/bin/env python3
"""
Tool Name   : IntegrityGuard - File Integrity Checker
Description : Creates a "baseline" of SHA-256 hashes for every file inside a
              directory, and later compares the directory against that baseline
              to detect modified, new, or deleted files.
Usage       : python3 tool.py baseline <directory> [-b baseline.json]
              python3 tool.py check <directory> [-b baseline.json] [-r report.txt]
              python3 tool.py -h
Note        : Use this tool only on files and systems you own or are authorised
              to monitor.

Exit codes  : 0 = no changes found / baseline created
              1 = changes were detected
              2 = an error occurred (useful when the tool is used in scripts)
"""

import argparse
import hashlib
import json
import os
import sys
from datetime import datetime

# -----------------------------------------------------------------------------
# Global settings
# -----------------------------------------------------------------------------
VERSION = "1.0"
DEFAULT_BASELINE = "baseline.json"
CHUNK_SIZE = 65536  # Files are read in 64 KB blocks so large files do not fill the memory.


# -----------------------------------------------------------------------------
# Helper functions for printing messages
# -----------------------------------------------------------------------------
def info(message):
    """Prints a general information message."""
    print(f"[*] {message}")


def success(message):
    """Prints a message indicating that something worked."""
    print(f"[+] {message}")


def warn(message):
    """Prints a warning message (the tool continues running)."""
    print(f"[!] {message}")


def error(message):
    """Prints an error message to the error stream."""
    print(f"[-] {message}", file=sys.stderr)


# -----------------------------------------------------------------------------
# Core functions
# -----------------------------------------------------------------------------
def calculate_hash(file_path):
    """
    Returns the SHA-256 hash of a file.
    A hash works like a fingerprint: if even one byte of the file changes,
    the hash will be completely different.
    """
    sha256 = hashlib.sha256()
    with open(file_path, "rb") as file:
        # Read the file piece by piece until nothing is left.
        for chunk in iter(lambda: file.read(CHUNK_SIZE), b""):
            sha256.update(chunk)
    return sha256.hexdigest()


def validate_directory(directory):
    """
    Confirms that the given path exists and is a directory.
    Stops the program with a clear message if it is not.
    """
    if not os.path.exists(directory):
        error(f"The path '{directory}' does not exist.")
        sys.exit(2)
    if not os.path.isdir(directory):
        error(f"'{directory}' is not a directory.")
        sys.exit(2)


def scan_directory(directory, skip_files=()):
    """
    Walks through the directory (including sub-folders) and returns a dictionary
    that maps each file's relative path to its hash and size.
    Files that cannot be read are skipped and counted instead of crashing the tool.
    """
    results = {}
    skipped = 0
    skip_files = {os.path.abspath(path) for path in skip_files}

    for current_folder, _, file_names in os.walk(directory):
        for name in file_names:
            full_path = os.path.join(current_folder, name)

            # Ignore symbolic links and the baseline/report files themselves.
            if os.path.islink(full_path) or os.path.abspath(full_path) in skip_files:
                continue

            relative_path = os.path.relpath(full_path, directory)
            try:
                results[relative_path] = {
                    "hash": calculate_hash(full_path),
                    "size": os.path.getsize(full_path),
                }
            except (PermissionError, OSError) as problem:
                warn(f"Skipped '{relative_path}': {problem.strerror or problem}")
                skipped += 1

    return results, skipped


def save_baseline(directory, baseline_path):
    """Scans the directory and stores the results in a JSON baseline file."""
    info(f"Scanning '{directory}' ...")
    files, skipped = scan_directory(directory, skip_files=[baseline_path])

    baseline = {
        "created": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "directory": os.path.abspath(directory),
        "algorithm": "sha256",
        "files": files,
    }

    try:
        with open(baseline_path, "w", encoding="utf-8") as file:
            json.dump(baseline, file, indent=2)
    except OSError as problem:
        error(f"Could not write the baseline file '{baseline_path}': {problem.strerror}")
        sys.exit(2)

    success(f"Baseline created with {len(files)} file(s).")
    if skipped:
        warn(f"{skipped} file(s) could not be read and were not included.")
    success(f"Baseline saved to: {baseline_path}")


def load_baseline(baseline_path):
    """Loads the baseline file and checks that it has the expected structure."""
    if not os.path.isfile(baseline_path):
        error(f"Baseline file '{baseline_path}' not found. Run the 'baseline' command first.")
        sys.exit(2)

    try:
        with open(baseline_path, "r", encoding="utf-8") as file:
            baseline = json.load(file)
    except json.JSONDecodeError:
        error(f"'{baseline_path}' is not a valid baseline file (corrupted JSON).")
        sys.exit(2)
    except OSError as problem:
        error(f"Could not read '{baseline_path}': {problem.strerror}")
        sys.exit(2)

    if "files" not in baseline or not isinstance(baseline["files"], dict):
        error(f"'{baseline_path}' does not look like a baseline created by this tool.")
        sys.exit(2)

    return baseline


def compare(old_files, new_files):
    """
    Compares the saved baseline with the current scan.
    Returns three sorted lists: modified, new, and deleted files.
    """
    modified = sorted(
        path for path in old_files
        if path in new_files and old_files[path]["hash"] != new_files[path]["hash"]
    )
    added = sorted(path for path in new_files if path not in old_files)
    deleted = sorted(path for path in old_files if path not in new_files)
    return modified, added, deleted


def build_report(directory, baseline, modified, added, deleted, unchanged):
    """Creates the final report as a list of text lines."""
    lines = [
        "=" * 55,
        f"IntegrityGuard v{VERSION} - Check Report",
        "=" * 55,
        f"Directory      : {os.path.abspath(directory)}",
        f"Baseline date  : {baseline.get('created', 'unknown')}",
        f"Check date     : {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
        "-" * 55,
    ]

    for title, items in (("MODIFIED", modified), ("NEW", added), ("DELETED", deleted)):
        lines.append(f"{title} ({len(items)}):")
        if items:
            lines.extend(f"  - {item}" for item in items)
        else:
            lines.append("  (none)")

    lines += [
        "-" * 55,
        f"Unchanged files: {unchanged}",
        f"Total changes  : {len(modified) + len(added) + len(deleted)}",
    ]
    return lines


def check_directory(directory, baseline_path, report_path=None):
    """Compares the directory with the baseline, prints the report, and returns an exit code."""
    baseline = load_baseline(baseline_path)

    # Warn if the baseline was created for a different folder.
    if baseline.get("directory") != os.path.abspath(directory):
        warn(f"The baseline was created for '{baseline.get('directory')}', not this directory.")

    info(f"Checking '{directory}' against '{baseline_path}' ...")
    skip = [baseline_path] + ([report_path] if report_path else [])
    current_files, skipped = scan_directory(directory, skip_files=skip)

    modified, added, deleted = compare(baseline["files"], current_files)
    unchanged = len(current_files) - len(modified) - len(added)

    report = build_report(directory, baseline, modified, added, deleted, unchanged)
    print("\n".join(report))
    if skipped:
        warn(f"{skipped} file(s) could not be read and were not checked.")

    # Optionally save the report to a text file.
    if report_path:
        try:
            with open(report_path, "w", encoding="utf-8") as file:
                file.write("\n".join(report) + "\n")
            success(f"Report saved to: {report_path}")
        except OSError as problem:
            error(f"Could not save the report: {problem.strerror}")
            return 2

    if modified or added or deleted:
        warn("Changes detected. Please review the files listed above.")
        return 1
    success("No changes detected. All files match the baseline.")
    return 0


# -----------------------------------------------------------------------------
# Command-line interface
# -----------------------------------------------------------------------------
def build_parser():
    """Defines the commands and options the user can type (this also creates -h)."""
    parser = argparse.ArgumentParser(
        prog="tool.py",
        description=f"IntegrityGuard v{VERSION} - detect modified, new, and deleted files.",
        epilog="Example: python3 tool.py baseline ./my_folder  then  python3 tool.py check ./my_folder",
    )
    subparsers = parser.add_subparsers(dest="command", metavar="<command>")

    base = subparsers.add_parser("baseline", help="create a baseline of the directory")
    base.add_argument("directory", help="directory to scan")
    base.add_argument("-b", "--baseline", default=DEFAULT_BASELINE,
                      help=f"baseline file to create (default: {DEFAULT_BASELINE})")

    chk = subparsers.add_parser("check", help="compare the directory with the baseline")
    chk.add_argument("directory", help="directory to check")
    chk.add_argument("-b", "--baseline", default=DEFAULT_BASELINE,
                     help=f"baseline file to compare with (default: {DEFAULT_BASELINE})")
    chk.add_argument("-r", "--report", help="optional file to save the report to")

    return parser


def main():
    """Reads the arguments and runs the selected command."""
    parser = build_parser()
    args = parser.parse_args()

    # If no command was given, show the help text instead of doing nothing.
    if args.command is None:
        parser.print_help()
        sys.exit(2)

    validate_directory(args.directory)

    if args.command == "baseline":
        save_baseline(args.directory, args.baseline)
    elif args.command == "check":
        sys.exit(check_directory(args.directory, args.baseline, args.report))


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        # Allows the user to stop the tool with Ctrl+C without a long error message.
        error("Stopped by the user.")
        sys.exit(2)

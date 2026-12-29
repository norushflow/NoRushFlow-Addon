"""Build a private test package whose TOC version is a unique test ID, e.g. 1.5.0-test.8+7fa0a68.

Only the copy inside the package is stamped. The repository keeps the release version and the release path
(release.sh, package.py) refuses test IDs. Every ID is logged in tools/testkennungen.tsv and committed with it.
Retail and Forever are built from separate branches (zentrale #81): Retail takes odd numbers, Forever even ones.
"""
from argparse import ArgumentParser
from pathlib import Path
import re
from shutil import copyfile
from subprocess import run
from tempfile import TemporaryDirectory
from zipfile import ZipFile

import package

ROOT = package.ROOT
LOG = Path("tools/testkennungen.tsv")
FIRST = 8  # Seven private builds before this went out as plain 1.5.0.
PARITY = {"Retail": 1, "Forever": 0}


def git(*args):
    return run(["git", "-C", str(ROOT), *args], check=True, capture_output=True, text=True).stdout.strip()


def next_number(log, client):
    used = [int(line.split("\t")[0]) for line in log.splitlines() if line and not line.startswith("#")]
    if len(set(used)) != len(used):
        raise SystemExit("testkennungen.tsv: number used twice")
    number = max(used, default=FIRST - 1) + 1
    return number + (number % 2 != PARITY[client])


def stamp(toc, version, test_id):
    field = f"## Version: {version}\n".encode()
    if toc.count(field) != 1:
        raise SystemExit("TOC version not found exactly once")
    return toc.replace(field, f"## Version: {test_id}\n".encode())


def main():
    parser = ArgumentParser()
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--client", choices=PARITY, required=True)
    args = parser.parse_args()
    output = args.output_dir.resolve()
    if output == ROOT or ROOT in output.parents:
        raise SystemExit("The package belongs outside the repository")
    if git("status", "--porcelain"):
        raise SystemExit("Uncommitted changes: commit first, then build")
    version, files = package.manifest()
    log = (ROOT / LOG).read_text(encoding="utf-8")
    number, commit = next_number(log, args.client), git("rev-parse", "--short=7", "HEAD")
    test_id = f"{version}-test.{number}+{commit}"
    path = output / f"{package.ADDON}-{test_id}.zip"
    if path.exists():
        raise SystemExit(f"Already there: {path}")
    # First the number, then the package: a failed build burns a number, but no ID can appear twice.
    (ROOT / LOG).write_text(f"{log}{number}\t{test_id}\n", encoding="utf-8")
    git("commit", "-q", "-m", f"Testkennung {test_id}", "--", str(LOG))
    with TemporaryDirectory() as folder:
        package.ROOT = Path(folder)
        for file in files:
            (package.ROOT / file).parent.mkdir(parents=True, exist_ok=True)
            copyfile(ROOT / file, package.ROOT / file)
        toc = package.ROOT / package.TOC
        toc.write_bytes(stamp(toc.read_bytes(), version, test_id))
        package.package(output, test_id, files)
    with ZipFile(path) as archive:
        lines = archive.read(f"{package.ADDON}/{package.TOC}").decode().splitlines()
    assert lines.count(f"## Version: {test_id}") == 1
    assert re.search(rf"^## Version: {re.escape(version)}$", (ROOT / package.TOC).read_text(), re.M)
    print(test_id)


if __name__ == "__main__":
    main()

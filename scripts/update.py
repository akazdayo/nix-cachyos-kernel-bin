# SPDX-License-Identifier: GPL-2.0-only
"""Pin kernel/header pairs in the CachyOS pacman database."""

import base64
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import tarfile
import tempfile

BASE = "https://mirror.cachyos.org/repo/x86_64/cachyos/"
ROOT = Path(__file__).resolve().parents[1]


def download(url):
    return subprocess.check_output(["curl", "-fsSL", "--retry", "3", url])


def parse(data):
    packages = {}
    with tarfile.open(fileobj=io.BytesIO(data)) as db:
        for entry in db:
            if not entry.isfile() or not entry.name.endswith("/desc"):
                continue
            fields = dict(part.split("\n", 1) for part in
                          db.extractfile(entry).read().decode().strip().split("\n\n"))
            name = fields["%NAME%"]
            if not name.startswith("linux-cachyos") or {"eac", "cacule"}.intersection(name.split("-")):
                continue
            if name in packages:
                raise ValueError(f"Duplicate package: {name}")
            packages[name] = fields

    releases = {}
    for header in sorted(packages):
        if not header.endswith("-headers"):
            continue
        name = header.removesuffix("-headers")
        if not re.fullmatch(r"linux-cachyos(-[a-z0-9]+)*", name) or name not in packages:
            raise ValueError(f"Missing or invalid kernel: {name}")
        version = packages[name]["%VERSION%"]
        release = {"version": version}
        for kind, pkg in [("kernel", name), ("headers", header)]:
            fields = packages[pkg]
            filename = fields["%FILENAME%"]
            digest = fields["%SHA256SUM%"]
            if (not re.fullmatch(r"[0-9]+(?:\.[0-9]+)+(?:\.rc[0-9]+)?-[0-9]+", version)
                    or fields["%VERSION%"] != version
                    or filename != f"{pkg}-{version}-x86_64.pkg.tar.zst"
                    or not re.fullmatch("[0-9a-f]{64}", digest)):
                raise ValueError(f"Unexpected metadata for {pkg}")
            signature = fields.get("%PGPSIG%", "")
            if not base64.b64decode(signature, validate=True):
                raise ValueError(f"Missing signature for {pkg}")
            release[kind] = {"url": BASE + filename, "sha256": digest, "pgpSig": signature}
        releases[name] = release
    if "linux-cachyos" not in releases:
        raise ValueError("Missing default kernel")
    return releases


def verified_download(package, name, version):
    archive = download(package["url"])
    if hashlib.sha256(archive).hexdigest() != package["sha256"]:
        raise ValueError(f"Checksum mismatch for {name}")
    with tempfile.NamedTemporaryFile() as tmp:
        tmp.write(archive)
        tmp.flush()
        subprocess.run(
            ["bash", ROOT / "scripts/verify.sh", ROOT / "keys/cachyos.gpg",
             tmp.name, name, version],
            input=package["pgpSig"].encode(), check=True,
        )
    return archive


def extract(archive):
    build = "usr/lib/modules/*/build/"

    def read(member):
        return subprocess.check_output(
            ["tar", "--zstd", "-xOf", "-", "--wildcards", "--no-wildcards-match-slash",
             build + member], input=archive)

    abi = read("include/config/kernel.release").decode().strip()
    if not re.fullmatch(r"[0-9][a-zA-Z0-9.+_-]*", abi):
        raise ValueError(f"Invalid kernel release: {abi}")
    return abi, read(".config")


def update():
    data = subprocess.check_output(["zstd", "-dc"], input=download(BASE + "cachyos.db"))
    releases = parse(data)
    pin = ROOT / "release.json"
    old = json.loads(pin.read_text()) if pin.exists() else {}
    configs = ROOT / "configs"
    configs.mkdir(exist_ok=True)
    changes = {}
    for name, release in releases.items():
        previous = old.get(name, {})
        if previous.get("kernel") != release["kernel"]:
            verified_download(release["kernel"], name, release["version"])
        if previous.get("headers") == release["headers"] and (configs / name).exists():
            release["modDirVersion"] = previous["modDirVersion"]
        else:
            print(f"Reading {name} {release['version']}", flush=True)
            release["modDirVersion"], changes[name] = extract(
                verified_download(release["headers"], name + "-headers", release["version"])
            )
    for name, settings in changes.items():
        (configs / name).write_bytes(settings)
    for path in configs.glob("linux-cachyos*"):
        if path.name not in releases:
            path.unlink()
    pin.write_text(json.dumps(releases, indent=2, sort_keys=True) + "\n")


if __name__ == "__main__":
    update()

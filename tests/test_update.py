# SPDX-License-Identifier: GPL-2.0-only
import io
import tarfile
import unittest

from scripts.update import parse


def database(packages, signature="YWJj"):
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w") as db:
        for name, version in packages.items():
            data = (f"%NAME%\n{name}\n\n%VERSION%\n{version}\n\n"
                    f"%FILENAME%\n{name}-{version}-x86_64.pkg.tar.zst\n\n"
                    f"%SHA256SUM%\n{'a' * 64}\n\n%PGPSIG%\n{signature}\n").encode()
            entry = tarfile.TarInfo(f"{name}-{version}/desc")
            entry.size = len(data)
            db.addfile(entry, io.BytesIO(data))
    return buf.getvalue()


class Releases(unittest.TestCase):
    def setUp(self):
        self.packages = {"linux-cachyos": "7.3.9-1", "linux-cachyos-headers": "7.3.9-1"}

    def test_discovery(self):
        for flavor in ["rc", "rt-bore", "eac", "cacule", "new-flavor"]:
            name = "linux-cachyos-" + flavor
            self.packages[name] = self.packages[name + "-headers"] = "7.4.rc5-2"
        self.packages["linux-cachyos-dbg"] = "7.3.9-1"
        self.assertEqual(set(parse(database(self.packages))), {
            "linux-cachyos", "linux-cachyos-rc", "linux-cachyos-rt-bore",
            "linux-cachyos-new-flavor",
        })

    def test_mismatch(self):
        self.packages["linux-cachyos-headers"] = "7.3.9-2"
        with self.assertRaises(ValueError):
            parse(database(self.packages))

    def test_missing_kernel(self):
        self.packages["linux-cachyos-lts-headers"] = "6.18.66-2"
        with self.assertRaises(ValueError):
            parse(database(self.packages))

    def test_signature_pinned(self):
        release = parse(database(self.packages))["linux-cachyos"]
        for kind in ("kernel", "headers"):
            self.assertEqual(release[kind]["pgpSig"], "YWJj")

    def test_missing_or_invalid_signature(self):
        for signature in ("", "not-base64!"):
            with self.subTest(signature=signature), self.assertRaises(ValueError):
                parse(database(self.packages, signature))

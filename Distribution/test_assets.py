"""Exercise the restore tool with tiny private fixtures, entirely offline."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import zipfile

import assets


class Packs(unittest.TestCase):
    def setUp(self):
        sandbox = tempfile.TemporaryDirectory()
        self.addCleanup(sandbox.cleanup)
        self.tmp = Path(sandbox.name)
        self.root = self.tmp / "checkout"
        self.root.mkdir()
        self.data = b"branch material"
        self.dest = self.root / "Materials" / "sample.bin"
        self.archive = self.tmp / "sample.zip"
        self.item = {"path":"Materials/sample.bin", "bytes":len(self.data),
                     "sha256":hashlib.sha256(self.data).hexdigest()}
        self.pack = {"group":"sample", "format":"zip", "name":"sample.zip",
                     "files":[self.item]}
        self.make_pack()

    def make_pack(self, extra=None, symlink=False):
        with zipfile.ZipFile(self.archive, "w") as z:
            head = zipfile.ZipInfo(self.item["path"])
            head.external_attr = (0o120777 if symlink else 0o100644) << 16
            z.writestr(head, self.data)
            if extra:
                z.writestr(extra, b"unexpected")
        self.pack.update(bytes=self.archive.stat().st_size,
                         sha256=hashlib.sha256(self.archive.read_bytes()).hexdigest())

    def read_index(self):
        index = self.tmp / "index.json"
        index.write_text(json.dumps({"version":1,"tag":"test","packs":[self.pack]}))
        return assets.catalogue(index)

    def restore(self):
        self.read_index()
        assets.check_file(self.archive, self.pack)
        assets.process(self.pack, self.archive, self.root, {self.item["path"]})

    def test_round_trip_and_audit(self):
        assets.process(self.pack, self.archive, self.root, set())
        self.assertFalse(self.dest.exists())
        self.restore()
        self.assertEqual(self.dest.read_bytes(), self.data)
        assets.check_file(self.dest, self.item)

    def test_damaged_container(self):
        self.archive.write_bytes(b"x" * self.pack["bytes"])
        with self.assertRaises(ValueError):
            self.restore()
        self.assertFalse(self.dest.exists())

    def test_damaged_member(self):
        self.item["sha256"] = "0"*64
        with self.assertRaises(ValueError):
            self.restore()
        self.assertFalse(self.dest.exists())

    def test_extra_member(self):
        self.make_pack(extra="../escape")
        with self.assertRaises(ValueError):
            self.restore()
        self.assertFalse((self.tmp / "escape").exists())
        self.assertFalse(self.dest.exists())

    def test_archive_link(self):
        self.make_pack(symlink=True)
        with self.assertRaises(ValueError):
            self.restore()
        self.assertFalse(self.dest.exists())

    def test_existing_link(self):
        other = self.tmp / "other"
        other.mkdir()
        self.dest.parent.symlink_to(other)
        with self.assertRaises(ValueError):
            self.restore()
        self.assertEqual(list(other.iterdir()), [])

    def test_local_change(self):
        self.dest.parent.mkdir()
        self.dest.write_bytes(b"keep my work")
        with self.assertRaises(FileExistsError):
            self.restore()
        self.assertEqual(self.dest.read_bytes(), b"keep my work")

    def test_manifest_paths(self):
        for path in ("Game/main.swift", "Materials/../intent", "/Assets/file",
                     "Assets//apple", "Materials/.git/config", "Captures/\\..\\a", "Builds/~/file"):
            self.item["path"] = path
            with self.assertRaises(ValueError):
                self.read_index()

    def test_case_collision(self):
        self.pack["files"].append(dict(self.item, path="Materials/Sample.bin"))
        with self.assertRaises(ValueError):
            self.read_index()


if __name__ == "__main__":
    unittest.main()

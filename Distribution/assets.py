#!/usr/bin/env python3
"""Select and restore Nutty release asset packs. Python 3.9+, standard library."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import os
import re
import shutil
import stat
import sys
import tempfile
import urllib.request
import zipfile

HERE = Path(__file__).resolve().parent
BASE = "https://github.com/magrathean-uk/Nutty/releases/download/"
CHUNK = 2 << 20
ROOTS = {"Assets", "Builds", "Captures", "Materials"}
TOKEN = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]*")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(source, limit, dest=None):
    h = hashlib.sha256()
    total = 0
    while True:
        chunk = source.read(CHUNK)
        if not chunk:
            break
        total += len(chunk)
        require(total <= limit, "Stream exceeded its listed size")
        h.update(chunk)
        if dest is not None:
            dest.write(chunk)
    require(total == limit, f"Short read. Received {total} of {limit} bytes")
    return h.hexdigest()


def check_stream(source, item, dest=None):
    actual = digest(source, item["bytes"], dest)
    require(actual == item["sha256"], "SHA-256 mismatch for " + item.get("path", item.get("name", "file")))


def check_file(path, item):
    require(path.is_file() and not path.is_symlink(), f"Regular file required at {path}")
    require(path.stat().st_size == item["bytes"], f"Size mismatch for {path}")
    with path.open("rb") as f:
        check_stream(f, item)


def catalogue(path):
    index = json.loads(path.read_text(encoding="utf-8"))
    require(index["version"] == 1 and TOKEN.fullmatch(index["tag"]), "Unsupported index")
    names, paths = set(), set()
    for pack in index["packs"]:
        name = pack["name"]
        require(TOKEN.fullmatch(name) and name.lower() not in names, "Unsafe or duplicate archive name")
        names.add(name.lower())
        require(TOKEN.fullmatch(pack["group"]), "Invalid group name")
        require(pack["format"] in ("raw", "zip") and pack["files"], "Unknown pack format")
        require(0 < pack["bytes"] < 2**31, "Invalid pack length")
        for entry in [pack] + pack["files"]:
            require(0 < entry["bytes"] < 2**31 and re.fullmatch("[0-9a-f]{64}", entry["sha256"]), "Bad inventory")
        for item in pack["files"]:
            key = item["path"]
            parts = PurePosixPath(key).parts
            require(len(parts) >= 2 and parts[0] in ROOTS and key == "/".join(parts), "Invalid file path")
            require(all(TOKEN.fullmatch(part) for part in parts), "Unsafe path component")
            require(key.lower() not in paths, "Duplicate destination")
            paths.add(key.lower())
        if pack["format"] == "raw":
            item, = pack["files"]
            require(item["bytes"] == pack["bytes"] and item["sha256"] == pack["sha256"], "Inconsistent raw file")
    return index


def local_path(root, item):
    p = root
    for part in item["path"].split("/"):
        p = p / part
        require(not p.is_symlink(), f"Refusing symlink {p}")
    return p


def get_archive(pack, tag, tmp, offline):
    if offline is not None:
        file = offline / pack["name"]
        check_file(file, pack)
        return file
    url = BASE + tag + "/" + pack["name"]
    file = tmp / "download"
    with urllib.request.urlopen(url, timeout=120) as response, file.open("xb") as dest:
        require(response.status == 200 and response.url.startswith("https://"), "Unexpected download")
        check_stream(response, pack, dest)
    return file


def process(pack, archive, root, wanted):
    """Verify all members and stage missing files on the destination filesystem."""
    with tempfile.TemporaryDirectory(prefix=".nutty-stage-", dir=root) as work:
        staged = []

        def handle(item, source):
            if item["path"] not in wanted:
                check_stream(source, item)
                return
            dest = local_path(root, item)
            temp = Path(work) / str(len(staged))
            with temp.open("xb") as output:
                check_stream(source, item, output)
            staged.append((item, temp, dest))

        if pack["format"] == "raw":
            with archive.open("rb") as data:
                handle(pack["files"][0], data)
        else:
            with zipfile.ZipFile(archive) as z:
                require(z.namelist() == [x["path"] for x in pack["files"]], "Unexpected ZIP member list")
                for item in pack["files"]:
                    info = z.getinfo(item["path"])
                    require(stat.S_ISREG(info.external_attr >> 16) and info.file_size == item["bytes"],
                            f"Invalid member {info.filename}")
                    with z.open(info, "r") as data:
                        handle(item, data)
        for item, temp, dest in staged:
            dest.parent.mkdir(parents=True, exist_ok=True)
            require(local_path(root, item) == dest, "Destination changed")
            # An atomic link fails if another writer created this path during verification.
            os.link(temp, dest)
            temp.unlink()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["list", "fetch", "verify", "audit"], nargs="?", default="list")
    parser.add_argument("items", nargs="*", help="one or more group names, exact filenames or all")
    parser.add_argument("--from-dir", type=Path, help="use downloaded packs from a local directory")
    parser.add_argument("--to", type=Path, default=HERE.parent, help="project directory for fetch or verify")
    args = parser.parse_args()
    index = catalogue(HERE / "index.json")
    packs = index["packs"]
    chosen = set(args.items)
    if not chosen and args.action == "list":
        chosen = {"all"}
    if not chosen:
        parser.error("Choose a group or file first. Use all for the entire library.")
    valid = {p[k] for p in packs for k in ("group", "name")} | {"all"}
    if chosen - valid:
        parser.error("Unknown selection " + ", ".join(sorted(chosen - valid)))
    if args.action == "audit" and not args.from_dir:
        parser.error("audit needs --from-dir containing downloaded packs")
    packs = [p for p in packs if chosen & {p["group"], p["name"], "all"}]
    root = args.to.resolve()
    total = sum(p["bytes"] for p in packs)
    count = sum(len(p["files"]) for p in packs)
    print(f"{len(packs)} downloads, {count} files, {total:,} download bytes", flush=True)
    if args.action == "list":
        for p in packs:
            print(f'{p["group"]:12} {p["bytes"]/1e6:8.1f} MB  {p["name"]}')
        return
    if args.action == "fetch":
        root.mkdir(parents=True, exist_ok=True)
    if args.action == "verify":
        require(root.is_dir(), f"Missing project directory {root}")
    for p in packs:
        print(p["name"], flush=True)
        wanted = set()
        if args.action != "audit":
            for item in p["files"]:
                dest = local_path(root, item)
                if dest.exists() or args.action == "verify":
                    check_file(dest, item)
                else:
                    wanted.add(item["path"])
            if not wanted:
                continue
        with tempfile.TemporaryDirectory(prefix="nutty-pack-",
                                         dir=root if args.action == "fetch" else None) as scratch:
            tmp = Path(scratch)
            staging = tmp if args.action == "audit" else root
            if args.action == "fetch":
                need = sum(i["bytes"] for i in p["files"] if i["path"] in wanted)
                if args.from_dir is None:
                    need += p["bytes"]
                require(shutil.disk_usage(root).free >= need, "Insufficient space for this pack")
            archive = get_archive(p, index["tag"], tmp, args.from_dir)
            process(p, archive, staging, wanted)
    print(f"Verified {count} files in {len(packs)} packs")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, zipfile.BadZipFile) as err:
        print("Stopped safely. " + str(err), file=sys.stderr)
        sys.exit(1)

#!/usr/bin/env python3
"""Join the README, the 16 chapters and the main reports into Docs/Nutty.md, for reading on one page.

Run `python3 Docs/combine.py` after changing any of them. With --check it changes nothing and
fails if the page is out of date or a link leads nowhere.
"""
import re
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parent.parent
SITE = "https://github.com/magrathean-uk/Nutty/"
RAW = "https://raw.githubusercontent.com/magrathean-uk/Nutty/main/"
PAGES = ["README.md", *sorted(p.name for p in ROOT.glob("[01][0-9]-*.md")),
         "Materials/Oak-8K/README.md", "Materials/Climb-8K/README.md", "Materials/AIRR-03/README.md",
         "Materials/AIRR-03/Results-9892536/README.md", "Materials/Woodland-04/README.md",
         "Materials/AIRR-05/CPU-2026-12-24/README.md", "Game/Gameplay.md", "Game/CHECKPOINT.md", "CREDITS.md"]
LINK = re.compile(r"(!?)\[((?:[^\[\]]|\[[^\]]*\])*)\]\((?!https?:|mailto:)([^)\s]+)\)")
missing = []


def title(name):
    """The heading a page gets here. The chapters lose the dot after their number."""
    text = (ROOT / name).read_text().split("\n", 1)[0].removeprefix("# ")
    return re.sub(r"^(\d\d) · ", r"\1 ", text)


def anchor(name):
    return "#" + re.sub(r"[^\w\- ]", "", title(name).lower()).replace(" ", "-")


def convert(source, line):
    def replace(match):
        mark, text, target = match.groups()
        path, _, part = target.partition("#")
        file = (source.parent / unquote(path)).resolve() if path else source
        if not file.exists():
            missing.append(f"{source.relative_to(ROOT)}: {target}")
            return match[0]
        name = file.relative_to(ROOT).as_posix()
        text = LINK.sub(replace, text)
        if mark:
            return f"![{text}]({RAW}{name})"
        if name in PAGES:
            return f"[{text}]({'#' + part if part else anchor(name)})"
        kind = "tree" if file.is_dir() else "blob"
        return f"[{text}]({SITE}{kind}/main/{name}{'#' + part if part else ''})"
    return LINK.sub(replace, line)


def page(name):
    source, out, fenced = ROOT / name, [], False
    for number, line in enumerate(source.read_text().splitlines()):
        if line.startswith("```"):
            fenced = not fenced
        elif not fenced:
            if name != "README.md" and re.match(r"#+ ", line):
                line = "## " + title(name) if number == 0 else "#" + line
            line = convert(source, line)
        out.append(line)
    return "\n".join(out).strip() + "\n"


text = "\n---\n\n".join(page(name) for name in PAGES)
if missing:
    sys.exit("Links that lead nowhere:\n" + "\n".join(missing))
target = ROOT / "Docs/Nutty.md"
if "--check" in sys.argv[1:]:
    sys.exit(0 if target.read_text() == text else "Docs/Nutty.md is out of date. Run python3 Docs/combine.py")
# Write beside the page first, so that a full disk cannot leave half of it.
draft = target.with_suffix(".new")
draft.write_text(text)
draft.replace(target)

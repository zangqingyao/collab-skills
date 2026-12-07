#!/usr/bin/env python3
"""Mechanical checks for skills, relative links, and known privacy patterns."""

from __future__ import annotations

import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MAX_LINES = 500
KEBAB = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
PRIVATE_PATTERNS = [
    (re.compile(r"/Users/[^/\s]+|/home/[^/\s]+|[A-Z]:\\Users\\"), "personal home path"),
    (re.compile(r"\b[C-Z]:\\(?:Antigravity|OpenAI-Codex|DevTools|Codex|Magpie)\\", re.I), "machine-specific drive path"),
    (re.compile(r"\b(?!git@)[\w.+-]+@(?:[\w-]+\.)+[a-z]{2,}\b"), "email address"),
    (re.compile(r"\b(sk-[A-Za-z0-9_-]{20,}|ghp_[A-Za-z0-9]{20,}|github_pat_\w{20,}|AKIA[0-9A-Z]{16})"), "token or API key"),
]

errors: list[str] = []


def err(path: Path, msg: str) -> None:
    errors.append(f"{path.relative_to(REPO).as_posix()}: {msg}")


def parse_frontmatter(text: str) -> dict[str, str] | None:
    m = re.match(r"^---\r?\n(.*?)\r?\n---\r?\n", text, re.S)
    if not m:
        return None
    keys: dict[str, str] = {}
    for line in m.group(1).splitlines():
        k, sep, v = line.partition(":")
        if sep and not line.startswith((" ", "\t")):
            keys[k.strip()] = v.strip()
    return keys


skills = sorted((REPO / "skills").rglob("SKILL.md"))
if not skills:
    errors.append("skills/: no SKILL.md files found")

for md in skills:
    d = md.parent
    text = md.read_text(encoding="utf-8")
    fm = parse_frontmatter(text)
    if fm is None:
        err(md, "missing YAML frontmatter")
    else:
        if set(fm) != {"name", "description"}:
            err(md, f"frontmatter must contain only name and description, got {sorted(fm)}")
        if fm.get("name") != d.name or not KEBAB.match(d.name):
            err(md, f"name must match kebab-case folder ({d.name} vs {fm.get('name')})")
        if not fm.get("description"):
            err(md, "empty description")
    if text.count("\n") > MAX_LINES:
        err(md, f"exceeds {MAX_LINES} lines")

docs = [REPO / "README.md", REPO / "README.en.md", *sorted((REPO / "templates").glob("*.md")), *skills]
for md in docs:
    for link in re.findall(r"\]\(([^)#\s]+)(?:#[^\s)]*)?\)", md.read_text(encoding="utf-8")):
        if link.startswith("//") or re.match(r"[a-z][a-z0-9+.-]*:", link, re.I):
            continue
        if not (md.parent / link).exists():
            err(md, f"broken relative link: {link}")

for f in sorted(REPO.rglob("*")):
    if not f.is_file() or ".git" in f.parts or f.suffix not in {".md", ".ps1", ".py", ".json", ".yaml", ".yml"}:
        continue
    if f == Path(__file__).resolve():
        continue
    for lineno, line in enumerate(f.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
        for pat, label in PRIVATE_PATTERNS:
            if pat.search(line):
                err(f, f"line {lineno} looks like {label}: {line.strip()[:80]}")

if errors:
    print("\n".join(errors))
    sys.exit(1)

print(f"OK: {len(skills)} skills verified, 0 broken links in {len(docs)} Markdown files.")
print("No known privacy patterns detected in checked text files")

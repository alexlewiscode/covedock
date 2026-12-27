"""Check Markdown destinations against the case-sensitive Git index."""
import os
import posixpath
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote, urlsplit

from markdown_it import MarkdownIt

parser = MarkdownIt("commonmark").enable("table")


def missing(source, text, targets):
    for block in parser.parse(text):
        for token in block.children or ():
            if token.type not in ("link_open", "image"):
                continue
            url = token.attrGet("href" if token.type == "link_open" else "src")
            parts = urlsplit(url)
            if parts.scheme or parts.netloc or not parts.path:
                continue
            path = unquote(parts.path)
            base = "" if path.startswith("/") else posixpath.dirname(source)
            target = posixpath.normpath(posixpath.join(base, path.lstrip("/")))
            if target not in targets:
                yield f"{source}:{block.map[0] + 1}: missing target {url}"


def main():
    fixture = """[valid][guide] ![logo](../logo%20image.png)
[guide link](../Guide.md#intro) [web](https://example.org)
`[ignored](missing.md)`

[guide]: ../Guide.md
"""
    targets = {"Guide.md", "logo image.png"}
    for link, count in [("", 0), ("[broken](../guide.md)", 1), ("![](missing.png)", 1)]:
        errors = list(missing("docs/index.md", fixture + "\n" + link, targets))
        if len(errors) != count:
            sys.exit(f"Link fixture failed for {link!r}: {errors}")

    files = set(os.fsdecode(subprocess.check_output(["git", "ls-files", "-z"])).split("\0"))
    files.discard("")
    targets = files | {str(parent) for name in files for parent in Path(name).parents}
    documents = sorted(name for name in files if name.lower().endswith(".md"))
    errors = [error for name in documents
              for error in missing(name, Path(name).read_text(encoding="utf-8"), targets)]
    print(f"Link fixtures passed. Checked {len(documents)} Markdown files.")
    for error in errors:
        print(error, file=sys.stderr)
    return bool(errors)


if __name__ == "__main__":
    sys.exit(main())

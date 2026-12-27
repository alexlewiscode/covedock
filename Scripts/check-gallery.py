"""Offline gallery v1 validation. Only the schema keywords used by v1 are implemented."""
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
GALLERY = ROOT / "Gallery"


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def read(path):
    if path.is_symlink() or not path.is_file() or path.stat().st_size > 1024 * 1024:
        raise ValueError("expected a regular file up to 1 MiB")
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)


def validate(rows):
    schema = read(GALLERY / "schema.json")
    fields = schema["items"]["properties"]
    if type(rows) is not list:
        raise ValueError("expected an array")
    identities = set()
    for index, row in enumerate(rows):
        if type(row) is not dict or row.keys() != fields.keys():
            raise ValueError(f"listing {index}: missing or unknown field")
        for key, rule in fields.items():
            value = row[key]
            if "$ref" in rule:
                rule = schema["$defs"]["link"]
            if rule["type"] == "integer":
                valid = type(value) is int and value == rule["const"]
            else:
                valid = (type(value) is str and value.strip() == value and value.isprintable()
                         and 0 < len(value) <= rule.get("maxLength", 512)
                         and re.fullmatch(rule.get("pattern", ".+"), value))
            if not valid:
                raise ValueError(f"listing {index}: invalid {key}")
        app, widget = row["appID"], row["extensionID"]
        if not widget.startswith(app + "."):
            raise ValueError(f"listing {index}: extension outside app namespace")
        if identities.intersection((app, widget)):
            raise ValueError(f"listing {index}: duplicate identity")
        identities.update((app, widget))
        repo = row["source"]
        if repo.count("/") != 4 or repo.endswith(".git"):
            raise ValueError(f"listing {index}: expected repository root")
        if not row["installation"].startswith(repo + "/blob/") or not row["installation"].endswith(".md"):
            raise ValueError(f"listing {index}: expected installation guide")
        if row["support"] not in (repo + "/issues", repo + "/discussions"):
            raise ValueError(f"listing {index}: expected support forum")


def self_test():
    sample = read(ROOT / "Tests/Gallery/sample.json")
    validate([sample])
    invalid = [[sample, sample], [None], {}, [dict(sample, extra=True)]]
    changes = [
        {"sdkMajor": 2}, {"sdkMajor": True}, {"minimumMacOS": 27}, {"schemaVersion": 0},
        {"teamID": "bad"}, {"extensionID": "org.example.other.widget"},
        {"source": "https://github.com@evil.example/a/b"},
        {"installation": "javascript:alert(1)"}, {"support": "file:///tmp"},
        {"support": sample["source"] + "/../escape"},
        {"support": sample["source"] + "/%2e%2e/escape"},
        {"support": "https://github.com/other/project/issues"},
        {"installation": sample["source"] + "/releases/download/v1/Example.dmg"},
        {"name": "  "}, {"permissions": "hidden\u202e"},
    ]
    invalid.extend([[dict(sample, **change)] for change in changes])
    for case in invalid:
        try:
            validate(case)
        except ValueError:
            continue
        raise RuntimeError(f"accepted invalid fixture {case!r}")
    print(f"PASS sample and {len(invalid)} rejection fixtures")


if __name__ == "__main__":
    try:
        if sys.argv[1:] == ["--self-test"]:
            self_test()
        elif sys.argv[1:]:
            raise ValueError("usage: check-gallery.py [--self-test]")
        listings = read(GALLERY / "listings.json")
        validate(listings)
        print(f"PASS {len(listings)} gallery listings")
    except (ValueError, OSError, RecursionError) as error:
        sys.exit(f"Gallery validation failed: {error}")

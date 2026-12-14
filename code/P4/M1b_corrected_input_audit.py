"""Compare corrected CSVs with the historical P4 Git input; never alter data."""
from pathlib import Path
import csv
import hashlib
import io
import json
import subprocess

historical = "dab0f291adfc0a8755f45b6b4f7194a89bbc2a7b"
out = Path("outputs/P4/rerun_audit/data_change_audit.json")
expected = {"dev_subsample.csv": (6489, 75, 24),
            "comparison_sample.csv": (3244, 32, 9)}
records = []
hashes = []
base = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
for filename, (rows, names, flags) in expected.items():
    old = subprocess.check_output(["git", "show", f"{historical}:{filename}"])
    current = Path(filename).read_bytes()
    canonical = subprocess.check_output(["git", "show", f"HEAD:{filename}"])
    assert current.replace(b"\r\n", b"\n") == canonical
    for convention, data in (("working_bytes", current), ("git_LF_bytes", canonical)):
        hashes.append(dict(file=filename, convention=convention, bytes=len(data),
                           md5=hashlib.md5(data).hexdigest(),
                           sha256=hashlib.sha256(data).hexdigest(), source_commit=base))
    before = list(csv.DictReader(io.StringIO(old.decode("utf-8-sig"))))
    after = list(csv.DictReader(io.StringIO(current.decode("utf-8-sig"))))
    assert len(before) == len(after) == rows
    assert list(before[0]) == list(after[0])
    assert [r["id"] for r in before] == [r["id"] for r in after]
    assert len({r["id"] for r in after}) == rows
    changes = {k: sum(a[k] != b[k] for a, b in zip(before, after))
               for k in before[0]}
    changes = {k: v for k, v in changes.items() if v}
    assert changes == {"designer_first": names, "designer_id": names,
                       "multi_designer": flags}, changes
    records.append(dict(file=filename, rows=rows, changed_fields_counts=changes,
                        historical_commit=historical,
                        historical_git_blob_sha256=hashlib.sha256(old).hexdigest(),
                        corrected_sha256=hashlib.sha256(current).hexdigest(),
                        IDs_and_order_identical=True,
                        all_non_designer_fields_identical=True))
if out.exists():
    saved = json.loads(out.read_text(encoding="utf-8-sig"))
    for a, b in zip(saved, records):
        for key in ("file", "rows", "changed_fields_counts", "corrected_sha256"):
            assert a[key] == b[key], (key, a, b)
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps(records, indent=2) + "\n", encoding="utf-8")
with out.with_name("training_data_hashes.csv").open("w", newline="", encoding="utf-8") as f:
    writer = csv.DictWriter(f, fieldnames=list(hashes[0]))
    writer.writeheader()
    writer.writerows(hashes)
print("PASS: historical Git inputs versus corrected CSV; only expected designer fields changed")

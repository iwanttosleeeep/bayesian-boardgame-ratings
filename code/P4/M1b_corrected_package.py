"""Build delivery inventories or verify uploaded bytes in Git's staged index."""
from pathlib import Path
import csv
import hashlib
import subprocess
import sys

audit=Path("outputs/P4/rerun_audit")
registry=audit/"delivery_artifacts.csv"
sources=audit/"delivery_sources.csv"
allowed_rds={"outputs/P4/M1b_WAIC_6489/pointwise_loglik_share.rds",
             "outputs/P4/ExternalSD_6416/matched_baseline/pointwise_loglik_share.rds",
             "outputs/P4/ExternalSD_6416/external_sd/pointwise_loglik_share.rds"}
digest=lambda b:hashlib.sha256(b).hexdigest()
def exact_hash(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for block in iter(lambda:f.read(1048576),b""):h.update(block)
    return h.hexdigest()
def write_rows(path,rows):
    with path.open("w",encoding="utf-8",newline="") as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
mode=sys.argv[1] if len(sys.argv)>1 else "build"
if mode=="build":
    paths=sorted(p for p in Path("code/P4").iterdir() if p.is_file()
                 and p.suffix.lower() in {".r",".py",".ps1",".bug",".md"})
    paths.append(Path("docs/P4_CORRECTED_JAGS_RERUN.md"))
    write_rows(sources,[dict(path=p.as_posix(),working_bytes=p.stat().st_size,
               sha256_working=exact_hash(p),
               sha256_git_lf=digest(p.read_bytes().replace(b"\r\n",b"\n")),
               note="post-execution delivery source; frozen fit manifests remain separate") for p in paths])
    files=sorted(p for folder in (Path("outputs/P4"),Path("figures/P4/presentation"))
                 for p in folder.rglob("*") if p.is_file() and p!=registry)
    proc=subprocess.run(["git","check-ignore","--no-index","--stdin","-z"],
         input=b"\0".join(p.as_posix().encode() for p in files)+b"\0",capture_output=True)
    if proc.returncode not in (0,1):raise SystemExit("git check-ignore failed")
    ignored=set(proc.stdout.decode("utf-8").strip("\0").split("\0"))
    rows=[]
    for p in files:
        name=p.as_posix();local=name in ignored
        if not local:
            assert p.stat().st_size<100*1024**2,("oversized upload",name)
            if p.suffix.lower()==".rds":assert name in allowed_rds,name
        text=not local and p.suffix.lower() not in {".rds",".png",".pdf"}
        if text:
            data=p.read_bytes().replace(b"\r\n",b"\n");size=len(data);sha=digest(data)
        else:size=p.stat().st_size;sha=exact_hash(p)
        rows.append(dict(path=name,bytes=size,sha256=sha,
             storage="local_only_ignored" if local else "uploaded",
             hash_bytes="Git LF normalized text" if text else "exact binary/working bytes"))
    write_rows(registry,rows)
    print("PASS: source/artifact registries; uploaded",sum(r["storage"]=="uploaded" for r in rows),
          "local-only",sum(r["storage"]=="local_only_ignored" for r in rows))
elif mode=="verify-staged":
    with registry.open(encoding="utf-8",newline="") as f:rows=list(csv.DictReader(f))
    uploaded=[r for r in rows if r["storage"]=="uploaded"]
    for r in uploaded:
        data=subprocess.check_output(["git","show",":"+r["path"]])
        assert len(data)==int(r["bytes"]) and digest(data)==r["sha256"],r["path"]
    with sources.open(encoding="utf-8",newline="") as f:
        for r in csv.DictReader(f):
            data=subprocess.check_output(["git","show",":"+r["path"]])
            assert digest(data)==r["sha256_git_lf"],r["path"]
    print("PASS: all",len(uploaded),"uploaded artifacts and delivery sources match staged Git bytes")
else:raise SystemExit("Specify build or verify-staged")

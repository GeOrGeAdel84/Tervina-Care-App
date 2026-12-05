#!/usr/bin/env python3
"""Back up and restore everything Tervina cannot rebuild: the database, the uploads, and FILES_KEY.

FILES_KEY travels inside the archive on purpose: without it every encrypted upload on disk is unreadable.

  # nightly on the server, 2:30am (put this in crontab):
  #   30 2 * * * cd /opt/tervina/app/backend && .venv/bin/python scripts/backup.py backup \
  #       --out /var/backups/tervina --offsite backup@other-host:/srv/tervina-backups --require-offsite

  python scripts/backup.py backup  --out DIR [--offsite SPEC] [--require-offsite]
  python scripts/backup.py verify  --from ARCHIVE
  python scripts/backup.py restore --from ARCHIVE --uploads-dir DIR --key-file FILE [--sqlite-db FILE | --mysql]

Reads DATABASE_URL (or the DB_* parts), UPLOAD_DIR and FILES_KEY from the environment, or from the .env
file in the backend directory. --offsite takes anything rsync accepts (host:/path); with --require-offsite
the script fails instead of leaving the only copy on the box it is backing up.
"""
import argparse
import hashlib
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tarfile
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import unquote, urlsplit

BACKEND = Path(__file__).resolve().parents[1]


def load_env_file() -> None:
    """Fill the environment from backend/.env without overriding values already set."""
    path = BACKEND / ".env"
    if not path.exists():
        return
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def db_settings() -> tuple[str, dict]:
    url = os.environ.get("DATABASE_URL", "").strip()
    if url:
        if url.startswith("sqlite"):
            return "sqlite", {"path": url.split("///", 1)[-1]}
        parts = urlsplit(url)
        return "mysql", {"host": parts.hostname or "127.0.0.1", "port": parts.port or 3306,
                         "user": unquote(parts.username or ""), "password": unquote(parts.password or ""),
                         "name": (parts.path or "/").lstrip("/")}
    return "mysql", {"host": os.environ.get("DB_HOST", "127.0.0.1"), "port": int(os.environ.get("DB_PORT", "3306")),
                     "user": os.environ.get("DB_USER", ""), "password": os.environ.get("DB_PASSWORD", ""),
                     "name": os.environ.get("DB_NAME", "tervina")}


def upload_path() -> Path:
    raw = os.environ.get("UPLOAD_DIR", "").strip()
    return Path(raw).expanduser() if raw else Path.home() / "tervina_uploads"


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def dump_db(engine: str, cfg: dict, work: Path) -> Path:
    if engine == "sqlite":
        src = Path(cfg["path"])
        if not src.exists():
            raise SystemExit(f"database file not found: {src}")
        dst = work / "db.sqlite"
        with sqlite3.connect(src) as s, sqlite3.connect(dst) as d:
            s.backup(d)
        return dst
    dst = work / "db.sql"
    cmd = ["mysqldump", "--single-transaction", "--quick", "--routines", "--events",
           "--default-character-set=utf8mb4", "-h", cfg["host"], "-P", str(cfg["port"]),
           "-u", cfg["user"], cfg["name"]]
    # The password goes in MYSQL_PWD, never in argv, so it does not show up in ps.
    with open(dst, "wb") as out:
        done = subprocess.run(cmd, stdout=out, stderr=subprocess.PIPE,
                              env=dict(os.environ, MYSQL_PWD=cfg["password"]))
    if done.returncode:
        raise SystemExit("mysqldump failed: " + done.stderr.decode("utf-8", "replace")[:400])
    return dst


def tar_uploads(src: Path, dst: Path) -> int:
    count = 0
    with tarfile.open(dst, "w:gz") as tar:
        if src.exists():
            for path in sorted(src.rglob("*")):
                if path.is_file():
                    tar.add(path, arcname=str(path.relative_to(src)))
                    count += 1
    return count


def extract(archive: Path, dest: Path) -> None:
    with tarfile.open(archive, "r:gz") as tar:
        try:
            tar.extractall(dest, filter="data")
        except TypeError:  # Python < 3.12 has no filter argument
            tar.extractall(dest)


def read_manifest(archive: Path) -> dict:
    with tarfile.open(archive, "r:gz") as tar:
        member = tar.extractfile("manifest.json")
        if member is None:
            raise SystemExit(f"{archive}: no manifest.json inside")
        return json.load(member)


def verify(archive: Path) -> dict:
    """Recompute every checksum in the archive. Raises SystemExit when anything is off."""
    manifest = read_manifest(archive)
    problems = []
    with tarfile.open(archive, "r:gz") as tar:
        for name, info in manifest["files"].items():
            member = tar.extractfile(name) if name in tar.getnames() else None
            if member is None:
                problems.append(f"{name}: missing")
                continue
            data = member.read()
            if hashlib.sha256(data).hexdigest() != info["sha256"]:
                problems.append(f"{name}: checksum mismatch")
            elif len(data) != info["bytes"]:
                problems.append(f"{name}: size mismatch")
        if "uploads.tar.gz" in tar.getnames():
            member = tar.extractfile("uploads.tar.gz")
            with tempfile.TemporaryDirectory() as tmp:
                inner = Path(tmp) / "uploads.tar.gz"
                inner.write_bytes(member.read())
                try:
                    with tarfile.open(inner, "r:gz") as uploads:
                        if len(uploads.getnames()) != manifest["uploads"]["files"]:
                            problems.append("uploads.tar.gz: file count does not match the manifest")
                except tarfile.TarError as exc:
                    problems.append(f"uploads.tar.gz: unreadable ({exc})")
    if problems:
        raise SystemExit("BACKUP VERIFY FAILED\n  " + "\n  ".join(problems))
    return manifest


def cmd_backup(args) -> int:
    load_env_file()
    engine, cfg = db_settings()
    key = os.environ.get("FILES_KEY", "").strip()
    if not key:
        raise SystemExit("FILES_KEY is not set: the archive would not be able to decrypt the uploads")
    out = Path(args.out).expanduser()
    out.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M")
    name = f"tervina-{stamp}.tar.gz"
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        db_file = dump_db(engine, cfg, work)
        uploads_tar = work / "uploads.tar.gz"
        uploads_count = tar_uploads(upload_path(), uploads_tar)
        key_file = work / "files.key"
        key_file.write_text(key + "\n", encoding="utf-8")
        key_file.chmod(0o600)
        parts = [db_file, uploads_tar, key_file]
        manifest = {
            "created_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
            "db_engine": engine,
            "uploads": {"files": uploads_count},
            "files": {p.name: {"sha256": sha256(p), "bytes": p.stat().st_size} for p in parts},
        }
        (work / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        parts.append(work / "manifest.json")
        archive = out / name
        with tarfile.open(archive, "w:gz") as tar:
            for part in parts:
                tar.add(part, arcname=part.name)
    verify(archive)
    digest = sha256(archive)
    size = archive.stat().st_size
    offsite = args.offsite
    if offsite:
        done = subprocess.run(["rsync", "-a", "--partial", str(archive), offsite])
        if done.returncode:
            raise SystemExit(f"rsync to {offsite} failed: the copy is still only on this box")
    elif args.require_offsite:
        raise SystemExit("no --offsite target: this copy is on the same disk as the data it backs up, "
                         "so it does not survive losing the box")
    print(f"backup {archive} {size} bytes sha256={digest} uploads={uploads_count} db={engine}")
    if not offsite:
        print("warning: this copy is local only (no --offsite target)")
    return 0


def cmd_verify(args) -> int:
    manifest = verify(Path(args.archive))
    print(f"ok {args.archive} created_at={manifest['created_at']} uploads={manifest['uploads']['files']}")
    return 0


def cmd_restore(args) -> int:
    load_env_file()
    archive = Path(args.archive)
    manifest = verify(archive)
    engine = manifest["db_engine"]
    with tempfile.TemporaryDirectory() as tmp:
        extract(archive, Path(tmp))
        work = Path(tmp)
        if engine == "sqlite":
            target = Path(args.sqlite_db or db_settings()[1]["path"])
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(work / "db.sqlite", target)
            print(f"restored database -> {target}")
        else:
            if not args.mysql:
                raise SystemExit("this archive holds a MySQL dump: pass --mysql to restore it into the "
                                 "database in DATABASE_URL / DB_*")
            _, cfg = db_settings()
            cmd = ["mysql", "-h", cfg["host"], "-P", str(cfg["port"]), "-u", cfg["user"], cfg["name"]]
            with open(work / "db.sql", "rb") as dump:
                done = subprocess.run(cmd, stdin=dump, env=dict(os.environ, MYSQL_PWD=cfg["password"]))
            if done.returncode:
                raise SystemExit("mysql restore failed")
            print("restored database from dump")
        uploads = Path(args.uploads_dir).expanduser()
        uploads.mkdir(parents=True, exist_ok=True)
        extract(work / "uploads.tar.gz", uploads)
        print(f"restored uploads -> {uploads}")
        key_file = Path(args.key_file).expanduser()
        key_file.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(work / "files.key", key_file)
        key_file.chmod(0o600)
        print(f"restored FILES_KEY -> {key_file} (put it in .env, then delete the file)")
    return 0


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="Tervina Care backups: database + uploads + FILES_KEY")
    sub = parser.add_subparsers(dest="cmd", required=True)
    back = sub.add_parser("backup", help="write one archive")
    back.add_argument("--out", required=True)
    back.add_argument("--offsite", default="", help="rsync target, e.g. backup@host:/srv/tervina-backups")
    back.add_argument("--require-offsite", action="store_true", help="fail when no --offsite target is given")
    back.set_defaults(func=cmd_backup)
    ver = sub.add_parser("verify", help="recompute the checksums of an archive")
    ver.add_argument("--from", dest="archive", required=True)
    ver.set_defaults(func=cmd_verify)
    res = sub.add_parser("restore", help="restore an archive")
    res.add_argument("--from", dest="archive", required=True)
    res.add_argument("--uploads-dir", required=True)
    res.add_argument("--key-file", required=True)
    res.add_argument("--sqlite-db", default="")
    res.add_argument("--mysql", action="store_true")
    res.set_defaults(func=cmd_restore)
    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())

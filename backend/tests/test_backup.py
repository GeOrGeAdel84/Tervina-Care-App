"""Review C2: uploads must survive the container, and the database, the uploads and FILES_KEY must be
restorable from one archive.

Before this change the repo had no backup path at all (scripts/backup.py did not exist), and the compose
file kept the uploads inside the container, so `docker compose up -d --build` deleted every prescription.
"""
import os
import sqlite3
import subprocess
import sys
import tarfile
from pathlib import Path

import pytest

BACKEND = Path(__file__).resolve().parents[1]
SCRIPT = BACKEND / "scripts" / "backup.py"
KEY = "uXrw16mWOt5SEjp77N648gzn7PukmHDbRT1Dme4ihd0="


@pytest.fixture
def box(tmp_path):
    db = tmp_path / "app.db"
    with sqlite3.connect(db) as con:
        con.execute("CREATE TABLE requests (ref TEXT, price INT)")
        con.executemany("INSERT INTO requests VALUES (?, ?)", [("A-1", 400), ("A-2", 250)])
    uploads = tmp_path / "uploads"
    (uploads / "2026").mkdir(parents=True)
    (uploads / "2026" / "a.webp").write_bytes(b"cipher-a")
    (uploads / "b.webp").write_bytes(b"cipher-b")
    env = {k: v for k, v in os.environ.items()
           if k not in ("DATABASE_URL", "UPLOAD_DIR", "FILES_KEY") and not k.startswith("DB_")}
    env.update(DATABASE_URL=f"sqlite:///{db}", UPLOAD_DIR=str(uploads), FILES_KEY=KEY, APP_ENV="dev")
    return tmp_path, env


def run(args, env, code=0):
    done = subprocess.run([sys.executable, str(SCRIPT), *args], cwd=BACKEND, env=env,
                          capture_output=True, text=True)
    assert done.returncode == code, done.stdout + done.stderr
    return done


def make_archive(root, env):
    out = root / "backups"
    run(["backup", "--out", str(out)], env)
    return next(out.glob("tervina-*.tar.gz"))


def test_backup_then_restore_round_trips(box):
    root, env = box
    archive = make_archive(root, env)
    with tarfile.open(archive) as tar:
        assert set(tar.getnames()) == {"db.sqlite", "uploads.tar.gz", "files.key", "manifest.json"}
    run(["verify", "--from", str(archive)], env)

    restored_db = root / "restored.db"
    restored_uploads = root / "restored-uploads"
    restored_key = root / "restored.key"
    run(["restore", "--from", str(archive), "--uploads-dir", str(restored_uploads),
         "--key-file", str(restored_key), "--sqlite-db", str(restored_db)], env)

    with sqlite3.connect(restored_db) as con:
        assert con.execute("SELECT ref, price FROM requests ORDER BY ref").fetchall() == [("A-1", 400), ("A-2", 250)]
    assert (restored_uploads / "2026" / "a.webp").read_bytes() == b"cipher-a"
    assert (restored_uploads / "b.webp").read_bytes() == b"cipher-b"
    assert restored_key.read_text().strip() == KEY
    assert oct(restored_key.stat().st_mode)[-3:] == "600"


def test_a_damaged_archive_is_refused(box):
    root, env = box
    archive = make_archive(root, env)
    damaged = root / "damaged.tar.gz"
    with tarfile.open(archive) as src, tarfile.open(damaged, "w:gz") as dst:
        for member in src.getmembers():
            data = src.extractfile(member).read()
            if member.name == "uploads.tar.gz":
                data += b"tampered"
            info = tarfile.TarInfo(member.name)
            info.size = len(data)
            import io
            dst.addfile(info, io.BytesIO(data))
    done = run(["verify", "--from", str(damaged)], env, code=1)
    assert "BACKUP VERIFY FAILED" in done.stderr


def test_backup_refuses_to_lie_about_being_off_the_box(box):
    root, env = box
    done = run(["backup", "--out", str(root / "b"), "--require-offsite"], env, code=1)
    assert "offsite" in done.stderr


def test_backup_without_the_file_key_is_refused(box):
    root, env = box
    env = dict(env)
    env.pop("FILES_KEY")
    done = run(["backup", "--out", str(root / "b")], env, code=1)
    assert "FILES_KEY" in done.stderr

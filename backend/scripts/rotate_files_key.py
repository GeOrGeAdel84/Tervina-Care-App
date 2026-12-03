"""Change FILES_KEY: re-encrypt every uploaded file with a new key.

    1. Stop the server.  2. Back up the upload folder.
    3. python scripts/rotate_files_key.py          (prints the new key, re-encrypts, keeps FILES_KEY as is)
    4. Put the printed key in .env as FILES_KEY, start the server.

Each file is written to a temporary name and swapped in, so a crash never leaves a half written file.
Run from the backend folder. The old key comes from .env (FILES_KEY).
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from cryptography.fernet import Fernet, InvalidToken  # noqa: E402

from app.config import get_settings  # noqa: E402


def rotate(folder: Path, old_key: str, new_key: str) -> tuple[int, int]:
    old, new = Fernet(old_key.encode()), Fernet(new_key.encode())
    done = failed = 0
    for p in sorted(folder.iterdir()):
        if not p.is_file() or p.suffix == ".tmp":
            continue
        try:
            data = old.decrypt(p.read_bytes())
        except InvalidToken:
            failed += 1
            print("SKIPPED (cannot open with the current key):", p.name)
            continue
        tmp = p.with_suffix(p.suffix + ".tmp")
        tmp.write_bytes(new.encrypt(data))
        tmp.replace(p)
        done += 1
    return done, failed


def main() -> int:
    s = get_settings()
    new_key = Fernet.generate_key().decode()
    done, failed = rotate(s.upload_path, s.files_key.strip(), new_key)
    print(f"Re-encrypted {done} files, skipped {failed}.")
    print("NEW FILES_KEY (copy it into .env now, then restart; do not share it):")
    print(new_key)
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())

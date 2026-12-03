"""Security self-check with a grade from A to F and a plain Arabic report.

    python -m app.security_check                       # checks your .env settings
    python -m app.security_check --url http://127.0.0.1:8000   # also probes a running server

It never prints a secret. Exit code 0 for grade A or B, 1 otherwise (so CI or a script can use it).
"""
import argparse
import os
import stat
import sys
import urllib.error
import urllib.request
from dataclasses import dataclass
from pathlib import Path

from .config import Settings


@dataclass
class Check:
    ok: bool
    weight: int
    title: str
    fix: str = ""


def config_checks(s: Settings, env_file: Path | None = None) -> list[Check]:
    c: list[Check] = []
    repo = Path(__file__).resolve().parents[2]
    c.append(Check(len(s.jwt_secret) >= 32 and len(set(s.jwt_secret)) > 8, 3, "مفتاح الجلسات JWT_SECRET طويل وعشوائي",
                   'ولّد واحد جديد: python -c "import secrets; print(secrets.token_urlsafe(48))" وحطه في .env'))
    c.append(Check(s.is_production, 2, "البيئة APP_ENV=production", "غيّر APP_ENV=production في .env على السيرفر الحقيقي (بيقفل صفحة /docs ويفعّل HSTS)"))
    c.append(Check(s.otp_mode == "totp", 3, "كود دخول الأدمن حقيقي (OTP_MODE=totp)", "غيّر OTP_MODE=totp، الكود الثابت للتجربة بس"))
    c.append(Check(s.cors_origins.strip() != "*", 2, "CORS محدد بعناوين تطبيقك", "حط CORS_ORIGINS=https://موقعك.com بدل *"))
    key_ok = False
    try:
        from cryptography.fernet import Fernet
        Fernet(s.files_key.strip().encode())
        key_ok = True
    except Exception:  # noqa: BLE001
        pass
    c.append(Check(key_ok, 3, "مفتاح تشفير الملفات FILES_KEY شغال", 'ولّد: python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"'))
    up = s.upload_path.resolve()
    c.append(Check(repo not in up.parents and up != repo, 2, "ملفات العملاء المرفوعة خارج فولدر المشروع", "حط UPLOAD_DIR في مكان برا فولدر المشروع (مش بيتحط في git)"))
    db_user = (s.db_user or "").lower()
    if not s.database_url:
        c.append(Check(db_user != "root", 2, "قاعدة البيانات مش بتستخدم مستخدم root", "اعمل مستخدم مخصوص للتطبيق بصلاحيات على قاعدة tervina بس"))
    c.append(Check(not (s.superadmin_password and len(s.superadmin_password) < 12) and not (s.superadmin_password and s.superadmin_password.lower() in {"admin", "password", "12345678", "admin123"}),
                   2, "باسورد السوبر أدمن قوي (12 حرف فأكتر)", "غيّر الباسورد من التطبيق، وشيله من .env بعد ما تشغّل seed"))
    c.append(Check(s.max_failed_logins <= 5 and s.lockout_minutes >= 10, 1, "قفل الحساب بعد محاولات غلط (5 محاولات، 10 دقايق فأكتر)", "MAX_FAILED_LOGINS=5 و LOCKOUT_MINUTES=15"))
    c.append(Check(s.rate_limit_auth_per_min <= 30, 1, "حد المحاولات لكل IP على الدخول والتسجيل", "RATE_LIMIT_AUTH_PER_MIN=20"))
    if env_file and env_file.exists() and os.name == "posix":
        mode = stat.S_IMODE(env_file.stat().st_mode)
        c.append(Check(mode & 0o077 == 0, 1, "ملف .env مقفول (صلاحيات المالك بس)", "chmod 600 .env"))
    return c


def probe_checks(base: str) -> list[Check]:
    base = base.rstrip("/")
    out: list[Check] = []

    def fetch(path: str):
        try:
            r = urllib.request.urlopen(urllib.request.Request(base + path), timeout=6)
            return r.status, r.headers
        except urllib.error.HTTPError as e:
            return e.code, e.headers
        except Exception:  # noqa: BLE001
            return None, None

    for p in ("/.env", "/.git/config", "/backup.sql", "/app/config.py"):
        code, _ = fetch(p)
        out.append(Check(code in (404, 403, 401, 405), 3, f"الملف الحساس {p} مش متاح من برا", f"امنع الوصول للملف {p} من السيرفر أو الـ proxy"))
    code, h = fetch("/api/health")
    if code is None:
        out.append(Check(False, 3, "السيرفر بيرد على الفحص", "شغّل السيرفر أو راجع العنوان"))
        return out
    need = {"x-content-type-options": "nosniff", "x-frame-options": "DENY", "referrer-policy": None, "content-security-policy": None}
    for k, v in need.items():
        got = h.get(k)
        out.append(Check(bool(got) and (v is None or got.lower() == v.lower()), 1, f"هيدر الأمان {k}", "حدّث التطبيق (بيضيفه تلقائيًا)"))
    if base.startswith("https://"):
        out.append(Check(bool(h.get("strict-transport-security")), 2, "هيدر HSTS (إجبار HTTPS)", "ضع APP_ENV=production"))
    else:
        out.append(Check(False, 2, "الاتصال بـ HTTPS", "فعّل HTTPS (شهادة) قبل ما تفتح التطبيق للناس"))
    code, _ = fetch("/docs")
    out.append(Check(code == 404, 1, "صفحة /docs مقفولة", "APP_ENV=production بيقفلها"))
    return out


def grade(checks: list[Check]) -> tuple[str, int]:
    total = sum(c.weight for c in checks) or 1
    got = sum(c.weight for c in checks if c.ok)
    pct = round(got * 100 / total)
    letter = "A" if pct >= 90 else "B" if pct >= 80 else "C" if pct >= 70 else "D" if pct >= 60 else "F"
    return letter, pct


def report(checks: list[Check]) -> str:
    letter, pct = grade(checks)
    lines = [f"تقييم الأمان: {letter}  ({pct}%)", ""]
    bad = [c for c in checks if not c.ok]
    for c in checks:
        lines.append(("[تمام]  " if c.ok else "[مشكلة] ") + c.title)
    if bad:
        lines += ["", "اللي محتاج إصلاح:"]
        lines += [f"{i}. {c.title}\n   الحل: {c.fix}" for i, c in enumerate(sorted(bad, key=lambda c: -c.weight), 1)]
    else:
        lines += ["", "كل الفحوصات سليمة."]
    lines += ["", "لو حصلت مشكلة (مفتاح اتسرب أو حساب اتخترق): افتح SECURITY.md واتبع الخطوات بالترتيب."]
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", help="also probe a running server, e.g. http://127.0.0.1:8000")
    a = ap.parse_args(argv)
    env = Path(".env")
    checks = config_checks(Settings(), env)
    if a.url:
        checks += probe_checks(a.url)
    for stream in (sys.stdout,):
        try:
            stream.reconfigure(encoding="utf-8")  # Windows console
        except Exception:  # noqa: BLE001
            pass
    print(report(checks))
    return 0 if grade(checks)[0] in ("A", "B") else 1


if __name__ == "__main__":
    raise SystemExit(main())

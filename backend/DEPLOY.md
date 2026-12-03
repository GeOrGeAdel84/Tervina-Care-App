# دليل تشغيل Tervina على سيرفر الشركة (AlmaLinux، prod.esmartsoft.net)

دليل فقط. محدش جرب الأوامر على السيرفر. **مرحلتين**: المرحلة 1 تركيب وتجهيز من غير أي تعريض للنت. المرحلة 2 فتح الوصول من بره بعد ما كل حاجة تشتغل محليًا.

## معلومات معروفة وافتراضات
- IP عام مفترض: `41.131.49.42` (George عنده 5 IPs عامة). غير مؤكد إنه ثابت وإن الدومين موجّه له.
- **فيه خدمة موجودة على نفس السيرفر/الدومين على بورت 8443 (تطبيق الـrepository). ما تتلمسش ومش هنغيّر فيها.**
- MySQL بتاعنا على بورت **8907**، على localhost بس.
- الـAPI بتاعنا بيسمع على `127.0.0.1:8000` بس (محدش من بره بيوصل له مباشرة).
- لو مش متأكد من حاجة مشغولة: `sudo ss -ltnp` بيوريك كل البورتات المستخدمة.

---
# المرحلة 1: تركيب وتجهيز (من غير تعريض)

## 1.1 فحص السيرفر
1. `cat /etc/os-release` (Alma 8 ولا 9) و`getenforce` (سيبه Enforcing) و`df -h` و`free -h`.
2. البورتات المشغولة: `sudo ss -ltnp`. دوّر على 80 و443 و8000 و8907. سجّل مين بيستخدم 80/443 (nginx موجود؟ Apache؟ الـrepository app؟). ده بيحدد خطوة nginx في 1.6 والمرحلة 2.
3. هل فيه nginx شغال؟ `systemctl status nginx`. لو آه، **هنضيف ملف جديد جنبه مش هنعدل ملفاتهم**، وبعد `sudo nginx -t` نعمل reload (مش restart).
4. تحديث: `sudo dnf update -y` (لو السيرفر بيخدم ناس، اعمله في وقت هادي).
5. مستخدم للتطبيق: `sudo useradd -r -m -d /opt/tervina -s /sbin/nologin tervina`

## 1.2 تركيب MySQL على 8907 (localhost فقط)
1. `sudo dnf install -y mysql-server policycoreutils-python-utils`
2. ملف `/etc/my.cnf.d/tervina.cnf`:
   ```
   [mysqld]
   port=8907
   bind-address=127.0.0.1
   character-set-server=utf8mb4
   collation-server=utf8mb4_unicode_ci
   ```
3. SELinux لبورت غير 3306: `sudo semanage port -a -t mysqld_port_t -p tcp 8907`
4. `sudo systemctl enable --now mysqld` ثم `sudo mysql_secure_installation` (باسورد root قوي في مدير باسوردات).
5. تأكد: `sudo ss -ltnp | grep 8907` لازم يظهر `127.0.0.1:8907` مش `0.0.0.0`.
6. قاعدة ومستخدم (مش root). اكتب الباسورد على السيرفر بس:
   ```
   sudo mysql --port=8907 -h127.0.0.1 -e "CREATE DATABASE tervina CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; CREATE USER 'tervina_app'@'127.0.0.1' IDENTIFIED BY 'ضع-باسورد-قوي'; GRANT ALL ON tervina.* TO 'tervina_app'@'127.0.0.1'; FLUSH PRIVILEGES;"
   ```
   (لو الأمر رفض اتصال root: `sudo mysql -S /var/lib/mysql/mysql.sock -e ...`)

## 1.3 تركيب الـBackend (بدون Docker، systemd)
1. `sudo dnf install -y git python3.12 python3.12-pip` (لو مش متاح: `dnf search python3.1`).
2. الكود:
   ```
   sudo -u tervina git clone https://github.com/GeOrGeAdel84/Tervina-Care-App.git /opt/tervina/app
   cd /opt/tervina/app/backend
   sudo -u tervina python3.12 -m venv /opt/tervina/venv
   sudo -u tervina /opt/tervina/venv/bin/pip install --require-hashes -r requirements.lock
   ```
3. مجلد الملفات المرفوعة (مشفّرة) خارج الكود: `sudo mkdir -p /var/lib/tervina/uploads && sudo chown -R tervina /var/lib/tervina && sudo chmod 700 /var/lib/tervina/uploads`

## 1.4 ملف `.env` (الأسرار تتولد على السيرفر ومش بتتبعت في شات)
`sudo -u tervina cp .env.example .env && sudo chmod 600 .env` وعدّل:
```
APP_ENV=production
OTP_MODE=totp
DB_HOST=127.0.0.1
DB_PORT=8907
DB_NAME=tervina
DB_USER=tervina_app
DB_PASSWORD=<الباسورد اللي عملته>
JWT_SECRET=<python -c "import secrets; print(secrets.token_urlsafe(48))">
FILES_KEY=<python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())">
UPLOAD_DIR=/var/lib/tervina/uploads
SUPERADMIN_USERNAME=<اسم>
SUPERADMIN_PASSWORD=<باسورد قوي، 12 حرف فأكتر>
CORS_ORIGINS=<عنوان موقع الويب لو فيه، مش *>
TRUST_PROXY=true
```
- شغّل أوامر التوليد بـ`/opt/tervina/venv/bin/python`.
- **اعمل نسخة من `.env` (خصوصًا FILES_KEY) في مدير باسوردات.** لو FILES_KEY ضاع، الصور المرفوعة ما تتفتحش.
- ما تستخدمش أي سر استخدمناه في التجربة.

## 1.5 الجداول والتشغيل المحلي
```
cd /opt/tervina/app/backend
sudo -u tervina /opt/tervina/venv/bin/python -m app.migrate
sudo -u tervina /opt/tervina/venv/bin/python -m app.seed
sudo -u tervina /opt/tervina/venv/bin/python -m app.security_check
```
الفحص لازم يطلع A أو B. بعدين خدمة systemd، ملف `/etc/systemd/system/tervina.service`:
```
[Unit]
Description=Tervina API
After=network.target mysqld.service
[Service]
User=tervina
WorkingDirectory=/opt/tervina/app/backend
EnvironmentFile=/opt/tervina/app/backend/.env
ExecStart=/opt/tervina/venv/bin/uvicorn app.main:app --host 127.0.0.1 --port 8000 --workers 2
Restart=always
[Install]
WantedBy=multi-user.target
```
`sudo systemctl daemon-reload && sudo systemctl enable --now tervina` ثم `curl http://127.0.0.1:8000/api/health`.
- لو 8000 مشغول بحاجة تانية: غيّر البورت هنا وفي nginx.
- لو SELinux رفض حاجة: `sudo ausearch -m avc -ts recent` (ما تقفلوش).
- ملاحظة: مع `--workers 2` الحد من محاولات الدخول لكل IP بيتضاعف (العداد جوه كل worker). مقبول في الأول.

## 1.6 nginx (تجهيز بس، من غير ملف ولا فتح للنت)
1. لو nginx مش موجود: `sudo dnf install -y nginx certbot python3-certbot-nginx` (من غير تشغيل). لو موجود وبيخدم الـrepository app: **ما تعدلش ملفاتهم**. ملفنا الجديد بيتكتب في المرحلة 2.3 بعد ما نعرف البورتات الفاضية.
2. SELinux عشان nginx يكلم الـAPI: `sudo setsebool -P httpd_can_network_connect 1`.
3. في المرحلة 1 نختبر الـAPI مباشرة على `127.0.0.1:8000`.

## 1.7 النسخ الاحتياطي
1. مجلد: `sudo mkdir -p /backup/tervina && sudo chmod 700 /backup/tervina`
2. ملف `/opt/tervina/backup.sh` (chmod 700):
   ```
   #!/bin/bash
   set -e
   D=/backup/tervina; N=$(date +%F)
   mysqldump -h127.0.0.1 -P8907 -utervina_app --single-transaction tervina | gzip > $D/db-$N.sql.gz
   tar czf $D/files-$N.tgz -C /var/lib/tervina uploads
   find $D -type f -mtime +14 -delete
   ```
   الباسورد من ملف `~/.my.cnf` (`[client] password=...`, chmod 600) للمستخدم اللي بيشغّله، مش في السكربت.
3. cron الساعة 3 صباحًا: `0 3 * * * /opt/tervina/backup.sh`
4. نسخة أسبوعية على جهاز تاني أو خارج الشركة، ونسخة `.env` منفصلة.
5. **جرّب الاسترجاع مرة على جهاز تاني قبل اللايف.**

## 1.8 أمان السيرفر (من غير تعريض)
- firewalld: **ما تفتحش 8907 ولا 8000**. بما إن Sophos بيمرّر Any service، لازم firewalld يسمح فقط بـ80 و443 وبورتات الريبوزيتوري (8443، 49595) وSSH 30288، وكل الباقي drop. شوف `sudo firewall-cmd --list-all` وسجل اللي مفتوح أصلاً (8443 وغيره).
- SSH: شوف 1.8.1 (بورت 30288). `sudo dnf install -y dnf-automatic && sudo systemctl enable --now dnf-automatic-install.timer`.

## 1.8.1 SSH على بورت 30288
1. SELinux: `sudo semanage port -l | grep ssh_port_t` لو 30288 مش موجود: `sudo semanage port -a -t ssh_port_t -p tcp 30288`.
2. firewalld: `sudo firewall-cmd --permanent --add-port=30288/tcp && sudo firewall-cmd --reload`. اتأكد إن البورت ده شغال قبل ما تقفل أي حاجة تانية. لو عايزه من IP محدد بس: `sudo firewall-cmd --permanent --add-rich-rule='rule family=ipv4 source address=<IP-بتاعك>/32 port port=30288 protocol=tcp accept'` وتشيل الإضافة العامة.
3. `/etc/ssh/sshd_config.d/tervina.conf`:
   ```
   Port 30288
   PermitRootLogin no
   PasswordAuthentication no
   PubkeyAuthentication yes
   MaxAuthTries 3
   ```
   **قبل ما تقفل الباسورد**: ضيف مفتاحك (`ssh-copy-id -p 30288 tervina_admin@prod.esmartsoft.net`) وجرّب دخول بالمفتاح في نافذة تانية. بعدين `sudo sshd -t && sudo systemctl reload sshd`. ما تقفلش الجلسة الحالية قبل التجربة.
4. fail2ban: `sudo dnf install -y epel-release fail2ban` ثم `/etc/fail2ban/jail.d/sshd.local`:
   ```
   [sshd]
   enabled = true
   port = 30288
   maxretry = 4
   bantime = 1h
   ```
   `sudo systemctl enable --now fail2ban` و`sudo fail2ban-client status sshd`.
5. شيل بورت 22 من firewalld لو كان مفتوح: `sudo firewall-cmd --permanent --remove-service=ssh`.

## 1.9 اختبار محلي قبل ما نفتح (على السيرفر)
- `curl http://127.0.0.1:8000/api/health` يرجع ok.
- `python -m app.security_check --url http://127.0.0.1:8000` يطلع A/B.
- سجّل دخول سوبر أدمن (ومعاه الـTOTP)، اعمل طلب تجريبي ورفع صورة، وتأكد إن الصورة بتتفتح.
- مفيش حاجة من بره اتفتحت. الخدمة على 8443 لسه شغالة زي ما هي (اتأكد منها: `curl -k https://127.0.0.1:8443`).
**لو كل ده تمام، ابعتلي ننتقل للمرحلة 2.**

---
# المرحلة 2: فتح الوصول من بره واختبار

## 2.1 DNS
- `nslookup prod.esmartsoft.net` لازم يرجع `41.131.49.42`. على السيرفر `curl -4 ifconfig.me` نفس الرقم. لو الدومين مش بيشاور عليه، عدّل الـA record. اسأل المزود إن الـIP ثابت وبدون CGNAT (بما إن عندك 5 IPs عامة غالبًا مفيش مشكلة).

## 2.2 اختيار البورتات (حسب اللي طلع في 1.1)
- **80 و443 فاضيين على الـIP ده** (الأفضل): نستخدمهم. شهادة Let's Encrypt بالطريقة العادية (HTTP-01 على 80).
- **443 مشغول (بالـrepository app مثلا) و80 فاضي**: HTTPS على بورت تاني مثلا **8444** (التطبيق بيستخدم `https://prod.esmartsoft.net:8444`). الشهادة بـHTTP-01 على 80 تمام.
- **80 كمان مشغول**: شهادة بـDNS challenge (`certbot --manual --preferred-challenges dns -d prod.esmartsoft.net`، أو plugin لمزود الـDNS للتجديد التلقائي)، وبورت HTTPS مثلا 8444.
- ما نستخدمش 8443 (مشغول) ولا 8907 ولا 8000.
- **بديل أنضف**: ساب الدومين الحالي للـrepository، وسمّي دومين فرعي جديد (مثلا `api.esmartsoft.net`) على IP عام تاني من الـ5، فنستخدم 80/443 عادي من غير تعارض. ده أفضل لو متاح.

## 2.3 nginx النهائي والشهادة
ملف جديد (مش بنعدل ملفات الـrepository app). مثال لبورت 443 (غيّره لـ8444 لو لزم):
```
server {
    listen 80;
    server_name prod.esmartsoft.net;
    location /.well-known/acme-challenge/ { root /var/www/html; }
    location / { return 301 https://$host$request_uri; }
}
server {
    listen 443 ssl http2;   # أو 8444
    server_name prod.esmartsoft.net;
    client_max_body_size 12m;
    # ssl_certificate بعد certbot
    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```
`sudo nginx -t && sudo systemctl reload nginx` ثم `sudo certbot --nginx -d prod.esmartsoft.net` (أو DNS challenge). التجديد التلقائي: `sudo certbot renew --dry-run`.
- لو الـrepository app نفسه على نفس السيرفر وفيه server block لنفس الدومين على 443: كل server_name+port لازم يكون فريد. لو متعارض، استخدم الدومين الفرعي (2.2).
- firewalld: `sudo firewall-cmd --permanent --add-service=http --add-service=https` (أو `--add-port=8444/tcp`) ثم `--reload`. ده بس، من غير 8907 و8000.

## 2.4 Sophos (الوضع الفعلي عند George)
الموجود أصلًا: قاعدة DNAT اسمها **ProdServer**: أي خدمة على `41.131.49.42` تتحول لـ`192.168.0.53` (السيرفر). وقاعدة الفايروول **#5** بتسمح **Any service** من الـWAN. وفي قواعد loopback لـ8443 و49595 وPING وTELNET.
1. **مش محتاج DNAT جديد.** 80 و443 (أو 8444) هيوصلوا للسيرفر بالفعل.
2. ده معناه: **السيرفر كله مكشوف على الـIP ده، والحماية الفعلية هي firewalld على السيرفر.** لازم نظبطه قبل أي حاجة (القسمين 1.8 و1.8.1).
3. **توصية (بعد ما نخلص الاختبار):** عدّل قاعدة #5 من Any service لبورتات محددة بس: `80, 443, 8443, 49595` (+ `30288` للـSSH مقيّد بـIP مصدر معروف). ما تشيلش بورت من القاعدة قبل ما تتأكد إنه مش مستخدم (راجع الريبوزيتوري app). جرّب بنافذة صيانة والـrollback جاهز.
4. شيل قاعدة TELNET لو مش لازمة (بروتوكول غير مشفر). وPING اتركه لو محتاجه للمراقبة.
5. فعّل IPS و Web/App protection على القاعدة لو متاح. ما تفتحش 8907 ولا 8000.

## 2.5 اختبارات بعد الفتح (من بره الشركة، مثلا موبايل بداتا)
1. `https://prod.esmartsoft.net/api/health` (أو `:8444`) يفتح بشهادة سليمة.
2. `python -m app.security_check --url https://prod.esmartsoft.net` يطلع A/B (بيفحص /.env و/.git وهيدرز).
3. `nmap -p 8907,8000 prod.esmartsoft.net` من بره: closed/filtered. و`https://prod.esmartsoft.net/.env` يرجع 404.
4. جرّب تطبيق الموبايل على بيانات الموبايل: دخول، طلب، رفع صورة. غيّر عنوان الـAPI في التطبيق لـ`https://prod.esmartsoft.net` (ومعاه :8444 لو استخدمنا).
5. خدمة 8443 لسه شغالة.
6. UptimeRobot على `/api/health`.

## 2.6 قبل ما نعتبره لايف
- اختبار حِمل على MySQL الحقيقي بداتا كبيرة (slow query log `long_query_time=0.5` و`EXPLAIN`). هنا نرجع للبنود المؤجلة: لوحة الأدمن بالـSQL، رفع الصور خارج الـevent loop، فهارس migration 010، pagination للعملاء، والحد لكل IP مع أكتر من worker.
- استرجاع نسخة احتياطية اتجرب. كل الأسرار جديدة. `OTP_MODE=totp`.

## بديل: Docker
متاح (compose فيه ثغرات للإنتاج: مفيش volume للملفات المرفوعة، والبورت مفتوح للشبكة). أجهّز `docker-compose.prod.yml` لو عايزه. الطريق ده (systemd) أبسط ومبيتعارضش مع أي حاجة Docker موجودة على السيرفر.

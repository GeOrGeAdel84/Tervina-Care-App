# دليل تشغيل Tervina على سيرفر الشركة (AlmaLinux، الدومين prod.esmartsoft.net)

دليل فقط. مفيش حاجة بتتنفذ تلقائي ومحدش دخل السيرفر.

## 0. لازم نعرف الأول
- مواصفات السيرفر (أقل حاجة: 2 كور، 4 جيجا رام، 50 جيجا) ونسخة Alma (8 ولا 9): `cat /etc/os-release`.
- الدومين `prod.esmartsoft.net` بيشاور على إيه؟ لازم A record على الـIP العام اللي هيوصل للسيرفر. (من عند من يدير الدومين.)
- هل الـIP العام ثابت ومش CGNAT؟ ومين بيدير Sophos وهل هيفتح 80 و443.

**IP العام المفترض: `41.131.49.42`** (George بعته، لسه غير مؤكد إنه ثابت أو إن الدومين موجّه له). فحص سريع:
1. من أي جهاز: `nslookup prod.esmartsoft.net` (أو `dig +short prod.esmartsoft.net`). لازم يرجّع `41.131.49.42`.
2. من السيرفر نفسه: `curl -4 ifconfig.me`. لازم يطلع نفس الرقم. لو مختلف، السيرفر خارج بـIP تاني (يمكن أكتر من خط نت) والدومين لازم يشاور على اللي هيدخل منه الطلبات.
3. اسأل المزود: هل الـIP ده ثابت (Static) وبدون CGNAT؟ علامة CGNAT: الـIP اللي بيظهر في الراوتر غير اللي في ifconfig.me.
4. لو الدومين مش بيشاور عليه: عدّل الـA record عند مزود الدومين (esmartsoft.net).
لو الفحوصات نجحت، نستخدم الطريق (أ) في القسم 6. غير كده: الطريق (ب) (Tunnel).

## 1. تجهيز AlmaLinux
1. تحديث: `sudo dnf update -y`
2. SSH بمفتاح فقط، وقفل دخول root وباسورد.
3. فايروول (firewalld): `sudo firewall-cmd --permanent --add-service=http --add-service=https && sudo firewall-cmd --reload`. بورت 3306 و8000 **ما يتفتحوش**.
4. SELinux: سيبه شغال (Enforcing). متقفلوش. تأكد: `getenforce`.
5. Docker (على Alma مفيش docker في الريبو الافتراضي):
   ```
   sudo dnf install -y dnf-plugins-core
   sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
   sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
   sudo systemctl enable --now docker
   ```
   (بديل مدعوم أكتر من ريد هات: Podman. بس Docker أسهل مع ملف compose الموجود.)
6. git: `sudo dnf install -y git`

## 2. الكود والإعدادات
1. `git clone https://github.com/GeOrGeAdel84/Tervina-Care-App.git && cd Tervina-Care-App/backend`
2. `cp .env.example .env` وعدّل (الأسرار تتولّد على السيرفر، ما تتبعتش في شات):
   - `APP_ENV=production`
   - `OTP_MODE=totp` (مش dev)
   - `JWT_SECRET`, `FILES_KEY`, `DB_PASSWORD`, `SUPERADMIN_PASSWORD`: جداد وعشوائيين (أوامر التوليد في `.env.example`)
   - `CORS_ORIGINS=` عنوان موقع/تطبيق الويب لو فيه (مش `*`). تطبيق الموبايل مش بيحتاج CORS.
   - `TRUST_PROXY=true` (بعد ما الـproxy يشتغل)
   - `chmod 600 .env`
3. خد نسخة من `.env` في مكان آمن (مدير باسوردات). لو FILES_KEY ضاع، الملفات المرفوعة ما تتفتحش.

## 3. تعديلات لازمة على docker-compose قبل الإنتاج (محتاجة مني أعملها، مش معمولة)
- **الملفات المرفوعة**: حاليًا مفيش volume ليها، فلو الحاوية اتبنت من جديد الملفات تضيع. لازم volume + `UPLOAD_DIR` ليه. على SELinux أي فولدر من السيرفر يتركب لازم ياخد `:Z` (وإلا Permission denied).
- بورت الـAPI يتربط على `127.0.0.1:8000` بدل ما يبقى مفتوح للشبكة.
- تشغيل 2 إلى 4 workers.
قولّي أجهزها في ملف `docker-compose.prod.yml` مع اختبار.

## 4. التشغيل
1. `docker compose up -d --build`
2. `docker compose exec api python -m app.migrate`
3. `docker compose exec api python -m app.seed` (مرة واحدة)
4. `docker compose exec api python -m app.security_check` لازم يطلع A أو B.
5. جرّب: `curl http://127.0.0.1:8000/api/health`

## 5. HTTPS وReverse Proxy (Nginx + Let's Encrypt)
1. `sudo dnf install -y nginx certbot python3-certbot-nginx`
2. ملف `/etc/nginx/conf.d/tervina.conf`:
```
server {
    listen 80;
    server_name prod.esmartsoft.net;
    client_max_body_size 12m;
    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```
3. SELinux لازم يسمح لـnginx يكلم الـAPI: `sudo setsebool -P httpd_can_network_connect 1`
4. `sudo systemctl enable --now nginx` ثم `sudo certbot --nginx -d prod.esmartsoft.net` (الشهادة بتتجدد لوحدها). محتاج الدومين يشاور على السيرفر وبورت 80 مفتوح من النت وقت الإصدار.
5. اضبط `TRUST_PROXY=true` في `.env` وأعد تشغيل الـAPI. (حجم الرفع في nginx أكبر من MAX_UPLOAD_MB.)
6. جرّب: `curl https://prod.esmartsoft.net/api/health`

## 6. إزاي التطبيق يوصل للسيرفر من بره (Sophos)
- **أ) IP عام + الدومين (التوصية لو IP ثابت)**: في Sophos XG: Firewall > NAT rule (DNAT) بورت 80 و443 من WAN على IP السيرفر الداخلي، وقاعدة فايروول تسمح بيهم بس. يفضل السيرفر في DMZ/VLAN منفصل عن شبكة الموظفين. لو الـIP متغير، DDNS.
- **ب) Tunnel (لو IP مش ثابت أو CGNAT)**: Cloudflare Tunnel (`cloudflared`) على السيرفر بيفتح اتصال للخارج بس، فمفيش بورتات تتفتح، والـHTTPS بيجي منه. محتاج الدومين يكون على Cloudflare. جرّبه على السيرفر نفسه (مش أجهزة الموظفين) عشان موضوع تعارض Cloudflare One اللي اتذكر قبل كده.
- التطبيق: غيّر عنوان الـAPI إلى `https://prod.esmartsoft.net` ووضع real.

## 7. النسخ الاحتياطي (أهم حاجة)
- قاعدة البيانات يوميًا: `docker compose exec -T db sh -c 'mysqldump -u$MYSQL_USER -p$MYSQL_PASSWORD --single-transaction tervina' | gzip > /backup/tervina-$(date +%F).sql.gz` في cron الساعة 3 صباحًا، واحتفظ بـ14 يوم.
- فولدر الملفات المرفوعة (مشفّر): rsync يومي.
- `.env` (فيه FILES_KEY): نسخة منفصلة آمنة، مش جنب الباك أب.
- نسخة أسبوعية على جهاز تاني أو خارج الشركة.
- **جرّب الاسترجاع مرة** على جهاز تاني قبل اللايف. نسخة ما اتجربتش مش نسخة.

## 8. فحوصات قبل اللايف
1. `OTP_MODE=totp` و`APP_ENV=production` والفحص الذاتي A/B.
2. كل الأسرار جديدة (مفيش ولا واحد استخدمناه في التجربة)، وSUPERADMIN باسورد قوي.
3. اختبار حِمل على MySQL الحقيقي بداتا كبيرة: slow query log (`long_query_time=0.5`) و`EXPLAIN`. هنا نرجع للبنود المؤجلة: لوحة الأدمن بالـSQL، رفع الصور off الـevent loop، فهارس migration 010، وpagination للعملاء.
4. الـworkers أكتر من واحد معناها الحد على IP بيتضاعف (العداد داخل كل نسخة). عند نسخة واحدة مفيش مشكلة.
5. بورت 3306 و8000 مقفولين من بره (`nmap` من جهاز خارجي).
6. تحديثات أمنية تلقائية: `sudo dnf install -y dnf-automatic && sudo systemctl enable --now dnf-automatic-install.timer`.
7. مراقبة بسيطة: UptimeRobot على `/api/health` وتنبيه لما الهارد يعدي 80%.
8. جرّب التطبيق الفعلي من موبايل على بيانات الموبايل (مش واي فاي الشركة).

## تركيب MySQL مباشرة على Alma (بدون Docker) ببورت مخصص
البورت المختار: **8907** (بدل 3306 الافتراضي).

1. التركيب (Alma 9: `mysql8.0` من ريبو النظام، أو MySQL Community من ريبو mysql.com):
   ```
   sudo dnf module list mysql
   sudo dnf install -y mysql-server
   sudo systemctl enable --now mysqld
   sudo mysql_secure_installation
   ```
   اختار باسورد root قوي (يتحفظ في مدير باسوردات، مش في شات).
2. البورت والربط: في `/etc/my.cnf.d/tervina.cnf`:
   ```
   [mysqld]
   port=8907
   bind-address=127.0.0.1
   character-set-server=utf8mb4
   collation-server=utf8mb4_unicode_ci
   ```
   - لو الـAPI مش في Docker (systemd على نفس الجهاز): `127.0.0.1` كفاية وده الأأمن.
   - لو الـAPI في Docker: خلي `bind-address=172.17.0.1` (عنوان جسر Docker) بدل 127.0.0.1، وفي `.env` حط `DOCKER_DB_HOST=host.docker.internal` و`DOCKER_DB_PORT=8907` (دول اللي compose بيستخدمهم للـAPI وبيغلبوا `DB_HOST/DB_PORT`)، وشغّل الـAPI بس: `docker compose up -d --build api --no-deps`. ما تشغّلش خدمة `db` بتاعة compose (دي MySQL تاني في Docker).
   - **ما تحطش 0.0.0.0** ولا تفتح البورت في الفايروول للخارج.
3. SELinux (لازم وإلا MySQL ما يشتغلش على بورت غير 3306):
   ```
   sudo dnf install -y policycoreutils-python-utils
   sudo semanage port -a -t mysqld_port_t -p tcp 8907
   ```
4. firewalld: **ما تفتحش البورت للإنترنت.** لو الـAPI في Docker وحصل رفض اتصال، اسمح لمنطقة docker بس: `sudo firewall-cmd --permanent --zone=docker --add-port=8907/tcp && sudo firewall-cmd --reload`.
5. إعادة التشغيل: `sudo systemctl restart mysqld` وتأكد: `sudo ss -ltnp | grep 8907` لازم يظهر 127.0.0.1 (أو 172.17.0.1) مش 0.0.0.0.
6. قاعدة البيانات ومستخدم التطبيق (مش root):
   ```
   sudo mysql -e "CREATE DATABASE tervina CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   CREATE USER 'tervina_app'@'127.0.0.1' IDENTIFIED BY 'باسورد-قوي';
   GRANT ALL ON tervina.* TO 'tervina_app'@'127.0.0.1'; FLUSH PRIVILEGES;"
   ```
   (لو Docker: المستخدم بـ`'tervina_app'@'172.17.%'`.) الباسورد يتكتب على السيرفر نفسه ويتحط في `.env`، مش في شات.
7. `.env`: `DB_HOST=127.0.0.1` `DB_PORT=8907` `DB_NAME=tervina` `DB_USER=tervina_app` `DB_PASSWORD=...`
8. الجداول: `python -m app.migrate` ثم `python -m app.seed` (أو `mysql -P 8907 -u tervina_app -p tervina < sql/schema.sql` ثم migrate). التفاصيل بدون Docker في القسم اللي بعده.
9. الباك أب (mysqldump) لازم يستخدم `-P 8907 -h 127.0.0.1`.
10. اختبار الأمان من جهاز بره الشركة: `nmap -p 8907 prod.esmartsoft.net` لازم يطلع closed/filtered.

## تشغيل بدون Docker (بديل)
MySQL 8 (الخطوات فوق)، Python 3.12 وvenv، وخدمة systemd تشغّل `uvicorn app.main:app --host 127.0.0.1 --port 8000 --workers 2` بمستخدم غير root. باقي الخطوات (nginx، certbot، SELinux، الباك أب، الفحوصات) زي ما هي. Docker أسهل في التحديث والرجوع.

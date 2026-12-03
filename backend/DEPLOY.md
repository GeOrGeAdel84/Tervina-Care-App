# دليل تشغيل Tervina على سيرفر الشركة (AlmaLinux، الدومين prod.esmartsoft.net)

دليل فقط. مفيش حاجة بتتنفذ تلقائي ومحدش دخل السيرفر.

## 0. لازم نعرف الأول
- مواصفات السيرفر (أقل حاجة: 2 كور، 4 جيجا رام، 50 جيجا) ونسخة Alma (8 ولا 9): `cat /etc/os-release`.
- الدومين `prod.esmartsoft.net` بيشاور على إيه؟ لازم A record على الـIP العام اللي هيوصل للسيرفر. (من عند من يدير الدومين.)
- هل الـIP العام ثابت ومش CGNAT؟ ومين بيدير Sophos وهل هيفتح 80 و443.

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

## تشغيل بدون Docker (بديل)
MySQL 8 من ريبو Alma (`dnf module install mysql:8.0`)، Python 3.12 وvenv، وخدمة systemd تشغّل `uvicorn app.main:app --host 127.0.0.1 --port 8000 --workers 2` بمستخدم غير root. باقي الخطوات (nginx، certbot، SELinux، الباك أب، الفحوصات) زي ما هي. Docker أسهل في التحديث والرجوع.

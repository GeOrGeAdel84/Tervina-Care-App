# دليل تشغيل Tervina على سيرفر الشركة

دليل فقط. مفيش حاجة بتتنفذ تلقائي. السيرفر نفترض Linux (Ubuntu 22.04/24.04). فروق ويندوز في الآخر.

## 0. لازم نعرف الأول
- نظام السيرفر ورامه وهاردسك (أقل حاجة: 2 كور، 4 جيجا رام، 50 جيجا).
- هل فيه IP عام ثابت من مزود النت؟ (وي/فودافون غالبًا IP متغير أو CGNAT).
- مين بيدير Sophos وهل ينفع يفتح بورت 443 للسيرفر.
- دومين (مثلا api.اسم-شركتك.com) أو نشتري واحد.

## 1. تجهيز السيرفر
1. تحديث: `sudo apt update && sudo apt upgrade -y`
2. فايروول: `sudo ufw allow OpenSSH && sudo ufw allow 443 && sudo ufw allow 80 && sudo ufw enable`. بورت MySQL (3306) والـ8000 **ما يتفتحوش** من بره.
3. SSH بمفتاح فقط، وإقفال دخول الباسورد وroot.
4. ثبّت Docker: `curl -fsSL https://get.docker.com | sh` ثم `sudo usermod -aG docker $USER`.

## 2. الكود والإعدادات
1. `git clone https://github.com/GeOrGeAdel84/Tervina-Care-App.git && cd Tervina-Care-App/backend`
2. `cp .env.example .env` وعدّل (الأسرار تتولّد على السيرفر، ما تتبعتش في شات):
   - `APP_ENV=production`
   - `OTP_MODE=totp` (مش dev)
   - `JWT_SECRET`, `FILES_KEY`, `DB_PASSWORD`, `SUPERADMIN_PASSWORD`: جداد وعشوائيين (أوامر التوليد في `.env.example`)
   - `CORS_ORIGINS=https://موقعك` (مش `*`)
   - `TRUST_PROXY=true` (بعد ما الـproxy يشتغل)
   - `chmod 600 .env`
3. خد نسخة من `.env` في مكان آمن (مدير باسوردات). لو FILES_KEY ضاع، الملفات المرفوعة ما تتفتحش.

## 3. تعديلات لازمة على docker-compose قبل الإنتاج (محتاجة مني أعملها، مش معمولة)
- **الملفات المرفوعة**: حاليًا مفيش volume ليها، فلو الحاوية اتبنت من جديد الملفات تضيع. لازم volume + `UPLOAD_DIR` ليه.
- بورت الـAPI يتربط على `127.0.0.1:8000` بدل ما يبقى مفتوح للشبكة.
- تشغيل 2 إلى 4 workers.
قولّي أجهزها في ملف `docker-compose.prod.yml` مع اختبار.

## 4. التشغيل
1. `docker compose up -d --build`
2. `docker compose exec api python -m app.migrate`
3. `docker compose exec api python -m app.seed` (مرة واحدة)
4. `docker compose exec api python -m app.security_check` لازم يطلع A أو B.
5. جرّب: `curl http://127.0.0.1:8000/api/health`

## 5. HTTPS وReverse Proxy
أسهل حاجة Caddy (بيجيب شهادة Let's Encrypt لوحده): ملف Caddyfile فيه
```
api.موقعك.com {
    reverse_proxy 127.0.0.1:8000
}
```
شغّله بـ`sudo apt install caddy`. بديل: Nginx + certbot. الشهادة محتاجة دومين يشاور على السيرفر وبورت 80/443 مفتوحين.

## 6. إزاي التطبيق يوصل للسيرفر من بره (Sophos)
اختار واحد:
- **أ) IP عام + دومين**: في Sophos تعمل Port Forward (DNAT) للبورت 443 (و80 للشهادة) على IP السيرفر الداخلي، وقاعدة فايروول تسمح. المزود لازم يدّي IP عام حقيقي (مش CGNAT). لو IP متغير استخدم DDNS. السيرفر يفضل في DMZ/VLAN منفصل عن شبكة الموظفين.
- **ب) Tunnel (من غير فتح بورتات)**: Cloudflare Tunnel (`cloudflared`) على السيرفر بيطلع اتصال للخارج بس، وبيشتغل حتى مع CGNAT وSophos. ملاحظة: فيه موضوع تعارض Cloudflare One عندكم مع VPN مذكور قبل كده، فجرّبه على السيرفر نفسه مش على أجهزة الموظفين. الحل ده أسهل وأأمن لو الـIP العام مش مضمون.
توصيتي: **ب** لو مفيش IP عام ثابت، و**أ** لو فيه ومدير الشبكة موافق.
التطبيق نفسه: غيّر عنوان الـAPI في الإعدادات إلى `https://الدومين` وحط الوضع real.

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
6. تحديثات أمنية تلقائية للسيرفر: `sudo apt install unattended-upgrades`.
7. مراقبة بسيطة: UptimeRobot على `/api/health` وتنبيه لما الهارد يعدي 80%.
8. جرّب التطبيق الفعلي من موبايل على بيانات الموبايل (مش واي فاي الشركة).

## ويندوز سيرفر
- Docker Desktop/WSL2 بيشتغل لكنه أقل ثباتًا للسيرفرات. الأفضل Linux (ولو VM على نفس الجهاز).
- بدون Docker: Python 3.12 + MySQL 8 كخدمة + `uvicorn` كخدمة بـNSSM، و Caddy أو IIS مع ARR للـHTTPS.
- النسخ الاحتياطي بـTask Scheduler بدل cron، والفايروول بـWindows Defender Firewall.
- باقي الخطوات (الإعدادات، الـtunnel، الفحوصات) زي ما هي.

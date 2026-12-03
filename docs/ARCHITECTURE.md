# Tervina Care: Architecture

```mermaid
flowchart TB
    subgraph clients["Clients (one Flutter app, two roles)"]
        cust["Customer app<br/>phone + password<br/>orders, addresses, uploads, notifications"]
        adm["Admin / Staff app<br/>username + password + OTP<br/>orders, customers, services, users and permissions"]
    end

    inet(("Internet"))

    subgraph company["Company network (planned: prod.esmartsoft.net)"]
        sophos["Sophos firewall<br/>DNAT 80/443 only"]
        subgraph server["AlmaLinux server"]
            nginx["nginx<br/>HTTPS (Let's Encrypt)<br/>reverse proxy"]
            api["Backend API<br/>FastAPI + uvicorn, 2 workers<br/>127.0.0.1:8000<br/>JWT auth, roles, rate limit, security headers"]
            notif["Notifications<br/>rows in MySQL<br/>app checks every 30s"]
            db[("MySQL 8<br/>127.0.0.1:8907<br/>localhost only")]
            up[/"Uploads storage<br/>/var/lib/tervina/uploads<br/>encrypted files (Fernet)"/]
            bk["Backups<br/>daily mysqldump + uploads"]
            repo["Existing repository app<br/>:8443 (not touched)"]
        end
    end

    geo["Address lookup<br/>OpenStreetMap / Google Geocoding"]

    cust -->|"HTTPS / JSON"| inet
    adm -->|"HTTPS / JSON"| inet
    inet --> sophos --> nginx --> api
    api -->|SQL| db
    api -->|"encrypted read/write"| up
    api -->|creates| notif
    notif -->|"stored in"| db
    api -->|"reverse geocode"| geo
    db -.-> bk
    up -.-> bk

    classDef client fill:#BBDEFB,stroke:#1565C0,color:#000
    classDef edge fill:#FFE0B2,stroke:#EF6C00,color:#000
    classDef app fill:#A5D6A7,stroke:#2E7D32,color:#000
    classDef store fill:#FFF9C4,stroke:#F9A825,color:#000
    class cust,adm client
    class sophos,nginx edge
    class api app
    class db,up,notif,bk store
```

> The diagram shows the planned setup. The server is not installed yet.

---


## التطبيق نفسه
تطبيق Flutter واحد فيه واجهتين حسب نوع المستخدم:
- **العميل**: دخول بالموبايل والباسورد. يطلب خدمة، يضيف عناوينه، يرفع صورة روشتة أو تحليل، ويستلم إشعارات.
- **الأدمن/الموظف**: دخول باسم مستخدم وباسورد وكود OTP. يدير الطلبات والعملاء والخدمات والمستخدمين وصلاحية كل واحد. السوبر أدمن هو اللي بيدي الصلاحيات.
التطبيق عنده وضعين: تجريبي (mock) من غير سيرفر، وحقيقي (real) بيكلم الـAPI.

## الباك إند (FastAPI)
- كل طلب من التطبيق بيروح للـAPI بصيغة JSON على HTTPS.
- الـAPI بيتحقق من الهوية (JWT)، ويطبّق الصلاحيات، ويحدّ محاولات الدخول لكل IP، ويضيف هيدرز الأمان.
- منظّم في أقسام: الكتالوج العام (الخدمات)، العميل، الأدمن، الموظفين، العملاء، الملفات، الإشعارات، العناوين.

## التخزين
- **MySQL 8**: العملاء، الطلبات، الخدمات، الموظفين والصلاحيات، الإشعارات، سجل الأحداث.
- **مجلد الملفات المرفوعة**: الصور وPDF مشفّرة (Fernet) خارج كود المشروع. الصور بتتضغط وتتحول WebP. الملف مش بيتحمّل إلا بلينك مؤقت (5 دقايق).
- **الإشعارات**: بتتكتب في MySQL، والتطبيق بيسأل عنها كل 30 ثانية.
- **خدمة العناوين الخارجية**: الـAPI بيحوّل إحداثيات الخريطة لعنوان عن طريق OpenStreetMap (أو Google لو فيه مفتاح).

## الاستضافة المخططة (سيرفر الشركة)
الإنترنت ← فايروول Sophos (بيفتح 80/443 بس) ← nginx (HTTPS) ← الـAPI على 127.0.0.1:8000 ← MySQL على 127.0.0.1:8907 ومجلد الملفات. كل ده على AlmaLinux. بورتات الـAPI وMySQL مش بيتفتحوا للإنترنت. نسخ احتياطي يومي للداتابيز والملفات. تطبيق الـrepository الموجود على 8443 مش بنلمسه.

## مين بيكلم مين
1. العميل أو الأدمن ← الإنترنت ← Sophos ← nginx ← الـAPI.
2. الـAPI هو الوحيد اللي بيكلم MySQL والملفات والخدمة الخارجية. التطبيق ما بيوصلش لقاعدة البيانات مباشرة أبدًا.

## ملاحظة صراحة
ده الوضع المخطط. السيرفر لسه مش متركّب، والتصميم متجرّب بالاختبارات المحلية بس، مش على MySQL حقيقي ولا من الإنترنت.

# Tervina Care: Architecture

```mermaid
flowchart TB
    subgraph clients["Clients (one Flutter app, two roles)"]
        cust["Customer app<br/>phone + password<br/>requests, addresses, uploads, notifications"]
        adm["Admin / Staff app<br/>username + password + one-time code<br/>requests, customers, services, users and permissions"]
    end

    subgraph server["Server"]
        proxy["Reverse proxy<br/>HTTPS"]
        api["Backend API<br/>FastAPI<br/>auth, roles and permissions,<br/>rate limits, security headers"]
        notif["Notifications<br/>stored in the database<br/>app checks periodically"]
        db[("MySQL 8")]
        up[/"Uploads storage<br/>encrypted files"/]
    end

    geo["Address lookup<br/>map geocoding service"]

    cust -->|"HTTPS / JSON"| proxy
    adm -->|"HTTPS / JSON"| proxy
    proxy --> api
    api -->|SQL| db
    api -->|"encrypted read/write"| up
    api -->|creates| notif
    notif -->|"stored in"| db
    api -->|"reverse geocode"| geo

    classDef client fill:#BBDEFB,stroke:#1565C0,color:#000
    classDef edge fill:#FFE0B2,stroke:#EF6C00,color:#000
    classDef app fill:#A5D6A7,stroke:#2E7D32,color:#000
    classDef store fill:#FFF9C4,stroke:#F9A825,color:#000
    class cust,adm client
    class proxy edge
    class api app
    class db,up,notif store
```

---

## شرح بنية تطبيق Tervina

### التطبيق نفسه
تطبيق Flutter واحد فيه واجهتين حسب نوع المستخدم:
- **العميل**: دخول بالموبايل والباسورد. يطلب خدمة، يضيف عناوينه، يرفع صورة روشتة أو تحليل، ويستلم إشعارات.
- **الأدمن/الموظف**: دخول باسم مستخدم وباسورد وكود لمرة واحدة. يدير الطلبات والعملاء والخدمات والمستخدمين وصلاحية كل واحد. السوبر أدمن هو اللي بيدي الصلاحيات.

التطبيق عنده وضعين: تجريبي (mock) من غير سيرفر، وحقيقي (real) بيكلم الـAPI.

### الباك إند (FastAPI)
- كل طلب من التطبيق بيروح للـAPI بصيغة JSON على HTTPS.
- الـAPI بيتحقق من الهوية، ويطبّق الصلاحيات، ويحدّ محاولات الدخول لكل IP، ويضيف هيدرز الأمان.
- منظّم في أقسام: الكتالوج العام (الخدمات)، العميل، الأدمن، الموظفين، العملاء، الملفات، الإشعارات، العناوين.

### التخزين
- **MySQL 8**: العملاء، الطلبات، الخدمات، الموظفين والصلاحيات، الإشعارات، سجل الأحداث.
- **الملفات المرفوعة**: الصور وPDF مشفّرة خارج كود المشروع. الصور بتتضغط وتتحول WebP. الملف مش بيتحمّل إلا بلينك مؤقت.
- **الإشعارات**: بتتكتب في قاعدة البيانات، والتطبيق بيسأل عنها كل فترة.
- **خدمة العناوين الخارجية**: الـAPI بيحوّل إحداثيات الخريطة لعنوان.

### مين بيكلم مين
1. العميل أو الأدمن يكلم الـAPI عن طريق الـreverse proxy.
2. الـAPI هو الوحيد اللي بيكلم قاعدة البيانات والملفات والخدمة الخارجية. التطبيق ما بيوصلش لقاعدة البيانات مباشرة أبدًا.

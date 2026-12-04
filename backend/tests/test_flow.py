from pathlib import Path
import pytest


def staff_login(client, username, password, code="123456"):
    r = client.post("/api/admin/login", json={"username": username, "password": password})
    assert r.status_code == 200, r.text
    r = client.post("/api/admin/verify-otp", json={"challenge_id": r.json()["challenge_id"], "code": code})
    assert r.status_code == 200, r.text
    return {"Authorization": "Bearer " + r.json()["token"]}


def test_catalog(client):
    cats = client.get("/api/categories").json()
    assert len(cats) == 7 and cats[0]["id"] == "visit" and cats[0]["has_children"] is True
    subs = client.get("/api/categories/visit/children").json()
    assert [c["id"] for c in subs] == ["visit_specialist", "visit_consultant"]
    svcs = client.get("/api/categories/visit_specialist/services").json()
    assert len(svcs) == 10 and svcs[0]["category_id"] == "visit_specialist" and svcs[0]["name_ar"].startswith("أخصائي ")
    cons = client.get("/api/categories/visit_consultant/services").json()
    assert len(cons) == 15 and all(x["name_ar"].startswith("استشاري ") for x in cons)
    assert not {x["id"] for x in svcs} & {x["id"] for x in cons}
    assert client.get("/api/services/n1").json()["name_en"] == "Injections and IV fluids"


def test_full_flow(client):
    # customer: phone + password, no OTP
    r = client.post("/api/auth/register", json={"name": "Mahmoud", "phone": "+20 100 000 0001", "password": "secret1"})
    assert r.status_code == 201 and r.json()["customer"]["phone"] == "01000000001"
    assert client.post("/api/auth/register", json={"name": "X Y", "phone": "01000000001", "password": "secret1"}).status_code == 409
    assert client.post("/api/auth/login", json={"phone": "01000000001", "password": "bad"}).status_code == 401
    c = {"Authorization": "Bearer " + client.post("/api/auth/login", json={"phone": "01000000001", "password": "secret1"}).json()["token"]}

    r = client.post("/api/requests", headers=c, json={
        "service_id": "l1", "patient_name": "Hag Mahmoud", "phone": "01000000001", "address": "El-Zeitoun, Cairo"})
    assert r.status_code == 201, r.text
    ref = r.json()["id"]
    assert ref.startswith("A-") and r.json()["status"] == "new"
    assert client.post("/api/requests", headers=c, json={"service_id": "nope", "patient_name": "ab", "phone": "01000000001", "address": "abc"}).status_code == 404
    assert [x["id"] for x in client.get("/api/requests", headers=c).json()] == [ref]

    # unauthenticated / wrong token type
    assert client.get("/api/requests").status_code == 401
    assert client.get("/api/admin/requests", headers=c).status_code == 401

    # super admin: sign in with username + password + OTP
    bad = client.post("/api/admin/login", json={"username": "root", "password": "Sup3rSecret!"}).json()["challenge_id"]
    assert client.post("/api/admin/verify-otp", json={"challenge_id": bad, "code": "000000"}).status_code == 401
    sa = staff_login(client, "root", "Sup3rSecret!")
    assert client.post("/api/admin/login", json={"username": "root", "password": "wrong"}).status_code == 401

    # super admin creates staff with limited permissions
    r = client.post("/api/admin/staff", headers=sa, json={
        "username": "mona", "name": "Mona", "password": "monapass1", "female": True, "permissions": ["change_status"]})
    assert r.status_code == 201, r.text
    mona_id = r.json()["id"]
    mona = staff_login(client, "mona", "monapass1")
    assert client.get("/api/admin/staff", headers=mona).status_code == 403  # not super

    # staff quotes, customer accepts
    r = client.post(f"/api/admin/requests/{ref}/quote", headers=mona, json={"price": 450, "visit_time": "Tomorrow 10 AM"})
    assert r.status_code == 200 and r.json()["status"] == "quoted"
    r = client.post(f"/api/requests/{ref}/quote/respond", headers=c, json={"accept": True})
    assert r.status_code == 200 and r.json()["status"] == "confirmed" and r.json()["price"] == 450
    assert client.post(f"/api/requests/{ref}/quote/respond", headers=c, json={"accept": True}).status_code == 409

    # status moves by permission; skipping a step is refused
    assert client.post(f"/api/admin/requests/{ref}/status", headers=mona, json={"status": "done"}).status_code == 409
    assert client.post(f"/api/admin/requests/{ref}/status", headers=mona, json={"status": "on_way"}).status_code == 200
    assert client.post(f"/api/admin/requests/{ref}/status", headers=mona, json={"status": "done"}).json()["status"] == "done"

    # mona has no cancel / returns / delete
    assert client.post(f"/api/admin/requests/{ref}/cancel", headers=mona, json={"reason": "test"}).status_code == 403
    assert client.post(f"/api/admin/requests/{ref}/refund", headers=mona, json={"action": "request", "amount": 10, "reason": "x1"}).status_code == 403
    assert client.delete(f"/api/admin/requests/{ref}", headers=mona).status_code == 403

    # super admin grants returns + delete, takes effect on the next call
    r = client.patch(f"/api/admin/staff/{mona_id}", headers=sa, json={"permissions": ["change_status", "returns", "delete"]})
    assert sorted(r.json()["permissions"]) == ["change_status", "delete", "returns"]
    assert client.post(f"/api/admin/requests/{ref}/refund", headers=mona, json={"action": "request", "amount": 9999, "reason": "too much"}).status_code == 422
    r = client.post(f"/api/admin/requests/{ref}/refund", headers=mona, json={"action": "refund", "amount": 200, "reason": "partial"})
    assert r.json()["refund_state"] == "refunded" and r.json()["refund_amount"] == 200
    assert client.delete(f"/api/admin/requests/{ref}", headers=mona).status_code == 204
    assert client.get("/api/requests", headers=c).json() == []  # hidden from the customer
    assert client.get(f"/api/admin/requests/{ref}", headers=sa).json()["deleted"] is True  # only staff with delete permission can still see it

    # disabled staff can no longer use an old token
    assert client.patch(f"/api/admin/staff/{mona_id}", headers=sa, json={"active": False}).status_code == 200
    assert client.get("/api/admin/me", headers=mona).status_code == 401
    assert client.post("/api/admin/login", json={"username": "mona", "password": "monapass1"}).status_code == 403


def test_cancel_and_decline(client):
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Sara Ali", "phone": "01100000002", "password": "secret2"}).json()["token"]}
    sa = staff_login(client, "root", "Sup3rSecret!")
    ref = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Sara", "phone": "01100000002", "address": "Nasr City"}).json()["id"]
    client.post(f"/api/admin/requests/{ref}/quote", headers=sa, json={"price": 400, "visit_time": "Today 8 PM"})
    assert client.post(f"/api/requests/{ref}/quote/respond", headers=c, json={"accept": False}).json()["status"] == "declined"
    ref2 = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Sara", "phone": "01100000002", "address": "Nasr City"}).json()["id"]
    r = client.post(f"/api/admin/requests/{ref2}/cancel", headers=sa, json={"reason": "no nurse available"})
    assert r.json()["status"] == "cancelled" and r.json()["cancel_reason"] == "no nurse available"
    assert client.get("/api/admin/stats", headers=sa).json()["by_status"]["cancelled"] >= 1
    # a customer cannot read someone else's request
    other = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Other One", "phone": "01200000003", "password": "secret3"}).json()["token"]}
    assert client.get(f"/api/requests/{ref}", headers=other).status_code == 404


def test_lockout_and_guards(client):
    for _ in range(5):
        client.post("/api/auth/login", json={"phone": "01100000002", "password": "wrong"})
    assert client.post("/api/auth/login", json={"phone": "01100000002", "password": "secret2"}).status_code == 429
    sa = staff_login(client, "root", "Sup3rSecret!")
    me = client.get("/api/admin/me", headers=sa).json()
    assert me["is_super"]
    assert client.patch(f"/api/admin/staff/{me['id']}", headers=sa, json={"active": False}).status_code == 409
    assert client.delete(f"/api/admin/staff/{me['id']}", headers=sa).status_code == 403
    assert client.post("/api/auth/register", json={"name": "Bad", "phone": "12345", "password": "secret3"}).status_code == 422


def test_direct_confirm_with_price(client):
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Direct Cust", "phone": "01500000004", "password": "secret4"}).json()["token"]}
    sa = staff_login(client, "root", "Sup3rSecret!")
    ref = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Direct", "phone": "01500000004", "address": "Ain Shams"}).json()["id"]
    r = client.post(f"/api/admin/requests/{ref}/status", headers=sa, json={"status": "confirmed", "price": 220, "visit_time": "Today 9 AM", "paid_online": True})
    assert r.json()["status"] == "confirmed" and r.json()["price"] == 220 and r.json()["paid_online"] is True


def test_customers_and_overview(client):
    sa = staff_login(client, "root", "Sup3rSecret!")
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Vip Client", "phone": "01011112222", "password": "secret5"}).json()["token"]}
    for i in range(2):
        ref = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Vip", "phone": "01011112222",
                          "address": "Zeitoun 5", "landmark": "near metro", "lat": 30.1, "lng": 31.3}).json()["id"]
        client.post(f"/api/admin/requests/{ref}/status", headers=sa, json={"status": "confirmed", "price": 300})
        client.post(f"/api/admin/requests/{ref}/status", headers=sa, json={"status": "on_way"})
        client.post(f"/api/admin/requests/{ref}/status", headers=sa, json={"status": "done"})
    me = client.get("/api/me", headers=c).json()
    assert me["address"] == "Zeitoun 5" and me["landmark"] == "near metro" and me["lat"] == 30.1
    rows = client.get("/api/admin/customers?q=0101111&sort=spend", headers=sa).json()
    assert rows[0]["phone"] == "01011112222" and rows[0]["orders"] == 2 and rows[0]["total_spent"] == 600
    d = client.get(f"/api/admin/customers/{rows[0]['id']}", headers=sa).json()
    assert len(d["orders_list"]) == 2 and d["address"] == "Zeitoun 5"
    # a refund lowers spend
    client.post(f"/api/admin/requests/{d['orders_list'][0]['id']}/refund", headers=sa, json={"action": "refund", "amount": 100, "reason": "partial"})
    assert client.get("/api/admin/customers?q=0101111", headers=sa).json()[0]["total_spent"] == 500
    # permission gate
    client.post("/api/admin/staff", headers=sa, json={"username": "nocust", "name": "No Cust", "password": "nocust123", "permissions": ["change_status"]})
    nc = staff_login(client, "nocust", "nocust123")
    assert client.get("/api/admin/customers", headers=nc).status_code == 403
    assert client.get("/api/admin/customers", headers={"Authorization": c["Authorization"]}).status_code == 401
    ov = client.get("/api/admin/stats/overview?range=week", headers=nc).json()
    assert len(ov["bars"]) == 7 and ov["done"] >= 2 and ov["avg_response_minutes"] is not None and ov["revenue"] > 0
    assert len(client.get("/api/admin/stats/overview?range=day", headers=sa).json()["bars"]) == 8


def real_image(fmt="PNG", size=(40, 30)):
    import io
    from PIL import Image
    out = io.BytesIO()
    Image.new("RGB", size, (200, 30, 30)).save(out, fmt)
    return out.getvalue()


def test_request_files_and_location(client):
    import io  # noqa: F401
    r = client.post("/api/auth/register", json={"name": "Files Person", "phone": "01000000556", "password": "secret1"})
    c = {"Authorization": "Bearer " + r.json()["token"]}
    r2 = client.post("/api/auth/register", json={"name": "Other Person", "phone": "01000000778", "password": "secret1"})
    other = {"Authorization": "Bearer " + r2.json()["token"]}
    r = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Files Person", "phone": "01000000556",
                                                       "address": "Somewhere 1", "lat": 30.0444, "lng": 31.2357})
    assert r.status_code == 201 and r.json()["lat"] == 30.0444
    ref = r.json()["id"]
    assert client.get("/api/me", headers=c).json()["lat"] == 30.0444
    png = real_image()
    pdf = b"%PDF-1.4\n" + b"0" * 200
    up = client.post(f"/api/requests/{ref}/files?name=rx.png", headers=c, content=png)
    assert up.status_code == 201 and up.json()["mime"] == "image/webp" and up.json()["name"] == "rx.webp"
    fid = up.json()["id"]
    assert client.post(f"/api/requests/{ref}/files?name=a.pdf", headers=c, content=pdf).status_code == 201
    # wrong type (a script renamed to .jpg), empty body, other customer, no login
    assert client.post(f"/api/requests/{ref}/files?name=x.jpg", headers=c, content=b"<script>alert(1)</script>").status_code == 415
    assert client.post(f"/api/requests/{ref}/files?name=x.jpg", headers=c, content=b"").status_code == 415
    assert client.post(f"/api/requests/{ref}/files?name=x.png", headers=other, content=png).status_code == 404
    assert client.post(f"/api/requests/{ref}/files?name=x.png", content=png).status_code == 401
    # too big
    big = b"\xff\xd8\xff" + b"0" * (8 * 1024 * 1024 + 10)
    assert client.post(f"/api/requests/{ref}/files?name=big.jpg", headers=c, content=big).status_code == 413
    # max 5
    for i in range(3):
        assert client.post(f"/api/requests/{ref}/files?name=p{i}.png", headers=c, content=png).status_code == 201
    assert client.post(f"/api/requests/{ref}/files?name=p9.png", headers=c, content=png).status_code == 409
    got = client.get(f"/api/requests/{ref}", headers=c).json()
    assert len(got["files"]) == 5
    # links: owner and staff only; the link works without headers, garbage does not
    assert client.post(f"/api/requests/{ref}/files/{fid}/link", headers=other).status_code == 404
    assert client.post(f"/api/requests/{ref}/files/{fid}/link").status_code == 401
    url = client.post(f"/api/requests/{ref}/files/{fid}/link", headers=c).json()["url"]
    d = client.get(url)
    assert d.status_code == 200 and d.content[:4] == b"RIFF" and d.headers["content-type"] == "image/webp"
    assert d.headers["x-content-type-options"] == "nosniff"
    assert client.get("/api/files/dl?t=garbage").status_code == 404
    sa = staff_login(client, "root", "Sup3rSecret!")
    url2 = client.post(f"/api/admin/requests/{ref}/files/{fid}/link", headers=sa).json()["url"]
    assert client.get(url2).content[:4] == b"RIFF"
    assert client.post(f"/api/admin/requests/{ref}/files/{fid}/link", headers=c).status_code == 401
    adm = client.get(f"/api/admin/requests/{ref}", headers=sa).json()
    assert len(adm["files"]) == 5 and adm["lat"] == 30.0444


def test_files_encrypted_on_disk_and_key_required(client, monkeypatch):
    from app.config import get_settings
    r = client.post("/api/auth/register", json={"name": "Enc Person", "phone": "01000000888", "password": "secret1"})
    c = {"Authorization": "Bearer " + r.json()["token"]}
    ref = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Enc Person",
                                                         "phone": "01000000888", "address": "Somewhere 2"}).json()["id"]
    png = real_image()
    assert client.post(f"/api/requests/{ref}/files?name=rx.png", headers=c, content=png).status_code == 201
    on_disk = [p.read_bytes() for p in get_settings().upload_path.iterdir()]
    assert on_disk and all(b.startswith(b"gAAAA") for b in on_disk)  # Fernet tokens only, no readable image
    monkeypatch.setattr(get_settings(), "files_key", "")
    assert client.post(f"/api/requests/{ref}/files?name=rx.png", headers=c, content=png).status_code == 503


def test_map_address_is_stored_once(client, monkeypatch):
    from app import geocode
    calls = []
    monkeypatch.setattr(geocode, "reverse", lambda lat, lng: (calls.append((lat, lng)) or ("شارع التحرير، الدقي، الجيزة", "osm")))
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Geo Person", "phone": "01000000999", "password": "secret1"}).json()["token"]}
    with_loc = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Geo Person", "phone": "01000000999",
                                                              "address": "Dokki 1", "lat": 30.04, "lng": 31.21}).json()["id"]
    no_loc = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Geo Person", "phone": "01000000999",
                                                            "address": "Dokki 2"}).json()["id"]
    sa = staff_login(client, "root", "Sup3rSecret!")
    assert client.post(f"/api/admin/requests/{no_loc}/map-address", headers=sa).status_code == 409
    assert client.post(f"/api/admin/requests/{with_loc}/map-address", headers=c).status_code == 401
    r = client.post(f"/api/admin/requests/{with_loc}/map-address", headers=sa)
    assert r.status_code == 200 and r.json()["map_address"] == "شارع التحرير، الدقي، الجيزة" and r.json()["map_address_source"] == "osm"
    # stored: reading the request later does not call the geocoder
    assert client.get(f"/api/admin/requests/{with_loc}", headers=sa).json()["map_address"] == "شارع التحرير، الدقي، الجيزة"
    assert len(calls) == 1
    monkeypatch.setattr(geocode, "reverse", lambda lat, lng: (None, "osm"))
    assert client.post(f"/api/admin/requests/{with_loc}/map-address", headers=sa).status_code == 502


def test_default_price_confirm_rule_and_floor(client):
    sa = staff_login(client, "root", "Sup3rSecret!")
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Price Person", "phone": "01000000555", "password": "secret1"}).json()["token"]}

    def order(svc="x2", **extra):
        return client.post("/api/requests", headers=c, json={"service_id": svc, "patient_name": "Price Person", "phone": "01000000555",
                                                              "address": "Zamalek 5", **extra})
    o = order(floor="3", apartment="12")
    assert o.status_code == 201 and o.json()["floor"] == "3" and o.json()["apartment"] == "12"
    ref = o.json()["id"]
    got = client.get(f"/api/admin/requests/{ref}", headers=sa).json()
    assert got["floor"] == "3" and got["apartment"] == "12" and got["service_default_price"] is None
    # no price anywhere: confirming is refused with a clear message
    r = client.post(f"/api/admin/requests/{ref}/status", headers=sa, json={"status": "confirmed"})
    assert r.status_code == 422 and "سعر" in r.json()["detail"]
    # services screen: needs the permission, sets and clears the default
    r = client.post("/api/admin/staff", headers=sa, json={"username": "sam", "name": "Sam", "password": "sampass12", "permissions": ["change_status"]})
    assert r.status_code == 201, r.text
    sam = staff_login(client, "sam", "sampass12")
    assert client.get("/api/admin/services", headers=sam).status_code == 403
    svcs = client.get("/api/admin/services", headers=sa).json()
    assert len(svcs) == 42 and svcs[0]["default_price"] is None
    r = client.patch("/api/admin/services/x2", headers=sa, json={"default_price": 250})
    assert r.status_code == 200 and r.json()["default_price"] == 250
    assert client.patch("/api/admin/services/x2", headers=sa, json={"default_price": -5}).status_code == 422
    assert client.patch("/api/admin/services/nope", headers=sa, json={"default_price": 5}).status_code == 404
    # default used when confirming without a price; the default itself is untouched
    r = client.post(f"/api/admin/requests/{ref}/status", headers=sa, json={"status": "confirmed"})
    assert r.status_code == 200 and r.json()["price"] == 250 and r.json()["service_default_price"] == 250
    # override for one order only
    ref2 = order().json()["id"]
    r = client.post(f"/api/admin/requests/{ref2}/status", headers=sa, json={"status": "confirmed", "price": 300})
    assert r.json()["price"] == 300
    assert [s for s in client.get("/api/admin/services", headers=sa).json() if s["id"] == "x2"][0]["default_price"] == 250
    # clearing
    assert client.patch("/api/admin/services/x2", headers=sa, json={"default_price": None}).json()["default_price"] is None


def test_orders_and_users_permissions(client):
    sa = staff_login(client, "root", "Sup3rSecret!")
    mk = lambda u, perms: client.post("/api/admin/staff", headers=sa, json={"username": u, "name": u.title(), "password": "pass12345", "permissions": perms})
    assert mk("noperm", []).status_code == 201
    assert mk("viewer", ["orders"]).status_code == 201
    assert mk("hrboss", ["users"]).status_code == 201
    none, viewer, hr = (staff_login(client, u, "pass12345") for u in ("noperm", "viewer", "hrboss"))
    assert client.get("/api/admin/requests", headers=none).status_code == 403
    assert client.get("/api/admin/stats", headers=none).status_code == 403
    assert client.get("/api/admin/requests", headers=viewer).status_code == 200
    assert client.get("/api/admin/stats", headers=viewer).status_code == 200
    assert client.get("/api/admin/staff", headers=viewer).status_code == 403
    assert client.get("/api/admin/staff", headers=hr).status_code == 200
    # users holder: can add ordinary staff, cannot hand out `users` or touch super/users holders
    r = client.post("/api/admin/staff", headers=hr, json={"username": "kid", "name": "Kid", "password": "pass12345", "permissions": ["orders"]})
    assert r.status_code == 201
    r = client.post("/api/admin/staff", headers=hr, json={"username": "kid2", "name": "Kid2", "password": "pass12345", "permissions": ["users"]})
    assert r.status_code == 403
    staff = {s["username"]: s for s in client.get("/api/admin/staff", headers=sa).json()}
    assert client.patch(f"/api/admin/staff/{staff['root']['id']}", headers=hr, json={"name": "Hacked"}).status_code == 403
    assert client.patch(f"/api/admin/staff/{staff['kid']['id']}", headers=hr, json={"permissions": ["users"]}).status_code == 403
    assert client.patch(f"/api/admin/staff/{staff['kid']['id']}", headers=hr, json={"permissions": ["orders", "cancel"]}).status_code == 200
    assert client.delete(f"/api/admin/staff/{staff['root']['id']}", headers=hr).status_code == 403


def test_visit_time_confirm_takes_requested_and_admin_can_change(client):
    sa = staff_login(client, "root", "Sup3rSecret!")
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Time Person", "phone": "01000000557", "password": "secret1"}).json()["token"]}
    def order(**extra):
        return client.post("/api/requests", headers=c, json={"service_id": "x2", "patient_name": "Time Person", "phone": "01000000557",
                                                              "address": "Zamalek 5", **extra}).json()["id"]
    a = order(preferred_time="Tomorrow 6 PM")
    r = client.post(f"/api/admin/requests/{a}/status", headers=sa, json={"status": "confirmed", "price": 100})
    assert r.json()["visit_time"] == "Tomorrow 6 PM" and r.json()["preferred_time"] == "Tomorrow 6 PM"
    r = client.post(f"/api/admin/requests/{a}/visit-time", headers=sa, json={"visit_time": "Tomorrow 8 PM"})
    assert r.status_code == 200 and r.json()["visit_time"] == "Tomorrow 8 PM" and r.json()["preferred_time"] == "Tomorrow 6 PM"
    mine = [x for x in client.get("/api/requests", headers=c).json() if x["id"] == a][0]
    assert mine["visit_time"] == "Tomorrow 8 PM"
    b = order(preferred_time="Friday")
    r = client.post(f"/api/admin/requests/{b}/status", headers=sa, json={"status": "confirmed", "price": 100, "visit_time": "Friday 9 AM"})
    assert r.json()["visit_time"] == "Friday 9 AM"


def test_notifications(client):
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Notif Cust", "phone": "01000000015", "password": "secret5"}).json()["token"]}
    sa = staff_login(client, "root", "Sup3rSecret!")
    before = client.get("/api/admin/notifications", headers=sa).json()["unread"]
    ref = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Notif", "phone": "01000000015", "address": "Maadi", "preferred_time": "Today 5 PM"}).json()["id"]
    a = client.get("/api/admin/notifications", headers=sa).json()
    assert a["unread"] == before + 1 and a["items"][0]["request_ref"] == ref and a["items"][0]["kind"] == "new_order"
    assert client.get("/api/notifications", headers=c).json()["unread"] == 0  # customers do not get staff alerts
    client.post(f"/api/admin/requests/{ref}/status", headers=sa, json={"status": "confirmed", "price": 100})
    n = client.get("/api/notifications", headers=c).json()
    assert n["unread"] == 1 and n["items"][0]["kind"] == "confirmed" and n["items"][0]["request_ref"] == ref
    other = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Other Two", "phone": "01000000016", "password": "secret6"}).json()["token"]}
    assert client.post(f"/api/notifications/{n['items'][0]['id']}/read", headers=other).status_code == 200
    assert client.get("/api/notifications", headers=c).json()["unread"] == 1  # someone else cannot mark mine
    client.post(f"/api/admin/requests/{ref}/visit-time", headers=sa, json={"visit_time": "Tomorrow 9 AM"})
    assert client.get("/api/notifications", headers=c).json()["unread"] == 2
    client.post(f"/api/notifications/{n['items'][0]['id']}/read", headers=c)
    assert client.get("/api/notifications", headers=c).json()["unread"] == 1
    client.post("/api/notifications/read-all", headers=c)
    assert client.get("/api/notifications", headers=c).json()["unread"] == 0
    assert client.get("/api/notifications").status_code == 401


def test_saved_addresses(client):
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Addr Cust", "phone": "01000000017", "password": "secret7"}).json()["token"]}
    other = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Addr Other", "phone": "01000000018", "password": "secret8"}).json()["token"]}
    assert client.get("/api/addresses", headers=c).json() == []
    base = {"service_id": "l1", "patient_name": "Addr", "phone": "01000000017"}
    # first order: its address is saved automatically as the default
    r = client.post("/api/requests", headers=c, json={**base, "address": "Rehab 1", "floor": "4", "apartment": "41", "lat": 30.06, "lng": 31.48})
    assert r.status_code == 201, r.text
    a = client.get("/api/addresses", headers=c).json()
    assert len(a) == 1 and a[0]["is_default"] and a[0]["floor"] == "4" and a[0]["lat"] == 30.06
    # same address again: not duplicated
    client.post("/api/requests", headers=c, json={**base, "address": "Rehab 1", "floor": "4", "apartment": "41"})
    assert len(client.get("/api/addresses", headers=c).json()) == 1
    # a new typed address is not saved unless asked; asked + make default
    client.post("/api/requests", headers=c, json={**base, "address": "Office 2"})
    assert len(client.get("/api/addresses", headers=c).json()) == 1
    client.post("/api/requests", headers=c, json={**base, "address": "Office 2", "save_address": True, "make_default": True, "address_label": "الشغل"})
    a = client.get("/api/addresses", headers=c).json()
    assert [x["address"] for x in a] == ["Office 2", "Rehab 1"] and a[0]["is_default"] and a[0]["label"] == "الشغل" and not a[1]["is_default"]
    # ordering with a saved address copies its data
    rid = a[1]["id"]
    r = client.post("/api/requests", headers=c, json={**base, "address": "ignored", "address_id": rid}).json()
    assert r["address"] == "Rehab 1" and r["floor"] == "4" and r["apartment"] == "41" and r["lat"] == 30.06
    # not someone else's
    assert client.post("/api/requests", headers=other, json={**base, "address": "x y z", "address_id": rid}).status_code == 404
    assert client.patch(f"/api/addresses/{rid}", headers=other, json={"address": "hack"}).status_code in (404, 422)
    assert client.delete(f"/api/addresses/{rid}", headers=other).status_code == 404
    # edit does not change old orders
    assert client.patch(f"/api/addresses/{rid}", headers=c, json={"address": "Rehab 1 new", "floor": "5", "label": "البيت"}).json()["floor"] == "5"
    assert client.get(f"/api/requests/{r['id']}", headers=c).json()["address"] == "Rehab 1"
    # make default, delete default -> another takes over
    assert [x["is_default"] for x in client.post(f"/api/addresses/{rid}/default", headers=c).json()] == [True, False]
    assert client.delete(f"/api/addresses/{rid}", headers=c).status_code == 204
    left = client.get("/api/addresses", headers=c).json()
    assert len(left) == 1 and left[0]["is_default"]
    assert client.get("/api/addresses").status_code == 401


def test_image_is_compressed_with_thumbnail(client):
    import io
    from PIL import Image
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Img Person", "phone": "01000000611", "password": "secret1"}).json()["token"]}
    ref = client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Img Person", "phone": "01000000611", "address": "x 1"}).json()["id"]
    big = real_image("JPEG", (4000, 3000))
    up = client.post(f"/api/requests/{ref}/files?name=photo.jpg", headers=c, content=big)
    assert up.status_code == 201 and up.json()["mime"] == "image/webp" and up.json()["size"] < len(big)
    fid = up.json()["id"]
    full = Image.open(io.BytesIO(client.get(client.post(f"/api/requests/{ref}/files/{fid}/link", headers=c).json()["url"]).content))
    assert max(full.size) == 1600
    th = client.post(f"/api/requests/{ref}/files/{fid}/link?thumb=true", headers=c).json()["url"]
    assert th.endswith("&thumb=1")
    t = client.get(th)
    assert t.status_code == 200 and max(Image.open(io.BytesIO(t.content)).size) == 320
    # a PDF is stored as is, a broken image is refused
    assert client.post(f"/api/requests/{ref}/files?name=a.pdf", headers=c, content=b"%PDF-1.4\n" + b"0" * 50).status_code == 201
    assert client.post(f"/api/requests/{ref}/files?name=bad.png", headers=c, content=b"\x89PNG\r\n\x1a\n" + b"0" * 50).status_code == 415


def test_requests_are_paged(client):
    c = {"Authorization": "Bearer " + client.post("/api/auth/register", json={"name": "Page Person", "phone": "01000000612", "password": "secret1"}).json()["token"]}
    for i in range(23):
        assert client.post("/api/requests", headers=c, json={"service_id": "l1", "patient_name": "Page Person", "phone": "01000000612", "address": f"Somewhere {i}"}).status_code == 201
    p1 = client.get("/api/requests", headers=c).json()
    p2 = client.get("/api/requests?offset=20", headers=c).json()
    assert len(p1) == 20 and len(p2) == 3
    assert {r["id"] for r in p1}.isdisjoint({r["id"] for r in p2})
    assert len(client.get("/api/requests?limit=5", headers=c).json()) == 5
    assert client.get("/api/requests?limit=500", headers=c).status_code == 422
    sa = staff_login(client, "root", "Sup3rSecret!")
    a1 = client.get("/api/admin/requests", headers=sa).json()
    a2 = client.get("/api/admin/requests?offset=20", headers=sa).json()
    assert len(a1) == 20 and len(a2) >= 3


def test_catalog_is_cached_with_etag_and_cleared_on_price_change(client):
    r = client.get("/api/categories")
    assert r.status_code == 200 and "max-age" in r.headers["cache-control"]
    etag = r.headers["etag"]
    assert client.get("/api/categories", headers={"If-None-Match": etag}).status_code == 304
    assert client.get("/api/categories/visit_specialist/services").json() == client.get("/api/categories/visit_specialist/services").json()
    assert client.get("/api/categories/nope/services").status_code == 404
    from app import cache
    sa = staff_login(client, "root", "Sup3rSecret!")
    client.patch("/api/admin/services/n1", headers=sa, json={"default_price": 123})
    assert cache._store == {}


def test_security_headers_and_rate_limit(client, monkeypatch):
    from app.config import get_settings
    r = client.get("/api/categories")
    for h in ("x-content-type-options", "x-frame-options", "referrer-policy", "content-security-policy", "permissions-policy"):
        assert h in r.headers, h
    assert r.headers["x-frame-options"] == "DENY"
    assert client.get("/api/health").headers["x-content-type-options"] == "nosniff"
    me = client.get("/api/me")
    assert me.headers["cache-control"] == "no-store"
    assert "max-age" in r.headers["cache-control"]  # the catalog keeps its own caching
    # sensitive files are not served
    for p in ("/.env", "/.git/config", "/backup.sql", "/app/config.py"):
        assert client.get(p).status_code == 404
    # per-IP limit on sign in
    monkeypatch.setattr(get_settings(), "rate_limit_auth_per_min", 3)
    codes = [client.post("/api/auth/login", json={"phone": "01099999999", "password": "wrongpass"}).status_code for _ in range(6)]
    assert codes.count(429) >= 2 and "Retry-After" in client.post("/api/auth/login", json={"phone": "01099999999", "password": "x"}).headers


def test_security_check_grade_and_key_rotation(client, tmp_path):
    import importlib.util
    from cryptography.fernet import Fernet
    from app import security_check
    from app.config import Settings
    import secrets
    good = Settings(jwt_secret=secrets.token_urlsafe(48), rate_limit_auth_per_min=20, app_env="production", otp_mode="totp", cors_origins="https://x.example",
                    files_key=Fernet.generate_key().decode(), upload_dir="/var/tervina", db_user="app_user", superadmin_password="")
    assert security_check.grade(security_check.config_checks(good))[0] == "A"
    weak = Settings(jwt_secret="short", app_env="dev", otp_mode="dev", cors_origins="*", files_key="", db_user="root")
    letter, _ = security_check.grade(security_check.config_checks(weak))
    assert letter == "F" and "مشكلة" in security_check.report(security_check.config_checks(weak))
    spec = importlib.util.spec_from_file_location("rot", Path(__file__).resolve().parents[1] / "scripts" / "rotate_files_key.py")
    rot = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(rot)
    old, new = Fernet.generate_key().decode(), Fernet.generate_key().decode()
    (tmp_path / "a.webp").write_bytes(Fernet(old.encode()).encrypt(b"secret-bytes"))
    (tmp_path / "bad.webp").write_bytes(b"not encrypted")
    assert rot.rotate(tmp_path, old, new) == (1, 1)
    assert Fernet(new.encode()).decrypt((tmp_path / "a.webp").read_bytes()) == b"secret-bytes"

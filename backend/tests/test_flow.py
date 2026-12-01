import pytest


def staff_login(client, username, password, code="123456"):
    r = client.post("/api/admin/login", json={"username": username, "password": password})
    assert r.status_code == 200, r.text
    r = client.post("/api/admin/verify-otp", json={"challenge_id": r.json()["challenge_id"], "code": code})
    assert r.status_code == 200, r.text
    return {"Authorization": "Bearer " + r.json()["token"]}


def test_catalog(client):
    cats = client.get("/api/categories").json()
    assert len(cats) == 9 and cats[0]["id"] == "gp"
    svcs = client.get("/api/categories/specialists/services").json()
    assert len(svcs) == 11 and svcs[0]["category_id"] == "specialists"
    assert client.get("/api/services/n1").json()["name_en"] == "Injections and IV fluids"


def test_full_flow(client):
    # customer: phone + password, no OTP
    r = client.post("/api/auth/register", json={"name": "Mahmoud", "phone": "+20 100 000 0001", "password": "secret1"})
    assert r.status_code == 201 and r.json()["customer"]["phone"] == "01000000001"
    assert client.post("/api/auth/register", json={"name": "X Y", "phone": "01000000001", "password": "secret1"}).status_code == 409
    assert client.post("/api/auth/login", json={"phone": "01000000001", "password": "bad"}).status_code == 401
    c = {"Authorization": "Bearer " + client.post("/api/auth/login", json={"phone": "01000000001", "password": "secret1"}).json()["token"]}

    r = client.post("/api/requests", headers=c, json={
        "service_id": "n1", "patient_name": "Hag Mahmoud", "phone": "01000000001", "address": "El-Zeitoun, Cairo"})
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
    ref = client.post("/api/requests", headers=c, json={"service_id": "g1", "patient_name": "Sara", "phone": "01100000002", "address": "Nasr City"}).json()["id"]
    client.post(f"/api/admin/requests/{ref}/quote", headers=sa, json={"price": 400, "visit_time": "Today 8 PM"})
    assert client.post(f"/api/requests/{ref}/quote/respond", headers=c, json={"accept": False}).json()["status"] == "declined"
    ref2 = client.post("/api/requests", headers=c, json={"service_id": "g1", "patient_name": "Sara", "phone": "01100000002", "address": "Nasr City"}).json()["id"]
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

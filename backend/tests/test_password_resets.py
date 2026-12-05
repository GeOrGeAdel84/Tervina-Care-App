"""Forgotten passwords: the app request, the temporary password, and the forced change."""
from tests.test_flow import staff_login


def _register(client, phone="01200000099", password="secret1"):
    r = client.post("/api/auth/register", json={"name": "Forgot Me", "phone": phone, "password": password})
    assert r.status_code == 201, r.text
    body = r.json()
    return body["customer"]["id"], {"Authorization": "Bearer " + body["token"]}


def test_customer_forgot_password_flow(client):
    cid, c = _register(client)

    # The same answer whether the number exists or not.
    assert client.post("/api/auth/forgot-password", json={"phone": "+20 120 000 0099"}).status_code == 202
    assert client.post("/api/auth/forgot-password", json={"phone": "01111111111"}).status_code == 202
    assert client.post("/api/auth/forgot-password", json={"phone": "abc"}).status_code == 422

    sa = staff_login(client, "root", "Sup3rSecret!")
    reqs = client.get("/api/admin/password-requests", headers=sa).json()
    mine = [r for r in reqs if r["user_type"] == "customer" and r["user_id"] == cid]
    assert mine and mine[0]["phone"] == "01200000099"

    # A second request inside the hour does not pile up.
    client.post("/api/auth/forgot-password", json={"phone": "01200000099"})
    again = [r for r in client.get("/api/admin/password-requests", headers=sa).json() if r["user_id"] == cid]
    assert len(again) == 1

    r = client.post(f"/api/admin/customers/{cid}/temp-password", headers=sa)
    assert r.status_code == 200, r.text
    temp = r.json()["temp_password"]
    assert len(temp) == 10 and temp.isalnum()

    # The old password is gone, the temporary one works and carries the flag.
    assert client.post("/api/auth/login", json={"phone": "01200000099", "password": "secret1"}).status_code == 401
    r = client.post("/api/auth/login", json={"phone": "01200000099", "password": temp})
    assert r.status_code == 200, r.text
    assert r.json()["customer"]["must_change_password"] is True
    temp_h = {"Authorization": "Bearer " + r.json()["token"]}

    # Nothing else works until a real password is set.
    assert client.get("/api/requests", headers=temp_h).status_code == 403
    assert client.post("/api/auth/password", headers=temp_h, json={"new_password": "abc"}).status_code == 422
    r = client.post("/api/auth/password", headers=temp_h, json={"new_password": "1234"})
    assert r.status_code == 200, r.text
    temp_h = {"Authorization": "Bearer " + r.json()["token"]}
    assert client.get("/api/requests", headers=temp_h).status_code == 200

    # The request is closed, and the new password signs in without the flag.
    assert not [r for r in client.get("/api/admin/password-requests", headers=sa).json() if r["user_id"] == cid]
    r = client.post("/api/auth/login", json={"phone": "01200000099", "password": "1234"})
    assert r.status_code == 200 and r.json()["customer"]["must_change_password"] is False
    assert client.post("/api/auth/login", json={"phone": "01200000099", "password": temp}).status_code == 401


def test_customer_change_password_needs_the_current_one(client):
    _, c = _register(client, phone="01200000077", password="secret2")
    assert client.post("/api/auth/password", headers=c, json={"new_password": "another1"}).status_code == 403
    r = client.post("/api/auth/password", headers=c,
                    json={"current_password": "secret2", "new_password": "another1"})
    assert r.status_code == 200, r.text
    assert client.post("/api/auth/login", json={"phone": "01200000077", "password": "another1"}).status_code == 200


def test_staff_temp_password_and_permissions(client):
    sa = staff_login(client, "root", "Sup3rSecret!")
    r = client.post("/api/admin/staff", headers=sa, json={
        "username": "hala", "name": "Hala", "password": "halapass1", "permissions": ["orders"]})
    assert r.status_code == 201, r.text
    sid = r.json()["id"]
    hala = staff_login(client, "hala", "halapass1")

    # Without the customers permission a staff user cannot issue a customer password.
    cid, _c = _register(client, phone="01200000055", password="secret3")
    assert client.post(f"/api/admin/customers/{cid}/temp-password", headers=hala).status_code == 403

    r = client.post(f"/api/admin/staff/{sid}/temp-password", headers=sa)
    assert r.status_code == 200, r.text
    temp = r.json()["temp_password"]

    assert client.post("/api/admin/login", json={"username": "hala", "password": "halapass1"}).status_code == 401
    r = client.post("/api/admin/login", json={"username": "hala", "password": temp})
    assert r.status_code == 200, r.text
    ch = r.json()["challenge_id"]
    r = client.post("/api/admin/verify-otp", json={"challenge_id": ch, "code": "123456"})
    assert r.status_code == 200, r.text
    assert r.json()["staff"]["must_change_password"] is True
    temp_staff = {"Authorization": "Bearer " + r.json()["token"]}

    assert client.get("/api/admin/requests", headers=temp_staff).status_code == 403
    assert client.get("/api/admin/me", headers=temp_staff).status_code == 200
    r = client.post("/api/admin/me/password", headers=temp_staff,
                    json={"current_password": temp, "new_password": "halapass2"})
    assert r.status_code == 200, r.text
    temp_staff = {"Authorization": "Bearer " + r.json()["token"]}
    assert client.get("/api/admin/requests", headers=temp_staff).status_code == 200
    assert staff_login(client, "hala", "halapass2")

    # A staff user without the users permission cannot reset another staff password. (The session from
    # before the temp password is dead now, so sign in again with the password that was just set.)
    hala = staff_login(client, "hala", "halapass2")
    assert client.post(f"/api/admin/staff/{sid}/temp-password", headers=hala).status_code == 403


def test_dismiss_request(client):
    cid, _ = _register(client, phone="01200000066", password="secret4")
    client.post("/api/auth/forgot-password", json={"phone": "01200000066"})
    sa = staff_login(client, "root", "Sup3rSecret!")
    req = [r for r in client.get("/api/admin/password-requests", headers=sa).json() if r["user_id"] == cid][0]
    assert client.post(f"/api/admin/password-requests/{req['id']}/dismiss", headers=sa).status_code == 204
    assert not [r for r in client.get("/api/admin/password-requests", headers=sa).json() if r["user_id"] == cid]


def test_push_token_register_and_unregister(client):
    cid, c = _register(client, phone="01200000044", password="secret5")
    tok = "fcm-test-token-0123456789abcdef"
    assert client.post("/api/push/register", headers=c, json={"token": tok}).status_code == 204
    # registering again from another account moves the phone to that account
    cid2, c2 = _register(client, phone="01200000043", password="secret6")
    assert client.post("/api/push/register", headers=c2, json={"token": tok}).status_code == 204
    assert client.post("/api/push/unregister", headers=c, json={"token": tok}).status_code == 204  # not owner, no-op
    assert client.post("/api/push/unregister", headers=c2, json={"token": tok}).status_code == 204

    sa = staff_login(client, "root", "Sup3rSecret!")
    assert client.post("/api/admin/push/register", headers=sa,
                       json={"token": "fcm-staff-token-0123456789"}).status_code == 204
    assert client.post("/api/admin/push/unregister", headers=sa,
                       json={"token": "fcm-staff-token-0123456789"}).status_code == 204


def test_push_is_off_without_firebase(client):
    from app import push as push_mod
    assert push_mod.enabled() is False
    # a notification still works and never fails when push is not configured
    cid, c = _register(client, phone="01200000042", password="secret7")
    r = client.post("/api/requests", headers=c, json={
        "service_id": "l1", "patient_name": "Push Test", "phone": "01200000042", "address": "Cairo"})
    assert r.status_code == 201
    assert client.get("/api/notifications", headers=c).status_code == 200


def test_staff_and_customers_are_both_locked_out(client):
    # Staff used to be exempt from the lockout, so a staff password could be guessed forever (review C1).
    sa = staff_login(client, "root", "Sup3rSecret!")
    r = client.post("/api/admin/staff", headers=sa, json={
        "username": "nour", "name": "Nour", "password": "nourpass1", "permissions": ["orders"]})
    assert r.status_code == 201, r.text
    for _ in range(5):
        assert client.post("/api/admin/login", json={"username": "nour", "password": "wrong"}).status_code == 401
    assert client.post("/api/admin/login", json={"username": "nour", "password": "nourpass1"}).status_code == 429

    _register(client, phone="01200000033", password="1234")
    for _ in range(5):
        client.post("/api/auth/login", json={"phone": "01200000033", "password": "bad"})
    assert client.post("/api/auth/login", json={"phone": "01200000033", "password": "1234"}).status_code == 429


def test_staff_session_is_30_days(client):
    from app.config import get_settings
    from app.security import create_token, decode_token
    assert get_settings().staff_token_hours == 720
    tok = create_token(1, "staff", get_settings().staff_token_hours)
    import base64, json
    payload = json.loads(base64.urlsafe_b64decode(tok.split(".")[1] + "=="))
    assert payload["exp"] - payload["iat"] == 720 * 3600
    assert decode_token(tok, "staff") == 1

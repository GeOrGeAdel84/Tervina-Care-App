"""Review H1: a session token carries the password version it was issued for.

A token stolen before a password reset used to keep working, and could set the new password without the
temporary one, taking the account over. Each test here fails on 507f70d.
"""
from app.config import get_settings
from app.db import SessionLocal
from app.models import Customer
from app.security import create_token
from tests.test_flow import staff_login


def _register(client, phone="01200001111", password="secret11"):
    r = client.post("/api/auth/register", json={"name": "Version Me", "phone": phone, "password": password})
    assert r.status_code == 201, r.text
    return r.json()["customer"]["id"], {"Authorization": "Bearer " + r.json()["token"]}


def _login(client, phone, password):
    r = client.post("/api/auth/login", json={"phone": phone, "password": password})
    assert r.status_code == 200, r.text
    return {"Authorization": "Bearer " + r.json()["token"]}


def _temp_password(client, admin_headers, customer_id):
    r = client.post(f"/api/admin/customers/{customer_id}/temp-password", headers=admin_headers)
    assert r.status_code == 200, r.text
    return r.json()["temp_password"]


def test_a_stolen_token_dies_when_the_password_is_reset(client):
    cid, _ = _register(client, phone="01200001111")
    stolen = _login(client, "01200001111", "secret11")
    assert client.get("/api/me", headers=stolen).status_code == 200

    sa = staff_login(client, "root", "Sup3rSecret!")
    temp = _temp_password(client, sa, cid)

    # The thief's session is gone, and it cannot set a password of its own choosing.
    assert client.get("/api/me", headers=stolen).status_code == 401
    r = client.post("/api/auth/password", headers=stolen, json={"new_password": "thief-password"})
    assert r.status_code == 401
    # The real customer still gets in with the temporary password the admin read to them.
    assert client.get("/api/me", headers=_login(client, "01200001111", temp)).status_code == 200


def test_only_a_session_opened_with_the_temp_password_can_replace_it(client):
    cid, _ = _register(client, phone="01200001222")
    sa = staff_login(client, "root", "Sup3rSecret!")
    temp = _temp_password(client, sa, cid)

    # A token for the same account that was not created by the temporary-password sign-in is refused,
    # even when its version is current.
    with SessionLocal() as db:
        ver = db.get(Customer, cid).pwd_ver
    forged = {"Authorization": "Bearer " + create_token(cid, "customer", 24, pwd_ver=ver, tmp=False)}
    assert client.get("/api/requests", headers=forged).status_code == 403
    assert client.post("/api/auth/password", headers=forged,
                       json={"new_password": "chosen-by-someone-else"}).status_code == 403

    # The session that did use the temporary password may set the real one.
    real = _login(client, "01200001222", temp)
    r = client.post("/api/auth/password", headers=real, json={"new_password": "my-own-password"})
    assert r.status_code == 200, r.text
    assert client.get("/api/me", headers={"Authorization": "Bearer " + r.json()["token"]}).status_code == 200


def test_a_password_change_kills_the_other_sessions_and_keeps_this_one(client):
    _, _ = _register(client, phone="01200001333")
    this_device = _login(client, "01200001333", "secret11")
    other_device = _login(client, "01200001333", "secret11")

    r = client.post("/api/auth/password", headers=this_device,
                    json={"current_password": "secret11", "new_password": "secret22"})
    assert r.status_code == 200, r.text
    fresh = {"Authorization": "Bearer " + r.json()["token"]}

    assert client.get("/api/me", headers=this_device).status_code == 401
    assert client.get("/api/me", headers=other_device).status_code == 401
    assert client.get("/api/me", headers=fresh).status_code == 200
    assert client.post("/api/auth/login", json={"phone": "01200001333", "password": "secret22"}).status_code == 200


def test_a_staff_temp_password_kills_the_old_staff_session(client):
    sa = staff_login(client, "root", "Sup3rSecret!")
    r = client.post("/api/admin/staff", headers=sa, json={
        "username": "vermona", "name": "Mona", "password": "monapass1", "permissions": ["orders"]})
    assert r.status_code == 201, r.text
    sid = r.json()["id"]
    old = staff_login(client, "vermona", "monapass1")
    assert client.get("/api/admin/me", headers=old).status_code == 200

    r = client.post(f"/api/admin/staff/{sid}/temp-password", headers=sa)
    assert r.status_code == 200, r.text
    assert client.get("/api/admin/me", headers=old).status_code == 401


def test_a_token_without_a_version_still_works(client):
    # Tokens issued before this change carry no version; they keep working until the password changes,
    # so nobody is signed out by the upgrade itself.
    cid, _ = _register(client, phone="01200001444")
    legacy = {"Authorization": "Bearer " + create_token(cid, "customer", get_settings().customer_token_hours)}
    assert client.get("/api/me", headers=legacy).status_code == 200

"""A customer cancels their own request while it is still waiting for approval."""
from tests.test_flow import staff_login


def _register(client, phone="01200000301", password="secret1"):
    r = client.post("/api/auth/register", json={"name": "Cancel Me", "phone": phone, "password": password})
    assert r.status_code == 201, r.text
    return {"Authorization": "Bearer " + r.json()["token"]}


def _new(client, h, phone="01200000301"):
    r = client.post("/api/requests", headers=h,
                    json={"service_id": "l1", "patient_name": "Cancel Me", "phone": phone, "address": "Nasr City"})
    assert r.status_code == 201, r.text
    return r.json()["id"]


def test_customer_cancels_a_pending_request(client):
    c = _register(client)
    ref = _new(client, c)

    r = client.post(f"/api/requests/{ref}/cancel", headers=c, json={"reason": "اتأخرت عن الميعاد"})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["status"] == "cancelled"
    assert body["cancelled_by"] == "customer"
    assert body["cancel_reason"] == "اتأخرت عن الميعاد"

    # The admin side sees a customer cancellation, not a staff one.
    sa = staff_login(client, "root", "Sup3rSecret!")
    admin = client.get(f"/api/admin/requests/{ref}", headers=sa).json()
    assert admin["status"] == "cancelled"
    assert admin["cancelled_by"] == "customer"
    assert admin["cancel_reason"] == "اتأخرت عن الميعاد"

    # No reason given still records something readable, and a second cancel is refused.
    ref2 = _new(client, c)
    assert client.post(f"/api/requests/{ref2}/cancel", headers=c, json={}).json()["cancel_reason"]
    assert client.post(f"/api/requests/{ref2}/cancel", headers=c, json={}).status_code == 409


def test_another_customer_cannot_cancel_it(client):
    c = _register(client, phone="01200000302")
    ref = _new(client, c, phone="01200000302")
    other = _register(client, phone="01200000303")
    assert client.post(f"/api/requests/{ref}/cancel", headers=other, json={}).status_code == 404


def test_no_cancel_after_the_team_quoted(client):
    c = _register(client, phone="01200000304")
    ref = _new(client, c, phone="01200000304")
    sa = staff_login(client, "root", "Sup3rSecret!")
    assert client.post(f"/api/admin/requests/{ref}/quote", headers=sa,
                       json={"price": 400, "visit_time": "غدا ٥ م"}).status_code == 200
    assert client.post(f"/api/requests/{ref}/cancel", headers=c, json={}).status_code == 409


def test_staff_cancel_is_marked_as_staff(client):
    c = _register(client, phone="01200000305")
    ref = _new(client, c, phone="01200000305")
    sa = staff_login(client, "root", "Sup3rSecret!")
    r = client.post(f"/api/admin/requests/{ref}/cancel", headers=sa, json={"reason": "لا يوجد ممرض متاح"})
    assert r.status_code == 200, r.text
    assert r.json()["cancelled_by"] == "staff"

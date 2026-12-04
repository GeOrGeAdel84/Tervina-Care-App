"""Care-team services need the caregiver gender; other services ignore it."""
from tests.test_customer_cancel import _register


def _post(client, h, svc, **extra):
    return client.post("/api/requests", headers=h, json={
        "service_id": svc, "patient_name": "Care Test", "phone": "01200000411", "address": "Nasr City", **extra})


def test_care_service_needs_gender_and_stores_it(client):
    h = _register(client, phone="01200000411")
    for svc in ("n1", "cc1", "ca1", "ci1"):
        assert _post(client, h, svc).status_code == 422
    r = _post(client, h, "ci1", caregiver_gender="female")
    assert r.status_code == 201, r.text
    assert r.json()["caregiver_gender"] == "female"
    assert _post(client, h, "n3", caregiver_gender="robot").status_code == 422


def test_other_services_do_not_store_gender(client):
    h = _register(client, phone="01200000412")
    r = _post(client, h, "l1", caregiver_gender="male")
    assert r.status_code == 201 and r.json()["caregiver_gender"] in (None, "")


def test_dermatology_is_hidden(client):
    codes = [s["id"] for s in client.get("/api/categories/visit_specialist/services").json()]
    assert "s10" not in codes


def test_care_home_shared_rooms_need_patient_gender(client):
    h = _register(client, phone="01200000413")
    assert _post(client, h, "ch1").status_code == 201  # VIP single room: gender is not needed
    for svc in ("ch2", "ch3", "ch4"):
        assert _post(client, h, svc).status_code == 422
    r = _post(client, h, "ch3", patient_gender="male")
    assert r.status_code == 201, r.text
    assert r.json()["patient_gender"] == "male"
    assert _post(client, h, "l1", patient_gender="male").json()["patient_gender"] in (None, "")

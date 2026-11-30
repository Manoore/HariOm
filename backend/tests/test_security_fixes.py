import asyncio, base64, json, sys, types
import pytest
from fastapi import HTTPException

def b64(d): return base64.urlsafe_b64encode(json.dumps(d).encode()).decode().rstrip("=")

def run(c): return asyncio.run(c)

def test_forged_firebase_token_rejected():
    import auth
    forged = f"{b64({'alg':'none'})}.{b64({'sub':'x','user_id':'x','email':'admin@divine.com'})}.sig"
    assert run(auth.verify_firebase_token(forged)) is None

def test_jwt_secret_not_hardcoded():
    import auth
    assert auth.SECRET_KEY != "divine-app-secret-key-change-in-production"

def test_signup_cannot_pick_admin():
    from routes.auth_new import signup_role
    from models import UserRole
    for bad in ("admin", "super_admin", UserRole.ADMIN, UserRole.SUPER_ADMIN):
        with pytest.raises(HTTPException):
            signup_role(bad)
    assert signup_role("priest") == UserRole.PRIEST
    assert signup_role(None) == UserRole.DEVOTEE

class FakeUsed:
    def __init__(self): self.ids=set()
    async def create_index(self,*a,**k): pass
    async def insert_one(self, doc):
        from pymongo.errors import DuplicateKeyError
        if doc["payment_id"] in self.ids: raise DuplicateKeyError("dup")
        self.ids.add(doc["payment_id"])

def setup_rz(monkeypatch, payment, order):
    import services.razorpay_verify as rv, system_config
    async def creds(): return {"key_id":"k","key_secret":"s"}
    monkeypatch.setattr(system_config, "get_razorpay_credentials", creds)
    client = types.SimpleNamespace(
        payment=types.SimpleNamespace(fetch=lambda pid: payment, capture=lambda *a: None),
        order=types.SimpleNamespace(fetch=lambda oid: order))
    monkeypatch.setattr(rv, "_client", lambda c: client)
    monkeypatch.setattr(rv, "used_payments_collection", FakeUsed())
    return rv

PAY = {"id":"pay_1","order_id":"order_1","amount":10000,"currency":"INR","status":"captured"}

def test_wallet_amount_comes_from_order_and_no_replay(monkeypatch):
    rv = setup_rz(monkeypatch, PAY, {"id":"order_1","amount":10000,"currency":"INR","notes":{"type":"wallet_recharge","user_id":"u1"}})
    res = run(rv.verify_razorpay_payment("pay_1", user_id="u1", purpose="wallet_recharge"))
    assert res["amount"] == 100.0
    with pytest.raises(HTTPException, match="already been used"):
        run(rv.verify_razorpay_payment("pay_1", user_id="u1", purpose="wallet_recharge"))

def test_payment_of_other_user_rejected(monkeypatch):
    rv = setup_rz(monkeypatch, PAY, {"id":"order_1","amount":10000,"currency":"INR","notes":{"type":"wallet_recharge","user_id":"someone_else"}})
    with pytest.raises(HTTPException):
        run(rv.verify_razorpay_payment("pay_1", user_id="u1", purpose="wallet_recharge"))

def test_generic_order_cannot_pay_for_booking(monkeypatch):
    rv = setup_rz(monkeypatch, PAY, {"id":"order_1","amount":100,"currency":"INR","notes":{"type":"generic","user_id":"u1","meta_booking_id":"b1"}})
    with pytest.raises(HTTPException):
        run(rv.verify_razorpay_payment("pay_1", user_id="u1", purpose="puja_booking", expected_notes={"booking_id":"b1"}))

def test_booking_payment_for_other_booking_rejected(monkeypatch):
    rv = setup_rz(monkeypatch, PAY, {"id":"order_1","amount":10000,"currency":"INR","notes":{"type":"puja_booking","user_id":"u1","booking_id":"cheap"}})
    with pytest.raises(HTTPException):
        run(rv.verify_razorpay_payment("pay_1", user_id="u1", purpose="puja_booking", expected_notes={"booking_id":"expensive"}))

def test_upload_ext_from_content_type_and_html_not_served():
    from routes import uploads
    assert uploads.EXT_BY_TYPE["image/png"] == "png"
    with pytest.raises(HTTPException):
        run(uploads.get_uploaded_file("evil.html"))

"""
Server-side Razorpay payment verification.

Never trust the amount, purpose or payment id the client sends. Every paid
flow (wallet top-up, puja booking, class enrollment) must:
  1. create the Razorpay order on the server, with `notes` saying what it is for
     (type + ids + user_id) and the amount computed on the server;
  2. on confirmation, call `verify_razorpay_payment()` here, which fetches the
     payment and its order from Razorpay, checks they belong to this user and
     this purpose, and records the payment id so it can only be used once;
  3. deliver the purchase with steps that are safe to repeat, then call
     `mark_payment_fulfilled()`.

A payment's record stays "processing" until step 3 finishes. If the server
fails in between, a retry after `RESUME_AFTER` may finish delivering the
original purchase instead of being refused as "already used".
"""
import asyncio
from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import HTTPException
from pymongo.errors import DuplicateKeyError

from database import db

used_payments_collection = db["razorpay_payments_used"]
_index_ready = False

# How long a claim may sit in "processing" before a retry can take it over.
# Long enough that a double-tap never delivers twice.
RESUME_AFTER = timedelta(minutes=2)


async def _ensure_index():
    global _index_ready
    if not _index_ready:
        await used_payments_collection.create_index("payment_id", unique=True)
        _index_ready = True


def _client(creds: dict):
    import razorpay
    if not creds.get("key_id") or not creds.get("key_secret"):
        raise HTTPException(status_code=500, detail="Payment gateway not configured")
    return razorpay.Client(auth=(creds["key_id"], creds["key_secret"]))


async def verify_razorpay_payment(
    payment_id: Optional[str],
    *,
    user_id: str,
    purpose: str,
    expected_notes: Optional[dict] = None,
    expected_order_id: Optional[str] = None,
) -> dict:
    """Verify a Razorpay payment and claim it for one use.

    Returns {"payment": ..., "order": ..., "amount": <rupees paid>}.
    Raises HTTPException(400) if anything doesn't match.
    """
    from system_config import get_razorpay_credentials

    if not payment_id:
        raise HTTPException(status_code=400, detail="Payment ID required")

    client = _client(await get_razorpay_credentials())
    try:
        payment = await asyncio.to_thread(client.payment.fetch, payment_id)
    except Exception:
        raise HTTPException(status_code=400, detail="Payment not found")

    order_id = payment.get("order_id")
    if not order_id:
        raise HTTPException(status_code=400, detail="Payment is not linked to an order")
    if expected_order_id and order_id != expected_order_id:
        raise HTTPException(status_code=400, detail="Payment does not belong to this order")

    try:
        order = await asyncio.to_thread(client.order.fetch, order_id)
    except Exception:
        raise HTTPException(status_code=400, detail="Payment order not found")

    notes = order.get("notes") or {}
    if isinstance(notes, list):  # Razorpay returns [] when there are no notes
        notes = {}
    if str(notes.get("user_id")) != str(user_id):
        raise HTTPException(status_code=400, detail="Payment does not belong to this user")
    if notes.get("type") != purpose:
        raise HTTPException(status_code=400, detail="Payment was made for something else")
    for key, value in (expected_notes or {}).items():
        if str(notes.get(key)) != str(value):
            raise HTTPException(status_code=400, detail="Payment does not match this purchase")

    if payment.get("amount") != order.get("amount") or payment.get("currency") != order.get("currency"):
        raise HTTPException(status_code=400, detail="Payment amount mismatch")

    status = payment.get("status")
    if status == "authorized":
        try:
            await asyncio.to_thread(client.payment.capture, payment_id, payment["amount"])
            status = "captured"
        except Exception:
            raise HTTPException(status_code=400, detail="Payment could not be captured")
    if status != "captured":
        raise HTTPException(status_code=400, detail="Payment not completed")

    # One payment, one use. The unique index makes this safe against double-submits.
    await _ensure_index()
    now = datetime.now(timezone.utc)
    try:
        await used_payments_collection.insert_one({
            "payment_id": payment_id,
            "order_id": order_id,
            "user_id": str(user_id),
            "purpose": purpose,
            "amount_paise": payment["amount"],
            "status": "processing",
            "used_at": now,
            "claimed_at": now,
        })
    except DuplicateKeyError:
        await _resume_claim(payment_id, user_id=str(user_id), purpose=purpose, now=now)

    return {"payment": payment, "order": order, "amount": payment["amount"] / 100}


async def _resume_claim(payment_id: str, *, user_id: str, purpose: str, now: datetime) -> None:
    """The payment was claimed before. Allow finishing it only if that claim
    never completed and has been idle long enough; otherwise refuse."""
    existing = await used_payments_collection.find_one({"payment_id": payment_id})
    # Records from before fulfilment tracking have no status: treat as done.
    if (not existing or existing.get("status", "fulfilled") == "fulfilled"
            or existing.get("user_id") != user_id or existing.get("purpose") != purpose):
        raise HTTPException(status_code=400, detail="This payment has already been used")
    # Atomically take over the stale claim, so only one retry proceeds.
    taken = await used_payments_collection.find_one_and_update(
        {"payment_id": payment_id, "status": "processing",
         "claimed_at": {"$lte": now - RESUME_AFTER}},
        {"$set": {"claimed_at": now}, "$inc": {"resume_count": 1}},
    )
    if not taken:
        raise HTTPException(
            status_code=409,
            detail="This payment is still being processed. Please wait a moment "
                   "and try again; you will not be charged twice.",
        )


async def mark_payment_fulfilled(payment_id: str) -> None:
    """Call once the purchase this payment was for has been delivered."""
    await used_payments_collection.update_one(
        {"payment_id": payment_id},
        {"$set": {"status": "fulfilled", "fulfilled_at": datetime.now(timezone.utc)}},
    )

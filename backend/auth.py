from datetime import datetime, timezone, timedelta
from typing import Optional
from jose import jwt, JWTError
import bcrypt
from fastapi import HTTPException, Depends, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from database import users_collection
from bson import ObjectId
import httpx

import os

SECRET_KEY = os.environ.get("JWT_SECRET", "")
if not SECRET_KEY:
    if os.environ.get("ENVIRONMENT", "development") == "production":
        raise RuntimeError("JWT_SECRET must be set in production")
    SECRET_KEY = "dev-only-insecure-jwt-secret"
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_DAYS = 30

security = HTTPBearer()

def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify password using bcrypt directly"""
    try:
        return bcrypt.checkpw(
            plain_password.encode('utf-8'), 
            hashed_password.encode('utf-8')
        )
    except Exception as e:
        print(f"Password verification error: {e}")
        return False

def get_password_hash(password: str) -> str:
    """Hash password using bcrypt directly"""
    salt = bcrypt.gensalt()
    hashed = bcrypt.hashpw(password.encode('utf-8'), salt)
    return hashed.decode('utf-8')

def create_access_token(data: dict, expires_delta: Optional[timedelta] = None) -> str:
    to_encode = data.copy()
    expire = datetime.now(timezone.utc) + (expires_delta or timedelta(days=ACCESS_TOKEN_EXPIRE_DAYS))
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)

async def verify_firebase_token(token: str) -> Optional[dict]:
    """Verify a Firebase ID token's signature, audience and expiry with the Firebase Admin SDK.

    Returns the trusted identity, or None if the token is invalid or Firebase Admin isn't configured.
    Never decode a Firebase token without verifying it: anyone can forge an unsigned one.
    """
    import asyncio
    from services.notification_service import FIREBASE_ADMIN_READY
    if not FIREBASE_ADMIN_READY:
        print("Firebase Admin not configured; rejecting Firebase token")
        return None
    try:
        from firebase_admin import auth as fb_auth
        decoded = await asyncio.to_thread(fb_auth.verify_id_token, token)
    except Exception as e:
        print(f"Firebase token verification failed: {type(e).__name__}")
        return None
    return {
        "firebase_uid": decoded["uid"],
        "email": decoded.get("email"),
        "email_verified": bool(decoded.get("email_verified")),
        "phone": decoded.get("phone_number"),
    }

async def find_user_for_firebase_identity(identity: dict) -> Optional[dict]:
    """Find the app user for a verified Firebase identity.

    Links by email or phone only when Firebase has verified it, so nobody can claim
    an existing account just by signing up to Firebase with someone else's email.
    """
    user = await users_collection.find_one({"firebase_uid": identity["firebase_uid"]})
    if user:
        return user
    candidate = None
    if identity.get("email") and identity.get("email_verified"):
        candidate = await users_collection.find_one({"email": identity["email"]})
    if candidate is None and identity.get("phone"):
        candidate = await users_collection.find_one({"phone": identity["phone"]})
    if candidate and candidate.get("firebase_uid") and candidate["firebase_uid"] != identity["firebase_uid"]:
        # Already linked to a different Firebase account; don't hijack it.
        return None
    return candidate

async def get_firebase_identity(credentials: HTTPAuthorizationCredentials = Depends(security)) -> dict:
    """Dependency: require a valid Firebase ID token in the Authorization header."""
    identity = await verify_firebase_token(credentials.credentials)
    if identity is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid Firebase token")
    return identity

async def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(security)) -> dict:
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    
    token = credentials.credentials
    user = None
    
    # First try to decode as our own JWT
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        user_id: str = payload.get("sub")
        if user_id:
            user = await users_collection.find_one({"_id": ObjectId(user_id)})
    except JWTError:
        pass
    
    # If not our JWT, try Firebase token
    if user is None:
        firebase_data = await verify_firebase_token(token)
        if firebase_data:
            user = await find_user_for_firebase_identity(firebase_data)
    
    if user is None:
        raise credentials_exception
    if not user.get("is_active", True):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Account is deactivated")
    
    user["id"] = str(user["_id"])
    return user

async def get_optional_user(credentials: Optional[HTTPAuthorizationCredentials] = Depends(HTTPBearer(auto_error=False))) -> Optional[dict]:
    if credentials is None:
        return None
    try:
        return await get_current_user(credentials)
    except HTTPException:
        return None

def require_role(allowed_roles: list):
    async def role_checker(user: dict = Depends(get_current_user)):
        user_role = user.get("role")
        # Super admin has access to all admin routes
        if user_role == "super_admin":
            return user
        if user_role not in allowed_roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You don't have permission to access this resource"
            )
        return user
    return role_checker

def decode_token(token: str) -> dict:
    """Decode and verify JWT token, return payload"""
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        return payload
    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token"
        )

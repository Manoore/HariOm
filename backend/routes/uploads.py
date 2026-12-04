"""
File Upload Routes
Handles image, document and video uploads.

Files are stored in MongoDB GridFS (bucket "uploads"), not on the server's disk,
because Render's free plan wipes the filesystem on every deploy and restart.
URLs stay the same: /api/uploads/<filename>.
"""
from datetime import datetime, timezone
from fastapi import APIRouter, HTTPException, Depends, UploadFile, File, Request
from fastapi.responses import StreamingResponse
from motor.motor_asyncio import AsyncIOMotorGridFSBucket
from gridfs.errors import NoFile
import uuid
import os

from auth import get_current_user
from database import db

router = APIRouter(prefix="/api", tags=["Uploads"])

# The free Atlas cluster holds 512 MB in total, shared with all app data,
# so keep size limits modest.
MAX_IMAGE_BYTES = 5 * 1024 * 1024
MAX_DOCUMENT_BYTES = 10 * 1024 * 1024
MAX_VIDEO_BYTES = int(os.environ.get("MAX_VIDEO_MB", "20")) * 1024 * 1024

_bucket = None

def get_bucket() -> AsyncIOMotorGridFSBucket:
    global _bucket
    if _bucket is None:
        _bucket = AsyncIOMotorGridFSBucket(db, bucket_name="uploads")
    return _bucket

async def store_file(filename: str, contents: bytes, content_type: str, user: dict) -> None:
    await get_bucket().upload_from_stream(
        filename,
        contents,
        metadata={
            "content_type": content_type,
            "user_id": str(user.get("_id")),
            "uploaded_at": datetime.now(timezone.utc),
        },
    )

# The stored extension comes from the checked content type, never from the user's
# filename, so nobody can upload e.g. "x.html" and have it served from our domain.
EXT_BY_TYPE = {
    "image/jpeg": "jpg", "image/png": "png", "image/gif": "gif", "image/webp": "webp",
    "application/pdf": "pdf",
    "video/mp4": "mp4", "video/webm": "webm", "video/quicktime": "mov",
    "video/x-msvideo": "avi", "video/mpeg": "mpeg",
}
TYPE_BY_EXT = {ext: ctype for ctype, ext in EXT_BY_TYPE.items()}

def get_base_url(request: Request) -> str:
    """Get the base URL from the request, handling proxies and env vars"""
    # Check forwarded headers first (set by reverse proxies like nginx/ingress)
    forwarded_proto = request.headers.get("x-forwarded-proto", "")
    forwarded_host = request.headers.get("x-forwarded-host", "")
    if forwarded_proto and forwarded_host:
        return f"{forwarded_proto}://{forwarded_host}"
    # Fall back to env vars
    backend_url = os.environ.get("REACT_APP_BACKEND_URL", "")
    if not backend_url:
        backend_url = os.environ.get("BACKEND_URL", "")
    if backend_url:
        return backend_url
    # Final fallback to request URL
    return str(request.base_url).rstrip("/")

@router.post("/upload/image")
async def upload_image(
    request: Request,
    file: UploadFile = File(...),
    user: dict = Depends(get_current_user)
):
    """Upload an image file and return the URL"""
    allowed_types = ["image/jpeg", "image/png", "image/gif", "image/webp"]
    if file.content_type not in allowed_types:
        raise HTTPException(status_code=400, detail="Invalid file type. Only JPEG, PNG, GIF, and WebP are allowed.")
    
    contents = await file.read()
    if len(contents) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=400, detail="File too large. Maximum size is 5MB.")
    
    ext = EXT_BY_TYPE[file.content_type]
    unique_filename = f"{uuid.uuid4()}.{ext}"
    await store_file(unique_filename, contents, file.content_type, user)
    
    base_url = get_base_url(request)
    image_url = f"{base_url}/api/uploads/{unique_filename}"
    
    return {"url": image_url, "filename": unique_filename}

@router.post("/upload/document")
async def upload_document(
    request: Request,
    file: UploadFile = File(...),
    user: dict = Depends(get_current_user)
):
    """Upload a document file (PDF, images) and return the URL"""
    allowed_types = [
        "application/pdf",
        "image/jpeg", "image/png", "image/gif", "image/webp"
    ]
    if file.content_type not in allowed_types:
        raise HTTPException(status_code=400, detail="Invalid file type. Only PDF, JPEG, PNG, GIF, and WebP are allowed.")
    
    contents = await file.read()
    if len(contents) > MAX_DOCUMENT_BYTES:
        raise HTTPException(status_code=400, detail="File too large. Maximum size is 10MB.")
    
    ext = EXT_BY_TYPE[file.content_type]
    unique_filename = f"doc_{uuid.uuid4()}.{ext}"
    await store_file(unique_filename, contents, file.content_type, user)
    
    base_url = get_base_url(request)
    doc_url = f"{base_url}/api/uploads/{unique_filename}"
    
    return {"url": doc_url, "filename": unique_filename, "content_type": file.content_type}

@router.post("/upload/video")
async def upload_video(
    request: Request,
    file: UploadFile = File(...),
    user: dict = Depends(get_current_user)
):
    """Upload a video file and return the URL"""
    allowed_types = ["video/mp4", "video/webm", "video/quicktime", "video/x-msvideo", "video/mpeg"]
    if file.content_type not in allowed_types:
        raise HTTPException(status_code=400, detail="Invalid file type. Only MP4, WebM, MOV, AVI, and MPEG are allowed.")
    
    contents = await file.read()
    if len(contents) > MAX_VIDEO_BYTES:
        raise HTTPException(status_code=400, detail=f"File too large. Maximum size is {MAX_VIDEO_BYTES // (1024 * 1024)}MB.")
    
    ext = EXT_BY_TYPE[file.content_type]
    unique_filename = f"video_{uuid.uuid4()}.{ext}"
    await store_file(unique_filename, contents, file.content_type, user)
    
    base_url = get_base_url(request)
    video_url = f"{base_url}/api/uploads/{unique_filename}"
    
    return {"url": video_url, "filename": unique_filename}

@router.get("/uploads/{filename}")
async def get_uploaded_file(filename: str):
    """Serve uploaded files"""
    ext = filename.rsplit(".", 1)[-1].lower() if "." in filename else ""
    if "/" in filename or "\\" in filename or ".." in filename or ext not in TYPE_BY_EXT:
        raise HTTPException(status_code=404, detail="File not found")
    try:
        stream = await get_bucket().open_download_stream_by_name(filename)
    except NoFile:
        raise HTTPException(status_code=404, detail="File not found")

    async def chunks():
        while True:
            chunk = await stream.readchunk()
            if not chunk:
                break
            yield chunk

    return StreamingResponse(
        chunks(),
        media_type=TYPE_BY_EXT[ext],
        headers={
            "Content-Length": str(stream.length),
            "Cache-Control": "public, max-age=31536000, immutable",
            "X-Content-Type-Options": "nosniff",
            "Content-Security-Policy": "sandbox",
        },
    )

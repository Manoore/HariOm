"""Upload routes store files in GridFS; these tests use an in-memory stand-in bucket."""
import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from gridfs.errors import NoFile

from routes import uploads
from auth import get_current_user


class FakeStream:
    def __init__(self, data):
        self.data, self.length, self.pos = data, len(data), 0

    async def readchunk(self):
        chunk = self.data[self.pos:self.pos + 4]
        self.pos += 4
        return chunk


class FakeBucket:
    def __init__(self):
        self.files = {}

    async def upload_from_stream(self, filename, data, metadata=None):
        self.files[filename] = (data, metadata)

    async def open_download_stream_by_name(self, filename):
        if filename not in self.files:
            raise NoFile(filename)
        return FakeStream(self.files[filename][0])


@pytest.fixture
def client(monkeypatch):
    bucket = FakeBucket()
    monkeypatch.setattr(uploads, "get_bucket", lambda: bucket)
    app = FastAPI()
    app.include_router(uploads.router)
    app.dependency_overrides[get_current_user] = lambda: {"_id": "u1"}
    c = TestClient(app)
    c.bucket = bucket
    return c


def test_image_round_trip(client):
    r = client.post("/api/upload/image", files={"file": ("evil.html", b"\x89PNG-data", "image/png")})
    assert r.status_code == 200
    name = r.json()["filename"]
    assert name.endswith(".png")  # extension from content type, not the user's filename
    assert client.bucket.files[name][1]["user_id"] == "u1"

    got = client.get(f"/api/uploads/{name}")
    assert got.status_code == 200
    assert got.content == b"\x89PNG-data"
    assert got.headers["content-type"] == "image/png"
    assert got.headers["x-content-type-options"] == "nosniff"


def test_rejects_wrong_type_and_oversize(client, monkeypatch):
    assert client.post("/api/upload/image", files={"file": ("a.html", b"<script>", "text/html")}).status_code == 400
    monkeypatch.setattr(uploads, "MAX_VIDEO_BYTES", 10)
    assert client.post("/api/upload/video", files={"file": ("v.mp4", b"x" * 11, "video/mp4")}).status_code == 400


def test_missing_and_unsafe_names_404(client):
    assert client.get("/api/uploads/nope.png").status_code == 404
    assert client.get("/api/uploads/page.html").status_code == 404

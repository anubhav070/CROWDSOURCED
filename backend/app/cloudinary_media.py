"""Private Cloudinary image storage. The SDK and signed download URLs stay on the server."""
import io
import os
import re
import time
import uuid
from typing import Literal
from urllib.request import Request, urlopen
from urllib.parse import urlparse

PREFIX = "cloudinary:"
MAX_DOWNLOAD = 4 * 1024 * 1024
_ID_PATTERN = re.compile(r"civic/[A-Za-z0-9_-]+/(?:before|after)-[a-f0-9]{32}")

class MediaError(RuntimeError):
    pass

class MediaUnavailable(MediaError):
    pass

def _sdk():
    # Lazy import: complaints without an image and unit tests do not require a live account.
    try:
        import cloudinary
        import cloudinary.uploader
        import cloudinary.utils
    except ImportError:
        raise MediaUnavailable("Install backend requirements to enable Cloudinary.") from None
    keys = [os.getenv("CLOUDINARY_CLOUD_NAME"), os.getenv("CLOUDINARY_API_KEY"), os.getenv("CLOUDINARY_API_SECRET")]
    if not all(keys):
        raise MediaUnavailable("Configure Cloudinary in the backend .env file.")
    cloudinary.config(cloud_name=keys[0], api_key=keys[1], api_secret=keys[2], secure=True)
    return cloudinary

def public_id(ref):
    if not isinstance(ref, str) or not ref.startswith(PREFIX):
        raise MediaError("Legacy photo has not been migrated to Cloudinary.")
    asset = ref[len(PREFIX):]
    if not _ID_PATTERN.fullmatch(asset):
        raise MediaError("Invalid photo reference.")
    return asset

def matches(ref, complaint_id, kind):
    try:
        asset = public_id(ref)
        return asset.startswith(f"civic/{complaint_id}/{kind}-")
    except MediaError:
        return False

def upload_photo(complaint_id: str, kind: Literal["before", "after"], jpeg: bytes) -> str:
    asset = f"civic/{complaint_id}/{kind}-{uuid.uuid4().hex}"
    ref = PREFIX + asset
    if not matches(ref, complaint_id, kind):
        raise MediaError("Invalid complaint image ID.")
    sdk = _sdk()
    try:
        result = sdk.uploader.upload(io.BytesIO(jpeg), public_id=asset, resource_type="image",
                                     type="authenticated", format="jpg", overwrite=False, timeout=30)
        # Never use a public-upload fallback, even if an account is misconfigured.
        if (result.get("public_id") != asset or result.get("type") != "authenticated"
                or result.get("format") != "jpg"):
            raise MediaError("Cloudinary did not confirm an authenticated JPEG upload.")
        return ref
    except MediaError:
        raise
    except Exception:
        raise MediaUnavailable("Image upload failed. Check Cloudinary credentials/quota and try again.") from None

def delete_photo(ref):
    asset = public_id(ref)
    sdk = _sdk()
    try:
        result = sdk.uploader.destroy(asset, resource_type="image", type="authenticated", invalidate=True, timeout=15)
        if result.get("result") not in ("ok", "not found"):
            raise MediaError("Cloudinary could not remove the photo.")
    except MediaError:
        raise
    except Exception:
        raise MediaUnavailable("Cloudinary image cleanup failed.") from None

def download_photo(ref):
    asset = public_id(ref)
    sdk = _sdk()
    try:
        # Time-limited authenticated download. Never expose the signed URL or API secret to Flutter.
        url = sdk.utils.private_download_url(asset, "jpg", resource_type="image",
                                             type="authenticated", expires_at=int(time.time()) + 90)
        if urlparse(url).scheme != "https":
            raise MediaError("Insecure Cloudinary download URL.")
        with urlopen(Request(url, method="GET"), timeout=20) as r:
            if urlparse(r.geturl()).scheme != "https":
                raise MediaError("Insecure Cloudinary redirect.")
            if not r.headers.get("Content-Type", "").lower().startswith("image/jpeg"):
                raise MediaError("Cloudinary returned an unexpected image type.")
            data = bytearray()
            while True:
                chunk = r.read(65536)
                if not chunk:
                    break
                data.extend(chunk)
                if len(data) > MAX_DOWNLOAD:
                    raise MediaError("Cloudinary image exceeds the permitted size.")
        if not data.startswith(b"\xff\xd8"):
            raise MediaError("Invalid JPEG response.")
        return bytes(data)
    except MediaError:
        raise
    except Exception:
        # HTTP exceptions may contain the signed URL. Do not propagate/log it.
        raise MediaUnavailable("Photo download failed. Try again.") from None

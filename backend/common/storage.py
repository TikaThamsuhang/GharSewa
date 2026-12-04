"""Private file storage and upload validators for sensitive GHARSEWA documents."""
from pathlib import Path

from django.conf import settings
from django.core.exceptions import ValidationError
from django.core.files.storage import FileSystemStorage

ALLOWED_ID_DOCUMENT_EXTENSIONS = {".jpg", ".jpeg", ".png", ".pdf"}
MAX_ID_DOCUMENT_SIZE_BYTES = 5 * 1024 * 1024  # 5 MB


class PrivateMediaStorage(FileSystemStorage):
    """Stores sensitive files outside MEDIA_ROOT so they are never served publicly."""

    def __init__(self, *args, **kwargs):
        kwargs.setdefault("location", settings.PRIVATE_STORAGE_ROOT)
        kwargs.setdefault("base_url", None)
        super().__init__(*args, **kwargs)


private_file_storage = PrivateMediaStorage()


def validate_id_document(uploaded_file) -> None:
    """Validate file extension and size for technician identity documents."""
    ext = Path(uploaded_file.name).suffix.lower()
    if ext not in ALLOWED_ID_DOCUMENT_EXTENSIONS:
        raise ValidationError(
            "Unsupported file type. Upload a JPG, PNG, or PDF identity document."
        )
    if uploaded_file.size > MAX_ID_DOCUMENT_SIZE_BYTES:
        raise ValidationError("Identity document size must not exceed 5 MB.")

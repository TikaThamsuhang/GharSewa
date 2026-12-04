"""Standard JSON response envelope helpers for GHARSEWA API."""
from rest_framework import status
from rest_framework.response import Response


def success_response(data=None, meta=None, status_code=status.HTTP_200_OK):
    """Return a consistently wrapped success Response."""
    payload = {"success": True, "data": data}
    if meta is not None:
        payload["meta"] = meta
    return Response(payload, status=status_code)


def error_response(code: str, message: str, field=None, status_code=status.HTTP_400_BAD_REQUEST):
    """Return a consistently wrapped error Response."""
    return Response(
        {
            "success": False,
            "error": {
                "code": code,
                "message": message,
                "field": field,
            },
        },
        status=status_code,
    )

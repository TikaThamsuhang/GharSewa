"""Custom DRF exception handler producing structured GHARSEWA error responses."""
from rest_framework.views import exception_handler


def _extract_first_error(detail):
    """Recursively extract the first human-readable message and field name."""
    if isinstance(detail, dict):
        for field, value in detail.items():
            msg, nested_field = _extract_first_error(value)
            resolved_field = nested_field or (None if field == "non_field_errors" else str(field))
            return msg, resolved_field
    if isinstance(detail, list) and detail:
        return _extract_first_error(detail[0])
    return str(detail), None


def custom_exception_handler(exc, context):
    """Wrap DRF exceptions in the standard GHARSEWA error envelope."""
    response = exception_handler(exc, context)
    if response is None:
        return None

    message, field = _extract_first_error(response.data)
    code = getattr(exc, "default_code", "ERROR")
    if isinstance(code, str):
        code = code.upper()

    response.data = {
        "success": False,
        "error": {
            "code": code,
            "message": message,
            "field": field,
        },
    }
    return response

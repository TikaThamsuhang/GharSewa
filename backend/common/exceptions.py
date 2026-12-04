"""Custom DRF exception classes and handler producing structured GHARSEWA error responses."""
from rest_framework import status
from rest_framework.exceptions import APIException
from rest_framework.views import exception_handler


class ServiceError(APIException):
    """Domain/service-layer error rendered using the standard GHARSEWA error envelope."""

    def __init__(
        self,
        code: str,
        message: str,
        field: str | None = None,
        status_code: int = status.HTTP_400_BAD_REQUEST,
    ):
        self.error_code = code.upper()
        self.error_message = message
        self.error_field = field
        self.status_code = status_code
        super().__init__(detail=message, code=self.error_code)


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

    if isinstance(exc, ServiceError):
        response.data = {
            "success": False,
            "error": {
                "code": exc.error_code,
                "message": exc.error_message,
                "field": exc.error_field,
            },
        }
        return response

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

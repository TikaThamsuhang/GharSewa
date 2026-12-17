"""Development settings for GHARSEWA."""
from .base import *  # noqa: F401, F403

DEBUG = True

# Allow all CORS origins in local development for mobile emulator/simulator testing
CORS_ALLOW_ALL_ORIGINS = True
ENABLE_DEMO_PAYMENTS = env.bool("ENABLE_DEMO_PAYMENTS", default=True)

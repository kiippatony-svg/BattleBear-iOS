#!/usr/bin/env python3
"""Decode the repository's single signing secret in memory; never log its fields."""
import base64, gzip, json, os, subprocess, sys
from pathlib import Path
FIELDS = {"IOS_DISTRIBUTION_P12_BASE64", "IOS_CERTIFICATE_PASSWORD",
          "IOS_APP_PROFILE_BASE64", "IOS_BROADCAST_PROFILE_BASE64"}
try:
    encoded = os.environ["IOS_SIGNING_BUNDLE"].strip()
    if len(encoded) > 48000:
        raise ValueError("Too large")
    raw = gzip.decompress(base64.b64decode(encoded, validate=True))
    if len(raw) > 130000:
        raise ValueError("Too large")
    data = json.loads(raw)
    if not isinstance(data, dict) or set(data) != FIELDS or not all(isinstance(v, str) and v for v in data.values()):
        raise ValueError("Invalid fields")
except Exception:
    raise SystemExit("Invalid signing bundle. Check IOS_SIGNING_BUNDLE.") from None
env = {k: v for k, v in os.environ.items() if k != "IOS_SIGNING_BUNDLE"}
env.update(data)
subprocess.run([sys.executable, str(Path(__file__).with_name("prepare_signing.py"))], env=env, check=True)

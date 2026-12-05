#!/usr/bin/env python3
"""Reconstruct the exact original v7 build bundle from verified Git blobs."""
from pathlib import Path
import hashlib, tempfile, zipfile
root=Path(__file__).resolve().parents[1]
parts=sorted((root/'.bb-v7-bundle').glob('part-*.bin'))
if len(parts)!=93: raise SystemExit("Incomplete v7 bundle")
with tempfile.TemporaryDirectory() as temp:
    archive=Path(temp)/"BattleBear-iOS-v7-Native-Integration.zip"
    digest=hashlib.sha256()
    with archive.open("wb") as out:
        for part in parts:
            data=part.read_bytes()
            digest.update(data);out.write(data)
    if digest.hexdigest()!="43d6158dd8583b3633169a86ae737bb54d1fdbcb3d66050c194c7e952ba0c9da": raise SystemExit("Bundle SHA256 mismatch")
    with zipfile.ZipFile(archive) as z:
        for item in z.infolist():
            destination=(root/item.filename).resolve()
            if not destination.is_relative_to(root): raise SystemExit("Unsafe archive path")
            # Keep the repository-specific reconstruction workflows in place.
            if destination.exists() or item.filename.startswith(".github/workflows/"): continue
            z.extract(item,root)
print("Verified and restored v7 source and resources.")

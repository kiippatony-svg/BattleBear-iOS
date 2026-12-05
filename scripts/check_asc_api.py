#!/usr/bin/env python3
"""Read-only ASC readiness probe. No credential values, tokens, or API payloads in logs."""
import base64, json, os, re, subprocess, tempfile, time
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

# This key was attached to the conversation and must not be used.
RETIRED_KEY_IDS = {"WKCGBBYDVX"}

def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")

def raw_signature(der):
    # P-256 ECDSA DER sequence of two INTEGERs (maximum 72 bytes).
    if len(der) < 8 or der[0] != 0x30 or der[1] != len(der)-2:
        raise ValueError("Invalid ECDSA signature")
    pos=2
    result=[]
    for _ in range(2):
        if der[pos] != 2: raise ValueError("Invalid ECDSA integer")
        n=der[pos+1];v=der[pos+2:pos+2+n];pos+=2+n
        result.append(int.from_bytes(v,"big").to_bytes(32,"big"))
    if pos != len(der): raise ValueError("Invalid ECDSA length")
    return b"".join(result)

def token(key, kid, issuer, path, filters):
    now=int(time.time())
    scope="GET "+path+"?"+"&".join(k+"="+v for k,v in filters.items())
    head=b64(json.dumps({"alg":"ES256","kid":kid,"typ":"JWT"},separators=(",",":")).encode())
    claims=b64(json.dumps({"iss":issuer,"iat":now,"exp":now+300,"aud":"appstoreconnect-v1","scope":[scope]},separators=(",",":")).encode())
    data=(head+"."+claims).encode()
    with tempfile.TemporaryDirectory() as d:
        p=Path(d)/"AuthKey.p8"
        p.write_text(key);p.chmod(0o600)
        signature=subprocess.run(["openssl","dgst","-sha256","-sign",str(p)],input=data,capture_output=True,check=True).stdout
    return data.decode()+"."+b64(raw_signature(signature))

def probe(key,kid,issuer,path,filters):
    try:
        jwt=token(key,kid,issuer,path,filters)
        query=urlencode({**filters,"limit":"1"})
        request=Request("https://api.appstoreconnect.apple.com"+path+"?"+query,headers={"Authorization":"Bearer "+jwt,"Accept":"application/json"})
        with urlopen(request,timeout=20) as response:
            payload=json.load(response)
        return "present" if payload.get("data") else "not_found"
    except HTTPError as e:
        return "http_"+str(e.code)
    except (URLError, TimeoutError):
        return "network_error"
    except (ValueError, subprocess.CalledProcessError, OSError):
        return "invalid_key_format"

def main():
    required=["ASC_KEY_ID","ASC_ISSUER_ID","ASC_PRIVATE_KEY"]
    missing=[k for k in required if not os.environ.get(k)]
    if missing:
        print("Apple API: missing inputs: "+", ".join(missing));return
    kid=os.environ["ASC_KEY_ID"].strip()
    if kid in RETIRED_KEY_IDS:
        print("Apple API: previously exposed key ID still configured; rotation required. No request was sent.");return
    issuer=os.environ["ASC_ISSUER_ID"].strip()
    key=os.environ["ASC_PRIVATE_KEY"].strip()+"\n"
    if not re.fullmatch(r"[A-Z0-9]{10}",kid) or not re.fullmatch(r"[0-9a-fA-F-]{36}",issuer) or "-----BEGIN PRIVATE KEY-----" not in key or "-----END PRIVATE KEY-----" not in key:
        print("Apple API: credential format invalid. No request was sent.");return
    bundle=os.environ.get("BUNDLE_ID_PREFIX") or "com.battlebear.ios"
    if not re.fullmatch(r"[A-Za-z0-9.-]+",bundle):
        print("Apple API: invalid bundle ID configuration.");return
    app=probe(key,kid,issuer,"/v1/apps",{"filter[bundleId]":bundle})
    print("Apple API app record:",app)
    if app in ("present","not_found"):
        print("Apple API authentication: verified")
        for label,identifier in [("app",bundle),("broadcast",bundle+".broadcast")]:
            print("Apple API bundle registration "+label+":",probe(key,kid,issuer,"/v1/bundleIds",{"filter[identifier]":identifier}))
    else:
        print("Apple API authentication: not verified")

if __name__=="__main__":
    main()

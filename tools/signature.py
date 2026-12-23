"""Check APK signature, optionally pin the single signer before publication."""
import os
from pathlib import Path
import re
import subprocess
import sys


def check(java, jar, apk):
    output = subprocess.check_output(
        [java, "-jar", jar, "verify", "--verbose", "--print-certs", apk], text=True)
    print(output, end="")
    pin = os.environ.get("MT_EXPECTED_CERT_SHA256")
    if pin is not None:
        pin = pin.lower().replace(":", "").strip()
        signers = re.findall(r"^Signer #\d+ certificate SHA-256 digest: ([0-9a-fA-F]{64})$",
                             output, re.MULTILINE)
        if [cert.lower() for cert in signers] != [pin]:
            raise SystemExit("Unexpected signing certificate. Output not published.")


if __name__ == "__main__":
    check(*(Path(arg) for arg in sys.argv[1:]))

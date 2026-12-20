"""Install the published 2.3.1 APK over 2.3, then verify Android and the game UI."""
import re
import run as api
assert api.label=="release" and api.serial=="emulator-5594"
def install_date():
 return re.search(r"firstInstallTime=([0-9: -]+)",api.details()).group(1).strip()
first=install_date()
before=api.work/"baseline"/"06-return.png"
api.install()
api.verify()
assert install_date()==first
api.log("Confirmed in-place upgrade, first installation preserved",first)
api.launch()
api.status()
for image in sorted(api.out.glob("01-launch*.png")):
 if image.stat().st_size>35000:
  api.log("Byte-identical to the previous pause screen",image.name,image.read_bytes()==before.read_bytes())

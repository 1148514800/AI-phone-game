"""Collect reviewed screenshots and non-sensitive test logs from this dedicated AVD run."""
from pathlib import Path
from contextlib import redirect_stdout
from movement import measure
import io, re, shutil, struct, hashlib
home=Path(__file__).resolve().parent
assert home.name=='mobile231'
dest=home/'evidence'
dest.mkdir(exist_ok=True)
def checked_text(src,dst):
    data=src.read_text(encoding='utf-8')
    assert not re.search(r'(?i)(?:[a-z]:[\\/](?:users|naijia)|sk-[\w-]{20,}|token=|password=|bearer[ ]|mountain-local)',data),src.name
    dst.write_text(data,encoding='utf-8')

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
for name in ('boot.ps1','clone.ps1','run.py','upgrade.py','touch_console.py','check_link.py','play23.py','start-mock.ps1','mock.py','multitouch.py','second_touch.py','movement.py','collect.py'):
    shutil.copyfile(home/name,dest/name)
checked_text(home/'mock.txt',dest/'mock.txt')
for label in ['baseline','release','connection','interaction']:
    src=home/label
    folder=dest/label
    folder.mkdir(exist_ok=True)
    checked_text(src/'actions.txt',folder/'actions.txt')
    for png in sorted(src.glob('*.png')):
        if png.stat().st_size<=35000 or struct.unpack('>II',png.read_bytes()[16:24])!=(768,432):continue
        if label=='baseline' and png.name in {'04-resume-2.png','48-board.png','49-shi.png'}: continue
        shutil.copyfile(png,folder/png.name)
    buf=io.StringIO()
    with redirect_stdout(buf):
        if label=='release':
            before=dest/'baseline'/'06-return.png'
            for after in sorted(folder.glob('01-launch*.png')):
                print('Last pause before in-place update',sha(before))
                print('First pause after in-place update',sha(after),after.name)
                print('Byte identical',before.read_bytes()==after.read_bytes())
        if label=='interaction':
            for a,b in [('07-ready','08-quick'),('08-quick','09-walk'),('09-walk','10-two-held'),('10-two-held','11-release'),('08-quick','11-release'),('11-release','12-still'),('13-return','14-west'),('14-west','15-double'),('15-double','16-hold'),('16-hold','17-up'),('17-up','18-stop')]:
                measure(folder/(a+'.png'),folder/(b+'.png'))
        for f in sorted(folder.glob('*.png')):print(sha(f)+'  '+f.name)
    (folder/'comparison.txt').write_text(buf.getvalue(),encoding='utf-8')

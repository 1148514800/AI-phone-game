"""Create a low-uniform Godot 4.5.1 x86_64 shader variant for this unlit game."""
from pathlib import Path
from zipfile import ZipFile
import hashlib
import shutil

import sys
import tempfile
project=Path(sys.argv[1]).resolve()
tools=Path(sys.argv[2]).resolve()
dest=Path(tempfile.mkdtemp(dir=tools,prefix="export-game-"))
shutil.copytree(project,dest,ignore=shutil.ignore_patterns("tests"),dirs_exist_ok=True)
template=tools/'engine/editor_data/export_templates/4.5.1.stable/android_release.apk'
out=tools/'low-uniforms.apk'
# GLES shader source in the official template. Keep all code, offsets and ARM targets unchanged.
with ZipFile(template) as src, ZipFile(out,'w') as z:
    for item in src.infolist():
        buf=src.read(item)
        if item.filename=='lib/x86_64/libgodot_android.so':
            if hashlib.sha256(buf).hexdigest()!='10e4a3a3c12f32185436efa68a094f3ff7d114c9efd1ebfa6dde100e351327d0':
                raise ValueError('Unexpected Godot x86_64 library')
            for old,new,count in [(b'#define MAX_GLOBAL_SHADER_UNIFORMS 256\n',b'#define MAX_GLOBAL_SHADER_UNIFORMS  16\n',1),
                                  (b'Light light_array[MAX_LIGHTS];',b'Light light_array[         8];',2)]:
                if len(old)!=len(new) or buf.count(old)!=count: raise ValueError('Unexpected GLSL text')
                buf=buf.replace(old,new)
        z.writestr(item,buf)
with (dest/'export_presets.cfg').open('a',encoding='utf-8') as f:
    f.write('\ncustom_template/release="'+out.resolve().as_posix()+'"\n')
with (dest/'project.godot').open('a',encoding='utf-8') as f:
    f.write('\nlimits/opengl/max_renderable_lights=4\nlimits/opengl/max_lights_per_object=2\nlimits/global_shader_variables/buffer_size=16\n')

print(dest)

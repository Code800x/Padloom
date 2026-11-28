#!/usr/bin/env python3
"""Fetch and extract official Debian trixie amd64 packages, without installation.

Only Depends/Pre-Depends are followed, never maintainer scripts or recommendations.
Indexes and packages are obtained over HTTPS; package SHA256 is checked before extraction.
"""
import concurrent.futures
import hashlib
import json
import lzma
from pathlib import Path
import re
import subprocess
import sys
import urllib.request

BASE=Path(sys.argv[1]).resolve()
BASE.mkdir(parents=True,exist_ok=True)
SOURCES=[('Packages.xz','https://deb.debian.org/debian','trixie'),
         ('Updates.xz','https://deb.debian.org/debian','trixie-updates'),
         ('Security.xz','https://security.debian.org/debian-security','trixie-security')]

def download(url,path,expected=None):
    if path.exists() and (not expected or hashlib.sha256(path.read_bytes()).hexdigest()==expected):
        return
    with urllib.request.urlopen(url,timeout=60) as source:
        data=source.read()
    if expected and hashlib.sha256(data).hexdigest()!=expected:
        raise RuntimeError('SHA256 mismatch: '+url)
    stage=path.with_suffix(path.suffix+'.part')
    stage.write_bytes(data)
    stage.replace(path)

def order(c):
    if c=='~': return -1
    if not c: return 0
    if c.isalpha(): return ord(c)
    return ord(c)+256

def compare_part(a,b):
    while a or b:
        while (a and not a[0].isdigit()) or (b and not b[0].isdigit()):
            ca=a[0] if a and not a[0].isdigit() else ''
            cb=b[0] if b and not b[0].isdigit() else ''
            if order(ca)!=order(cb): return order(ca)-order(cb)
            if ca:a=a[1:]
            if cb:b=b[1:]
        na=re.match(r'\d*',a)[0]; nb=re.match(r'\d*',b)[0]
        a=a[len(na):];b=b[len(nb):]
        va=int(na or 0);vb=int(nb or 0)
        if va!=vb:return va-vb
    return 0

def version_compare(a,b):
    def split(v):
        epoch,rest=v.split(':',1) if ':' in v else ('0',v)
        main,rev=rest.rsplit('-',1) if '-' in rest else (rest,'0')
        return int(epoch),main,rev
    ea,ma,ra=split(a);eb,mb,rb=split(b)
    return (ea-eb) or compare_part(ma,mb) or compare_part(ra,rb)

packages={}
for filename,server,suite in SOURCES:
    path=BASE/filename
    download(f'{server}/dists/{suite}/main/binary-amd64/Packages.xz',path)
    for paragraph in lzma.decompress(path.read_bytes()).decode().split('\n\n'):
        item={};last=None
        for line in paragraph.splitlines():
            if line.startswith(' ') and last:item[last]+=' '+line.strip()
            elif ': ' in line:
                last,value=line.split(': ',1);item[last]=value
        if 'Package' not in item:continue
        item['Repository']=server
        name=item['Package']
        if name not in packages or version_compare(item['Version'],packages[name]['Version'])>0:
            packages[name]=item
providers={}
for name,item in packages.items():
    for entry in item.get('Provides','').split(','):
        virtual=entry.strip().split(' ')[0]
        if virtual:providers.setdefault(virtual,name)

runtime = ["base-files", "qt6-qpa-plugins", "qt6-wayland", "qml6-module-qtqml", "qml6-module-qtqml-models",
           "qml6-module-qtqml-workerscript", "qml6-module-qtquick", "qml6-module-qtquick-window",
           "qml6-module-qtquick-dialogs", "qml6-module-qt-labs-folderlistmodel", "qml6-module-qtquick-controls", "qml6-module-qtquick-layouts", "qml6-module-qtquick-templates",
           "libqt6concurrent6", "libusb-1.0-0", "fonts-dejavu-core"]
build = ["libfontconfig-dev", "g++", "cmake", "ninja-build", "pkgconf", "qt6-base-dev", "qt6-declarative-dev",
         "libusb-1.0-0-dev", "bash", "coreutils", "libc-bin", "binutils"]
mode = sys.argv[2]
if mode not in ("runtime", "sdk"):
    sys.exit("Expected runtime or sdk")
initial = runtime if mode == "runtime" else runtime + build
queue=list(initial);selected={}
while queue:
    name=queue.pop()
    if name in selected:continue
    item=packages[name];selected[name]=item
    for group in (item.get('Pre-Depends','')+','+item.get('Depends','')).split(','):
        if not group.strip():continue
        choices=[]
        for alternative in group.split('|'):
            dependency=re.split(r'[\s(:]',alternative.strip(),maxsplit=1)[0]
            candidate=dependency if dependency in packages else providers.get(dependency)
            if candidate:choices.append(candidate)
        if not choices:raise RuntimeError('Unresolved dependency: '+group)
        queue.append(choices[0])
cache=BASE/'packages';cache.mkdir(exist_ok=True)
def fetch(item):
    path=cache/Path(item['Filename']).name
    download(item['Repository']+'/'+item['Filename'],path,item['SHA256'])
    return path
print('Downloading verified Debian packages:',len(selected),flush=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
    list(pool.map(fetch,selected.values()))
root=BASE/mode;root.mkdir(exist_ok=True)
for name,item in sorted(selected.items()):
    path=cache/Path(item['Filename']).name
    members=subprocess.check_output(['ar','t',str(path)],text=True).splitlines()
    member=next(m for m in members if m.startswith('data.tar'))
    with subprocess.Popen(['ar','p',str(path),member],stdout=subprocess.PIPE) as archive:
        subprocess.run(['bsdtar','--no-same-owner','-xf','-','-C',str(root)],stdin=archive.stdout,check=True)
        archive.stdout.close()
        if archive.wait():raise RuntimeError('ar failed')
(BASE/(mode+'.json')).write_text(json.dumps(list(selected.values()),indent=2)+'\n')

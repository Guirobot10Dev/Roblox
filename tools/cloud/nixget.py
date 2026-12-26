# Downloads prebuilt tools from the public Nix binary cache, checking every archive hash.
# For machines where GitHub releases are blocked. Usage: python nixget.py <temp folder> <store path>...
import zstandard,io,subprocess,sys,os,hashlib,struct
C="https://cache.nixos.org/"; A="0123456789abcdfghijklmnpqrsvwxyz"
def b32(d):
    n=(len(d)*8-1)//5+1;o=""
    for i in range(n-1,-1,-1):
        b=i*5;j=b//8;k=b%8
        c=(d[j]>>k)|((d[j+1]<<(8-k)) if j+1<len(d) else 0);o+=A[c&31]
    return o
def curl(u,o=None):
    r=subprocess.run(["curl","-sfL","--retry","3",u]+(["-o",o] if o else []),capture_output=True)
    if r.returncode: raise SystemExit("fail "+u)
    return r.stdout
def info(h):
    return dict(l.split(": ",1) for l in curl(C+h+".narinfo").decode().splitlines() if ": " in l)
def unpack(b,dst):
    p=0
    def s():
        nonlocal p
        n=struct.unpack_from("<Q",b,p)[0];p+=8;v=b[p:p+n];p+=(n+7)//8*8;return v
    assert s()==b"nix-archive-1"
    def node(path):
        assert s()==b"(" and s()==b"type";t=s()
        if t==b"symlink": assert s()==b"target";os.symlink(s().decode(),path);assert s()==b")"
        elif t==b"regular":
            x=False;k=s()
            if k==b"executable": s();x=True;k=s()
            d=b""
            if k==b"contents": d=s();k=s()
            open(path,"wb").write(d);os.chmod(path,0o755 if x else 0o644);assert k==b")"
        else:
            os.mkdir(path)
            while s()==b"entry":
                assert s()==b"(" and s()==b"name";n=s().decode();assert "/" not in n and n not in("..",".")
                assert s()==b"node";node(path+"/"+n);assert s()==b")"
    node(dst)
seen=set()
def get(base,root=False):
    if base in seen: return
    seen.add(base);d="/nix/store/"+base
    i=info(base[:32])
    if root: print(base,i.get("System"),i.get("Deriver"))
    for r in i.get("References","").split():
        if r!=base: get(r)
    if os.path.lexists(d): return
    f=sys.argv[1]+"/x.nar";curl(C+i["URL"],f)
    raw=subprocess.run(["xz","-dc",f],capture_output=True,check=True).stdout if i["Compression"]=="xz" else zstandard.ZstdDecompressor().stream_reader(open(f,"rb")).read()
    assert "sha256:"+b32(hashlib.sha256(raw).digest())==i["NarHash"],base
    unpack(raw,d)
os.makedirs("/nix/store",exist_ok=True)
import re
for b in sys.argv[2:]: get(b,True)

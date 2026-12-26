"""Puts the Linux build into a .tar.gz with the right to run set on what has to run, which Windows itself can't keep."""
import gzip, os, sys, tarfile
v = sys.argv[1]; root = f'DeadHook-{v}'; out = f'build/DeadHook-Linux-{v}.tar.gz'
files = [('build/linux/DeadHook.x86_64', 'DeadHook.x86_64', 0o755), ('installer/linux/play.sh', 'play.sh', 0o755), ('installer/linux/add-to-menu.sh', 'add-to-menu.sh', 0o755), ('installer/linux/README.txt', 'README.txt', 0o644),
         ('assets/icon.png', 'icon.png', 0o644), ('ASSETS.md', 'ASSETS.md', 0o644), ('installer/THIRD-PARTY-NOTICES.txt', 'THIRD-PARTY-NOTICES.txt', 0o644)]
with tarfile.open(out, 'w:gz', compresslevel=6) as t:
    for src, name, mode in files:
        i = t.gettarinfo(src, f'{root}/{name}'); i.mode = mode; i.uid = i.gid = 0; i.uname = i.gname = ''
        if src.endswith(('.sh', '.txt', '.md')):
            import io; b = open(src, 'rb').read().replace(b'\r\n', b'\n'); i.size = len(b); t.addfile(i, io.BytesIO(b))
        else:
            with open(src, 'rb') as f: t.addfile(i, f)
print(out, os.path.getsize(out) // 1048576, 'MB')

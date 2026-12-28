#!/usr/bin/env python3
"""Signe un .app en ad hoc (SHA-256) sans outils Apple : l'équivalent de `codesign -s -` pour un build Linux.
Godot sous Linux ne produit qu'une signature SHA-1, que macOS récent déclare « endommagée ».
Usage : sign_adhoc.py Hexagone.app          (garde la seule partie arm64 du binaire)"""
import hashlib, pathlib, plistlib, struct, sys

PAGE = 4096
app = pathlib.Path(sys.argv[1])
contents = app / "Contents"
info = (contents / "Info.plist").read_bytes()
meta = plistlib.loads(info)
exe = contents / "MacOS" / meta["CFBundleExecutable"]

# --- Sceau des ressources -------------------------------------------------------------------------
sealed1, sealed2 = {}, {}
for f in sorted(contents.rglob("*")):
    rel = f.relative_to(contents).as_posix()
    if not f.is_file() or rel in ("Info.plist", "PkgInfo") or rel.startswith("_CodeSignature/") or f == exe:
        continue
    # HFS+/APFS changent la forme Unicode des accents : le sceau ne correspondrait plus.
    assert rel.isascii(), f"nom non ASCII dans l'application : {rel}"
    data = f.read_bytes()
    sealed1[rel] = hashlib.sha1(data).digest()
    sealed2[rel] = {"hash2": hashlib.sha256(data).digest()}
# Règles exactes de codesign : macOS refuse une enveloppe aux règles d'omission personnalisées.
W = lambda w, **k: {**k, "weight": float(w)}
lproj = {"^Resources/.*\\.lproj/": W(1000, optional=True), "^Resources/.*\\.lproj/locversion.plist$": W(1100, omit=True),
    "^Resources/Base\\.lproj/": W(1010)}
resources = plistlib.dumps({
    "files": sealed1, "files2": sealed2,
    "rules": {"^Resources/": True, "^version.plist$": True, **lproj},
    "rules2": {".*\\.dSYM($|/)": W(11), "^(.*/)?\\.DS_Store$": W(2000, omit=True), "^.*": True,
        "^(Frameworks|SharedFrameworks|PlugIns|Plug-ins|XPCServices|Helpers|MacOS|Library/(Automator|Spotlight|LoginItems))/": W(10, nested=True),
        "^Info\\.plist$": W(20, omit=True), "^PkgInfo$": W(20, omit=True), "^Resources/": W(20), **lproj,
        "^[^/]+$": W(10, nested=True), "^embedded\\.provisionprofile$": W(20), "^version\\.plist$": W(20)},
})
(contents / "_CodeSignature").mkdir(exist_ok=True)
(contents / "_CodeSignature/CodeResources").write_bytes(resources)

# --- Binaire Mach-O -------------------------------------------------------------------------------
m = bytearray(exe.read_bytes())
if m[:4] == b"\xca\xfe\xba\xbe": # binaire universel : on ne garde que la tranche Apple Silicon (moitié moins lourd)
    slices = [struct.unpack(">5I", m[8 + 20 * i:28 + 20 * i]) for i in range(struct.unpack(">I", m[4:8])[0])]
    start, size = next((o, s) for cpu, _, o, s, _ in slices if cpu == 0x0100000C)
    m = m[start:start + size]
magic, cpu = struct.unpack("<II", m[:8])
assert magic == 0xFEEDFACF and cpu == 0x0100000C, "binaire arm64 attendu"
off, sig_cmd, linkedit, text = 32, None, None, None
for _ in range(struct.unpack("<I", m[16:20])[0]):
    cmd, size = struct.unpack("<II", m[off:off + 8])
    if cmd == 0x1D:
        sig_cmd = off
    elif cmd == 0x19:
        name = bytes(m[off + 8:off + 24]).rstrip(b"\0")
        if name == b"__LINKEDIT":
            linkedit = off
        elif name == b"__TEXT":
            text = struct.unpack("<QQ", m[off + 40:off + 56])
    off += size
assert sig_cmd and linkedit and text, "commandes Mach-O manquantes"
limit = struct.unpack("<I", m[sig_cmd + 8:sig_cmd + 12])[0] # la nouvelle signature remplace l'ancienne
del m[limit:]

ident = meta["CFBundleIdentifier"].encode() + b"\0"
requirements = struct.pack(">III", 0xFADE0C01, 12, 0)
cms = struct.pack(">II", 0xFADE0B01, 8)
pages = (limit + PAGE - 1) // PAGE
ident_off, special = 88, 3
hash_off = ident_off + len(ident) + special * 32
cd_len = hash_off + pages * 32
index = 12 + 3 * 8
sig_len = (index + cd_len + len(requirements) + len(cms) + 15) // 16 * 16
struct.pack_into("<I", m, sig_cmd + 12, sig_len)
fileoff = struct.unpack("<Q", m[linkedit + 40:linkedit + 48])[0]
filesize = limit + sig_len - fileoff
struct.pack_into("<Q", m, linkedit + 48, filesize)
struct.pack_into("<Q", m, linkedit + 32, (filesize + 0x3FFF) // 0x4000 * 0x4000)

sha = lambda b: hashlib.sha256(b).digest()
cd = struct.pack(">9I4BI", 0xFADE0C02, cd_len, 0x20400, 0x2, hash_off, ident_off, special, pages, limit, 32, 2, 0, 12, 0)
cd += struct.pack(">IIIQQQQ", 0, 0, 0, 0, text[0], text[1], 1) # scatter, équipe, réservé, limite64, __TEXT, binaire principal
assert len(cd) == ident_off
cd += ident + sha(resources) + sha(requirements) + sha(info)
cd += b"".join(sha(m[i * PAGE:min((i + 1) * PAGE, limit)]) for i in range(pages))
blobs = [(0, cd), (2, requirements), (0x10000, cms)]
head, pos = b"", index
for kind, blob in blobs:
    head += struct.pack(">II", kind, pos)
    pos += len(blob)
sig = struct.pack(">III", 0xFADE0CC0, pos, len(blobs)) + head + b"".join(b for _, b in blobs)
exe.write_bytes(bytes(m) + sig.ljust(sig_len, b"\0"))
print(f"signé ad hoc SHA-256 : {len(sealed2)} ressources, {pages} pages")

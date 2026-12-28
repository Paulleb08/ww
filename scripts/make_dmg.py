#!/usr/bin/env python3
"""Fabrique sous Linux un vrai .dmg compressé (UDIF/UDZO, celui de `hdiutil`) à partir d'un dossier.
xorriso écrit le volume HFS+, fsck.hfsplus répare ses compteurs (sinon macOS le déclare « endommagé »),
puis on ajoute l'enveloppe UDIF. Prérequis : xorriso, hfsprogs.
Usage : make_dmg.py dossier sortie.dmg nom_du_volume"""
import os, plistlib, struct, subprocess, sys, tempfile, uuid, zlib

SECTOR, CHUNK = 512, 512 * 512 # blocs compressés de 256 Kio


def hfs_volume(folder: str, name: str, work: str) -> str:
    iso, vol = os.path.join(work, "image.iso"), os.path.join(work, "volume.hfs")
    subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-input-charset", "utf-8", "-V", name, "-R", "-hfsplus", "-o", iso, folder],
        check=True, env={**os.environ, "LC_ALL": "C.UTF-8"})
    with open(iso, "rb") as f: # table des partitions Apple : on ne garde que la partition HFS+
        for i in range(1, 64):
            f.seek(i * SECTOR)
            e = f.read(SECTOR)
            if e[:2] == b"PM" and e[48:80].rstrip(b"\0") == b"Apple_HFS":
                start, count = struct.unpack(">II", e[8:16])
                break
        else:
            sys.exit("partition HFS+ introuvable")
        f.seek(start * SECTOR)
        with open(vol, "wb") as out:
            left = count * SECTOR
            while left:
                b = f.read(min(left, 1 << 22))
                if not b:
                    sys.exit("image xorriso tronquée")
                out.write(b)
                left -= len(b)
    for _ in range(2): # la première passe recrée l'en-tête de secours, la seconde répare la table des blocs
        subprocess.run(["fsck.hfsplus", "-fy", vol], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    with open(vol, "r+b") as f: # fsck allonge le fichier : retour à la taille déclarée, en-tête de secours à 1 Kio de la fin
        f.seek(1024)
        header = f.read(SECTOR)
        size = struct.unpack(">I", header[40:44])[0] * struct.unpack(">I", header[44:48])[0]
        f.truncate(size)
        f.seek(size - 1024)
        f.write(header)
    subprocess.run(["fsck.hfsplus", "-fn", vol], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) # contrôle final
    return vol


def checksum(crc: int) -> bytes:
    return struct.pack(">III", 2, 32, crc) + bytes(124) # type 2 = CRC-32


def udif(volume: str, out: str) -> None:
    chunks, pos, raw_crc, data_crc, sector = [], 0, 0, 0, 0
    with open(volume, "rb") as src, open(out, "wb") as dst:
        while b := src.read(CHUNK):
            assert len(b) % SECTOR == 0
            raw_crc = zlib.crc32(b, raw_crc)
            n = len(b) // SECTOR
            if b.count(0) == len(b):
                chunks.append((2, sector, n, pos, 0)) # zéros : rien à stocker
            else:
                z = zlib.compress(b, 9)
                kind = 0x80000005 if len(z) < len(b) else 1 # zlib, ou brut si incompressible
                z = z if kind != 1 else b
                chunks.append((kind, sector, n, pos, len(z)))
                dst.write(z)
                data_crc = zlib.crc32(z, data_crc)
                pos += len(z)
            sector += n
        chunks.append((0xFFFFFFFF, sector, 0, pos, 0))
        mish = b"mish" + struct.pack(">IQQQII", 1, 0, sector, 0, CHUNK // SECTOR + 8, 0xFFFFFFFE) + bytes(24) + checksum(raw_crc)
        mish += struct.pack(">I", len(chunks)) + b"".join(struct.pack(">IIQQQQ", k, 0, s, n, o, l) for k, s, n, o, l in chunks)
        title = "whole disk (Apple_HFS : 0)"
        plist = plistlib.dumps({"resource-fork": {"blkx": [{"Attributes": "0x0050", "CFName": title, "Data": mish, "ID": "0", "Name": title}]}})
        dst.write(plist)
        koly = b"koly" + struct.pack(">IIIQQQQQII", 4, 512, 1, 0, 0, pos, 0, 0, 1, 1) + uuid.uuid4().bytes + checksum(data_crc)
        koly += struct.pack(">QQ", pos, len(plist)) + bytes(120) + checksum(zlib.crc32(struct.pack(">I", raw_crc)))
        koly += struct.pack(">IQIII", 1, sector, 0, 0, 0)
        assert len(koly) == 512
        dst.write(koly)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=os.path.dirname(os.path.abspath(sys.argv[2]))) as work:
        udif(hfs_volume(sys.argv[1], sys.argv[3], work), sys.argv[2])

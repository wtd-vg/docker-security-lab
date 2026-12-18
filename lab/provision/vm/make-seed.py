#!/usr/bin/env python3
"""
Build a NoCloud cloud-init seed ISO (volume label CIDATA) from user-data +
meta-data. Pure Python (pycdlib) — no mkisofs/genisoimage/WSL needed.

    python make-seed.py <user-data> <meta-data> <out.iso>

The ISO carries the files under Rock Ridge + Joliet so their real lowercase
names (user-data / meta-data) survive for cloud-init's NoCloud datasource.
"""
import io
import sys
import pycdlib


def main():
    if len(sys.argv) != 4:
        print(__doc__); return 2
    ud, md, out = sys.argv[1], sys.argv[2], sys.argv[3]
    iso = pycdlib.PyCdlib()
    iso.new(interchange_level=3, joliet=3, rock_ridge="1.09", vol_ident="CIDATA")
    for src, iso_name, real in ((ud, "/USERDATA.;1", "user-data"),
                                (md, "/METADATA.;1", "meta-data")):
        data = open(src, "rb").read()
        iso.add_fp(io.BytesIO(data), len(data), iso_name,
                   rr_name=real, joliet_path="/" + real)
    iso.write(out)
    iso.close()
    print(f"wrote {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

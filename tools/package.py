"""Run from the repository root after committing runtime changes."""
import argparse
import re
import subprocess
import tarfile
import zipfile
import io
import zlib
from pathlib import Path

def git(*args):
    return subprocess.check_output(["git", *args])

args = argparse.ArgumentParser()
args.add_argument("--refresh", action="store_true", help="pin installer to committed runtime")
args.add_argument("--out", type=Path, help="produce a plain tar and source zip")
opts = args.parse_args()
paths = ["main.lua", "config.lua", "version.lua", "LICENSE"]
paths += sorted(git("ls-files", "src", "lib", "bin").decode().splitlines())
installer = Path("install.lua")
source = installer.read_text(encoding="utf8")
revision = (git("rev-parse", "HEAD").decode().strip() if opts.refresh
            else re.search(r'local revision = "([0-9a-f]{40})"', source)[1])
rows = []
for p in paths:
    data = git("show", revision + ":" + p)
    if data != Path(p).read_bytes().replace(b"\r\n", b"\n"):
        raise SystemExit(f"{p} differs from {revision}. Commit the runtime and refresh the installer.")
    rows.append(f'  {{"{p}", {len(data)}, {zlib.adler32(data)}}},')
release = f'-- BEGIN RELEASE\nlocal revision = "{revision}"\nlocal files = {{\n' + "\n".join(rows) + "\n}\n-- END RELEASE"
updated = re.sub(r"-- BEGIN RELEASE.*?-- END RELEASE", release, source, flags=re.S)
if opts.refresh:
    installer.write_text(updated, encoding="utf8", newline="\n")
elif updated != source:
    raise SystemExit("Stale installer manifest")
if opts.out:
    opts.out.mkdir(parents=True, exist_ok=True)
    tar = opts.out / "TeleposerControl-local.tar"
    entries = paths + ["install.lua", "README.md", "LOCAL-UPDATE.md", "docs/station-north-underfloor.svg",
                       "docs/clearance.svg", "docs/touch-interface-123.png"]
    with tarfile.open(tar, "w", format=tarfile.USTAR_FORMAT) as archive:
        for path in entries:
            data = Path(path).read_bytes()
            if not path.endswith(".png"):
                data = data.replace(b"\r\n", b"\n")
            entry = tarfile.TarInfo(path)
            entry.size = len(data)
            archive.addfile(entry, io.BytesIO(data))
    with tarfile.open(tar) as archive:
        assert set(archive.getnames()) == set(entries)
    with zipfile.ZipFile(opts.out / "GTNH-OC-Teleposer-Control-local.zip", "w", zipfile.ZIP_DEFLATED) as archive:
        for path in git("ls-files").decode().splitlines():
            archive.writestr("GTNH-OC-Teleposer-Control/" + path, git("show", "HEAD:" + path))
        assert archive.testzip() is None
print("Verified", len(paths), "runtime files at", revision)

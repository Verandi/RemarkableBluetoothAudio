#!/usr/bin/env python3
"""Install RemarkableBluetoothAudio on a reMarkable over SSH.

    python3 install.py                 asks for the address
    python3 install.py 192.168.1.50    installs
    python3 install.py --check ...     only checks what the tablet has
    python3 install.py --uninstall ... removes it

Needs Python 3.8 or later, an internet connection and the "ssh" command
(included in macOS, Linux and Windows 10 or later). The audio programs are
downloaded from Debian and checked before use. The password is asked by ssh
itself, once: this script never sees it. Nothing is changed if the tablet
lacks something it needs.
"""
import argparse
import array
import hashlib
import io
import math
import re
import shutil
import subprocess
import sys
import tarfile
import urllib.request
import wave
from pathlib import Path

HERE = Path(__file__).resolve().parent
PAYLOAD, CACHE = HERE / "payload", HERE / "cache"
USB = "10.11.99.1"
LIBDIR = "usr/lib/aarch64-linux-gnu/"
PAGE = "https://github.com/rmitchellscott/xovi-bluetoothsettings/releases/download/v0.2.1/"
PAGE_FILES = {
    "bluetoothSettings.qmd": "dc08c045cf9699516d42a6057b42b763adad6029f6ce4ee4906727fede329595",
    "bluetooth.rcc": "aa2af56e9416528d9a5ec93e9250d813c06f943c48e3ca2f1ce2d9f15b3f357c",
}


def fetch(urls, sha256):
    """Download a file, or take it from the cache. Its SHA-256 must match."""
    CACHE.mkdir(exist_ok=True)
    saved = CACHE / sha256
    if saved.is_file() and hashlib.sha256(saved.read_bytes()).hexdigest() == sha256:
        return saved.read_bytes()
    problem = ""
    for url in urls:
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "RemarkableBluetoothAudio"}), timeout=60) as r:
                data = r.read()
        except OSError as e:
            problem = f"{url}: {e}"
            continue
        if hashlib.sha256(data).hexdigest() == sha256:
            saved.write_bytes(data)
            return data
        problem = f"{url}: the file is not the expected one"
    sys.exit(f"Download failed. {problem}\nNothing was changed.")


def unpack(deb):
    """The files in a .deb package, by path; links are followed."""
    pos = 8
    while pos < len(deb):
        name, size = deb[pos:pos + 16].decode().strip().rstrip("/"), int(deb[pos + 48:pos + 58])
        if name.startswith("data.tar"):
            files, links = {}, {}
            with tarfile.open(fileobj=io.BytesIO(deb[pos + 60:pos + 60 + size])) as tar:
                for m in tar:
                    path = m.name[2:] if m.name.startswith("./") else m.name
                    if m.isfile():
                        files[path] = tar.extractfile(m).read()
                    elif m.issym():
                        links[path] = path.rsplit("/", 1)[0] + "/" + m.linkname
            for path, target in links.items():
                for _ in range(5):
                    if target in files:
                        files[path] = files[target]
                        break
                    target = links.get(target, "")
            return files
        pos += 60 + size + size % 2
    raise ValueError("not a Debian package")


def programs():
    """Programs and libraries from Debian, as {path on the tablet: content}."""
    out = {}
    lines = [x.split() for x in (PAYLOAD / "packages.txt").read_text().splitlines() if x and x[0] != "#"]
    for n, (url, sha256, sha1, *wanted) in enumerate(lines, 1):
        print(f"\rDownloading the audio programs from Debian: {n}/{len(lines)}", end="", flush=True)
        files = unpack(fetch([url, f"https://snapshot.debian.org/file/{sha1}"], sha256))
        for want in wanted:
            kind, name = want.split("/", 1)
            if kind == "alsa":
                for path, data in files.items():
                    if re.match(r"usr/share/alsa/(alsa\.conf|(pcm|ctl)/[^/]+)$", path):
                        out["app/alsa/" + path[len("usr/share/alsa/"):]] = data
                continue
            place = {"bin": "usr/bin/", "lib": LIBDIR, "plugins": LIBDIR + "alsa-lib/"}[kind]
            out[f"app/{want}"] = files[place + name]
    print()
    return out


def test_sound():
    """A short arpeggio, 24 kHz mono."""
    rate, samples = 24000, array.array("h")
    for note in (523, 659, 784, 1047, 784, 659, 523):
        for i in range(int(rate * .45)):
            samples.append(int(9000 * min(1, i / 200) * math.exp(-3 * i / rate) * math.sin(2 * math.pi * note * i / rate)))
    if sys.byteorder == "big":
        samples.byteswap()
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(samples.tobytes())
    return out.getvalue()


def hashes(qmd):
    """The names of the interface that an extension relies on, one per line."""
    found = re.findall(r"~&[\"'`]?(\d+)|\[\[(\d+)\]\]", qmd.decode())
    return "".join(f"{int(a or b):016x}\n" for a, b in sorted(set(found)))


def package(action):
    """The files for the tablet, as a tar.gz in memory."""
    files = {}
    for path in [PAYLOAD / "install.sh", PAYLOAD / "bluetoothAudio.qmd", *sorted((PAYLOAD / "app").iterdir())]:
        if not path.is_file():
            sys.exit("Some files are missing: download the whole repository, not only install.py.")
        # git on Windows may change line endings
        files[path.relative_to(PAYLOAD).as_posix()] = path.read_bytes().replace(b"\r\n", b"\n")
    if action != "uninstall":
        for name, sha256 in PAGE_FILES.items():
            files["page/" + name] = fetch([PAGE + name], sha256)
        for name in ("bluetoothAudio.qmd", "page/bluetoothSettings.qmd"):
            files[name + ".names"] = hashes(files[name]).encode()
    if action == "install":
        files.update(programs())
        files["app/test.wav"] = test_sound()
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w:gz") as tar:
        for name, data in files.items():
            info = tarfile.TarInfo(name)
            info.size = len(data)
            info.mode = 0o755 if name.startswith("app/bin/") or name in ("app/btaudio", "install.sh") else 0o644
            tar.addfile(info, io.BytesIO(data))
    return out.getvalue()


def main():
    ap = argparse.ArgumentParser(description="Install RemarkableBluetoothAudio on a reMarkable over SSH.")
    ap.add_argument("address", nargs="?", help=f"address of the tablet ({USB} over USB)")
    group = ap.add_mutually_exclusive_group()
    group.add_argument("--check", action="store_true", help="only check what the tablet has")
    group.add_argument("--uninstall", action="store_true", help="remove RemarkableBluetoothAudio")
    group.add_argument("--build", metavar="FILE", help="only write the package for the tablet to FILE (.tar.gz)")
    args = ap.parse_args()

    if args.build:
        Path(args.build).write_bytes(package("install"))
        return
    if not shutil.which("ssh"):
        sys.exit('The "ssh" command was not found. Install OpenSSH and try again.')
    address = args.address
    if not address:
        print("The address and the password are on the tablet, in Settings > Help > Copyrights and licenses.")
        address = input(f"Tablet address [{USB}]: ").strip() or USB
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9.:_-]*", address):
        sys.exit("This is not a valid address.")

    action = "check" if args.check else "uninstall" if args.uninstall else "install"
    data = package(action)
    remote = ("d=$(mktemp -d /home/root/.remarkable-bluetooth-audio.XXXXXX) || exit 1; "
              "trap 'rm -rf \"$d\"' EXIT; "
              f"tar -xzf - -C \"$d\" && bash \"$d/install.sh\" {action} < /dev/null")
    print(f"Connecting to {address}. Type the tablet's password if asked.", flush=True)
    try:
        code = subprocess.run(["ssh", "-T", "-o", "StrictHostKeyChecking=accept-new", "-o", "ConnectTimeout=15",
                               "-o", "ServerAliveInterval=15", "-l", "root", address, remote], input=data).returncode
    except KeyboardInterrupt:
        sys.exit("\nStopped.")
    if code == 255:
        print("\nCould not connect. Check that the tablet is awake, the address and the password.\n"
              "If ssh says that the host key has changed, which happens after a tablet update, run:\n"
              f"    ssh-keygen -R {address}")
    sys.exit(code)


if __name__ == "__main__":
    main()

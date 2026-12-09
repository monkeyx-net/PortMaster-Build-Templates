#!/usr/bin/env python3
"""ERROR-level rules taken from pmcheck (https://github.com/PortsMaster/pmcheck), the checker
PortMaster-New reviewers run, for the launcher scripts, .gptk/.ini control files, bundled
archives and the game licence. check_port.sh runs it; nothing here executes port code.

Usage: check_port_rules.py <root> <port> <port_rules.json>
Prints one finding per line: "E<TAB>message" (error), "W<TAB>message" (warning) or "N<TAB>message" (note).
"""
import json
import re
import shutil
import subprocess
import sys
import tarfile
from pathlib import Path

root, port, rules_file = Path(sys.argv[1]).resolve(), sys.argv[2], sys.argv[3]
gamedir = root / port
rules = json.loads(Path(rules_file).read_text())


def out(sev, msg):
    print(f"{sev}\t{msg}")


def read(p):
    return p.read_bytes().decode("utf-8", "replace").replace("\r\n", "\n")


scripts = sorted(root.glob("*.sh"))
all_text = "\n".join(read(s) for s in scripts)


def resolve(path, assigns, cwd):
    """A script path ($GAMEDIR/x, /$directory/ports/<port>/x, $VAR from a plain assignment, or relative
    to cwd, the folder the script cd's into) as a file in the port, or None."""
    for _ in range(3):
        path = re.sub(r"\$\{?(\w+)\}?", lambda v: assigns.get(v.group(1), v.group(0)) if v.group(1) not in ("GAMEDIR", "directory") else v.group(0), path)
    path = re.sub(r"^/?\$\{?directory\}?/ports/", str(root) + "/", path)
    path = re.sub(r"\$\{?GAMEDIR\}?", str(gamedir), path)
    if "$" in path or "~" in path or (not path.startswith("/") and cwd is None):
        return None
    return Path(path) if path.startswith("/") else cwd / path


# ---------------------------------------------------------------- launcher scripts
# PortMaster's own folder (pmcheck sh.controlfolder-write): a folder a port makes at
# $XDG_DATA_HOME/PortMaster is picked by every other port's header, which then fails.
PM_DIR = (r"(\$\{?controlfolder\}?|\$\{?XDG_DATA_HOME\}?/PortMaster|(\$\{?HOME\}?|~|/root|/home/\w+)/\.local/share/PortMaster"
          r"|/roms/ports/PortMaster|/opt/(system/Tools|tools)/PortMaster|/mnt/\w+/MUOS/PortMaster)\b")
PM_WRITERS = re.compile(r"(?:^|[;&|(]\s*|\bsudo\s+|\$ESUDO\s+|\bthen\s+|\bdo\s+)(mkdir|touch|ln|install|tee|rsync|rm)\b([^;&|]*)")
PM_COPIERS = re.compile(r"(?:^|[;&|(]\s*|\bsudo\s+|\$ESUDO\s+|\bthen\s+|\bdo\s+)(cp|mv)\b([^;&|]*)")


def controlfolder_writes(code):
    hits = []
    for n, l in code:
        hit = any(re.search(PM_DIR, m.group(2)) for m in PM_WRITERS.finditer(l))
        for m in PM_COPIERS.finditer(l):
            args = [a for a in m.group(2).split() if not a.startswith("-")]
            hit |= bool(args and re.search(PM_DIR, args[-1]))   # the destination; reading from it is fine
        hit |= bool(re.search(r"(?<![&\d])\d?>>?\s*\"?" + PM_DIR, l))
        hit |= bool(re.search(r"\b(unzip\s[^;&|]*-d|tar\s[^;&|]*-C)\s*\"?" + PM_DIR, l))
        if hit:
            hits.append(n)
    return hits


for s in scripts:
    name = s.name
    text = read(s)
    lines = text.splitlines()
    # a short wrapper that runs another launcher of the port: the header and gptokeyb live there
    others = [o.name for o in scripts if o != s]
    real = [l for l in lines[1:] if l.strip() and not l.strip().startswith("#")]
    if others and len(real) <= 8 and any(o in l and re.search(r"\bexec\b|^\s*\"?\$", l) for o in others for l in real):
        continue
    if not lines or not lines[0].startswith("#!/bin/bash"):
        env_bash = bool(lines) and re.match(r"#!\s*/usr/bin/env\s+bash\b", lines[0])
        out("W" if env_bash else "E", f"{name}: the first line must be #!/bin/bash")
    for n, line in enumerate(lines[1:], 2):
        st = line.strip()
        if not st or st.startswith("# PORTMASTER:"):
            continue
        if not st.startswith("XDG_DATA_HOME="):
            out("W" if st.startswith("#") else "E", f"{name}:{n}: nothing may come before the PortMaster header (XDG_DATA_HOME=... / controlfolder block)")
        break
    code = [(n, l) for n, l in enumerate(lines, 1) if not l.strip().startswith("#")]
    body = "\n".join(l for _, l in code)
    assigns = dict(re.findall(r"^\s*(?:export\s+|local\s+)?(\w+)=\"?([^\"\s;$]+)\"?\s*$", body, re.M))

    def grep(rx):
        return [(n, l) for n, l in code if re.search(rx, l)]

    # GAMEDIR must be the port folder: PortMaster installs the zip as it is
    for n, l in grep(r"^\s*(export\s+)?GAMEDIR=.*?/ports/"):
        m = re.search(r"/ports/([^/\"'\s]+)", l)
        if m and "$" not in m.group(1) and m.group(1) != port:
            out("E", f"{name}:{n}: GAMEDIR points to ports/{m.group(1)}/, but the port folder is {port}/")
        break
    cf = controlfolder_writes(code)
    if cf:
        out("E", f"{name}:{cf[0]}: writes inside PortMaster's own folder; a folder made at $XDG_DATA_HOME/PortMaster breaks every other port. Write only below $GAMEDIR")
    for n, _ in grep(r"^\s*export\s+LD_PRELOAD="):
        out("E", f"{name}:{n}: export LD_PRELOAD leaks into gptokeyb; set it as a prefix on the game command only")
    if re.search(r"libgl_default\.txt", body) and not re.search(r"libgl_\$\{?CFW_NAME\}?\.txt", body):
        out("E", f"{name}:{grep(r'libgl_default.txt')[0][0]}: source libgl_${{CFW_NAME}}.txt with a libgl_default.txt fallback, never libgl_default.txt alone")
    for n, l in grep(r"\btar\s+-?[a-zA-Z]*z[a-zA-Z]*f?\b|\btar\b.*\s-z\b"):
        if not re.search(r"\btar\s+(c|-c)", l):
            out("E", f"{name}:{n}: tar -z is unsupported on some BusyBox builds: gunzip -c \"$ARCHIVE\" | tar --no-same-owner -xf -")
    hits = grep(r"(^|\s|export\s+)HOME=|(^|\s|export\s+)XDG_CONFIG_HOME=")

    def fallback(n):   # else-branch for a PortMaster without bind_directories
        i = next(k for k, (m, _) in enumerate(code) if m == n)
        before = [x for _, x in code[max(0, i - 4):i]]
        return any(re.search(r"(type|command\s+-v|declare\s+-F)\s+bind_directories", x) for x in before) and any(re.match(r"\s*else\b", x) for x in before)
    hits = [n for n, _ in hits if not fallback(n)]
    if hits:
        more = f" (also lines {', '.join(map(str, hits[1:]))})" if len(hits) > 1 else ""
        out("E", f"{name}:{hits[0]}: don't redirect HOME/XDG_CONFIG_HOME (the PulseAudio symlink fails on FAT); use bind_directories{more}")
    for n, _ in grep(r"\bpm_(message|show_error)\s+--"):
        out("E", f"{name}:{n}: pm_message/pm_show_error take the message first, options after")
    for n, _ in grep(r"portmsg\.\$\{?DEVICE_ARCH|\./portmsg"):
        out("E", f"{name}:{n}: don't call portmsg directly; use pm_message/pm_show_error")
    shim = re.search(r"SDL3SHIM_SDL2_(VIDEO|AUDIO)DRIVER=", body)
    for n, l in grep(r"\bSDL_(VIDEO|AUDIO)DRIVER="):
        if re.match(r"\s*(echo|printf)\b", l) or shim or re.search(r"DRIVER=\"?\$\{SDL_(VIDEO|AUDIO)DRIVER:-", l):
            continue   # logging it, the SDL3 shim pattern, or a default the CFW can override
        if "sdl2" in l.lower() and "SDL3SHIM" in body:
            continue
        out("E", f"{name}:{n}: never force SDL_VIDEODRIVER/SDL_AUDIODRIVER; the CFW selects the backend")
    # pmcheck's template WARNs (sh.controlfolder, sh.control, sh.mod, sh.gamedir, sh.platform-helper);
    # get_controls and pm_finish are checked in check_port.sh
    for need, msg in (
        (r"controlfolder=\"?/opt/system/Tools/PortMaster", "the standard controlfolder detection block is missing"),
        (r"source\s+\"?\$\{?controlfolder\}?/control\.txt", "control.txt is not sourced"),
        (r"mod_\$\{?CFW_NAME\}?\.txt", "mod_${CFW_NAME}.txt is not sourced"),
        (r"^\s*(export\s+)?GAMEDIR=", f"GAMEDIR is not set: GAMEDIR=/$directory/ports/{port}"),
        (r"\bpm_platform_helper\b", "pm_platform_helper is not called before the game starts: pm_platform_helper \"$GAMEDIR/$GAMEBINARY.${DEVICE_ARCH}\""),
    ):
        if not re.search(need, body, re.M):
            if "control.txt is" in msg and "control.txt" in body and re.search(r"^\s*(source|\.)\s+\"?\$\{?\w+\}?\"?\s*$", body, re.M):
                continue   # found by a search loop, sourced through a variable
            out("W", f"{name}: {msg}")
    if not re.search(r"gptokeyb", body, re.I):
        out("E", f"{name}: no gptokeyb is started, so there is no hotkey exit: $GPTOKEYB2 \"$BINARY\" & (or $GPTOKEYB)")
    cd_gamedir = re.search(r"^\s*cd\s+\"?\$\{?GAMEDIR\}?/?\"?\s*(;|&&|\|\||$)", body, re.M)
    for n, l in code:
        m = re.search(r"GPTOKEYB2?\}?\"?\s.*?\s-c\s+(\"[^\"]+\"|'[^']+'|\S+)", l)
        if not m:
            continue
        arg = m.group(1).strip("\"'")
        target = resolve(arg, assigns, gamedir if cd_gamedir else None)
        base = arg.rsplit("/", 1)[-1]
        made = any(base in x for k, x in code if k != n)   # copied, generated or chosen elsewhere
        if target is not None and not made and not target.exists():
            out("E", f"{name}:{n}: gptokeyb is started with -c {arg}, but the port has no such file, so no button is mapped")
    if not shutil.which("shellcheck"):   # shellcheck -S error (check_port.sh) covers syntax errors
        r = subprocess.run(["bash", "-n", "/dev/stdin"], input=text, capture_output=True, text=True, timeout=30)
        for m in re.finditer(r"line (\d+): (.+)", r.stderr):
            out("E", f"{name}:{m.group(1)}: bash: {m.group(2)}")

# ---------------------------------------------------------------- .gptk / .ini key names
# an unknown key name leaves the button dead
G1_KEYS = {k.lower() for k in rules["gptk_keys"]}
G1_BUTTONS, NUMERIC = set(rules["gptk_buttons"]), set(rules["gptk_numeric"])
G2_KEYS = set(rules["gptokeyb2_keys"])
G2_KEYS_CI = {k.lower() for k in G2_KEYS}
G2_SPECIAL, G2_BUTTONS = set(rules["gptokeyb2_special"]), set(rules["gptokeyb2_buttons"])
EMPTY, EXTRA = '\\"', {"add_alt", "add_ctrl", "add_shift", "repeat"}
HK = {"a", "b", "x", "y", "l1", "l2", "r1", "r2"}
code_all = "\n".join(l for l in all_text.splitlines() if not l.strip().startswith("#"))
c_lines = [l for l in code_all.splitlines() if re.search(r"gptokeyb", l, re.I) and re.search(r"\s-c\b", l)]


def g2_ok(v):
    return v in G2_KEYS or v.lower() in G2_KEYS_CI or v in G2_SPECIAL or re.match(r"mouse_(movement|absolute)_", v)


def check_ini(text, rel):
    sect = None
    for n, line in enumerate(text.splitlines(), 1):
        s = line.strip()
        if not s or s[0] in "#;":
            continue
        if s.startswith("["):
            sect = s.lower()
            continue
        if "=" not in s or sect is None or sect.startswith("[config"):
            continue
        s = re.sub(r"\s[;#].*$", "", s)
        k, v = (x.strip() for x in s.split("=", 1))
        if k.lower() not in G2_BUTTONS or not v:
            continue
        prev = None
        for q, w in re.findall(r'"((?:[^"\\]|\\.)*)"|(\S+)', v):
            t = q or w
            if not t or t == EMPTY:
                continue
            if prev not in ("push_state", "set_state", "hold_state") and not g2_ok(t):
                out("E", f"{rel}:{n}: unknown key \"{t}\" for {k} (gptokeyb2 ignores it, the button is dead)")
            prev = t


def check_gptk(text, rel, g2):
    for n, line in enumerate(text.splitlines(), 1):
        s = line.strip()
        if not s or s.startswith("#") or "=" not in s:
            continue
        if g2:
            s = re.sub(r"\s[;#].*$", "", s)
        k, v = (x.strip() for x in s.split("=", 1))
        v = re.split(r"\s+#", v, maxsplit=1)[0].strip()
        if g2 and v != EMPTY and len(v) >= 2 and v[0] == v[-1] and v[0] in "\"'":
            v = v[1:-1]
        if not re.fullmatch(r"\S+", k) or not v:
            continue
        v = v.split()[0]
        if len(v) >= 2 and re.fullmatch(r'["\\/]+', v):
            continue   # "no key" spellings
        if k == "deadzone_mode" or k in NUMERIC or k not in G1_BUTTONS or v == EMPTY or v in EXTRA:
            continue
        if v == "mouse_slow" and k in HK:
            continue
        if re.fullmatch(r"mouse_movement_(up|down|left|right)", v) and (k.endswith(("_up", "_down", "_left", "_right")) or k in ("up", "down", "left", "right")):
            continue
        if g2:
            if not g2_ok(v):
                out("E", f"{rel}:{n}: unknown key \"{v}\" for {k} (gptokeyb2 ignores it, the button is dead)")
        elif v.lower() not in G1_KEYS:
            if len(v) > 2 and v[0] == v[-1] == '"' and v[1:-1].lower() in G1_KEYS:
                out("E", f"{rel}:{n}: {k} = {v}: classic gptokeyb keeps the quotes as part of the key name, so the button is dead; use {v[1:-1]}")
            else:
                why = f"; mouse_slow only works on {', '.join(sorted(HK))} (as the hotkey modifier)" if v == "mouse_slow" else ""
                out("E", f"{rel}:{n}: unknown key \"{v}\" for {k} (classic gptokeyb maps it to nothing, the button is dead{why})")


def passed_to_gptokeyb(fname):
    """Is this control file given to gptokeyb with -c (by name, via a variable, or a path that can't be resolved)?"""
    if not c_lines:
        return False
    if any(fname in l for l in c_lines):
        return True
    holders = {m.group(1) for m in re.finditer(r"^\s*(?:export\s+|local\s+)?(\w+)=.*" + re.escape(fname), code_all, re.M)}
    if any(re.search(r"\$\{?" + v + r"\b", l) for v in holders for l in c_lines):
        return True
    return fname not in code_all


def by_g2(fname):
    stem = re.escape(fname.rsplit(".", 1)[0])
    for l in code_all.splitlines():
        if re.search(r"\s-c\s", l) and (fname in l or re.search(r"\$\{?BINARY\}?\.gptk", l) or re.search(stem, l)):
            return bool(re.search(r"GPTOKEYB2", l))
    return False


if gamedir.is_dir():
    for p in sorted(gamedir.glob("*.ini")):
        t = read(p)
        if "[controls" in t and passed_to_gptokeyb(p.name):
            check_ini(t, p.relative_to(root))
    for p in sorted(gamedir.rglob("*.gptk")):
        if not passed_to_gptokeyb(p.name):
            continue
        t = read(p)
        if "[controls" in t:
            check_ini(t, p.relative_to(root))
        else:
            check_gptk(t, p.relative_to(root), by_g2(p.name))

# ---------------------------------------------------------------- archives
# entries that keep a real owner fail to extract on CFWs that run unprivileged
for p in sorted(gamedir.rglob("*")) if gamedir.is_dir() else []:
    if not p.is_file() or not re.search(r"\.(tar\.gz|tgz|tar\.xz|tar)$", p.name) or re.search(r"\.part\.\d+$", p.name):
        continue
    rel = p.relative_to(root)
    if p.read_bytes()[:40].startswith(b"version https://git-lfs"):
        out("N", f"{rel} is a Git LFS pointer, ownership not checked")
        continue
    try:
        with tarfile.open(p, "r|*") as tf:
            bad = next(((m.name, m.uid, m.gid) for n, m in enumerate(tf) if (m.uid or m.gid) or n > 200_000), None)
    except (tarfile.TarError, OSError, EOFError) as e:
        out("N", f"{rel} could not be read ({e}), ownership not checked")
        continue
    if bad and (bad[1] or bad[2]):
        out("E", f"{rel}: entries keep real ownership ({bad[0]} uid {bad[1]}, gid {bad[2]}), so extraction fails on CFWs that run unprivileged: "
                 "tar czf <archive> --owner=0 --group=0 --numeric-owner <folders>")

# ---------------------------------------------------------------- game licence (rtr ports)
pj_path = gamedir / "port.json"
try:
    attr = json.loads(pj_path.read_text()).get("attr") or {}
except (OSError, ValueError, AttributeError):
    attr = {}
GENERIC = re.compile(r"^(licen[cs]e|copying|eula|permission|copyright|[al]?gpl(-?v?[23](\.0)?)?|mit|bsd|zlib|unlicense)s?(\.(txt|md))?$", re.I)
IMAGE_EXT = (".png", ".jpg", ".jpeg", ".webp", ".gif")


def game_licence():
    """Something in the port looks like the game's own licence or the developer's permission."""
    lic = gamedir / "licenses"
    title = str(attr.get("title", "")).lower()
    keys = {port.lower(), re.sub(r"[^a-z0-9]", "", title), "game", "permission", "eula"} | set(re.findall(r"[a-z0-9]{4,}", title))
    for st in attr.get("store") or []:
        for u in (st.get("developerurl"), st.get("gameurl")) if isinstance(st, dict) else ():
            for w in re.findall(r"[a-z0-9]{4,}", re.sub(r"^https?://(www\.)?", "", str(u or "").lower())):
                if w not in ("itch", "steampowered", "store", "https", "http", "html", "games", "gamejolt", "github", "com", "net", "org", "app", "apps"):
                    keys.add(w)
    keys.discard("")
    # what the port bundles: a licence named after one of these is that component's, not the game's
    components = {re.sub(r"^lib", "", p.name.lower()).split(".")[0] for p in gamedir.rglob("*.so*")}
    components |= {"frt", "gl4es", "sdl", "sdl2", "godot", "love", "mono", "dotnet", "box64", "box86", "gmloader", "gmloadernext", "westonpack",
                   "openal", "zlib", "png", "ogg", "vorbis", "freetype", "portmaster", "gptokeyb", "monogame", "fna", "renpy", "python"}
    for f in gamedir.rglob("*"):
        if not f.is_file() or any(x.startswith("libs.") for x in f.relative_to(gamedir).parts):
            continue
        name = f.name.lower()
        squashed = re.sub(r"[^a-z0-9]", "", name)
        if GENERIC.match(name):
            return True
        if re.search(r"licen[cs]e|copying|eula|permission", name) and any(k in squashed for k in keys):
            return True
        if f.parent == gamedir and re.search(r"licen[cs]e|copying|eula", name):
            words = {w for w in re.split(r"[^a-z0-9]+", name) if len(w) >= 3} - {"license", "licence", "licenses", "licences", "copying", "eula", "txt", "md"}
            if words and not any(w in components or any(c.startswith(w) or w.startswith(c) for c in components if len(c) >= 3) for w in words):
                return True
        if lic in f.parents and (name.endswith(IMAGE_EXT) or any(k in squashed for k in keys)):
            return True
    return False


if attr.get("rtr") is True and attr.get("availability") != "paid" and gamedir.is_dir() and not game_licence():
    out("E", f"ready-to-run port (rtr) with no licence for the game itself: add licenses/LICENSE.{port}.txt with the game's licence, "
             "or the developer's permission to distribute (an image of it is fine)")

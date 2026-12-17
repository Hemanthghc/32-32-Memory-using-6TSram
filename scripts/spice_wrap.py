#!/usr/bin/env python3
"""
spice_wrap.py
Give a Magic-extracted (post-layout) subcircuit the same name and port order
as its schematic (pre-layout) version, so the same ngspice testbench can use
either one.

Usage:
    python3 scripts/spice_wrap.py <extracted.spice> <extracted_subckt> <name> <out.spice> PORT [PORT ...]

Each PORT is a port of the wrapper, in the order the testbench expects:
    bl                  connects to the extracted port with the same name
    vdd:VPWR            wrapper port vdd connects to extracted port VPWR
    vss:VGND,VNB        wrapper port vss connects to extracted ports VGND and VNB
    eff_addr_*          expands to every extracted port eff_addr_0, eff_addr_1, ...
                        (numerically sorted)
Port names are compared case-insensitively, and bus brackets are normalised:
base_addr[0], base_addr_0 and base_addr.0 all match "base_addr_0".

Examples (see README section 14):
    python3 scripts/spice_wrap.py layout/build/sram6t.spice sram6t sram6t \
        spice/post/sram6t.spice bl blb wl vdd vss
    python3 scripts/spice_wrap.py layout/build/sram_addr_path.spice sram_addr_path sram_addr_path \
        spice/post/sram_addr_path.spice 'base_addr_*' 'offset_*' cin en 'eff_addr_*' cout 'wl_*' \
        vdd:VPWR,VPB vss:VGND,VNB
"""
import re
import sys


def die(msg):
    sys.exit(f"spice_wrap: {msg}")


def norm(name):
    name = name.lower()
    name = re.sub(r"\[(\d+)\]", r"_\1", name)
    return re.sub(r"[.<>]", "_", name).strip("_")


def safe(name):
    """Node names ngspice accepts: base_addr[3] -> base_addr_3."""
    return re.sub(r"\[(\d+)\]", r"_\1", name)


def main():
    if len(sys.argv) < 6:
        die("usage: spice_wrap.py <extracted.spice> <extracted_subckt> <name> <out.spice> PORT [PORT ...]")
    src, sub, name, out = sys.argv[1:5]
    specs = sys.argv[5:]

    with open(src) as f:
        lines = f.read().splitlines()

    # Join continuation lines so every .subckt header is on one line
    joined = []
    for ln in lines:
        if ln.startswith("+") and joined:
            joined[-1] += " " + ln[1:]
        else:
            joined.append(ln)

    inner = f"{name}_extracted"
    ext_ports = None
    body = []
    for ln in joined:
        t = ln.split()
        if t and t[0].lower() == ".subckt" and t[1].lower() == sub.lower():
            ext_ports = [p for p in t[2:] if "=" not in p]
            ln = f".subckt {inner} " + " ".join(safe(p) for p in ext_ports)
        elif t and t[0].lower() == ".ends" and len(t) > 1 and t[1].lower() == sub.lower():
            ln = f".ends {inner}"
        else:
            ln = safe(ln)
        body.append(ln)
    if ext_ports is None:
        die(f"subcircuit {sub} not found in {src}")

    by_norm = {norm(p): p for p in ext_ports}
    connect = {}           # extracted port -> wrapper port
    wrapper_ports = []
    for spec in specs:
        wport, _, targets = spec.partition(":")
        if wport.endswith("*"):
            stem = norm(wport[:-1]).rstrip("_")
            hits = []
            for n, p in by_norm.items():
                m = re.fullmatch(re.escape(stem) + r"_(\d+)", n)
                if m:
                    hits.append((int(m.group(1)), p))
            if not hits:
                die(f"no extracted ports match {wport}; extracted ports are: {' '.join(ext_ports)}")
            for i, p in sorted(hits):
                w = f"{stem}_{i}"
                wrapper_ports.append(w)
                connect[p] = w
            continue
        wrapper_ports.append(wport)
        for t in (targets.split(",") if targets else [wport]):
            p = by_norm.get(norm(t))
            if p is None:
                die(f"extracted port {t} not found; extracted ports are: {' '.join(ext_ports)}")
            connect[p] = wport

    nc = 0
    inst = []
    for p in ext_ports:
        if p in connect:
            inst.append(connect[p])
        else:
            nc += 1
            inst.append(f"wrap_nc_{nc}")
            print(f"spice_wrap: warning, extracted port {p} is left unconnected")

    with open(out, "w", newline="\n") as f:
        f.write(f"* {name}: post-layout view, wrapped by scripts/spice_wrap.py from {src}\n")
        f.write("\n".join(body) + "\n\n")
        f.write(f".subckt {name} {' '.join(wrapper_ports)}\n")
        f.write(f"Xext {' '.join(inst)} {inner}\n")
        f.write(f".ends {name}\n")
    print(f"spice_wrap: {name} ({len(wrapper_ports)} ports) -> {out}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
netlist_to_spice.py
Convert the Yosys gate-level netlist (Part B) into a SPICE subcircuit that uses
the transistor-level models of the SKY130 standard cells, for ngspice.

Usage (from the repository root):
    python3 scripts/netlist_to_spice.py \
        synth/sram_addr_path_netlist.v \
        $PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/spice/sky130_fd_sc_hd.spice \
        spice/build/sram_addr_path.spice

What it does
  * Reads the pin order of every standard cell from the PDK SPICE file
    (".subckt sky130_fd_sc_hd__nand2_1 A B VGND VNB VPB VPWR Y").
  * Writes one X-line per cell instance with the nets in that order.
    Power pins are tied to the subcircuit's VPWR / VGND ports
    (VPWR, VPB, KAPWR -> VPWR;  VGND, VNB -> VGND).
  * Bus bits become plain names: wl[3] -> wl_3.
  * "assign a = b;" statements become 1 milliohm resistors (a pure wire).
  * Ports are ordered as in the Verilog module header, each bus expanded
    from bit 0 upwards, followed by VPWR and VGND. For sram_addr_path:
      base_addr_0..4 offset_0..2 cin en eff_addr_0..4 cout wl_0..31 VPWR VGND
"""
import re
import sys

POWER = {"VPWR": "VPWR", "VPB": "VPWR", "KAPWR": "VPWR",
         "VGND": "VGND", "VNB": "VGND"}


def die(msg):
    sys.exit(f"netlist_to_spice: {msg}")


def read_cell_pins(path):
    pins = {}
    with open(path) as f:
        for line in f:
            t = line.split()
            if len(t) >= 2 and t[0].lower() == ".subckt":
                pins[t[1]] = [p for p in t[2:] if "=" not in p]
    if not pins:
        die(f"no .subckt definitions found in {path}")
    return pins


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    return re.sub(r"//[^\n]*", " ", text)


def clean_ident(name):
    """Escaped identifiers (\\foo.bar ) and odd characters -> SPICE-safe names."""
    name = name.strip()
    if name.startswith("\\"):
        name = name[1:]
    return re.sub(r"[^A-Za-z0-9_]", "_", name)


class Netlist:
    def __init__(self, text):
        self.text = strip_comments(text)
        m = re.search(r"\bmodule\s+(\S+)\s*\((.*?)\)\s*;", self.text, re.S)
        if not m:
            die("no module header found")
        self.name = m.group(1)
        self.port_names = [clean_ident(p) for p in m.group(2).split(",") if p.strip()]
        self.width = {}                  # name -> (msb, lsb)
        self.direction = {}
        decl = re.compile(r"\b(input|output|inout|wire)\s+(?:\[\s*(\d+)\s*:\s*(\d+)\s*\]\s*)?([^;]+);")
        for kind, msb, lsb, names in decl.findall(self.text):
            for n in names.split(","):
                n = clean_ident(n)
                if not n:
                    continue
                if msb != "":
                    self.width[n] = (int(msb), int(lsb))
                else:
                    self.width.setdefault(n, None)
                if kind != "wire":
                    self.direction[n] = kind

    def bit(self, name, i):
        return f"{name}_{i}" if self.width.get(name) else name

    def bits_of(self, name):
        """All bits of a declared signal, MSB first (Verilog order)."""
        w = self.width.get(name)
        if not w:
            return [name]
        msb, lsb = w
        step = -1 if msb >= lsb else 1
        return [f"{name}_{i}" for i in range(msb, lsb + step, step)]

    def expand(self, expr):
        """Expand an expression into a list of single-bit nets, MSB first."""
        expr = expr.strip()
        if expr.startswith("{") and expr.endswith("}"):
            out = []
            for part in split_top(expr[1:-1]):
                out += self.expand(part)
            return out
        m = re.fullmatch(r"(\d+)'([bhdBHD])([0-9a-fA-FxXzZ_]+)", expr)
        if m:
            width, base, digits = int(m.group(1)), m.group(2).lower(), m.group(3).replace("_", "")
            if any(c in "xXzZ" for c in digits):
                die(f"x/z constant not supported: {expr}")
            value = int(digits, {"b": 2, "h": 16, "d": 10}[base])
            return ["VPWR" if (value >> i) & 1 else "VGND" for i in range(width - 1, -1, -1)]
        m = re.fullmatch(r"(\\?\S+?)\s*\[\s*(\d+)\s*:\s*(\d+)\s*\]", expr)
        if m:
            name, a, b = clean_ident(m.group(1)), int(m.group(2)), int(m.group(3))
            step = -1 if a >= b else 1
            return [f"{name}_{i}" for i in range(a, b + step, step)]
        m = re.fullmatch(r"(\\?\S+?)\s*\[\s*(\d+)\s*\]", expr)
        if m:
            return [f"{clean_ident(m.group(1))}_{m.group(2)}"]
        return self.bits_of(clean_ident(expr))

    def instances(self):
        body = self.text[self.text.index(";") + 1:]
        inst = re.compile(r"(\\?[A-Za-z_][\w$]*)\s+(\\\S+\s|[A-Za-z_][\w$]*)\s*\((\s*\..*?)\)\s*;", re.S)
        for cell, iname, conns in inst.findall(body):
            if cell in ("module", "input", "output", "inout", "wire", "assign"):
                continue
            pins = {}
            for pin, net in re.findall(r"\.(\w+)\s*\(\s*(.*?)\s*\)\s*(?:,|$)", conns.strip(), re.S):
                if net:
                    nets = self.expand(net)
                    if len(nets) != 1:
                        die(f"{iname.strip()}.{pin}: expected one bit, got {net}")
                    pins[pin] = nets[0]
            yield cell, clean_ident(iname), pins

    def assigns(self):
        for lhs, rhs in re.findall(r"\bassign\s+(.*?)\s*=\s*(.*?)\s*;", self.text, re.S):
            l, r = self.expand(lhs), self.expand(rhs)
            if len(l) != len(r):
                die(f"width mismatch in assign {lhs} = {rhs}")
            yield from zip(l, r)


def split_top(s):
    """Split on commas that are not inside braces."""
    parts, depth, cur = [], 0, ""
    for c in s:
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
        if c == "," and depth == 0:
            parts.append(cur)
            cur = ""
        else:
            cur += c
    parts.append(cur)
    return [p for p in parts if p.strip()]


def main():
    if len(sys.argv) != 4:
        die("usage: netlist_to_spice.py <netlist.v> <stdcells.spice> <out.spice>")
    vpath, spath, opath = sys.argv[1:]
    cell_pins = read_cell_pins(spath)
    with open(vpath) as f:
        nl = Netlist(f.read())

    ports = []
    for p in nl.port_names:
        bits = nl.bits_of(p)
        ports += list(reversed(bits))          # bit 0 first
    ports += ["VPWR", "VGND"]

    lines = [f"* {nl.name}: generated by scripts/netlist_to_spice.py from {vpath}",
             f"* Ports: {' '.join(ports)}",
             f".subckt {nl.name} {' '.join(ports)}"]
    n_inst, nc, used = 0, 0, {}
    for cell, iname, pins in nl.instances():
        if cell not in cell_pins:
            die(f"cell {cell} (instance {iname}) is not in {spath}")
        nets = []
        for pin in cell_pins[cell]:
            if pin in pins:
                nets.append(pins[pin])
            elif pin in POWER:
                nets.append(POWER[pin])
            else:
                nc += 1
                nets.append(f"nc_{nc}")        # unconnected output pin
        lines.append(f"X{iname} {' '.join(nets)} {cell}")
        used[cell] = used.get(cell, 0) + 1
        n_inst += 1
    n_asg = 0
    for a, b in nl.assigns():
        n_asg += 1
        lines.append(f"Rassign{n_asg} {a} {b} 1m")
    lines.append(f".ends {nl.name}")

    if n_inst == 0:
        die("no standard cell instances found")
    with open(opath, "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print(f"netlist_to_spice: {n_inst} cells ({len(used)} types), {n_asg} assigns -> {opath}")
    print("Ports: " + " ".join(ports))


if __name__ == "__main__":
    main()

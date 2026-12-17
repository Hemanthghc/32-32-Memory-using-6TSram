# tile_array.py  (KLayout, batch mode)
# Build the 32 x 32 array from ONE drawn cell, plus one precharge and one sense
# amplifier per column:
#
#        [precharge] [precharge] ...  x cols     <- row above the array
#        [ sram6t  ] [ sram6t  ] ...  x cols  \
#             ...                              > rows
#        [ sram6t  ] [ sram6t  ] ...  x cols  /
#        [sense_amp] [sense_amp] ...  x cols     <- row below the array
#
# Optionally the LibreLane GDS of the CLA + decoder is placed to the left.
# The word line wires from the decoder to the rows are NOT drawn by this script.
#
# Run from the repository root:
#   klayout -b -r layout/tile_array.py \
#       -rd cell_gds=layout/sram6t.gds -rd pre_gds=layout/precharge.gds \
#       -rd sa_gds=layout/sense_amp.gds -rd out_gds=layout/build/sram_array.gds
# Optional:
#   -rd dig_gds=pnr/sram_addr_path.gds   place the CLA + decoder to the left
#   -rd pitch_x=<um> -rd pitch_y=<um>    cell pitch (default: cell bounding box)
#   -rd mirror=1                         mirror every second row (shared VSS rail)
#   -rd rows=32 -rd cols=32
#
# For the cells to connect by abutment, draw them so BL, BLB, VDD and VSS run
# straight across the cell edges, and make precharge and sense_amp exactly one
# cell pitch wide.
import pya
import sys


def arg(name, default=None):
    v = globals().get(name, default)
    return v


def need(name):
    v = arg(name)
    if v is None:
        sys.exit(f"tile_array: missing -rd {name}=<file>")
    return v


rows = int(arg("rows", 32))
cols = int(arg("cols", 32))
mirror = str(arg("mirror", "0")) == "1"
out_gds = need("out_gds")

ly = pya.Layout()
first = True


def import_cell(path):
    global first
    src = pya.Layout()
    src.read(path)
    tops = src.top_cells()
    if len(tops) != 1:
        sys.exit(f"tile_array: {path} must have exactly one top cell, found {[c.name for c in tops]}")
    if first:
        ly.dbu = src.dbu
        first = False
    elif abs(src.dbu - ly.dbu) > 1e-9:
        sys.exit(f"tile_array: {path} has database unit {src.dbu}, expected {ly.dbu}")
    c = ly.create_cell(tops[0].name)
    c.copy_tree(tops[0])
    return c


cell = import_cell(need("cell_gds"))
pre = import_cell(need("pre_gds"))
sa = import_cell(need("sa_gds"))

cb = cell.bbox()
px = int(round(float(arg("pitch_x")) / ly.dbu)) if arg("pitch_x") else cb.width()
py = int(round(float(arg("pitch_y")) / ly.dbu)) if arg("pitch_y") else cb.height()
for other in (pre, sa):
    if other.bbox().width() != px:
        print(f"tile_array: warning, {other.name} is {other.bbox().width() * ly.dbu:.3f} um wide, "
              f"cell pitch is {px * ly.dbu:.3f} um; columns will not line up")

top = ly.create_cell("sram_array")
ex, ey = pya.Vector(px, 0), pya.Vector(0, py)

# Array of cells; the cell's bounding box corner goes to (0, 0)
ox, oy = -cb.left, -cb.bottom
if not mirror:
    top.insert(pya.CellInstArray(cell.cell_index(), pya.Trans(ox, oy), ex, ey, cols, rows))
else:
    ey2 = pya.Vector(0, 2 * py)
    top.insert(pya.CellInstArray(cell.cell_index(), pya.Trans(ox, oy), ex, ey2, cols, (rows + 1) // 2))
    # Odd rows: mirrored about the x axis, occupying [py, 2*py], [3*py, 4*py], ...
    top.insert(pya.CellInstArray(cell.cell_index(), pya.Trans(0, True, ox, py + cb.top),
                                 ex, ey2, cols, rows // 2))

# Precharge row above, sense amplifier row below
pb, sb = pre.bbox(), sa.bbox()
top.insert(pya.CellInstArray(pre.cell_index(), pya.Trans(-pb.left, rows * py - pb.bottom),
                             ex, pya.Vector(0, 0), cols, 1))
top.insert(pya.CellInstArray(sa.cell_index(), pya.Trans(-sb.left, -sb.height() - sb.bottom),
                             ex, pya.Vector(0, 0), cols, 1))

# Optional digital block (CLA + decoder) to the left, with a 20 um gap
if arg("dig_gds"):
    dig = import_cell(arg("dig_gds"))
    db = dig.bbox()
    gap = int(round(20.0 / ly.dbu))
    top.insert(pya.CellInstArray(dig.cell_index(), pya.Trans(-db.right - gap, -db.bottom)))

ly.write(out_gds)
w, h = top.bbox().width() * ly.dbu, top.bbox().height() * ly.dbu
print(f"tile_array: {rows} x {cols} cells, pitch {px * ly.dbu:.3f} x {py * ly.dbu:.3f} um, "
      f"total {w:.1f} x {h:.1f} um -> {out_gds}")

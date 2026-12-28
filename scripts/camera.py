"""Generate the optional CSI variant from the same pinned board's power tree."""
from pathlib import Path
import re
import sys

work, base, output = map(Path, sys.argv[1:])
board = (work / "zero.dts").read_text()
graph = (work / "csi.dtsi").read_text()
if "RK3568_PD_VI" not in graph or "dphy0_in_imx415" not in graph:
    raise ValueError("unexpected RK356x CSI topology")


def extract(pattern):
    match = re.search(pattern, board, re.S)
    if match is None:
        raise ValueError(pattern)
    return match[0]


rails = extract(r"vdd_cam_5v: vdd-cam-5v-regulator \{.*?cam_dvdd: cam-dvdd \{.*?\n\t\};")
pins = extract(r"cam_pwr_en: cam-pwr-en \{.*?\n\t\t\};")
controls = extract(r"&ov8858 \{.*?&gc4653 \{.*?\n\};")
if not all("RK_PC" + n in rails + controls for n in "346"):
    raise ValueError("unknown GPIO assignment")
output.write_text(base.read_text() + "\n" + graph + "\n/ {\n" + rails +
                  "\n};\n&pinctrl { cam {\n" + pins + "\n}; };\n" +
                  controls + '\n&i2c1 { clock-frequency = <100000>; };\n')

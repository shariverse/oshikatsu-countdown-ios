#!/usr/bin/env python3
#
# デザインで描いたステッカーの絵（docs/design/stickers/*.svg）を、アプリに同梱する透過の PNG
# （OshiCon/Sticker/Bundled/BundledSticker-<名前>.png）に書き出す。絵を直したり足したりしたら流す。
#
# 使い方:
#   scripts/make-bundled-stickers.py
#
# - Google Chrome のヘッドレスで描く（場所は環境変数 CHROME で変えられる）
# - 絵の長い辺を LONG_EDGE 画素にし、まわりに透明の余白を付ける（SVG の枠からはみ出した所も切らない）
# - 棚の形（被写体の周りの余白・白いふちのぶんの余白・長い辺 1024px）にするのはアプリ（`BundledSticker`）。
#   ここでは、絵をそのまま大きめの透過の画像にするだけにする
# - 絵を足したら、`BundledSticker.all` にも足す（id は一度配ったら変えない）
#
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "docs/design/stickers"
OUTPUT = ROOT / "OshiCon/Sticker/Bundled"
CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")

# SVG のファイル名 → 書き出す PNG の名前（バンドルの中で重ならない名前）
STICKERS = {
    "bear": "BundledSticker-Bear",
    "rabbit": "BundledSticker-Rabbit",
    "penlight": "BundledSticker-Penlight",
    "uchiwa": "BundledSticker-Uchiwa",
}
# 絵の長い辺（画素）。アプリが棚の形にするとき、余白を足して長い辺 1024px に縮める
LONG_EDGE = 1000
# 絵のまわりの透明の余白（画素）。SVG の枠の外に少しはみ出す絵（うちわの縁の玉）を切らないため
PADDING = 48


def view_box(svg: str) -> tuple[float, float]:
    match = re.search(r'viewBox="\s*[-\d.]+\s+[-\d.]+\s+([\d.]+)\s+([\d.]+)\s*"', svg)
    if not match:
        sys.exit("viewBox が読めません")
    return float(match.group(1)), float(match.group(2))


def render(name: str, resource: str, work: Path) -> None:
    svg = (SOURCE / f"{name}.svg").read_text(encoding="utf-8")
    width, height = view_box(svg)
    scale = LONG_EDGE / max(width, height)
    css_width, css_height = round(width * scale), round(height * scale)
    inline = svg.replace(
        "<svg ",
        f'<svg width="{css_width}" height="{css_height}" style="display:block;overflow:visible" ',
        1,
    )
    page = work / f"{name}.html"
    page.write_text(
        "<!doctype html><html><head><meta charset=\"utf-8\"><style>"
        f"html,body{{margin:0;background:transparent}}body{{padding:{PADDING}px}}"
        f"</style></head><body>{inline}</body></html>",
        encoding="utf-8",
    )
    screenshot = work / f"{name}.png"
    subprocess.run(
        [
            CHROME,
            "--headless=new",
            "--disable-gpu",
            "--hide-scrollbars",
            "--force-device-scale-factor=1",
            "--default-background-color=00000000",
            "--virtual-time-budget=2000",
            f"--window-size={css_width + PADDING * 2},{css_height + PADDING * 2}",
            f"--screenshot={screenshot}",
            page.as_uri(),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    if not screenshot.is_file() or screenshot.stat().st_size == 0:
        sys.exit(f"{name} を書き出せませんでした")
    shutil.copyfile(screenshot, OUTPUT / f"{resource}.png")
    print(f"    {resource}.png（{css_width + PADDING * 2}×{css_height + PADDING * 2}）")


def main() -> None:
    if not Path(CHROME).is_file():
        sys.exit(f"Google Chrome が見つかりません（CHROME で場所を指定できます）: {CHROME}")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as work:
        for name, resource in STICKERS.items():
            render(name, resource, Path(work))


if __name__ == "__main__":
    main()

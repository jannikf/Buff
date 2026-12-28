"""Makes packaging/DS_Store: the size, icon positions and background of the installer window.

Only needed when the layout changes. From the project root, in a virtual environment:
    pip install ds_store==1.3.1 mac_alias==2.2.2
    python scripts/make-dmg-layout.py

Finder only shows the background if the reference to it is a bookmark made by macOS itself, so
dmgbuild and mac_alias's own bookmarks don't work here.
"""
import os
import shutil
import subprocess
import tempfile

from ds_store import DSStore
from mac_alias import Alias, Bookmark

VOLUME = "/Volumes/Buff"  # The same name as in release.sh.
BOOKMARK = """
import Foundation
let url = URL(fileURLWithPath: "%s")
FileHandle.standardOutput.write(try! url.bookmarkData())
"""
# References to the Mac this ran on: its startup disk, the disk image's path and access to both.
LOCAL_KEYS = {0x2000, 0x2040, 0x2050, 0xF017, 0xF080, 0xF081}


def run(*args, **kwargs):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE, **kwargs).stdout


assert not os.path.exists(VOLUME), f"Eject {VOLUME} first"
with tempfile.TemporaryDirectory() as work:
    image = f"{work}/layout.dmg"
    run("hdiutil", "create", "-quiet", "-volname", "Buff", "-size", "20m", "-fs", "HFS+", image)
    run("hdiutil", "attach", "-quiet", "-nobrowse", image)
    try:
        background = f"{VOLUME}/.background.tiff"
        shutil.copy("packaging/background.tiff", background)
        bookmark = Bookmark.from_bytes(run("swift", "-", input=(BOOKMARK % background).encode()))
        # The first section describes the background itself, the others that Mac.
        bookmark.tocs = bookmark.tocs[:1]
        for key in LOCAL_KEYS & set(bookmark.tocs[0][1]):
            del bookmark.tocs[0][1][key]
        with DSStore.open(f"{VOLUME}/.DS_Store", "w+") as store:
            store["."]["bwsp"] = {
                "ShowSidebar": False, "ShowToolbar": False, "ShowStatusBar": False,
                "ShowPathbar": False, "ShowTabView": False, "ContainerShowSidebar": False,
                "WindowBounds": "{{200, 200}, {660, 452}}",
            }
            store["."]["icvp"] = {
                "viewOptionsVersion": 1, "arrangeBy": "none", "iconSize": 128.0, "textSize": 14.0,
                "gridSpacing": 100.0, "gridOffsetX": 0.0, "gridOffsetY": 0.0,
                "labelOnBottom": True, "showIconPreview": True, "showItemInfo": False,
                "scrollPositionX": 0.0, "scrollPositionY": 0.0, "backgroundType": 2,
                "backgroundColorRed": 1.0, "backgroundColorGreen": 1.0, "backgroundColorBlue": 1.0,
                "backgroundImageAlias": Alias.for_file(background).to_bytes(),
            }
            store["."]["pBBk"] = bookmark
            store["."]["icvl"] = ("type", b"icnv")
            store["."]["vSrn"] = ("long", 1)
            store["Buff.app"]["Iloc"] = (170, 215)
            store["Applications"]["Iloc"] = (490, 215)
        shutil.copy(f"{VOLUME}/.DS_Store", "packaging/DS_Store")
    finally:
        run("hdiutil", "detach", "-quiet", VOLUME)

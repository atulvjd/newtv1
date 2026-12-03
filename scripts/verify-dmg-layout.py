"""Verify the saved Finder installation layout on a mounted disk image."""
import os
import sys
from ds_store import DSStore

with DSStore.open(os.path.join(sys.argv[1], ".DS_Store"), "r") as store:
    assert store["Newtv1.app"]["Iloc"] == (180, 213), "App icon position missing"
    assert store["Applications"]["Iloc"] == (540, 213), "Applications icon position missing"
    window = store["."]["bwsp"]
    assert "720" in window["WindowBounds"] and "440" in window["WindowBounds"]
    assert not window["ShowToolbar"] and not window["ShowSidebar"]
    view = store["."]["icvp"]
    assert view["backgroundType"] == 2, "Installer background missing"
    assert view["iconSize"] == 88
print("Verified Finder install layout: 720×440, app → Applications, branded background")

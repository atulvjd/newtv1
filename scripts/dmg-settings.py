"""Finder presentation; invoked only by build-dmg.sh with its staging directory."""
import os

stage = defines["stage"]
files = [os.path.join(stage, name) for name in ["Newtv1.app", "Install Newtv1.txt", "Extras"]]
symlinks = {"Applications": "/Applications"}
background = defines["background"]
format = "UDZO"
filesystem = "HFS+"
window_rect = ((180, 120), (720, 440))
default_view = "icon-view"
show_toolbar = False
show_status_bar = False
show_pathbar = False
show_sidebar = False
show_tab_view = False
include_icon_view_settings = True
include_list_view_settings = False
icon_size = 88
text_size = 12
arrange_by = None
icon_locations = {
    "Newtv1.app": (180, 213),
    "Applications": (540, 213),
    "Install Newtv1.txt": (90, 367),
    "Extras": (630, 367),
}
hide_extensions = ["Install Newtv1.txt"]

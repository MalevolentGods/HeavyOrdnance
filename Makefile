GODOT ?= $(HOME)/Library/Application Support/craft-anything/engines/godot/Godot_v4.4.1-stable.app/Contents/MacOS/Godot
ZEUS_DIR := HeavyOrdnance-dev-1220
WIN_ENGINE := .build\Godot_v4.4.1-stable_win64_console.exe
.PHONY: check mac windows webrtc
check: webrtc
	"$(GODOT)" --headless --path . --import
	"$(GODOT)" --headless --path . --quit-after 120
	"$(GODOT)" --headless --path . --suite
	"$(GODOT)" --path . --self-test "$(CURDIR)/.build/self-test.json"
	"$(GODOT)" --path . --screenshot "$(CURDIR)/.build/title.png"
mac: check
	"$(GODOT)" --headless --path . --export-debug Mac
webrtc:
	python3 .github/webrtc.py
windows: webrtc
	COPYFILE_DISABLE=1 tar -cf - addons/webrtc_native *.gd *.tscn *.mp3 *.mp3.import project.godot export_presets.cfg tables.json | ssh zeus 'cd $(ZEUS_DIR) && tar -xf - && $(WIN_ENGINE) --headless --import && $(WIN_ENGINE) --headless --export-debug Windows && ".build\Heavy Ordnance.exe" --headless --suite && ".build\Heavy Ordnance.exe" --headless --self-test .build\test.json'

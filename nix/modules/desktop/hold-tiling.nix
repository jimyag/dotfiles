{
  pkgs,
  name ? "kwin-hold-tiling",
  shortcutPrefix ? "HoldTile",
}:
let
  python = pkgs.python3.withPackages (p: [ p.evdev ]);
  script = pkgs.writeText "${name}.qml" ''
    import QtQuick
    import QtQuick.Window
    import org.kde.kwin

    Window {
        id: ui
        color: "transparent"
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
        property var client: null
        property point origin
        property int index: -1
        readonly property var sides: ["Right", "BottomRight", "Bottom", "BottomLeft", "Left", "TopLeft", "Top", "TopRight"]
        readonly property bool restoring: client !== null && client.maximizeMode === 3
        readonly property color accent: "#68bdff"
        readonly property rect destination: {
            const box = region(index)
            const left = Math.floor(width * box.x)
            const top = Math.floor(height * box.y)
            return Qt.rect(left, top, Math.floor(width * (box.x + box.width)) - left,
                           Math.floor(height * (box.y + box.height)) - top)
        }

        function region(i) {
            const name = sides[i] || ""
            return Qt.rect(name.includes("Right") ? 0.5 : 0, name.includes("Bottom") ? 0.5 : 0,
                           /Left|Right/.test(name) ? 0.5 : 1, /Top|Bottom/.test(name) ? 0.5 : 1)
        }
        function selectDirection() {
            const dx = Workspace.cursorPos.x - origin.x
            const dy = Workspace.cursorPos.y - origin.y
            index = Math.hypot(dx, dy) < 30 ? -1 : (Math.round(Math.atan2(dy, dx) * 4 / Math.PI) + 8) % 8
        }
        function cancel() {
            visible = false
            client = null
        }
        ShortcutHandler {
            name: "${shortcutPrefix}Begin"
            text: "Preview window tile"
            sequence: ""
            onActivated: {
                const win = Workspace.activeWindow
                if (!win || !win.normalWindow || !win.resizeable || win.fullScreen) return
                const area = Workspace.clientArea(KWin.MaximizeArea, win)
                ui.setGeometry(area.x, area.y, area.width, area.height)
                ui.origin = Qt.point(Workspace.cursorPos.x, Workspace.cursorPos.y)
                ui.client = win
                ui.index = -1
                ui.visible = true
            }
        }
        ShortcutHandler {
            name: "${shortcutPrefix}Cancel"
            text: "Cancel window tile"
            sequence: ""
            onActivated: ui.cancel()
        }
        ShortcutHandler {
            name: "${shortcutPrefix}End"
            text: "Apply window tile"
            sequence: ""
            onActivated: {
                if (!ui.visible) return
                ui.selectDirection()
                const win = ui.client
                ui.cancel()
                if (!win || win !== Workspace.activeWindow) return
                if (ui.index < 0) {
                    Workspace.slotWindowMaximize()
                    return
                }
                // KWin's directional shortcuts combine with an existing tile.
                const dest = ui.destination
                win.tile = null
                win.setMaximize(false, false)
                win.frameGeometry = Qt.rect(ui.x + dest.x, ui.y + dest.y, dest.width, dest.height)
            }
        }
        Connections {
            target: Workspace
            function onWindowActivated() { ui.cancel() }
            function onCursorPosChanged() { if (ui.visible) ui.selectDirection() }
        }

        Rectangle {
            x: ui.destination.x
            y: ui.destination.y
            width: ui.destination.width
            height: ui.destination.height
            radius: 19
            color: "#273b9dff"
            border.color: ui.accent
            border.width: 3
            visible: ui.index >= 0 || !ui.restoring
            Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        }

        Rectangle {
            id: wheel
            width: 196
            height: width
            radius: width / 2
            x: Math.max(6, Math.min(ui.width - width - 6, ui.origin.x - ui.x - radius))
            y: Math.max(6, Math.min(ui.height - height - 6, ui.origin.y - ui.y - radius))
            color: "#ef161e2c"
            border.color: "#668da5bf"
            Repeater {
                model: 9
                delegate: Rectangle {
                    id: choice
                    required property int index
                    readonly property int side: index === 8 ? -1 : index
                    readonly property bool selected: side === ui.index
                    readonly property rect box: ui.region(side)
                    width: side < 0 ? 68 : 42
                    height: width
                    radius: side < 0 ? 34 : 13
                    x: wheel.radius - radius + (side < 0 ? 0 : 69 * Math.cos(index * Math.PI / 4))
                    y: wheel.radius - radius + (side < 0 ? 0 : 69 * Math.sin(index * Math.PI / 4))
                    color: selected ? "#2075da" : side < 0 ? "#343f52" : "transparent"
                    Behavior on color { ColorAnimation { duration: 85 } }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 25
                        height: 19
                        radius: 4
                        color: "transparent"
                        border.color: choice.selected ? "white" : "#93a6c2"
                        border.width: 1
                        Rectangle {
                            x: 3 + choice.box.x * 19
                            y: 3 + choice.box.y * 13
                            width: choice.box.width * 19
                            height: choice.box.height * 13
                            radius: 2
                            color: choice.selected ? "white" : ui.accent
                            visible: choice.side >= 0
                        }
                        visible: choice.side >= 0
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: choice.side < 0
                        color: "white"
                        font.pixelSize: 14
                        font.bold: true
                        text: ui.restoring ? "还原" : "最大化"
                    }
                }
            }
        }
    }
  '';
  watcher = pkgs.writeText "${name}.py" ''
    import errno
    from contextlib import closing
    import select
    import subprocess
    import sys
    import time
    from pathlib import Path

    from evdev import InputDevice, ecodes


    def call(service, path, interface, method, *args):
        return subprocess.check_output(
            ["busctl", "--user", "--timeout=3", "call", service, path, interface, method, *args],
            text=True,
        ).strip()


    def tile(action):
        call("org.kde.kglobalaccel", "/component/kwin", "org.kde.kglobalaccel.Component",
             "invokeShortcut", "s", "${shortcutPrefix}" + action)


    def watch(keyboard):
        deadline = None
        preview = False
        try:
            while True:
                timeout = None if deadline is None else max(0, deadline - time.monotonic())
                if not select.select([keyboard], [], [], timeout)[0]:
                    deadline = None
                    if keyboard.active_keys() == [ecodes.KEY_RIGHTCTRL]:
                        tile("Begin")
                        preview = True
                    continue
                for event in keyboard.read():
                    if event.type == ecodes.EV_SYN and event.code == ecodes.SYN_DROPPED:
                        deadline = None
                        if preview:
                            tile("Cancel")
                            preview = False
                    if event.type != ecodes.EV_KEY or event.value == 2:
                        continue
                    ctrl = event.code == ecodes.KEY_RIGHTCTRL
                    if preview:
                        tile("End" if ctrl and event.value == 0 else "Cancel")
                        preview = False
                    deadline = time.monotonic() + 0.5 if ctrl and event.value == 1 else None
        finally:
            if preview:
                tile("Cancel")


    def main():
        scripting = ("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting")
        name = "${name}"
        if call(*scripting, "isScriptLoaded", "s", name) == "b false":
            script = call(*scripting, "loadDeclarativeScript", "ss", sys.argv[1], name).split()[1]
            call("org.kde.KWin", "/Scripting/Script" + script, "org.kde.kwin.Script", "run")

        # Only the virtual keyboard has Caps Lock translated to right Ctrl.
        for _ in range(100):
            for path in Path("/sys/devices/virtual/input").glob("input*/name"):
                if path.read_text().strip() != "xremap":
                    continue
                for event in path.parent.glob("event*"):
                    try:
                        with closing(InputDevice("/dev/input/" + event.name)) as keyboard:
                            if keyboard.name == "xremap":
                                watch(keyboard)
                    except OSError as error:
                        if error.errno == errno.ENODEV:
                            return
                        if error.errno not in (errno.ENOENT, errno.EACCES):
                            raise
            time.sleep(0.05)
        raise RuntimeError("xremap keyboard unavailable")


    if __name__ == "__main__":
        main()
  '';
in
"${python}/bin/python3 -B ${watcher} ${script}"

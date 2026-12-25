import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import Meta from 'gi://Meta';
import Shell from 'gi://Shell';
import St from 'gi://St';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

const M = Clutter.ModifierType;
const SUPER = M.MOD4_MASK | M.SUPER_MASK;
const OTHER = M.SHIFT_MASK | M.MOD1_MASK | SUPER;
const NATIVE = /^(?:code|code-insiders|code-oss|com\.visualstudio\.code)$|herdr|ptyxis|console|kgx|terminal|kitty|wezterm|alacritty|ghostty|foot|xterm|tilix/i;
const ARROWS = ['→', '↘', '↓', '↙', '←', '↖', '↑', '↗'];

function target(area, index) {
    const angle = index * Math.PI / 4;
    const dx = Math.round(Math.cos(angle));
    const dy = Math.round(Math.sin(angle));
    const w = Math.floor(area.width / 2);
    const h = Math.floor(area.height / 2);
    return {
        x: area.x + (dx > 0 ? w : 0),
        y: area.y + (dy > 0 ? h : 0),
        width: dx < 0 ? w : dx > 0 ? area.width - w : area.width,
        height: dy < 0 ? h : dy > 0 ? area.height - h : area.height,
    };
}

export default class CommandKeys extends Extension {
    enable() {
        const seat = global.stage.get_context().get_backend().get_default_seat();
        this._keyboard = seat.create_virtual_device(Clutter.InputDeviceType.KEYBOARD_DEVICE);
        this._bindings = new Map();
        this._pending = [];
        this._keymap = seat.get_keymap();
        this._modId = this._keymap.connect('state-changed', () => this._modifiers());
        this._focusId = global.display.connect('notify::focus-window', () => this._focus());
        this._keyId = global.display.connect('accelerator-activated', (_, action) => {
            const key = this._bindings.get(action);
            if (key && this._normal())
                this._pending.push(key);
        });
        this._focus();
    }

    _normal() {
        return this._window && global.display.focus_window === this._window &&
            Main.actionMode === Shell.ActionMode.NORMAL && !Main.overview.visible;
    }

    _focus() {
        this._cancel();
        this._pending.length = 0;
        if (this._timeId)
            this._window.disconnect(this._timeId);
        this._timeId = 0;
        this._window = global.display.focus_window;
        if (this._window)
            this._timeId = this._window.connect('notify::user-time', () => this._input());

        const app = this._window?.get_wm_class() ?? '';
        const translate = app && !NATIVE.test(app) && !this._window.is_override_redirect();
        if (!translate) {
            for (const id of this._bindings.keys())
                global.display.ungrab_accelerator(id);
            this._bindings.clear();
        } else if (!this._bindings.size) {
            for (const key of 'cvas') {
                const id = global.display.grab_accelerator(
                    '<Super>' + key, Meta.KeyBindingFlags.IGNORE_AUTOREPEAT);
                if (id) {
                    Main.wm.allowKeybinding(Meta.external_binding_name_for_action(id),
                        Shell.ActionMode.NORMAL);
                    this._bindings.set(id, key.charCodeAt(0));
                }
            }
        }
    }

    _modifiers() {
        const mods = global.get_pointer()[2];
        if (this._timer) {
            if (mods & OTHER)
                this._cancel();
            else if (!(mods & M.CONTROL_MASK))
                this._finish();
        }
        // Wait for physical Super release so the client receives Ctrl, not Ctrl+Super.
        if (!this._pending.length || (mods & SUPER))
            return;
        const keys = this._pending.splice(0);
        if (!this._normal() || (mods & (OTHER | M.CONTROL_MASK)))
            return;
        const send = (key, down) => this._keyboard.notify_keyval(GLib.get_monotonic_time(),
            key, down ? Clutter.KeyState.PRESSED : Clutter.KeyState.RELEASED);
        for (const key of keys) {
            send(Clutter.KEY_Control_L, true);
            send(key, true);
            send(key, false);
            send(Clutter.KEY_Control_L, false);
        }
    }

    _input() {
        // Mutter updates this on input targeted at the window, even on Wayland.
        const event = Clutter.get_current_event();
        if (!event || !this._normal())
            return;
        if (event.type() !== Clutter.EventType.KEY_PRESS ||
            (global.get_pointer()[2] & OTHER) ||
            event.get_key_symbol() !== Clutter.KEY_Control_R) {
            this._cancel();
            return;
        }
        if (this._timer || this._window.is_fullscreen() ||
            (!this._window.is_maximized() &&
                (!this._window.allows_resize() || !this._window.allows_move())))
            return;
        this._timer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 500, () => {
            this._timer = 0;
            if (this._normal() && (global.get_pointer()[2] & M.CONTROL_MASK)) {
                this._show();
                this._timer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 25, () => {
                    if (!this._normal() || !(global.get_pointer()[2] & M.CONTROL_MASK)) {
                        this._timer = 0;
                        this._cancel();
                        return GLib.SOURCE_REMOVE;
                    }
                    this._update();
                    return GLib.SOURCE_CONTINUE;
                });
            }
            return GLib.SOURCE_REMOVE;
        });
    }

    _show() {
        this._area = this._window.get_work_area_for_monitor(this._window.get_monitor());
        this._origin = global.get_pointer();
        this._preview = new St.Widget({
            style: 'border: 3px solid #78aeff; background-color: rgba(53,132,228,0.24); border-radius: 14px;',
            reactive: false, visible: false,
        });
        this._ring = new St.Widget({
            width: 164, height: 164, reactive: false,
            style: 'border-radius: 82px; background-color: rgba(30,32,39,0.90);',
        });
        const a = this._area;
        this._ring.set_position(
            Math.max(a.x, Math.min(a.x + a.width - 164, this._origin[0] - 82)),
            Math.max(a.y, Math.min(a.y + a.height - 164, this._origin[1] - 82)));
        this._center = [this._ring.x + 82, this._ring.y + 82];
        this._labels = ARROWS.map((text, i) => {
            const label = new St.Label({text, style: 'color: white; font-size: 21px;'});
            label.set_position(71 + Math.round(56 * Math.cos(i * Math.PI / 4)),
                67 + Math.round(56 * Math.sin(i * Math.PI / 4)));
            this._ring.add_child(label);
            return label;
        });
        Main.uiGroup.add_child(this._preview);
        Main.uiGroup.add_child(this._ring);
        this._index = -1;
    }

    _update() {
        const [x, y] = global.get_pointer();
        const dx = x - this._center[0];
        const dy = y - this._center[1];
        const moved = Math.hypot(x - this._origin[0], y - this._origin[1]);
        const i = moved < 5 || Math.hypot(dx, dy) < 24 ? -1 :
            (Math.round(Math.atan2(dy, dx) * 4 / Math.PI) + 8) % 8;
        if (i === this._index)
            return;
        this._index = i;
        this._labels.forEach((label, n) => label.opacity = i < 0 || n === i ? 255 : 102);
        this._preview.visible = i >= 0;
        if (i >= 0) {
            const rect = target(this._area, i);
            this._preview.set_position(rect.x, rect.y);
            this._preview.set_size(rect.width, rect.height);
        }
    }

    _finish() {
        if (this._ring && this._normal()) {
            this._update();
            if (this._index >= 0) {
                const r = target(this._area, this._index);
                if (this._window.is_maximized())
                    this._window.unmaximize();
                this._window.move_resize_frame(true, r.x, r.y, r.width, r.height);
            }
        }
        this._cancel();
    }

    _cancel() {
        if (this._timer)
            GLib.Source.remove(this._timer);
        this._timer = 0;
        this._preview?.destroy();
        this._ring?.destroy();
        this._preview = this._ring = this._labels = null;
    }

    disable() {
        this._cancel();
        if (this._timeId)
            this._window.disconnect(this._timeId);
        this._timeId = 0;
        global.display.disconnect(this._focusId);
        global.display.disconnect(this._keyId);
        this._keymap.disconnect(this._modId);
        for (const id of this._bindings.keys())
            global.display.ungrab_accelerator(id);
        this._bindings.clear();
        this._keyboard = this._window = this._keymap = null;
    }
}

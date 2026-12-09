#!/usr/bin/env python3
import pathlib
import tomllib

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCHEMA = ROOT / "keybinds.toml"
HYPR_OUT = ROOT / "stow/hypr/.config/hypr/keybinds.lua"
MANGO_OUT = ROOT / "stow/mango/.config/mango/keybinds.conf"

SHIFTED_NUMS = {
    1: "exclam", 2: "at", 3: "numbersign", 4: "dollar", 5: "percent",
    6: "asciicircum", 7: "ampersand", 8: "asterisk", 9: "parenleft",
}

MANGO_KEY_NAMES = {
    "SPACE": "space", "SLASH": "slash", "COMMA": "comma", "TAB": "Tab",
    "LEFT": "Left", "RIGHT": "Right", "UP": "Up", "DOWN": "Down",
}

HYPR_KEY_NAMES = {
    "COMMA": "comma",
    "LEFT": "left", "RIGHT": "right", "UP": "up", "DOWN": "down",
}

HYPR_POWER_FALLBACK = (
    "case \"$(printf 'lock\\nsuspend\\nlogout\\nreboot\\npoweroff\\n' | rofi -dmenu -p 'power')\" in "
    "lock) loginctl lock-session ;; suspend) systemctl suspend ;; "
    "logout) command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch exit ;; "
    "reboot) systemctl reboot ;; poweroff) systemctl poweroff ;; esac"
)

ACTIONS = {
    "close_window": (
        "hl.dsp.window.close()",
        "killclient,",
    ),
    "toggle_floating": (
        'hl.dsp.window.float({ action = "toggle" })',
        "togglefloating,",
    ),
    "focus_left": (
        'hl.dsp.focus({ direction = "left" })',
        "focusdir,left",
    ),
    "focus_right": (
        'hl.dsp.focus({ direction = "right" })',
        "focusdir,right",
    ),
    "focus_up": (
        'hl.dsp.focus({ direction = "up" })',
        "focusdir,up",
    ),
    "focus_down": (
        'hl.dsp.focus({ direction = "down" })',
        "focusdir,down",
    ),
    "toggle_scratchpad": (
        'hl.dsp.workspace.toggle_special("magic")',
        "toggle_scratchpad",
    ),
    "move_scratchpad": (
        'hl.dsp.window.move({ workspace = "special:magic" })',
        "minimized",
    ),
    "power_menu": (
        f'hl.dsp.exec_cmd([[timeout 1 shellf ipc call shellf powerMenu || {HYPR_POWER_FALLBACK}]])',
        'spawn_shell,PATH="$HOME/.local/bin:$PATH" timeout 1 shellf ipc call shellf powerMenu || "$HOME/.config/mango/power-menu.sh"',
    ),
    "exit_session": (
        'hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch exit")',
        "quit",
    ),
}


def lua_str(s: str) -> str:
    if '"' not in s and "\\" not in s:
        return f'"{s}"'
    return f"[[{s}]]"


def hypr_combo(mods: list[str], key: str) -> str:
    k = HYPR_KEY_NAMES.get(key.upper(), key.upper() if len(key) > 1 and not key.startswith("XF86") else key)
    parts = [m.upper() for m in mods] + [k]
    return " + ".join(parts)


def mango_mods(mods: list[str]) -> str:
    return "+".join(m.upper() for m in mods) if mods else "NONE"


def mango_key(key: str) -> str:
    if key.startswith("XF86"):
        return key
    return MANGO_KEY_NAMES.get(key.upper(), key.lower())


def needs_shell(cmd: str) -> bool:
    return any(ch in cmd for ch in ("|", "&", ";", "$", "'", '"', "`", ">", "<"))


def build() -> None:
    data = tomllib.loads(SCHEMA.read_text())

    hypr = [
        "-- AUTO-GENERATED from ~/src/dotfiles/keybinds.toml — DO NOT EDIT",
        "return function(hl)",
    ]
    mango = [
        "# AUTO-GENERATED from ~/src/dotfiles/keybinds.toml — DO NOT EDIT",
    ]

    # 1. Spawns
    for item in data.get("spawn", []):
        mods, key, cmd = item["mods"], item["key"], item["cmd"]
        hypr.append(f'  hl.bind("{hypr_combo(mods, key)}", hl.dsp.exec_cmd({lua_str(cmd)}))')

        m_cmd = f'PATH="$HOME/.local/bin:$PATH" {cmd}' if item.get("shellf") else cmd
        verb = "spawn_shell" if needs_shell(m_cmd) else "spawn"
        mango.append(f"bind={mango_mods(mods)},{mango_key(key)},{verb},{m_cmd}")

    # 2. Shared WM actions
    for item in data.get("action", []):
        mods, key, act = item["mods"], item["key"], item["action"]
        h_expr, m_disp = ACTIONS[act]
        hypr.append(f'  hl.bind("{hypr_combo(mods, key)}", {h_expr})')
        mango.append(f"bind={mango_mods(mods)},{mango_key(key)},{m_disp}")

    # 3. Hardware & media keys
    for item in data.get("media", []):
        key = item["key"]
        repeat = item.get("repeat", False)
        keysym = item.get("keysym", False)

        if "shellf_key" in item:
            sk, fb = item["shellf_key"], item["fallback"]
            base_cmd = f"timeout 1 shellf ipc call shellf key {sk} || {fb}"
            m_cmd = f'PATH="$HOME/.local/bin:$PATH" {base_cmd}'
            verb = "spawn_shell"
        else:
            base_cmd = item["cmd"]
            m_cmd = base_cmd
            verb = "spawn_shell" if needs_shell(m_cmd) else "spawn"

        flags = ["locked = true"]
        if repeat:
            flags.append("repeating = true")
        hypr.append(f'  hl.bind("{key}", hl.dsp.exec_cmd({lua_str(base_cmd)}), {{ {", ".join(flags)} }})')

        m_prefix = "bindl" if repeat else ("bindlns" if keysym else "bindln")
        mango.append(f"{m_prefix}=NONE,{key},{verb},{m_cmd}")

    # 4. Workspaces & mouse binds
    ws = data.get("workspaces", {})
    if ws.get("super_digits"):
        for i in range(1, 11):
            k = str(i % 10)
            hypr.append(f'  hl.bind("SUPER + {k}", hl.dsp.focus({{ workspace = {i} }}))')
            hypr.append(f'  hl.bind("SUPER + SHIFT + {k}", hl.dsp.window.move({{ workspace = {i} }}))')
        for i in range(1, 10):
            mango.append(f"bind=SUPER,{i},view,{i},0")
            mango.append(f"bind=SUPER+SHIFT,{SHIFTED_NUMS[i]},tag,{i},0")

    if ws.get("mouse_binds"):
        hypr.extend([
            '  hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))',
            '  hl.bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "e-1" }))',
            '  hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })',
            '  hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })',
        ])
        mango.extend([
            "mousebind=SUPER,btn_left,moveresize,curmove",
            "mousebind=SUPER,btn_right,moveresize,curresize",
            "axisbind=SUPER,UP,viewtoleft_have_client",
            "axisbind=SUPER,DOWN,viewtoright_have_client",
        ])

    # 5. Compositor-specific binds
    for item in data.get("hypr", []):
        hypr.append(f'  hl.bind("{hypr_combo(item["mods"], item["key"])}", {item["expr"]})')

    for item in data.get("mango", []):
        mango.append(f'bind={mango_mods(item["mods"])},{mango_key(item["key"])},{item["dispatcher"]}')

    hypr.append("end")

    for line in mango:
        assert len(line) <= 255, f"Mango line exceeds 255 chars ({len(line)}): {line}"

    HYPR_OUT.write_text("\n".join(hypr) + "\n")
    MANGO_OUT.write_text("\n".join(mango) + "\n")
    print(f"Generated:\n  {HYPR_OUT}\n  {MANGO_OUT}")


if __name__ == "__main__":
    build()

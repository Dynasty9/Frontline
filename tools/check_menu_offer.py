#!/usr/bin/env python3
"""Exercise the real menu with disposable settings and inert launch calls.

Needs a display (a private X display is suitable). No game scene or service starts.
The .gd.in template is excluded from the normal game's Godot script import.
"""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def prepare(path):
    for name in ("scripts", "assets"):
        shutil.copytree(ROOT / name, path / name)
    shutil.copy2(ROOT / "icon.svg", path / "icon.svg")
    project = (ROOT / "project.godot").read_text()
    project = re.sub(r"run/main_scene=.*", 'run/main_scene="res://fixture.tscn"', project)
    project = project.replace('config/name="Frontline"', 'config/name="Menu handoff fixture"')
    for name in ("InfantryAssets", "Errors", "Links", "Net", "Sfx", "Music", "Online", "Updater", "LocalServer"):
        snake = re.sub(r"(?<!^)(?=[A-Z])", "_", name).lower()
        stub = f'stub_{snake}.gd'
        project = re.sub(rf"^{name}=.*", f'{name}="*res://{stub}"', project, flags=re.M)
        code = f'extends "res://scripts/autoload/{snake}.gd"\n'
        code += 'func _ready() -> void:\n\tset_process(false)\n\tset_physics_process(false)\n'
        if name == "Sfx":
            code += '\tenabled = false\n'
        code += 'func _process(_dt: float) -> void:\n\tpass\n'
        if name == "LocalServer":
            code += '''var qa_calls := 0
func hint(_options: Dictionary) -> void: pass
func launch(_options: Dictionary, _team: int) -> int:
	qa_calls += 1
	return int(OS.get_environment("QA_OUTCOME"))
'''
        if name == "Net":
            code += '''var qa_hosts := 0
var qa_starts := 0
func host_game(_port := DEFAULT_PORT, _team := 0, _bind_ip := "*") -> int:
	qa_hosts += 1
	return int(OS.get_environment("QA_OUTCOME"))
func set_setting(key: String, value: Variant) -> void: settings[key] = value
func start_game() -> void: qa_starts += 1
'''
        (path / stub).write_text(code)
    (path / 'project.godot').write_text(project)
    (path / 'fixture.gd').write_text((ROOT / 'tools/menu_offer_fixture/fixture.gd.in').read_text())
    (path / 'fixture.tscn').write_text('''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://fixture.gd" id="1"]
[node name="Fixture" type="Control"]
layout_mode=3
anchors_preset=15
anchor_right=1.0
anchor_bottom=1.0
script=ExtResource("1")
''')
    # Inject only the platform decision, so the web path can also be tested
    # without sockets or a browser. This does not claim web runtime coverage.
    menu_path = path / 'scripts/ui/menu/menu.gd'
    menu = menu_path.read_text()
    a = menu.index('func _mission_solo()')
    b = menu.index('\n\n## Host the chosen', a)
    part = menu[a:b]
    assert part.count('not OS.has_feature("web")') == 1
    menu_path.write_text(menu[:a] + part.replace('not OS.has_feature("web")',
                                               'OS.get_environment("QA_WEB") != "1"') + menu[b:])


def run(godot, project, output, name, profile, mode, outcome, state, offer, web=False):
    env = dict(os.environ, XDG_DATA_HOME=str(output / profile),
               XDG_CONFIG_HOME=str(output / 'config'), XDG_CACHE_HOME=str(output / 'cache'),
               QA_MODE=mode, QA_OUTCOME=str(outcome), QA_WEB=str(int(web)))
    env.pop('FL_DEBUG_TUTORIAL_OFFER', None)
    env.pop('QA_RETURN', None)
    command = [godot, '--path', str(project), '--rendering-method', 'gl_compatibility',
               '--render-thread', 'safe', '--audio-driver', 'Dummy']
    result = subprocess.run(command, env=env, capture_output=True, text=True, timeout=90)
    text = result.stdout + result.stderr
    (output / f'{name}.log').write_text(text)
    expected = f'RESULT state={state} offer={str(offer).lower()}'
    if result.returncode or 'SCRIPT ERROR' in text or 'ERROR:' in text or 'PASS assertions' not in text or expected not in text:
        raise RuntimeError(f'{name} failed; see {output / (name + ".log")}')
    print(f'PASS {name}', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True)
    parser.add_argument('--output', type=Path, required=True, help='New directory for disposable profiles and logs')
    args = parser.parse_args()
    if sys.platform != "linux" or not os.environ.get("DISPLAY"):
        parser.error("Use a Linux display with isolated XDG profiles (a private X display is suitable).")
    godot = str(Path(args.godot).resolve())
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory(prefix='menu-handoff-') as tmp:
        project = Path(tmp)
        prepare(project)
        env = dict(os.environ, XDG_DATA_HOME=str(output / 'import-data'),
                   XDG_CONFIG_HOME=str(output / 'config'), XDG_CACHE_HOME=str(output / 'cache'))
        imported = subprocess.run([godot, '--headless', '--path', str(project), '--import'],
                                  env=env, capture_output=True, text=True, timeout=180)
        text = imported.stdout + imported.stderr
        (output / 'import.log').write_text(text)
        if imported.returncode or 'SCRIPT ERROR' in text:
            raise RuntimeError('Fixture import failed')
        cases = [
            ('failure', 'retry-profile', 'begin', 20, 0, True),
            ('failure-restart', 'retry-profile', 'inspect', 20, 0, True),
            ('retry-accepted', 'retry-profile', 'retry', 20, 1, False),
            ('accepted-restart', 'retry-profile', 'inspect', 0, 1, False),
            ('skip', 'skip-profile', 'skip', 0, 1, False),
            ('skip-restart', 'skip-profile', 'inspect', 0, 1, False),
            ('alternate', 'alternate-profile', 'alternate', 0, 1, False),
        ]
        for case in cases:
            run(godot, project, output, *case)
        run(godot, project, output, 'web-failure', 'web-profile', 'begin', 20, 0, True, True)
        run(godot, project, output, 'web-retry', 'web-profile', 'retry', 20, 1, False, True)
    print('Nine menu-only cases passed; acceptance is not scene readiness.')


if __name__ == '__main__':
    main()

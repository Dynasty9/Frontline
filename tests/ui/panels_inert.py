#!/usr/bin/env python3
"""Standalone PANELS regression: no main scene, services, actors or simulation.

Run: python3 tests/ui/panels_inert.py --godot /path/to/godot --work /tmp/new-dir
Logs and separate settings profiles remain in --work. Requires Godot 4.7.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--godot', required=True)
parser.add_argument('--work', required=True, type=Path)
args = parser.parse_args()
repo = Path(__file__).resolve().parents[2]
work = args.work.resolve()
work.mkdir(parents=True, exist_ok=False)
project = work / 'project'
project.mkdir()
for folder in ('scripts', 'assets'):
    shutil.copytree(repo / folder, project / folder)
shutil.copy2(repo / 'icon.svg', project / 'icon.svg')
text = (repo / 'project.godot').read_text()
text = text.replace('run/main_scene="res://main.tscn"', 'run/main_scene="res://fixture.tscn"')
text = text.replace('config/name="Frontline"', 'config/name="PANELS inert regression"')
# Keep real types available for compilation; disable service and audio startup.
for name, file in [('InfantryAssets', 'infantry_assets'), ('Errors', 'errors'),
                   ('Links', 'links'), ('Net', 'net'), ('Sfx', 'sfx'),
                   ('Music', 'music'), ('Online', 'online'), ('Updater', 'updater'),
                   ('LocalServer', 'local_server')]:
    text = text.replace(f'{name}="*res://scripts/autoload/{file}.gd"',
                        f'{name}="*res://stub_{file}.gd"')
    stub = (f'extends "res://scripts/autoload/{file}.gd"\n'
            'func _ready() -> void:\n\tset_process(false)\n\tset_physics_process(false)\n')
    if file == 'sfx':
        stub += '\tenabled = false\n'
    stub += 'func _process(_dt: float) -> void:\n\tpass\n'
    (project / f'stub_{file}.gd').write_text(stub)
text = text.replace('Settings="*res://scripts/autoload/settings.gd"',
                    'Settings="*res://settings_probe.gd"')
(project / 'settings_probe.gd').write_text(
    'extends "res://scripts/autoload/settings.gd"\nvar global_apply_calls := 0\n'
    'func apply_global() -> void:\n\tglobal_apply_calls += 1\n\tsuper.apply_global()\n')
(project / 'project.godot').write_text(text)
shutil.copy2(Path(__file__).with_suffix('.gd'), project / 'fixture.gd')
(project / 'fixture.tscn').write_text(
    '[gd_scene load_steps=2 format=3]\n'
    '[ext_resource type="Script" path="res://fixture.gd" id="1"]\n'
    '[node name="Fixture" type="Control"]\nscript = ExtResource("1")\n')
base = [args.godot, '--headless', '--audio-driver', 'Dummy', '--path', str(project)]
failed = False
for label, profile, flags in [
    ('import', 'import', ['--editor', '--import']),
    ('input', 'pointer', ['--']),
    ('restart', 'pointer', ['--', '--restart']),
    ('binding', 'binding', ['--', '--custom']),
    ('binding-restart', 'binding', ['--', '--restart']),
]:
    env = dict(os.environ)
    for key, leaf in [('XDG_DATA_HOME', 'data'), ('XDG_CONFIG_HOME', 'config'),
                      ('XDG_CACHE_HOME', 'cache')]:
        env[key] = str(work / profile / leaf)
    result = subprocess.run(base + flags, env=env, capture_output=True, text=True, timeout=240)
    output = result.stdout + result.stderr
    (work / f'{label}.log').write_text(output)
    ok = result.returncode == 0 and 'SCRIPT ERROR' not in output and 'FAIL ' not in output
    print(f'{label}: {"PASS" if ok else "FAIL"}')
    failed |= not ok
    if label == 'import' and not ok:
        break
raise SystemExit(1 if failed else 0)

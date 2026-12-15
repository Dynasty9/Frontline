"""Check presentation coverage and provenance without rendering or network access."""
from pathlib import Path
import hashlib
import importlib.util
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('changelog', ROOT / '.github/scripts/changelog.py')
changelog = importlib.util.module_from_spec(spec)
spec.loader.exec_module(changelog)


# Footage for players is rendered on a real graphics card at Cinematic (tools/launch.py film), never on a software rasterizer (llvmpipe,
# lavapipe, SwiftShader) or a cloud machine without a GPU, and not with the Compatibility renderer unless the
# change only shows there (the browser build, OpenGL machines): see changelog/README.md, "Pictures and clips".
SOFTWARE = re.compile(r'llvmpipe|lavapipe|swiftshader|software|mesa|xvfb|no gpu|cloud|headless', re.I)
COMPATIBILITY = re.compile(r'compatibility|opengl|gl_compat|webgl', re.I)
CINEMATIC = re.compile(r'cinematic', re.I)


def render_problems(key, item, entry):
    """New entries' clips and pictures say which graphics card rendered them, and it is a real one."""
    if not key.startswith('changelog/unreleased/'):
        return []
    if not (entry['videos'] or entry['comparisons'] or entry['screenshots']):
        return []
    rendered_on = item.get('rendered_on')
    if not isinstance(rendered_on, str) or not rendered_on.strip():
        return [f'Say which graphics card rendered the media in "rendered_on" (e.g. "RTX 3090, Forward+, High"): {key}']
    if SOFTWARE.search(rendered_on):
        return [f'Media rendered in software or in the cloud; re-record it on a real graphics card: {key}']
    if COMPATIBILITY.search(rendered_on):
        if not str(item.get('compatibility_reason', '')).strip():
            return [f'Media rendered with the Compatibility renderer; record it with Forward+, or say in '
                    f'"compatibility_reason" why the change only shows there: {key}']
        return []
    if not CINEMATIC.search(rendered_on) and not str(item.get('preset_reason', '')).strip():
        return [f'Record player-facing media at the Cinematic preset (python tools/launch.py film) and name it in '
                f'"rendered_on", or say in "preset_reason" why the change has to be shown on another preset: {key}']
    return []


def load_catalog(root):
    catalog = json.loads((root / 'tools/showcase/catalog.json').read_text(encoding='utf-8'))
    for record in sorted((root / 'tools/showcase/entries').glob('*.json')):
        catalog['entries'].append(json.loads(record.read_text(encoding='utf-8')))
    return catalog


def audit():
    catalog = load_catalog(ROOT)
    paths = {p.relative_to(ROOT).as_posix(): p for p in (ROOT / 'changelog').glob('*/*.md')}
    seen, errors = set(), []
    for item in catalog['entries']:
        key = item['entry']
        if key not in paths and key.startswith('changelog/unreleased/'):
            matches = [k for k in paths if Path(k).name == Path(key).name]
            if len(matches) == 1:
                key = matches[0]  # release filing preserves the presentation review
        if key in seen:
            errors.append(f'Duplicate entry: {key}')
        seen.add(key)
        if key not in paths:
            errors.append(f'Missing entry: {key}')
            continue
        entry = changelog.read_entry(paths[key])
        if item['medium'] not in {'text', 'still', 'motion', 'audio', 'measurement'}:
            errors.append(f'Unknown medium: {key}')
        if not item.get('rationale') or not item.get('stage') or not item.get('source_ref'):
            errors.append(f'Missing editorial decision or provenance: {key}')
        if item['medium'] == 'motion' and not entry['videos']:
            errors.append(f'Motion entry has no clip: {key}')
        if item['medium'] == 'still' and not (entry['screenshots'] or entry['comparisons']):
            errors.append(f'Still entry has no picture or before and after: {key}')
        errors += render_problems(key, item, entry)
        def asset_path(value):
            # Filing a release moves the entry and its adjacent asset directory.
            old_folder = Path(item['entry']).with_suffix('').as_posix() + '/'
            new_folder = Path(key).with_suffix('').as_posix() + '/'
            if value.startswith(old_folder):
                value = new_folder + value[len(old_folder):]
            return (ROOT / value).resolve()

        for source in item.get('sources', []):
            file = asset_path(source['file'])
            if not file.is_relative_to(ROOT) or not file.is_file():
                errors.append(f'Missing source: {source["file"]}')
            elif hashlib.sha256(file.read_bytes()).hexdigest() != source['sha256']:
                errors.append(f'Source changed; review presentation: {source["file"]}')
        if item.get('output'):
            output = asset_path(item['output'])
            if not output.is_relative_to(ROOT) or not output.is_file() or output.stat().st_size > changelog.MAX_IMAGE:
                errors.append(f'Missing or oversized overview: {output}')
    errors += [f'Presentation decision needed: {key}' for key in sorted(paths.keys() - seen)]
    return catalog, errors


if __name__ == '__main__':
    catalog, errors = audit()
    if errors:
        print('\n'.join(errors), file=sys.stderr)
        sys.exit(1)
    counts = {kind: sum(e['medium'] == kind for e in catalog['entries']) for kind in ['text', 'still', 'motion', 'audio', 'measurement']}
    print(f'Presentation audit: {len(catalog["entries"])} entries, {counts}; sources and outputs verified')

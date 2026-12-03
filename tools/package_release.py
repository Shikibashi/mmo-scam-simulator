#!/usr/bin/env python3
"""Build and validate the four portable desktop release archives."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import json
import os
import re
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / 'dist'


def digest(path):
    with path.open('rb') as stream:
        hasher = sha256()
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            hasher.update(chunk)
    return hasher.hexdigest()


def source_id():
    runtime_paths = [ROOT / item for item in (
        'project.godot', 'export_presets.cfg', 'default_bus_layout.tres',
        'simulation', 'services', 'ui', 'content', 'assets',
    )]
    paths = []
    for path in runtime_paths:
        if path.is_file():
            paths.append(path)
        else:
            paths.extend(file for file in path.rglob('*') if file.is_file() and not any(
                part.startswith('.') or part == '__pycache__' for part in file.relative_to(ROOT).parts
            ) and file.suffix != '.pyc')
    identity = sha256()
    for file in sorted(paths):
        identity.update(f'{file.relative_to(ROOT).as_posix()} {digest(file)}\n'.encode())
    return identity.hexdigest()


def write_archive(path, folder):
    temporary = path.with_suffix('.zip.tmp')
    with zipfile.ZipFile(temporary, 'w', zipfile.ZIP_DEFLATED, compresslevel=7) as archive:
        for file in sorted(folder.rglob('*')):
            if file.is_file():
                archive.write(file, file.relative_to(folder.parent))
    with zipfile.ZipFile(temporary) as archive:
        broken = archive.testzip()
        if broken:
            raise RuntimeError(f'Broken archive entry: {broken}')
    temporary.replace(path)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path, default=ROOT / '.tooling/godot')
    args = parser.parse_args()
    godot = str(args.godot.resolve())
    version = re.search(r'^config/version="([\d.]+)"$', (ROOT / 'project.godot').read_text(), re.M)[1]
    engine = subprocess.check_output([godot, '--version'], text=True).strip()
    if not engine.startswith('4.7.2.stable.'):
        raise RuntimeError(f'Expected pinned Godot 4.7.2, received {engine}')
    DIST.mkdir(exist_ok=True)
    desired = [(platform, edition) for platform in ('Linux', 'Windows') for edition in ('Full', 'Demo')]
    artifacts = []
    with tempfile.TemporaryDirectory(prefix='mmo-release-', dir=DIST) as directory:
        temporary = Path(directory)
        staged = temporary / 'verified-archives'
        staged.mkdir()
        env = os.environ | {'XDG_DATA_HOME': str(temporary / 'editor-data'), 'XDG_CONFIG_HOME': str(temporary / 'editor-config')}
        imported = subprocess.run([godot, '--headless', '--path', str(ROOT), '--editor', '--import', '--quit'],
                                  text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env, check=True)
        (DIST / 'import.log').write_text(imported.stdout)
        if 'SCRIPT ERROR' in imported.stdout or 'Parse Error' in imported.stdout:
            raise RuntimeError('Godot reported script errors while importing. See dist/import.log.')
        build = source_id()
        for platform, edition in desired:
            slug = f'mmo-scam-simulator-{version}-{edition.lower()}-{platform.lower()}-x86_64'
            folder = temporary / slug
            folder.mkdir()
            suffix = '.exe' if platform == 'Windows' else '.x86_64'
            executable = folder / ('MMO Scam Simulator' + suffix)
            preset = f'{platform} {edition}'
            export = subprocess.run([godot, '--headless', '--path', str(ROOT), '--export-release', preset, str(executable)],
                                    text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
            (DIST / f'{slug}.export.log').write_text(export.stdout)
            if export.returncode or not executable.exists() or 'ERROR:' in export.stdout:
                raise RuntimeError(f'{preset} export failed. See dist/{slug}.export.log.')
            with executable.open('rb') as stream:
                magic = stream.read(4)
            if not magic.startswith(b'MZ' if platform == 'Windows' else b'\x7fELF'):
                raise RuntimeError(f'{preset} runtime has an unexpected binary header.')
            pack = folder / 'MMO Scam Simulator.pck'
            if not pack.is_file():
                raise RuntimeError(f'{preset} is missing its resource pack.')
            shutil.copy2(ROOT / 'docs/INSTALL.md', folder / 'INSTALL.md')
            shutil.copy2(ROOT / 'docs/DISTRIBUTION.md', folder / 'DISTRIBUTION.md')
            shutil.copy2(ROOT / 'CHANGELOG.md', folder / 'RELEASE-NOTES.md')
            shutil.copy2(ROOT / 'docs/LICENSES.md', folder / 'THIRD-PARTY-NOTICES.md')
            shutil.copytree(ROOT / 'docs/licenses', folder / 'licenses')
            for license_file in sorted((ROOT / 'assets').rglob('*')):
                name = license_file.name.lower()
                if license_file.is_file() and ('license' in name or name == 'ofl.txt' or name.endswith('-ofl.txt')):
                    target = folder / 'licenses/assets' / license_file.relative_to(ROOT / 'assets')
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(license_file, target)
            if (ROOT / 'assets/brand/icon.png').exists():
                shutil.copy2(ROOT / 'assets/brand/icon.png', folder / 'icon.png')
            metadata = {'version': version, 'source_sha256': build, 'engine': engine, 'edition': edition.lower(),
                        'os': platform.lower(), 'architecture': 'x86_64', 'binary': executable.name, 'binary_sha256': digest(executable),
                        'data': pack.name, 'data_sha256': digest(pack)}
            (folder / 'build.json').write_text(json.dumps(metadata, indent=2) + '\n')
            target = staged / f'{slug}.zip'
            write_archive(target, folder)
            artifacts.append(metadata | {'archive': target.name, 'archive_sha256': digest(target), 'bytes': target.stat().st_size})
            print(f'{preset}: {target.name}', flush=True)
        (staged / 'manifest.json').write_text(json.dumps(artifacts, indent=2) + '\n')
        (staged / 'SHA256SUMS.txt').write_text(''.join(f'{item["archive_sha256"]}  {item["archive"]}\n' for item in artifacts))
        for name in [item['archive'] for item in artifacts] + ['manifest.json', 'SHA256SUMS.txt']:
            (staged / name).replace(DIST / name)


if __name__ == '__main__':
    main()

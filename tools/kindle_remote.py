"""Task-local SSH helper. Requires pip install paramiko and an existing known_hosts file."""
import argparse
import hashlib
import io
import json
import tarfile
import uuid
from pathlib import Path
import shlex
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import paramiko
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('host')
parser.add_argument('--deploy', action='store_true')
parser.add_argument('--command')
parser.add_argument('--timeout', type=int, default=30)
parser.add_argument('--put', nargs=2, metavar=('LOCAL', 'REMOTE'))
parser.add_argument('--get', nargs=2, metavar=('REMOTE', 'LOCAL'))
args = parser.parse_args()
client = paramiko.SSHClient()
client.load_host_keys(str(ROOT / 'data/known_hosts'))
client.connect(args.host, port=2222, username='root', password='',
               allow_agent=False, look_for_keys=False, timeout=10)


def run(command, data=None):
    stdin, stdout, stderr = client.exec_command(command, timeout=args.timeout)
    if data is not None:
        stdin.write(data)
        stdin.flush()
        stdin.channel.shutdown_write()
    out, err = stdout.read().decode(), stderr.read().decode()
    status = stdout.channel.recv_exit_status()
    if status:
        raise RuntimeError(f'Remote command failed ({status}): {err or out}')
    return out


try:
    if args.put:
        local, remote = args.put
        run('cat > ' + shlex.quote(remote), Path(local).read_bytes())
        print('Uploaded ' + Path(local).name)
    if args.get:
        remote, local = args.get
        _, stdout, stderr = client.exec_command('cat ' + shlex.quote(remote))
        data = stdout.read()
        if stdout.channel.recv_exit_status():
            raise RuntimeError(stderr.read().decode())
        Path(local).write_bytes(data)
        print('Downloaded ' + Path(local).name)
    if args.deploy:
        sleep_image = ROOT / 'bg.png'
        if sleep_image.exists():
            with Image.open(sleep_image) as image:
                if image.format != 'PNG':
                    raise ValueError('bg.png must be a PNG image')
                image.verify()
        plugin_dir = ROOT / 'kindle/kindledesk.koplugin'
        files = [p for p in plugin_dir.rglob('*') if p.is_file() and p.suffix in ('.lua', '.png', '.ttf', '.txt')]
        stage = '/mnt/us/kindle-desk/deploy-' + uuid.uuid4().hex
        archive = io.BytesIO()
        manifest, lua_files = [], []
        with tarfile.open(fileobj=archive, mode='w:gz') as package:
            for local in files:
                relative = 'kindledesk.koplugin/' + local.relative_to(plugin_dir).as_posix()
                package.add(local, arcname=relative, recursive=False)
                manifest.append(hashlib.md5(local.read_bytes()).hexdigest() + '  ' + relative)
                if local.suffix == '.lua':
                    lua_files.append(stage + '/' + relative)
        run('mkdir -p ' + shlex.quote(stage))
        run('tar -xzf - -C ' + shlex.quote(stage), archive.getvalue())
        run('cat > ' + stage + '/manifest', ('\n'.join(manifest) + '\n').encode())
        run('cat > ' + stage + '/lua-files', ('\n'.join(lua_files) + '\n').encode())
        run('cd ' + stage + ' && md5sum -c manifest')
        run("cd /mnt/us/koreader && ./luajit -e 'for file in io.lines([[" + stage + "/lua-files]]) do assert(loadfile(file)) end'")
        # All staged files are verified before replacing plugin files. Personal state is outside this directory.
        run('mkdir -p /mnt/us/koreader/plugins/kindledesk.koplugin && cp -R ' + stage + '/kindledesk.koplugin/. /mnt/us/koreader/plugins/kindledesk.koplugin/')
        def install_initial(name, value):
            payload = json.dumps(value, ensure_ascii=False).encode('utf-8')
            staged = stage + '/' + name
            target = '/mnt/us/kindle-desk/' + name
            run('cat > ' + staged, payload)
            assert run('md5sum ' + staged).split()[0] == hashlib.md5(payload).hexdigest()
            run('if [ ! -e ' + target + ' ]; then cp ' + staged + ' ' + target + '; fi')

        # Migrate once; never replace on-device edits on subsequent deployments.
        config_path = ROOT / 'config.local.json'
        cfg = json.loads(config_path.read_text(encoding='utf-8')) if config_path.exists() else {}
        keys = ('city', 'latitude', 'longitude', 'timezone', 'temperature_unit', 'utc_offset_seconds')
        install_initial('config.json', {key: cfg[key] for key in keys if key in cfg})
        tasks_path = ROOT / 'data/todos.json'
        if tasks_path.exists():
            tasks = json.loads(tasks_path.read_text(encoding='utf-8'))
            if not isinstance(tasks, list):
                raise ValueError('Task migration requires a list')
            ids = set()
            for task in tasks:
                if not isinstance(task, dict) or not isinstance(task.get('text'), str) or not isinstance(task.get('done', False), bool):
                    raise ValueError('Invalid task in migration; source preserved')
                if not isinstance(task.get('id'), str) or not task['id'] or task['id'] in ids:
                    task['id'] = uuid.uuid4().hex
                ids.add(task['id'])
                task.setdefault('done', False)
            install_initial('local-data.json', dict(tasks=tasks, note=cfg.get('note', ''), next_id=1))
        if sleep_image.exists():
            destination = '/mnt/us/kindle-desk/screensaver/bg.png'
            run('mkdir -p /mnt/us/kindle-desk/screensaver')
            image_bytes = sleep_image.read_bytes()
            run('cat > ' + destination + '.tmp', image_bytes)
            assert run('md5sum ' + destination + '.tmp').split()[0] == hashlib.md5(image_bytes).hexdigest()
            run('mv ' + destination + '.tmp ' + destination)
            print('Installed local bg.png as the sleep image (not published to Git).')
        assert stage.startswith('/mnt/us/kindle-desk/deploy-') and len(stage.rsplit('-', 1)[-1]) == 32
        run('rm -rf ' + shlex.quote(stage))
        print(f'Installed {len(files)} verified plugin files; collection and tasks preserved.')
    if args.command:
        print(run(args.command))
finally:
    client.close()

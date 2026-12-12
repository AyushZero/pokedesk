"""Task-local SSH helper. Requires pip install paramiko and an existing known_hosts file."""
import argparse
import hashlib
import io
import tarfile
import uuid
from pathlib import Path
import shlex
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import paramiko
from PIL import Image
from desk_api import token_for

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
        token_for(ROOT / 'data/api-token.txt')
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
        secret = (ROOT / 'data/api-token.txt').read_bytes()
        run('cat > /mnt/us/kindle-desk/api-token.txt', secret)
        assert run('md5sum /mnt/us/kindle-desk/api-token.txt').split()[0] == hashlib.md5(secret).hexdigest()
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

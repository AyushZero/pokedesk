"""Task-local SSH helper. Requires pip install paramiko and an existing known_hosts file."""
import argparse
import hashlib
from pathlib import Path
import shlex
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import paramiko
from desk_api import token_for

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('host')
parser.add_argument('--deploy', action='store_true')
parser.add_argument('--command')
parser.add_argument('--put', nargs=2, metavar=('LOCAL', 'REMOTE'))
parser.add_argument('--get', nargs=2, metavar=('REMOTE', 'LOCAL'))
args = parser.parse_args()
client = paramiko.SSHClient()
client.load_host_keys(str(ROOT / 'data/known_hosts'))
client.connect(args.host, port=2222, username='root', password='',
               allow_agent=False, look_for_keys=False, timeout=10)


def run(command, data=None):
    stdin, stdout, stderr = client.exec_command(command, timeout=30)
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
        token_for(ROOT / 'data/api-token.txt')
        folder = '/mnt/us/koreader/plugins/kindledesk.koplugin'
        run('mkdir -p ' + folder)
        plugin_dir = ROOT / 'kindle/kindledesk.koplugin'
        files = [(p, folder + '/' + p.relative_to(plugin_dir).as_posix())
                 for p in plugin_dir.rglob('*') if p.is_file() and p.suffix in ('.lua', '.png', '.ttf', '.txt')]
        files += [(ROOT / 'data/api-token.txt', '/mnt/us/kindle-desk/api-token.txt')]
        for local, remote in files:
            run('mkdir -p ' + shlex.quote(remote.rsplit('/', 1)[0]))
            data = local.read_bytes()
            run('cat > ' + shlex.quote(remote + '.new'), data)
            digest = run('md5sum ' + shlex.quote(remote + '.new')).split()[0]
            if digest != hashlib.md5(data).hexdigest():
                raise RuntimeError('Upload checksum mismatch: ' + local.name)
            if remote.endswith('.lua'):
                run("cd /mnt/us/koreader && ./luajit -e 'assert(loadfile([[" + remote + ".new]]))'")
            run('mv ' + shlex.quote(remote + '.new') + ' ' + shlex.quote(remote))
            print('Installed and verified: ' + local.name)
    if args.command:
        print(run(args.command))
finally:
    client.close()

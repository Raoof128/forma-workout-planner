#!/usr/bin/env python3
"""Private-host encrypted backups and bounded operational monitoring.

Configuration and signing keys must be root-only files outside the checkout.
Only ciphertext leaves the host. No database contents are printed.
"""
import collections
from contextlib import contextmanager
import datetime as dt
import hashlib
import hmac
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request


def run(argv, **kwargs):
    return subprocess.run(argv, check=True, capture_output=True, **kwargs).stdout


def validate_restore(database, archive):
    if not re.fullmatch(r'forma_restore_[A-Za-z0-9_]+', database):
        raise ValueError('Restore must use a separate forma_restore_ database')
    if not re.fullmatch(r'archives/forma-(staging|production)-\d{8}T\d{6}Z\.dump\.age', archive):
        raise ValueError('Invalid encrypted archive name')


def verify_archive(manifest, contents):
    validate_restore('forma_restore_validation', manifest['archive'])
    if not hmac.compare_digest(hashlib.sha256(contents).hexdigest(), manifest['sha256']):
        raise ValueError('Encrypted archive checksum mismatch')


def verify_manifest_signature(config, manifest_file, signature_file):
    run(['openssl', 'pkeyutl', '-verify', '-pubin', '-rawin',
         '-inkey', config['verificationKey'], '-in', str(manifest_file),
         '-sigfile', str(signature_file)])


def verify_uploaded_backup(store, key, manifest_bytes, signature):
    if store.request('GET', key + '.json') != manifest_bytes:
        raise RuntimeError('Uploaded manifest differs from signed bytes')
    verify_archive(json.loads(manifest_bytes), store.request('GET', key))
    if store.request('GET', key + '.sig') != signature:
        raise RuntimeError('Uploaded signature differs')


def backup_signal(config):
    store = Store(config)
    try:
        manifest_bytes = store.request('GET', 'latest.json')
        manifest = json.loads(manifest_bytes)
        stamp = manifest['createdAt']
        created = dt.datetime.strptime(stamp, '%Y%m%dT%H%M%SZ').replace(tzinfo=dt.timezone.utc)
        archive = manifest['archive']
        validate_restore('forma_restore_validation', archive)
        if (stamp != created.strftime('%Y%m%dT%H%M%SZ')
                or manifest['project'] != config['project']
                or archive != f"archives/{config['project']}-{stamp}.dump.age"
                or not re.fullmatch(r'[a-f0-9]{64}', manifest['sha256'])
                or not re.fullmatch(r'[a-f0-9]{64}', manifest['databaseFingerprint'])):
            return 'backup_unavailable'
        age = dt.datetime.now(dt.timezone.utc) - created
        # Allow small clock differences between the producer and the monitors.
        if not -dt.timedelta(minutes=5) <= age <= dt.timedelta(hours=26):
            return 'backup_overdue'
        if store.request('GET', archive + '.json') != manifest_bytes:
            return 'backup_unavailable'
        with tempfile.TemporaryDirectory(prefix='forma-backup-monitor-') as directory:
            root = pathlib.Path(directory)
            manifest_file = root / 'manifest.json'
            signature_file = root / 'manifest.sig'
            manifest_file.write_bytes(manifest_bytes)
            signature_file.write_bytes(store.request('GET', archive + '.sig'))
            verify_manifest_signature(config, manifest_file, signature_file)
        # The signed object names bind the pointer to the recoverable upload.
        # HEAD checks presence without downloading a database image on each run.
        store.request('HEAD', archive)
    except Exception:
        return 'backup_unavailable'
    return None


def security_signals(events):
    signals = set()
    immediate = {'sign_in_lockout', 'mfa_lockout', 'email_suppressed', 'gateway_rejected'}
    for event in events:
        if event.get('event') in immediate:
            signals.add(event['event'])
    if sum(e.get('event') == 'sign_in_failure' for e in events) > 50:
        signals.add('sign_in_failures')
    actors = collections.Counter(e.get('actor') for e in events if e.get('event') == 'account_changed')
    if any(value > 20 for value in actors.values()):
        signals.add('account_changed')
    return signals


class Store:
    def __init__(self, config):
        self.config = config

    def request(self, method, key, body=b''):
        c = self.config
        host = c['account'] + '.r2.cloudflarestorage.com'
        path = '/' + c['bucket'] + '/' + urllib.parse.quote(key, safe='/~')
        now = dt.datetime.now(dt.timezone.utc)
        stamp, day = now.strftime('%Y%m%dT%H%M%SZ'), now.strftime('%Y%m%d')
        digest = hashlib.sha256(body).hexdigest()
        headers = {'host': host, 'x-amz-content-sha256': digest, 'x-amz-date': stamp}
        signed = ';'.join(sorted(headers))
        canonical = '\n'.join([method, path, '', ''.join(k + ':' + headers[k] + '\n' for k in sorted(headers)), signed, digest])
        scope = day + '/auto/s3/aws4_request'
        string = '\n'.join(['AWS4-HMAC-SHA256', stamp, scope, hashlib.sha256(canonical.encode()).hexdigest()])
        secret = ('AWS4' + c['secretAccessKey']).encode()
        for part in [day, 'auto', 's3', 'aws4_request']:
            secret = hmac.new(secret, part.encode(), hashlib.sha256).digest()
        signature = hmac.new(secret, string.encode(), hashlib.sha256).hexdigest()
        headers['Authorization'] = f"AWS4-HMAC-SHA256 Credential={c['accessKeyId']}/{scope}, SignedHeaders={signed}, Signature={signature}"
        request = urllib.request.Request('https://' + host + path, data=body if method == 'PUT' else None, headers=headers, method=method)
        with urllib.request.urlopen(request, timeout=60) as response:
            return response.read()


def db_command(config, *args):
    return ['docker', 'exec', '-i', config.get('dbContainer', config['project'] + '-db-1'), 'sh', '-c',
                'export PGPASSWORD="$(cat "$POSTGRES_PASSWORD_FILE")"; exec "$@"',
                'sh', *args]


def db(config, *args, input=None):
    return run(db_command(config, *args), input=input)


def sql(config, statement, database='forma', snapshot=None):
    if snapshot:
        if not re.fullmatch(r'[0-9A-Fa-f]+-[0-9A-Fa-f]+-[0-9A-Fa-f]+', snapshot):
            raise ValueError('Invalid database snapshot')
        statement = f"BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY; SET TRANSACTION SNAPSHOT '{snapshot}'; {statement}; COMMIT;"
    return db(config, 'psql', '-h', '127.0.0.1', '-U', 'forma_bootstrap', '-d', database,
              '-qAt', '-v', 'ON_ERROR_STOP=1', '-c', statement).decode().strip()


def fingerprint(config, database='forma', snapshot=None):
    # Fingerprints cover every table without exposing its rows or identifiers.
    tables = sql(config, "SELECT tablename FROM pg_tables WHERE schemaname='public' ORDER BY tablename", database, snapshot).splitlines()
    values = []
    for table in tables:
        if not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*', table):
            raise ValueError('Unexpected table name')
        statement = f'''SELECT md5(coalesce(string_agg(to_jsonb(t)::text, E'\\n' ORDER BY to_jsonb(t)::text), '')) FROM "{table}" t'''
        values.append(table + ':' + sql(config, statement, database, snapshot))
    return hashlib.sha256('\n'.join(values).encode()).hexdigest()


@contextmanager
def exported_snapshot(config):
    process = subprocess.Popen(db_command(config, 'psql', '-h', '127.0.0.1', '-U', 'forma_bootstrap', '-d', 'forma', '-qAt', '-v', 'ON_ERROR_STOP=1'),
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    try:
        process.stdin.write('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\nSELECT pg_export_snapshot();\n')
        process.stdin.flush()
        snapshot = process.stdout.readline().strip()
        if not re.fullmatch(r'[0-9A-Fa-f]+-[0-9A-Fa-f]+-[0-9A-Fa-f]+', snapshot):
            raise RuntimeError('Could not export a consistent backup snapshot')
        yield snapshot
    finally:
        try:
            process.communicate('ROLLBACK;\n', timeout=15)
        except Exception:
            process.kill()
            process.wait()


def verify_restored(manifest, actual_fingerprint, project):
    if manifest.get('project') != project or manifest.get('databaseFingerprint') != actual_fingerprint:
        raise ValueError('Restore differs from signed backup-time integrity evidence')


def container_healthy(name):
    try:
        data = json.loads(run(['docker', 'inspect', name], timeout=15))[0]
        return bool(data['State']['Running'] and data['State'].get('Health', {}).get('Status', 'healthy') == 'healthy')
    except Exception:
        return False


def container_running(name):
    try:
        data = json.loads(run(['docker', 'inspect', name], timeout=15))[0]
        # Running stays true through a restart; only a settled "running" status means docker exec can work.
        return bool(data['State']['Running']) and data['State'].get('Status') == 'running'

    except Exception:
        return False


def probe_succeeds(argv, timeout=15):
    # A wedged API makes docker exec hang. Count that as a failed probe instead of aborting the whole run,
    # which would skip the state write and keep the failure counters from ever reaching the alert threshold.
    try:
        return subprocess.run(argv, capture_output=True, timeout=timeout).returncode == 0
    except (subprocess.TimeoutExpired, OSError):
        return False


def captured_output(argv, timeout=15):
    try:
        result = subprocess.run(argv, capture_output=True, timeout=timeout)
        return result.stdout + result.stderr
    except (subprocess.TimeoutExpired, OSError):
        return b''


def tunnel_ready(config):
    # cloudflared's /ready is 200 only while an edge connection is registered; the API shares its network.
    try:
        probe = subprocess.run(['docker', 'exec', config['project'] + '-api-1', 'node', '-e',
            "fetch('http://cloudflared:20241/ready').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"], capture_output=True, timeout=15)
    except Exception:
        return False
    return probe.returncode == 0


def tunnel_signal(previous, ready):
    previous['tunnelFailures'] = 0 if ready else previous.get('tunnelFailures', 0) + 1
    return previous['tunnelFailures'] >= 2


def tunnel_judgement(previous, api_running, probe):
    # The probe runs docker exec into the API container, so a stopped API would look like a tunnel fault.
    # Skip the judgement for that run and leave the counter untouched; the API is reported by its own signals.
    if not api_running:
        return False
    return tunnel_signal(previous, probe())


def api_ready_command(config):
    # /readyz runs SELECT 1 under a short timeout. /healthz is liveness only and proves nothing about the database.
    return ['docker', 'exec', config['project'] + '-api-1', 'node', '-e',
            "fetch('http://127.0.0.1:3000/readyz').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"]


def backup(config):
    store = Store(config)
    stamp = dt.datetime.now(dt.timezone.utc).strftime('%Y%m%dT%H%M%SZ')
    key = f"archives/{config['project']}-{stamp}.dump.age"
    with tempfile.TemporaryDirectory(prefix='forma-backup-') as directory:
        archive = pathlib.Path(directory) / 'archive.age'
        with exported_snapshot(config) as snapshot:
            expected_fingerprint = fingerprint(config, snapshot=snapshot)
            dump = subprocess.Popen(db_command(config, 'pg_dump', '-h', '127.0.0.1', '-U', 'forma_bootstrap', '-d', 'forma', '-Fc', '--no-owner', '--no-privileges', '--snapshot=' + snapshot), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            try:
                encrypted = subprocess.run([config['age'], '-r', config['recipient'], '-o', str(archive)], stdin=dump.stdout, capture_output=True, timeout=120)
                dump.stdout.close()
                dump.communicate(timeout=120)
                if dump.returncode or encrypted.returncode:
                    raise RuntimeError('Database dump or encryption failed')
            finally:
                if dump.poll() is None:
                    dump.kill()
                    dump.wait()
        if archive.stat().st_size > 64 * 1024 * 1024:
            raise RuntimeError('Encrypted archive exceeds initial-host backup capacity; review capacity')
        contents = archive.read_bytes()
        manifest = {'archive': key, 'sha256': hashlib.sha256(contents).hexdigest(), 'createdAt': stamp,
                    'project': config['project'], 'databaseFingerprint': expected_fingerprint}
        manifest_bytes = (json.dumps(manifest, sort_keys=True) + '\n').encode()
        manifest_file = pathlib.Path(directory) / 'manifest.json'
        manifest_file.write_bytes(manifest_bytes)
        signature = run(['openssl', 'pkeyutl', '-sign', '-rawin', '-inkey', config['signingKey'], '-in', str(manifest_file)])
        store.request('PUT', key, contents)
        store.request('PUT', key + '.json', manifest_bytes)
        store.request('PUT', key + '.sig', signature)
        # Read the real uploaded objects before recording success.
        verify_uploaded_backup(store, key, manifest_bytes, signature)
        store.request('PUT', 'latest.json', manifest_bytes)
        print(json.dumps({'encryptedOffHostBackup': True, 'signatureUploaded': True, 'archive': key}))
        return key


def restore(config, key, identity_file):
    database = 'forma_restore_' + dt.datetime.now(dt.timezone.utc).strftime('%Y%m%dT%H%M%SZ')
    validate_restore(database, key)
    store = Store(config)
    contents = store.request('GET', key)
    manifest_bytes = store.request('GET', key + '.json')
    manifest = json.loads(manifest_bytes)
    if manifest.get('archive') != key:
        raise ValueError('Signed archive name differs from requested backup')
    verify_archive(manifest, contents)
    with tempfile.TemporaryDirectory(prefix='forma-restore-') as directory:
        root = pathlib.Path(directory)
        for name, data in [('archive.age', contents), ('manifest.json', manifest_bytes), ('manifest.sig', store.request('GET', key + '.sig'))]:
            (root / name).write_bytes(data)
        verify_manifest_signature(config, root / 'manifest.json', root / 'manifest.sig')
        db(config, 'createdb', '-h', '127.0.0.1', '-U', 'forma_bootstrap', database)
        try:
            decrypted = subprocess.Popen([config['age'], '-d', '-i', identity_file, str(root / 'archive.age')], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            restored = subprocess.run(db_command(config, 'pg_restore', '-h', '127.0.0.1', '-U', 'forma_bootstrap', '-d', database, '--exit-on-error', '--no-owner', '--no-privileges'), stdin=decrypted.stdout, capture_output=True)
            decrypted.stdout.close()
            decrypted.communicate(timeout=120)
            if decrypted.returncode or restored.returncode:
                raise RuntimeError('Decryption or isolated restore failed')
            verify_restored(manifest, fingerprint(config, database), config['project'])
            print(json.dumps({'offHostRestoreVerified': True, 'signedSnapshotMatches': True, 'liveDatabaseNotTargeted': True}))
        finally:
            db(config, 'dropdb', '-h', '127.0.0.1', '-U', 'forma_bootstrap', database)


def alert(config, signals, test=False):
    if not signals:
        return
    subject = '[FORMA OPERATIONS' + (' TEST' if test else '') + '] ' + config['project']
    text = 'FORMA requires attention.\n\nSignals: ' + ', '.join(sorted(signals)) + '\n\nCheck the private host logs and docs/security/incident-response.md. No member data is included.'
    body = json.dumps({'from': {'name': 'FORMA Operations', 'address': config['emailFrom']}, 'to': config['alertTo'], 'subject': subject, 'text': text,
                       'html': '<div style="font:16px Arial;background:#f5f7ef;padding:32px;color:#242a20"><h1>FORMA operations</h1><p>' + text.replace('\n', '<br>') + '</p></div>'}).encode()
    request = urllib.request.Request(f"https://api.cloudflare.com/client/v4/accounts/{config['account']}/email/sending/send", data=body,
        headers={'Authorization': 'Bearer ' + config['emailToken'], 'Content-Type': 'application/json'}, method='POST')
    with urllib.request.urlopen(request, timeout=30) as response:
        result = json.load(response)
    accepted = result.get('result', {})
    if not result.get('success') or config['alertTo'] not in accepted.get('queued', []) + accepted.get('delivered', []):
        raise RuntimeError('Operations alert was not accepted')
    print(json.dumps({'alertAccepted': True, 'signals': sorted(signals), 'test': test}))


def read_monitor_state(state_file):
    empty = {'failures': 0, 'lastAlert': {}}
    try:
        state = json.loads(state_file.read_text())
        if not isinstance(state, dict):
            return empty, True
        for key in ('failures', 'healthFailures', 'tunnelFailures'):
            count = state.get(key, 0)
            if type(count) is not int or count < 0:
                return empty, True
        alerts = state.get('lastAlert', {})
        if not isinstance(alerts, dict) or any(
            type(stamp) not in (float, int) or not 0 <= stamp < float('inf')
            for stamp in alerts.values()
        ):
            return empty, True
        return {**empty, **state}, False
    except FileNotFoundError:
        return empty, False
    except ValueError:
        return empty, True


def write_monitor_state(state_file, state):
    # Use the same directory so replacement is atomic even on a separate volume.
    with tempfile.NamedTemporaryFile(
        mode='w', encoding='utf-8', dir=state_file.parent, prefix=f'.{state_file.name}.',
        delete=False
    ) as temporary:
        pending = pathlib.Path(temporary.name)
        try:
            json.dump(state, temporary)
            temporary.flush()
            os.fsync(temporary.fileno())
            os.replace(pending, state_file)
        finally:
            pending.unlink(missing_ok=True)


def monitor(config):
    state_file = pathlib.Path(config['stateFile'])
    previous, invalid_state = read_monitor_state(state_file)
    signals = set()
    if invalid_state:
        signals.add('monitor_state_invalid')
        print(json.dumps({'event': 'monitor_state_invalid'}), file=sys.stderr)
    statuses = []
    for service in ['api', 'db', 'cloudflared']:
        statuses.append(container_healthy(config['project'] + '-' + service + '-1'))
    previous['failures'] = 0 if all(statuses) else previous['failures'] + 1
    if previous['failures'] >= 2:
        signals.add('backend_unhealthy')
    # Trusted local API probe uses /readyz, which includes the database SELECT 1; /healthz is liveness only.
    if not probe_succeeds(api_ready_command(config)):
        previous['healthFailures'] = previous.get('healthFailures', 0) + 1
        if previous['healthFailures'] >= 2:
            signals.add('database_or_api_unhealthy')
    else:
        previous['healthFailures'] = 0
    logs = captured_output(['docker', 'logs', '--since', '5m', '--tail', '5000', config['project'] + '-api-1'])
    events = []
    for line in logs.decode(errors='replace').splitlines():
        try:
            event = json.loads(line)
            if event.get('msg') == 'auth email suppressed by budget':
                events.append({'event': 'email_suppressed'})
            elif event.get('event'):
                events.append(event)
        except ValueError:
            continue
    signals.update(security_signals(events))
    pglogs = captured_output(['docker', 'logs', '--since', '5m', '--tail', '500', config['project'] + '-db-1'])
    if re.search(rb'password authentication failed|too many clients|remaining connection slots', pglogs):
        signals.add('database_auth_or_connection_limit')
    if tunnel_judgement(previous, container_running(config['project'] + '-api-1'), lambda: tunnel_ready(config)):
        signals.add('tunnel_error')
    archive_signal = backup_signal(config)
    if archive_signal:
        signals.add(archive_signal)
    disk = os.statvfs(config['directory'])
    if disk.f_bavail / disk.f_blocks < 0.15:
        signals.add('disk_capacity')
    now = dt.datetime.now(dt.timezone.utc).timestamp()
    fresh = {s for s in signals if now - previous['lastAlert'].get(s, 0) > 3600}
    try:
        alert(config, fresh)
        # Only delivered alerts start a suppression window; an undelivered one must be retried on the next run.
        for signal in fresh:
            previous['lastAlert'][signal] = now
    finally:
        # Persist failure counters even when the send raises, so consecutive failures keep counting.
        write_monitor_state(state_file, previous)
    print(json.dumps({'monitorSignals': sorted(signals), 'healthy': not signals}))


def main():
    os.umask(0o077)
    config_file, command = sys.argv[1:3]
    config = json.loads(pathlib.Path(config_file).read_text())
    if command == 'backup':
        try:
            backup(config)
        except Exception:
            alert(config, {'backup_failed'})
            raise
    elif command == 'restore':
        restore(config, sys.argv[3], sys.argv[4])
    elif command == 'monitor':
        monitor(config)
    elif command == 'test-alert':
        alert(config, {'launch_delivery_test'}, test=True)
    else:
        raise ValueError('Unknown operations command')


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        # Do not print subprocess output or exception bodies containing secrets.
        print('FORMA operations failed: ' + type(error).__name__, file=sys.stderr)
        sys.exit(1)

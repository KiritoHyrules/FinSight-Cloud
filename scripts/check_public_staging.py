"""Auxiliar offline para revisar el índice Git; no certifica ausencia de secretos."""
import re
import subprocess
import sys
from pathlib import PurePosixPath, Path

def git(*args):
    return subprocess.check_output(['git', *args])

def main():
    try:
        root = Path(git('rev-parse','--show-toplevel').decode().strip()).resolve()
        if not all((root / x).is_file() for x in ('KANBAN.md','AGENTS.md','scripts/check_public_staging.py')) or (root / 'REFERENCIAS_PRIVADAS').exists():
            print('Raíz Git incorrecta; no publicar el workspace padre.'); return 2
        entries = git('-C', str(root), 'ls-files', '--stage', '-z').decode('utf-8').split('\0')
    except (OSError, subprocess.CalledProcessError):
        print('Ejecutar dentro de un repo Git, después de staging.'); return 2
    blocked = {'input','raw','data','expected','artifacts','logs','dist','.local','.private','referencias_privadas','pc4_handoff','.snowflake','.opencode'}
    ext = {'.zip','.pdf','.docx','.xlsx','.parquet','.jsonl','.pem','.key','.pfx','.p12','.pkl','.joblib','.log','.ppk','.kdbx'}
    secret = re.compile(rb'-----BEGIN (?:RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----|\b(?:ghp_|github_pat_|sk-proj-|xoxb-)[A-Za-z0-9_\-]{16,}|\bAKIA[A-Z0-9]{16}\b')
    issues=[]
    for entry in filter(None, entries):
        metadata, name = entry.split('\t', 1)
        mode, oid, stage = metadata.split()
        p=PurePosixPath(name); parts={s.lower() for s in p.parts}; low=p.name.lower()
        if mode not in {'100644', '100755'} or (root / name).is_symlink() or parts & blocked or p.suffix.lower() in ext or (low.startswith('.env') and low!='.env.example') or low in {'connections.toml','config.toml','opencode.json','opencode.jsonc'} or (p.suffix.lower()=='.csv' and not name.startswith('docs/matrices/')):
            issues.append((name,'ruta o formato restringido')); continue
        if stage != '0':
            issues.append((name,'no se pudo revisar el índice')); continue
        try: content=git('-C', str(root), 'cat-file', 'blob', oid)
        except subprocess.CalledProcessError:
            issues.append((name,'no se pudo revisar el índice')); continue
        if secret.search(content): issues.append((name,'posible secreto (valor no mostrado)'))
    for name,reason in issues: print(f'REVISAR: {name}: {reason}')
    print(f'{len(issues)} alertas auxiliares. Revisión manual de contenido e historial obligatoria.')
    return 1 if issues else 0
if __name__ == '__main__': sys.exit(main())

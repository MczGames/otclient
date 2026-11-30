"""Gera data.zip e data.version (assets do APK) com os dados do cliente. Rodar na raiz do cliente.

SERVIDOR_APK=http://IP:8088/login define o servidor que aparece preenchido no login do celular.
"""
import hashlib
import json
import os
import zipfile
from pathlib import Path

DESTINO = Path('android/app/src/main/assets')
RAIZES = ['data', 'mods', 'modules']
ARQUIVOS = ['init.lua', 'otclientrc.lua', 'cacert.pem', 'config.ini']


def main():
    if not any(Path('data/things').glob('*/*')):
        raise SystemExit('Faltam os assets em data/things (rode o atualizar.ps1 ou copie data/things/1525).')
    conteudo = []
    for raiz in RAIZES:
        conteudo += [p for p in sorted(Path(raiz).rglob('*')) if p.is_file()]
    conteudo += [Path(a) for a in ARQUIVOS if Path(a).exists()]

    servidor = os.environ.get('SERVIDOR_APK', '').strip()
    extras = {}
    if servidor:
        extras['data/servidor.json'] = json.dumps(
            {'host': servidor, 'port': 80, 'protocol': 1525, 'httpLogin': True}).encode()

    DESTINO.mkdir(parents=True, exist_ok=True)
    resumo = hashlib.sha256()
    with zipfile.ZipFile(DESTINO / 'data.zip', 'w', zipfile.ZIP_DEFLATED) as z:
        for p in conteudo:
            nome = p.as_posix()
            dados = extras.pop(nome, None) or p.read_bytes()
            resumo.update(nome.encode() + b'\0' + dados)
            z.writestr(nome, dados)
        for nome, dados in extras.items():
            resumo.update(nome.encode() + b'\0' + dados)
            z.writestr(nome, dados)
    (DESTINO / 'data.version').write_text(resumo.hexdigest())
    print(f'data.zip: {(DESTINO / "data.zip").stat().st_size / 1e6:.1f} MB, versao {resumo.hexdigest()[:12]}')


if __name__ == '__main__':
    main()

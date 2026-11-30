"""Gera data.zip e data.version (assets do APK) com os dados do cliente. Rodar na raiz do cliente.

SERVIDOR_APK=http://IP:8088/login define o servidor que aparece preenchido no login do celular.
PORTA_PATCH=8092 liga a atualizacao pelo celular (ver publicar_patch.py).
"""
import hashlib
import json
import os
import zipfile
from pathlib import Path

from comum import SERVIDOR, arquivos_do_jogo, versao_nativa

DESTINO = Path('android/app/src/main/assets')


def main():
    conteudo = {nome: p.read_bytes() for nome, p in arquivos_do_jogo('.').items()}
    servidor = os.environ.get('SERVIDOR_APK', '').strip()
    if servidor:
        dados = {'host': servidor, 'port': 80, 'protocol': 1525, 'httpLogin': True, 'nativo': versao_nativa('.')}
        if os.environ.get('PORTA_PATCH'):
            dados['portaPatch'] = int(os.environ['PORTA_PATCH'])
        conteudo[SERVIDOR] = json.dumps(dados).encode()

    DESTINO.mkdir(parents=True, exist_ok=True)
    resumo = hashlib.sha256()
    with zipfile.ZipFile(DESTINO / 'data.zip', 'w', zipfile.ZIP_DEFLATED) as z:
        for nome, dados in conteudo.items():
            resumo.update(nome.encode() + b'\0' + dados)
            z.writestr(nome, dados)
    (DESTINO / 'data.version').write_text(resumo.hexdigest())
    print(f'data.zip: {(DESTINO / "data.zip").stat().st_size / 1e6:.1f} MB, versao {resumo.hexdigest()[:12]}')


if __name__ == '__main__':
    main()

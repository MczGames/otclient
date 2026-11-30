"""O que vai no APK e no patch, e a impressao digital da parte nativa. Usado por empacotar_dados.py e publicar_patch.py."""
import hashlib
from pathlib import Path

RAIZES = ['data', 'mods', 'modules']
ARQUIVOS = ['init.lua', 'otclientrc.lua', 'cacert.pem', 'config.ini']
# So existe dentro do APK (servidor padrao e versao nativa): o patch nunca mexe nele.
SERVIDOR = 'data/servidor.json'

# Tudo que entra na compilacao. Se mudar, o patch nao basta e o jogador precisa de um APK novo.
NATIVO = ['src', 'cmake', 'overlay-ports', 'CMakeLists.txt', 'vcpkg.json', 'android/build.gradle',
          'android/app/build.gradle.kts', 'android/app/src/main']
IGNORADOS = ('android/app/src/main/assets/',)


def arquivos_do_jogo(raiz):
    raiz = Path(raiz)
    lista = []
    for pasta in RAIZES:
        lista += [p for p in (raiz / pasta).rglob('*') if p.is_file()]
    lista += [raiz / a for a in ARQUIVOS if (raiz / a).exists()]
    nomes = {p.relative_to(raiz).as_posix(): p for p in lista}
    nomes.pop(SERVIDOR, None)
    if not any(n.startswith('data/things/') for n in nomes):
        raise SystemExit('Faltam os assets em data/things (rode o atualizar.ps1 ou copie data/things/1525).')
    return dict(sorted(nomes.items()))


def versao_nativa(raiz):
    raiz = Path(raiz)
    achados = {}
    for item in NATIVO:
        p = raiz / item
        for f in ([p] if p.is_file() else p.rglob('*')):
            nome = f.relative_to(raiz).as_posix()
            if f.is_file() and not nome.startswith(IGNORADOS) and f.name != 'gitinfo.h':
                achados[nome] = f
    h = hashlib.sha256()
    for nome, f in sorted(achados.items()):
        # sem diferenca entre o checkout do Windows (CRLF) e o do Linux
        h.update(nome.encode() + b'\0' + f.read_bytes().replace(b'\r\n', b'\n') + b'\0')
    return h.hexdigest()[:16]

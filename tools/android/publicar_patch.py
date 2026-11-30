"""Publica os dados e o Lua do cliente para os celulares baixarem ao abrir o jogo.

  python tools/android/publicar_patch.py <pasta de saida> [--apk arquivo.apk]

Com --apk, publica tambem o APK e anota a versao nativa dele. Sem, confere se a parte nativa do cliente ainda e a do
ultimo APK publicado: se mudou, o patch nao serve e e preciso compilar um APK novo.
"""
import argparse
import hashlib
import json
import os
import shutil
import sys
import zlib
from pathlib import Path

from comum import arquivos_do_jogo, versao_nativa

RAIZ = Path(__file__).resolve().parents[2]


def grava(caminho, texto):
    tmp = caminho.with_suffix('.tmp')
    tmp.write_text(texto, encoding='ascii')
    os.replace(tmp, caminho)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('saida', type=Path)
    ap.add_argument('--apk', type=Path)
    args = ap.parse_args()
    args.saida.mkdir(parents=True, exist_ok=True)

    nativo = versao_nativa(RAIZ)
    anotado = args.saida / 'apk.json'
    if args.apk:
        tmp = args.saida / 'fusion-legacy.apk.tmp'
        shutil.copyfile(args.apk, tmp)
        os.replace(tmp, args.saida / 'fusion-legacy.apk')
        grava(anotado, json.dumps({'nativo': nativo}))
    elif not anotado.exists() or json.loads(anotado.read_text())['nativo'] != nativo:
        sys.exit('A parte nativa do cliente (C++/Kotlin) mudou desde o ultimo APK. Rode scripts\\compilar-apk.ps1.')

    manifesto, resumo, dados = {}, hashlib.sha256(), {}
    for nome, p in arquivos_do_jogo(RAIZ).items():
        dados[nome] = p.read_bytes()
        crc = f'{zlib.crc32(dados[nome]):x}'
        manifesto['/' + nome] = crc
        resumo.update(f'{nome}\0{crc}\0'.encode('utf-8'))
    pasta = 'v-' + resumo.hexdigest()[:12]

    destino = args.saida / pasta
    if not destino.exists():
        tmp = args.saida / (pasta + '.tmp')
        shutil.rmtree(tmp, ignore_errors=True)
        for nome, conteudo in dados.items():
            f = tmp / nome
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_bytes(conteudo)
        tmp.rename(destino)
    destino.touch()

    # o manifesto entra por ultimo: quem esta baixando a versao anterior termina sem misturar arquivos
    grava(args.saida / 'manifesto.json', json.dumps(
        {'pasta': pasta, 'nativo': nativo, 'apk': 'fusion-legacy.apk', 'keepFiles': True, 'files': manifesto}))
    antigas = [d for d in args.saida.glob('v-*') if d.is_dir() and d.suffix != '.tmp']
    for d in sorted(antigas, key=lambda d: d.stat().st_mtime, reverse=True)[2:]:
        shutil.rmtree(d)
    print(f'Publicado {pasta}: {len(manifesto)} arquivos, nativo {nativo}')


if __name__ == '__main__':
    main()

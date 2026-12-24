"""Redueix les imatges incrustades d'un arbre per a la versió web. No modifica l'original.

Ús: python -I reduir.py <arbre.html> [<web.toml>]   (el resultat surt per la sortida estàndard)
`web.toml` (opcional, privat) té una taula [resolucio] amb el costat més llarg, en píxels,
dels fitxers que necessiten més detall: "nom-del-fitxer.jpg" = 2400
"""
import base64, io, pathlib, re, sys, tomllib
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageOps

COSTAT, QUALITAT = 1600, 60
# Els escaneigs ja arriben comprimits en WebP: a la web s'hi aplica una compressió més forta, encara llegible.
# Els fitxers de `web.toml` no la tenen, perquè la lletra és massa petita o massa fluixa.
QUALITAT_ESCANEIG = 25
IMATGE = re.compile(r'(?:"([^"\n]+)":\s*)?"data:image/(?:jpeg|png|webp);base64,([A-Za-z0-9+/=]+)"')


def redueix(dades, costat, qualitat):
    imatge = ImageOps.exif_transpose(Image.open(io.BytesIO(dades)))
    if imatge.mode != 'RGB':
        imatge = imatge.convert('RGBA')
        fons = Image.new('RGB', imatge.size, 'white')
        fons.paste(imatge, mask=imatge.getchannel('A'))
        imatge = fons
    imatge.thumbnail((costat, costat), Image.LANCZOS)
    sortida = io.BytesIO()
    imatge.save(sortida, 'WEBP', quality=qualitat)
    return sortida.getvalue()


def main():
    text = pathlib.Path(sys.argv[1]).read_text(encoding='utf-8')
    config = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else None
    excepcions = tomllib.loads(config.read_text(encoding='utf-8')).get('resolucio', {}) if config and config.exists() else {}
    trobades = list(IMATGE.finditer(text))
    if len(trobades) != text.count('data:image/'):
        raise SystemExit('Hi ha imatges en un format que no es reconeix; cal revisar reduir.py.')
    desconegudes = set(excepcions) - {m[1] for m in trobades}
    if desconegudes:
        raise SystemExit(f'web.toml anomena fitxers que no són a l’arbre: {", ".join(sorted(desconegudes))}')

    def feina(m):
        original = base64.b64decode(m[2])
        escaneig = 'data:image/webp' in m[0][:200] and m[1] not in excepcions
        nova = redueix(original, excepcions.get(m[1], COSTAT), QUALITAT_ESCANEIG if escaneig else QUALITAT)
        if len(nova) >= len(original):
            return m[0]
        clau = m[0][:m[0].index('data:')]
        return f'{clau}data:image/webp;base64,{base64.b64encode(nova).decode()}"'

    parts, fi = [], 0
    with ThreadPoolExecutor(4) as fils:
        for m, nou in zip(trobades, fils.map(feina, trobades)):
            parts += [text[fi:m.start()], nou]
            fi = m.end()
    resultat = ''.join([*parts, text[fi:]]).encode('utf-8')
    print(f'{len(trobades)} imatges: de {len(text) / 1e6:.0f} MB a {len(resultat) / 1e6:.0f} MB.', file=sys.stderr)
    sys.stdout.buffer.write(resultat)


if __name__ == '__main__':
    main()

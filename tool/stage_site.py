"""Stage the hosted Flutter app with a release-specific asset base.

Run after flutter build web. The standalone HTML bundle reads the unmodified
build tree directly. Keep unprefixed assets for cached older bootstraps.
"""
import argparse
import json
import re
import shutil
from pathlib import Path


def publishable(path: Path) -> bool:
    return (path.is_file() and not path.name.startswith(('.', 'skwasm'))
            and not path.name.endswith('.symbols')
            and path.name != 'flutter_service_worker.js')


SITE = 'https://ghareeb-community.lastinglapis1.chatgpt.site/'


def stage(source: Path, output: Path, origin: str = SITE) -> None:
    if not re.fullmatch(r'https://[a-z0-9.-]+/', origin):
        raise ValueError('Expected an https origin ending with a slash')
    number = json.loads((source / 'version.json').read_text())['build_number']
    if not re.fullmatch('[0-9]+', number):
        raise ValueError('Expected a numeric Flutter build number')
    prefix = f'ghareeb-{int(number):03d}/'
    bootstrap = (source / 'flutter_bootstrap.js').read_text()
    index = (source / 'index.html').read_text()
    marker = 'const config = {canvasKitBaseUrl:'
    script = 'src="flutter_bootstrap.js"'
    if bootstrap.count(marker) != 1 or index.count(script) != 1:
        raise ValueError('Expected the Ghareeb web bootstrap and index')
    if 'canvasKitBaseUrl:"canvaskit/"' not in bootstrap:
        raise ValueError('Renderer must be bundled locally')
    fonts = json.loads((source / 'assets/FontManifest.json').read_text())
    if not {'Roboto', 'Arabic'} <= {item['family'] for item in fonts}:
        raise ValueError('Missing required fonts')
    for family in fonts:
        for font in family['fonts']:
            if not (source / 'assets' / font['asset']).is_file():
                raise ValueError('Missing font file')
    for path in source.rglob('*'):
        if not publishable(path):
            continue
        target = output / path.relative_to(source)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
    shutil.copytree(source / 'assets', output / prefix / 'assets', dirs_exist_ok=True)
    config = 'const config = {assetBase:"' + prefix + '",canvasKitBaseUrl:'
    (output / 'flutter_bootstrap.js').write_text(bootstrap.replace(marker, config))
    versioned = f'src="flutter_bootstrap.js?v={number}"'
    # Public link previews always use the same generic image and copy. No
    # member identifiers, message excerpts, answers or invite codes.
    preview = f"""  <link rel="canonical" href="{origin}">
  <meta property="og:type" content="website">
  <meta property="og:locale" content="ar_EG">
  <meta property="og:url" content="{origin}">
  <meta property="og:site_name" content="غريب">
  <meta property="og:title" content="غريب · لو كنت مكاني، كنت هتعمل إيه؟">
  <meta property="og:description" content="احكي موقف، اسمع رد مختلف، واتعرّف على الناس من طريقة تعاملهم من غير صور أو أسماء حقيقية.">
  <meta property="og:image" content="{origin}icons/Icon-512.png">
  <meta property="og:image:alt" content="شعار غريب">
  <meta name="twitter:card" content="summary">
"""
    index = index.replace('</head>', preview + '</head>', 1)
    (output / 'index.html').write_text(index.replace(script, versioned), encoding='utf-8')
    (output / 'robots.txt').write_text(
        'User-agent: *\nDisallow: /api/\nDisallow: /*?*\n'
        f'Sitemap: {origin}sitemap.xml\n')
    (output / 'sitemap.xml').write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
        f'<url><loc>{origin}</loc></url></urlset>\n')



if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', nargs='?', type=Path, default=Path('build/web'))
    parser.add_argument('output', nargs='?', type=Path, default=Path('dist'))
    parser.add_argument('--origin', default=SITE)
    args = parser.parse_args()
    stage(args.source, args.output, args.origin)

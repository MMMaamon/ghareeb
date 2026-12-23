"""Build a local single-file copy of the GHAREEB_DEMO Flutter web release.

Usage: python3 bundle.py build/web Ghareeb.html
Uses the full CanvasKit renderer and the original Flutter loader. Every asset
is embedded. Open the result locally in a modern Chromium browser. The browser
owns storage for file URLs, so keep the same browser, profile and file path.
"""
import argparse
import base64
import gzip
import json
import mimetypes
import re
from pathlib import Path

PAGE = """<!doctype html>
<html lang="ar" dir="rtl"><head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline' 'wasm-unsafe-eval' blob:; style-src 'unsafe-inline'; img-src data: blob:; font-src data: blob:; worker-src blob:; connect-src 'none'; base-uri 'none'; form-action 'none'">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="theme-color" content="#210751">
<link rel="icon" href="data:image/png;base64,{{icon}}">
<title>غريب</title>
{{style}}</head>
<body>
{{startup}}
<script>{{vault}}</script>
<script>
{{loader}}
</script>
<script id="archive" type="application/json">{{archive}}</script>
<script>
(async () => {
  try {
    const packed = document.getElementById('archive');
    const archive = JSON.parse(packed.textContent);
    packed.remove();

    async function unpack(name) {
      const [type, encoded] = archive[name];
      const binary = atob(encoded);
      const bytes = new Uint8Array(binary.length);
      for (let i=0; i<binary.length; i++) bytes[i] = binary.charCodeAt(i);
      const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
      const buffer = await new Response(stream).arrayBuffer();
      return new Blob([buffer], {type});
    }

    // The Dart web engine fetches asset manifests and fonts by URL. Only
    // accept exact paths from this file's embedded package, never the network.
    const assets = new Map(Object.keys(archive).filter(k => k.startsWith('assets/'))
      .map(k => [new URL(k, document.baseURI).href, k]));
    window.fetch = async (input) => {
      const url = new URL(input instanceof Request ? input.url : input, document.baseURI);
      url.search = ''; url.hash = '';
      const name = assets.get(url.href);
      if (!name) return new Response('', {status:404});
      const data = await unpack(name);
      return new Response(data, {headers:{'Content-Type': data.type, 'Content-Length': String(data.size)}});
    };

    const [runtime, wasm, main] = await Promise.all([
      unpack('canvaskit/canvaskit.js'), unpack('canvaskit/canvaskit.wasm'), unpack('main.dart.js')
    ]);
    // The asset fetch hook retains the archive throughout the session.
    // Release the large one-use entries once decoded.
    delete archive['canvaskit/canvaskit.js'];
    delete archive['canvaskit/canvaskit.wasm'];
    delete archive['main.dart.js'];
    const moduleUrl = URL.createObjectURL(runtime);
    const canvasKit = (await import(moduleUrl)).default;
    const module = await WebAssembly.compile(await wasm.arrayBuffer());
    window.flutterCanvasKit = await canvasKit({
      instantiateWasm(imports, ready) {
        const instance = new WebAssembly.Instance(module, imports);
        ready(instance, module);
        return instance.exports;
      }
    });
    URL.revokeObjectURL(moduleUrl);
    const config = {{config}};
    const entry = URL.createObjectURL(main);
    config.builds[0].mainJsPath = entry;
    addEventListener('flutter-first-frame', () => URL.revokeObjectURL(entry), {once:true});
    window._flutter.buildConfig = config;
    // Keep the local-only renderer config, sharing the hosted recovery UI.
    await window.ghareebStartup.launch({
      renderer:'canvaskit', canvasKitVariant:'full', fontFallbackBaseUrl:'assets/fallback/'
    });
  } catch (_) {
    window.ghareebStartup.failed();
  }
})();
</script></body></html>
"""

def encode(raw):
    return base64.b64encode(raw).decode('ascii')


def bundle(root, destination):
    loader = (root/'flutter.js').read_text(encoding='utf-8').split('//# sourceMappingURL=')[0]
    bootstrap = (root/'flutter_bootstrap.js').read_text(encoding='utf-8')
    match = re.search(r'_flutter.buildConfig\s*=\s*(\{[^\n]+\});', bootstrap)
    if not match or '</script' in loader.lower():
        raise ValueError('Unknown Flutter loader format')
    config = json.loads(match.group(1))
    build = config['builds'][0]
    if not config.get('useLocalCanvasKit') or build != {
            'compileTarget':'dart2js','renderer':'canvaskit','mainJsPath':'main.dart.js'}:
        raise ValueError('Expected a dart2js release with --no-web-resources-cdn')
    paths = [root/n for n in ['canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm', 'main.dart.js']]
    paths.extend(sorted(p for p in (root/'assets').rglob('*') if p.is_file()))
    archive = {}
    for path in paths:
        name = path.relative_to(root).as_posix()
        mime = 'text/javascript' if name.endswith('.js') else mimetypes.guess_type(name)[0] or 'application/octet-stream'
        archive[name] = (mime, encode(gzip.compress(path.read_bytes(), compresslevel=9, mtime=0)))
    if 'assets/FontManifest.json' not in archive:
        raise ValueError('Missing bundled fonts')

    def as_json(value):
        return json.dumps(value, separators=(',',':')).replace('<',r'\u003c')

    index = (root/'index.html').read_text(encoding='utf-8')
    style = re.search(r'<style id="opening-style">.*?</style>', index, re.S)
    startup = re.search(r'<div id="opening">.*?<script id="startup">.*?</script>', index, re.S)
    if not style or not startup or 'icons/Icon-192.png' not in startup.group():
        raise ValueError('Missing shared startup markup')
    logo = 'data:image/png;base64,' + encode((root/'icons/Icon-192.png').read_bytes())
    vault = (root/'gh-vault-49.js').read_text(encoding='utf-8')
    if '</script' in vault.lower() or 'globalThis.ghVault49' not in vault:
        raise ValueError('Missing local message vault')
    output = (PAGE.replace('{{vault}}',vault).replace('{{style}}', style.group())
              .replace('{{startup}}', startup.group().replace('icons/Icon-192.png', logo))
              .replace('{{icon}}', encode((root/'favicon.png').read_bytes()))
              .replace('{{loader}}', loader)
              .replace('{{config}}', as_json(config))
              .replace('{{archive}}', as_json(archive)))
    destination.write_text(output, encoding='utf-8')
    print(f'{destination.name}: {len(archive)} resources, {destination.stat().st_size} bytes')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    bundle(args.root, args.destination)

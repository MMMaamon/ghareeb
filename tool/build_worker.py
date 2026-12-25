"""Package the standalone Ghareeb Worker and its ordered D1 migrations."""
from pathlib import Path
from shutil import copytree


def build_worker(source: Path, target: Path) -> None:
    chunks = []
    for name in ['social', 'chat', 'auth', 'rounds72', 'ties72', 'extra72', 'safety72', 'simple81', 'owner83', 'hub72', 'events72', 'tide86', 'ready86', 'character86', 'defense73', 'help75', 'reported84', 'groups87', 'meet88', 'launch75', 'push73', 'questions86', 'preview86', 'index']:
        code = (source / 'edge' / f'{name}.js').read_text(encoding='utf-8')
        if name in ('social','chat'):
            declaration = f'export async function {name}('
            if code.count(declaration) != 1:
                raise ValueError(f'Unexpected entry point for {name}')
            code = code.replace(declaration, declaration.removeprefix('export '))
        chunks.append(code)
    directory = target / 'dist/server'
    directory.mkdir(exist_ok=True, parents=True)
    (directory / 'index.js').write_text('\n'.join(chunks), encoding='utf-8')
    copytree(source / 'drizzle', target / 'drizzle', dirs_exist_ok=True)


if __name__ == '__main__':
    import sys
    build_worker(Path(__file__).resolve().parents[1], Path(sys.argv[1]))

"""Build a deterministic submission ZIP, from the project directories and files."""
from pathlib import Path
import sys
import zipfile

root = Path(__file__).resolve().parents[1]
output = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else root.parent / "agrodrone-submission.zip"
directories = ("data", "sql", "ops", "queries", "tests", "scripts", "docs")
root_files = (".env.example", ".gitattributes", ".gitignore", "Makefile", "README.md", "docker-compose.yml")
files = [root / name for name in root_files]
for directory in directories:
    files.extend(path for path in (root / directory).iterdir() if path.is_file() and not path.name.startswith("."))
if any(path.is_symlink() for path in files):
    sys.exit("Сборка остановлена: в комплекте обнаружена символическая ссылка")
if output in files:
    sys.exit("Имя архива совпадает с файлом проекта")
temporary = output.with_name(output.name + ".tmp")
with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED) as archive:
    for source in sorted(files):
        relative = source.relative_to(root).as_posix()
        entry = zipfile.ZipInfo(f"agrodrone-db/{relative}", date_time=(2026, 12, 6, 0, 0, 0))
        entry.create_system = 3
        entry.external_attr = (0o100755 if source.suffix == ".sh" else 0o100644) << 16
        archive.writestr(entry, source.read_bytes(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
if temporary.stat().st_size > 524_288_000:
    temporary.unlink()
    sys.exit("Архив превышает лимит 500 МБ")
temporary.replace(output)
print(f"{output} ({output.stat().st_size} байт)")

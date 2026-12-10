
"""Verify that the ER checker rejects a missing relation without touching the deliverable."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
catalog = Path(sys.argv[1]).resolve()
checker = root / "scripts" / "check_er.py"
with tempfile.TemporaryDirectory(dir=root / ".work") as folder:
    scratch = Path(folder)
    shutil.copytree(root / "docs", scratch / "docs", ignore=shutil.ignore_patterns("*.md"))
    mermaid = scratch / "docs" / "er.mmd"
    lines = mermaid.read_text(encoding="utf-8").splitlines()
    for index, line in enumerate(lines):
        if ' : "' in line:
            del lines[index]
            break
    else:
        sys.exit("FAIL: в ER нет внешних ключей для проверки")
    mermaid.write_text("\n".join(lines) + "\n", encoding="utf-8")
    result = subprocess.run([sys.executable, "-X", "utf8", str(checker), str(catalog)],
                            cwd=scratch, capture_output=True, encoding="utf-8", check=False)
    if result.returncode != 1 or "er.mmd не соответствует живой схеме" not in result.stderr:
        sys.exit(f"FAIL: проверка ER пропустила отсутствие связи или упала по другой причине\n{result.stderr}")
print("PASS: отсутствие FK в копии ER обнаружено")

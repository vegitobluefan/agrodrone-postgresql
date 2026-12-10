"""Copy the four untouched UTF-8 CSV streams to ASCII paths for Windows psql."""
from pathlib import Path
from shutil import copyfile

sources = (
    "01_оперативные_рапорты.csv",
    "02_результаты_дешифровки.csv",
    "03_полевые_поручения.csv",
    "04_акты_наземных_обходов.csv",
)
Path(".work").mkdir(exist_ok=True)
for source in sources:
    copyfile(Path("data", source), Path(".work", f"{source[:2]}.csv"))

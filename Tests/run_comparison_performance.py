"""Measure the whole-edit comparison sheet with a large synthetic revision.

The sheet is compiled from the real view code with a small probe added, so the test
checks that only visible rows are rendered. Nothing is saved.
"""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SHEETS = Path("App/Views/ContentView+Sheets.swift")
PROBE_ANCHOR = "}.multilineTextAlignment(.leading)"
PROBE = "}.onAppear { ComparisonProbe.visible.insert(item.id) }.multilineTextAlignment(.leading)"


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="cinecaption-comparison-") as temp:
        temp = Path(temp)
        sources = temp / "Sources"
        shutil.copytree(ROOT / "Sources", sources)
        (sources / "App/CineCaptionApp.swift").unlink()

        sheets = sources / SHEETS
        text = sheets.read_text()
        start = text.index("    func comparisonSheet")
        end = text.index("    var filmAISheet", start)
        text = text[:start] + text[start:end].replace(PROBE_ANCHOR, PROBE) + text[end:]
        sheets.write_text(text)

        binary = temp / "comparison-test"
        files = sorted(str(path) for path in sources.rglob("*.swift"))
        subprocess.run(
            ["swiftc", "-module-cache-path", str(temp / "cache"), *files,
             str(ROOT / "Tests/ComparisonPerformanceTests.swift"), "-o", str(binary),
             "-framework", "SwiftUI", "-framework", "AppKit", "-framework", "Security"],
            check=True,
        )
        subprocess.run([str(binary), *sys.argv[1:]], check=True, timeout=30)


if __name__ == "__main__":
    main()

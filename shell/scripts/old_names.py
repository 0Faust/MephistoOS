"""What the shell, its files and its services were called before (data/old-names.json): what other
people keep under those names — a save on GitHub, a password in the keyring — is still found."""
import json
from pathlib import Path

OLD = json.loads((Path(__file__).resolve().parents[1] / "data/old-names.json").read_text(encoding="utf-8"))

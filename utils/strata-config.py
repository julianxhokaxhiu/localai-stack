import json
import os
from pathlib import Path

def remove_legacy_engine_override(config_path: Path) -> None:
    if not config_path.exists():
        return

    with config_path.open() as config_file:
        config = json.load(config_file)
    if not isinstance(config, dict):
        raise ValueError(f"{config_path} must contain a JSON object")

    strata = config.get("strata")
    if not isinstance(strata, dict) or strata.get("rocm_bin") != "/opt/strata-engine/strata":
        return

    del strata["rocm_bin"]
    if not strata:
        del config["strata"]
    temporary_path = config_path.with_suffix(".json.tmp")
    with temporary_path.open("w") as config_file:
        json.dump(config, config_file, indent=2)
        config_file.write("\n")
    os.replace(temporary_path, config_path)
    print(f"Removed legacy Strata engine override from {config_path}", flush=True)


if __name__ == "__main__":
    # Clean both locations before Lemonade migrates legacy cache JSON files.
    for directory in ("/opt/lemonade/.config/lemonade", "/opt/lemonade/.cache/lemonade"):
        remove_legacy_engine_override(Path(directory) / "config.json")

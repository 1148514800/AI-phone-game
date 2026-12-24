"""Local MLX via the game's authenticated protocol, loopback only. No external API."""
import json
from pathlib import Path
import sys
from .local51 import serve


if __name__ == "__main__":
    path = Path(sys.argv[1]).resolve(strict=True)
    meta = json.loads((path / "config.json").read_text())
    if (meta["model_type"], meta["hidden_size"], meta["num_hidden_layers"],
            meta["quantization"]["bits"]) != ("qwen3", 2560, 36, 4):
        sys.exit("Expected Qwen3-4B-Instruct-2507-4bit. Check the model directory.")
    serve(str(path), "MLX-Qwen3-4B-Instruct-2507-4bit")

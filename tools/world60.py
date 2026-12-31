"""Execute the historical world58 runner with the RC salt transaction observer."""
from pathlib import Path
import world58
if __name__ == "__main__":
    world58.SCRIPT=Path(__file__).with_suffix('.gd').resolve()
    world58.main()

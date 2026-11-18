#!/usr/bin/env python3
"""Export the current wired Vader 4 Pro v3.1 profile after two matching reads."""
import argparse
from pathlib import Path
import re
import subprocess

def read_profile():
    binary = Path(__file__).resolve().with_name("vader4")
    lines = subprocess.check_output([binary, "perfil"], text=True).splitlines()
    fragments = {}
    for line in lines[3:]:
        match = re.fullmatch(r"(\d{3}) ([a-f0-9]{20})", line)
        if not match:
            raise ValueError("Fragmento inesperado")
        index, data = match.groups()
        fragments[int(index)] = bytes.fromhex(data)
    if set(fragments) != set(range(84)) or fragments[0][:3] != bytes.fromhex("010353"):
        raise ValueError("Perfil incompleto ou formato diferente do v3.1 observado")
    return lines[:2], b"".join(fragments[i] for i in range(84))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destino", type=Path)
    args = parser.parse_args()
    first = read_profile()
    if first != read_profile():
        raise ValueError("As duas leituras divergiram")
    info, data = first
    with args.destino.open("xb") as target:
        target.write(data)
    print(*info, sep="\n")
    print(f"Perfil verificado: {len(data)} bytes em {args.destino}")

if __name__ == "__main__":
    main()

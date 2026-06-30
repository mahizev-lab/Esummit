#!/usr/bin/env python3
"""
Inject keystore paths into export_presets.cfg for CI builds.

Usage:
    python3 ci/patch_export_presets.py <cfg_path> <keystore_path> <alias> <password>
"""

import re
import sys


def patch(cfg_path: str, keystore_path: str, alias: str, password: str) -> None:
    with open(cfg_path) as f:
        content = f.read()

    replacements = [
        (r'keystore/debug=""', f'keystore/debug="{keystore_path}"'),
        (r'keystore/debug_user=""', f'keystore/debug_user="{alias}"'),
        (r'keystore/debug_password=""', f'keystore/debug_password="{password}"'),
    ]

    for pattern, replacement in replacements:
        new_content = re.sub(pattern, replacement, content)
        if new_content == content:
            print(f"  ⚠  Pattern not found (already patched?): {pattern}")
        content = new_content

    with open(cfg_path, "w") as f:
        f.write(content)

    print(f"✓ Patched {cfg_path}")
    print(f"  keystore : {keystore_path}")
    print(f"  alias    : {alias}")


if __name__ == "__main__":
    if len(sys.argv) != 5:
        print(__doc__)
        sys.exit(1)
    patch(*sys.argv[1:5])

"""pip launcher that works around a filesystem-permission quirk of the sandbox.

The sandbox denies access to directories created with mode 0o700, which is what
``tempfile.mkdtemp`` uses by default.  pip relies on ``mkdtemp`` for every step,
so a plain ``python -m pip install`` fails with "Permission denied" while the
wheel download itself succeeds.  This launcher patches ``os.mkdir`` to ignore the
restrictive mode and then runs pip in-process.

Usage:
    python tools/pip_install.py install --no-cache-dir --target .pylibs scikit-learn
"""
import os
import runpy
import sys

_original_mkdir = os.mkdir


def _mkdir(path, mode=0o777, **kwargs):
    # Ignore the 0o700 requested by mkdtemp; the sandbox would deny that ACL.
    return _original_mkdir(path, 0o777, **kwargs)


os.mkdir = _mkdir

if __name__ == "__main__":
    sys.argv = ["pip"] + sys.argv[1:]
    runpy.run_module("pip", run_name="__main__", alter_sys=True)

"""Runs every test:  pip install lupa pillow  then  python3 test/run.py

The addon's real code runs against mock.lua, a small stand-in for the game.
It takes about a minute. The windows it draws end up in test/out/.
"""
import os
import subprocess
import sys

here = os.path.dirname(os.path.abspath(__file__))
sys.exit(subprocess.run([sys.executable, os.path.join(here, "tests.py")]).returncode)

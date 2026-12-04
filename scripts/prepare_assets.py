import pathlib
import runpy

runpy.run_path(str(pathlib.Path(__file__).with_name("generate_audio.py")), run_name="__main__")

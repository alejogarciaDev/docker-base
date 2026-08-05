import os, sys
_SIGEN_DIR = os.path.join(os.path.dirname(__file__), *[os.pardir] * 4)
if _SIGEN_DIR not in sys.path:
    sys.path.insert(0, _SIGEN_DIR)
from config.loader import ConfigLoader, SchoolConfig

SCHOOL_CONFIG_PATH = os.getenv("SCHOOL_CONFIG_PATH")
_loader = ConfigLoader()
_active_config = None

def get_school_config() -> SchoolConfig:
    global _active_config
    if _active_config is None:
        config_file = SCHOOL_CONFIG_PATH or os.getenv("SCHOOL_ID", "")
        if config_file and os.path.exists(config_file):
            _active_config = _loader._load_file(config_file)
        elif config_file:
            try:
                _active_config = _loader.load_school(config_file)
            except FileNotFoundError:
                _active_config = _loader.load_default()
        else:
            _active_config = _loader.load_default()
    return _active_config

def reload_school_config():
    global _active_config
    _active_config = None
    _loader._cache.clear()
    return get_school_config()

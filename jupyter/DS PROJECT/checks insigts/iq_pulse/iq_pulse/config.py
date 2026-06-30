"""Configuration loading. All engine behaviour is steered from config.yaml."""
from __future__ import annotations

import os
from pathlib import Path
from typing import Any

import yaml

DEFAULT_CONFIG_PATH = Path(__file__).resolve().parent.parent / "config.yaml"


class Config:
    """Thin dotted-access wrapper around the parsed YAML config."""

    def __init__(self, data: dict[str, Any], root: Path):
        self._data = data
        self.root = root  # project root (folder containing config.yaml)

    @classmethod
    def load(cls, path: str | os.PathLike | None = None) -> "Config":
        cfg_path = Path(path) if path else DEFAULT_CONFIG_PATH
        with open(cfg_path, "r") as fh:
            data = yaml.safe_load(fh) or {}
        return cls(data, cfg_path.resolve().parent)

    def get(self, dotted: str, default: Any = None) -> Any:
        node: Any = self._data
        for part in dotted.split("."):
            if isinstance(node, dict) and part in node:
                node = node[part]
            else:
                return default
        return node

    def path(self, relative: str) -> Path:
        """Resolve a path relative to the project root."""
        p = Path(relative)
        return p if p.is_absolute() else (self.root / p)

    def __getitem__(self, key: str) -> Any:
        return self._data[key]

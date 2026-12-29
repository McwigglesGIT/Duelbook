#!/usr/bin/env python3
"""Print a DuelBook bug report from a SavedVariables file.

Usage:
  python3 tools/extract_bugs.py "WTF/Account/<ACCOUNT>/SavedVariables/DuelBook.lua"

The 0.7.0 source drop documented this tool, but the files were not inside the
attached zip. This script reads DuelBookDB.bugs and prints the same Markdown
shape as the in-game copy box.
"""

from __future__ import annotations

import argparse
import datetime as dt
import sys
from pathlib import Path


class ParseError(ValueError):
    pass


class SavedVariablesParser:
    def __init__(self, text: str):
        self.text = text
        self.i = 0
        self.n = len(text)

    def parse(self):
        assigns = {}
        while True:
            self._skip()
            if self.i >= self.n:
                break
            name = self._ident()
            self._skip()
            self._expect("=")
            assigns[name] = self._value()
            self._skip()
        return assigns

    def _skip(self):
        while self.i < self.n:
            ch = self.text[self.i]
            if ch in " \t\r\n":
                self.i += 1
                continue
            if self.text.startswith("--", self.i):
                nl = self.text.find("\n", self.i)
                self.i = self.n if nl < 0 else nl + 1
                continue
            break

    def _peek(self) -> str:
        return self.text[self.i] if self.i < self.n else ""

    def _expect(self, token: str):
        self._skip()
        if not self.text.startswith(token, self.i):
            raise ParseError(f"expected {token!r} at offset {self.i}")
        self.i += len(token)

    def _ident(self) -> str:
        self._skip()
        start = self.i
        if self.i < self.n and (self.text[self.i].isalpha() or self.text[self.i] == "_"):
            self.i += 1
            while self.i < self.n and (self.text[self.i].isalnum() or self.text[self.i] == "_"):
                self.i += 1
            return self.text[start:self.i]
        raise ParseError(f"expected name at offset {self.i}")

    def _value(self):
        self._skip()
        ch = self._peek()
        if ch == "{":
            return self._table()
        if ch in "\"'":
            return self._string()
        if ch == "-" or ch.isdigit():
            return self._number()
        ident = self._ident()
        if ident == "true":
            return True
        if ident == "false":
            return False
        if ident == "nil":
            return None
        raise ParseError(f"unexpected name {ident!r} at offset {self.i}")

    def _number(self):
        start = self.i
        if self._peek() == "-":
            self.i += 1
        while self.i < self.n and (self.text[self.i].isdigit() or self.text[self.i] in ".eE+-"):
            # Stop a trailing sign that is not part of an exponent.
            if self.text[self.i] in "+-" and self.text[self.i - 1] not in "eE":
                break
            self.i += 1
        raw = self.text[start:self.i]
        if any(c in raw for c in ".eE"):
            return float(raw)
        return int(raw)

    def _string(self) -> str:
        quote = self.text[self.i]
        self.i += 1
        out = []
        while self.i < self.n:
            ch = self.text[self.i]
            self.i += 1
            if ch == quote:
                return "".join(out)
            if ch == "\\":
                if self.i >= self.n:
                    break
                esc = self.text[self.i]
                self.i += 1
                mapping = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'"}
                if esc in mapping:
                    out.append(mapping[esc])
                elif esc.isdigit():
                    digits = esc
                    for _ in range(2):
                        if self.i < self.n and self.text[self.i].isdigit():
                            digits += self.text[self.i]
                            self.i += 1
                        else:
                            break
                    out.append(chr(int(digits, 10)))
                else:
                    out.append(esc)
                continue
            out.append(ch)
        raise ParseError("unterminated string")

    def _table(self):
        self._expect("{")
        array = []
        mapping = {}
        next_index = 1
        while True:
            self._skip()
            if self._peek() == "}":
                self.i += 1
                break
            key = None
            if self._peek() == "[":
                self.i += 1
                key = self._value()
                self._skip()
                self._expect("]")
                self._skip()
                self._expect("=")
                value = self._value()
            else:
                # Bare name key, or array value.
                save = self.i
                try:
                    name = self._ident()
                    self._skip()
                    if self._peek() == "=":
                        self.i += 1
                        key = name
                        value = self._value()
                    else:
                        self.i = save
                        value = self._value()
                except ParseError:
                    self.i = save
                    value = self._value()
            if key is None:
                array.append(value)
                next_index += 1
            elif isinstance(key, int) and key == next_index and not mapping:
                array.append(value)
                next_index += 1
            else:
                if array and not mapping:
                    mapping = {i + 1: item for i, item in enumerate(array)}
                    array = []
                mapping[key] = value
            self._skip()
            if self._peek() == ",":
                self.i += 1
        if mapping and array:
            for i, item in enumerate(array, 1):
                mapping.setdefault(i, item)
            return mapping
        if mapping:
            return mapping
        return array


def lua_list(value):
    if value is None:
        return []
    if isinstance(value, list):
        return value
    if isinstance(value, dict):
        items = []
        i = 1
        while i in value:
            items.append(value[i])
            i += 1
        return items
    return []


def lua_get(table, key, default=None):
    if isinstance(table, dict):
        return table.get(key, default)
    return default


def format_time(stamp) -> str:
    try:
        stamp = int(stamp)
    except (TypeError, ValueError):
        return "unknown time"
    if stamp <= 0:
        return "unknown time"
    return dt.datetime.fromtimestamp(stamp, dt.timezone.utc).strftime("%Y-%m-%d %H:%M:%S")


def format_report(db: dict) -> str:
    bugs = lua_get(db, "bugs", {}) or {}
    issues = lua_list(lua_get(bugs, "list", []))
    reports = lua_list(lua_get(bugs, "reports", []))
    settings = lua_get(db, "settings", {}) or {}
    version = "unknown"
    if issues:
        version = lua_get(issues[-1], "version", version) or version
    elif reports:
        version = lua_get(reports[-1], "version", version) or version

    lines = [
        "# DuelBook bug report",
        "",
        f"- Version: {version}",
        f"- Client: {(lua_get(issues[-1], 'build') if issues else lua_get(reports[-1], 'build') if reports else 'unknown')}",
        f"- Date: extracted from SavedVariables",
        f"- Test season: unknown (SavedVariables extract)",
        f"- Window: unknown",
        f"- Transport: {lua_get(settings, 'transport', 'unknown') or 'unknown'}",
        "",
        "## Description",
        "",
    ]
    if reports:
        lines.append(str(lua_get(reports[-1], "text", "") or "(no player description)"))
    else:
        lines.append("(no player description)")
    lines.extend(["", "## Captured errors", ""])
    if not issues:
        lines.append("None.")
    else:
        for row in issues:
            lines.append(f"### Issue {lua_get(row, 'id', '?')} ({lua_get(row, 'count', 1)}x)")
            lines.append("")
            lines.append(f"- Location: {lua_get(row, 'location', 'unknown')}")
            lines.append(f"- First seen: {format_time(lua_get(row, 'firstSeen'))}")
            lines.append(f"- Last seen: {format_time(lua_get(row, 'lastSeen'))}")
            lines.append(f"- Version: {lua_get(row, 'version', '')}")
            lines.append(f"- Build: {lua_get(row, 'build', '')}")
            lines.append("")
            lines.append("```")
            lines.append(str(lua_get(row, "message", "")))
            stack = lua_get(row, "stack", "")
            if stack:
                lines.append(str(stack))
            lines.append("```")
            lines.append("")
    lines.extend(["## Recent log", ""])
    log_lines = []
    if issues:
        log_lines = lua_list(lua_get(issues[-1], "log", []))
    elif reports:
        log_lines = lua_list(lua_get(reports[-1], "log", []))
    if not log_lines:
        event_log = lua_list(lua_get(db, "eventLog", []))
        for row in event_log[-15:]:
            if isinstance(row, dict):
                log_lines.append(
                    f"{format_time(lua_get(row, 'time'))} [{lua_get(row, 'kind', 'event')}] {lua_get(row, 'text', '')}"
                )
    if not log_lines:
        lines.append("None.")
    else:
        for line in log_lines:
            lines.append(f"- {line}")
    lines.extend(["", "Paste this at github.com/McwigglesGIT/Duelbook/issues/new"])
    return "\n".join(lines) + "\n"


def load_db(path: Path) -> dict:
    text = path.read_text(encoding="utf-8", errors="replace")
    assigns = SavedVariablesParser(text).parse()
    db = assigns.get("DuelBookDB")
    if not isinstance(db, dict):
        raise ParseError("DuelBookDB table not found")
    return db


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="Extract a DuelBook bug report from SavedVariables.")
    parser.add_argument("saved_variables", help="Path to WTF/Account/<ACCOUNT>/SavedVariables/DuelBook.lua")
    args = parser.parse_args(argv)
    path = Path(args.saved_variables)
    if not path.is_file():
        print(f"File not found: {path}", file=sys.stderr)
        return 1
    try:
        db = load_db(path)
    except ParseError as exc:
        print(f"Could not parse {path}: {exc}", file=sys.stderr)
        return 1
    sys.stdout.write(format_report(db))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

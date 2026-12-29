#!/usr/bin/env python3
"""Read a DuelBook SavedVariables file and print a GitHub-ready bug report.

Usage:
  python3 tools/extract_bugs.py "WTF/Account/<ACCOUNT>/SavedVariables/DuelBook.lua"

The script understands the subset of Lua that WoW writes for DuelBookDB.
It prints the same Markdown shape as /duelbook Options > Copy bug report.
"""

from __future__ import print_function

import argparse
import datetime
import os
import sys


class LuaParseError(Exception):
    pass


class Parser(object):
    def __init__(self, text):
        self.text = text
        self.i = 0
        self.n = len(text)

    def peek(self):
        self.skip()
        if self.i >= self.n:
            return ""
        return self.text[self.i]

    def skip(self):
        while self.i < self.n:
            ch = self.text[self.i]
            if ch in " \t\r\n":
                self.i += 1
                continue
            if self.text.startswith("--", self.i):
                while self.i < self.n and self.text[self.i] != "\n":
                    self.i += 1
                continue
            break

    def eat(self, token):
        self.skip()
        if not self.text.startswith(token, self.i):
            raise LuaParseError("expected %r at %d" % (token, self.i))
        self.i += len(token)

    def parse_value(self):
        self.skip()
        if self.i >= self.n:
            raise LuaParseError("unexpected end of file")
        ch = self.text[self.i]
        if ch == "{":
            return self.parse_table()
        if ch in "\"'":
            return self.parse_string()
        if self.text.startswith("true", self.i) and self._boundary(4):
            self.i += 4
            return True
        if self.text.startswith("false", self.i) and self._boundary(5):
            self.i += 5
            return False
        if self.text.startswith("nil", self.i) and self._boundary(3):
            self.i += 3
            return None
        return self.parse_number()

    def _boundary(self, length):
        end = self.i + length
        if end >= self.n:
            return True
        nxt = self.text[end]
        return not (nxt.isalnum() or nxt == "_")

    def parse_string(self):
        quote = self.text[self.i]
        self.i += 1
        out = []
        while self.i < self.n:
            ch = self.text[self.i]
            self.i += 1
            if ch == "\\":
                if self.i >= self.n:
                    break
                esc = self.text[self.i]
                self.i += 1
                mapping = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'"}
                out.append(mapping.get(esc, esc))
                continue
            if ch == quote:
                return "".join(out)
            out.append(ch)
        raise LuaParseError("unterminated string")

    def parse_number(self):
        self.skip()
        start = self.i
        if self.text[self.i] in "+-":
            self.i += 1
        while self.i < self.n and (self.text[self.i].isdigit() or self.text[self.i] in ".eE+-"):
            # Stop a trailing sign that belongs to the next token.
            if self.text[self.i] in "+-" and self.i > start and self.text[self.i - 1] not in "eE":
                break
            self.i += 1
        raw = self.text[start:self.i]
        if raw in ("", "+", "-"):
            raise LuaParseError("bad number at %d" % start)
        if "." in raw or "e" in raw or "E" in raw:
            return float(raw)
        return int(raw)

    def parse_table(self):
        self.eat("{")
        array = []
        mapping = {}
        index = 1
        while True:
            self.skip()
            if self.peek() == "}":
                self.i += 1
                break
            if self.peek() == "[":
                self.i += 1
                key = self.parse_value()
                self.eat("]")
                self.eat("=")
                value = self.parse_value()
                mapping[key] = value
            else:
                # name = value, or a bare array value
                save = self.i
                if self.text[self.i].isalpha() or self.text[self.i] == "_":
                    start = self.i
                    self.i += 1
                    while self.i < self.n and (self.text[self.i].isalnum() or self.text[self.i] == "_"):
                        self.i += 1
                    name = self.text[start:self.i]
                    self.skip()
                    if self.peek() == "=":
                        self.i += 1
                        mapping[name] = self.parse_value()
                    else:
                        self.i = save
                        array.append(self.parse_value())
                        index += 1
                else:
                    array.append(self.parse_value())
                    index += 1
            self.skip()
            if self.peek() == ",":
                self.i += 1
                continue
            if self.peek() == "}":
                continue
            raise LuaParseError("expected comma or end of table at %d" % self.i)
        if mapping and not array:
            return mapping
        if array and not mapping:
            return array
        # Mixed tables keep named keys and numeric array slots.
        for i, value in enumerate(array, 1):
            mapping[i] = value
        return mapping


def load_saved_variables(path):
    with open(path, "r") as handle:
        text = handle.read()
    marker = "DuelBookDB"
    pos = text.find(marker)
    if pos < 0:
        raise LuaParseError("DuelBookDB was not found in %s" % path)
    parser = Parser(text[pos + len(marker):])
    parser.eat("=")
    data = parser.parse_value()
    if not isinstance(data, dict):
        raise LuaParseError("DuelBookDB is not a table")
    return data


def as_list(value):
    if isinstance(value, list):
        return value
    if isinstance(value, dict):
        rows = []
        index = 1
        while index in value:
            rows.append(value[index])
            index += 1
        return rows
    return []


def fmt_time(stamp):
    try:
        stamp = int(stamp)
    except (TypeError, ValueError):
        return "unknown time"
    if stamp <= 0:
        return "unknown time"
    return datetime.datetime.fromtimestamp(stamp).strftime("%Y-%m-%d %H:%M:%S")


def format_report(db, description=None):
    bugs = db.get("bugs") or {}
    issues = as_list(bugs.get("list"))
    reports = as_list(bugs.get("reports"))
    settings = db.get("settings") or {}
    lines = []
    lines.append("# DuelBook bug report")
    lines.append("")
    version = "unknown"
    build = "unknown"
    if issues:
        version = issues[-1].get("version") or version
        build = issues[-1].get("build") or build
    elif reports:
        version = reports[-1].get("version") or version
        build = reports[-1].get("build") or build
    lines.append("- Version: %s" % version)
    lines.append("- Client: %s" % build)
    lines.append("- Date: %s" % datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S"))
    lines.append("- Test season: saved data only; confirm in game if needed")
    context = {}
    if issues:
        context = issues[-1].get("context") or {}
    elif reports:
        context = reports[-1].get("context") or {}
    lines.append("- Window: %s" % context.get("tab", "unknown"))
    lines.append("- Transport: %s" % (context.get("transport") or settings.get("transport") or "unknown"))
    lines.append("")
    lines.append("## Description")
    lines.append("")
    if description:
        lines.append(description)
    elif reports:
        lines.append(str(reports[-1].get("text") or ""))
    else:
        lines.append("(no player description)")
    lines.append("")
    lines.append("## Captured errors")
    lines.append("")
    if not issues:
        lines.append("None.")
    else:
        for row in issues:
            lines.append("### Issue %s (%sx)" % (row.get("id"), row.get("count") or 1))
            lines.append("")
            lines.append("- Location: %s" % (row.get("location") or "unknown"))
            lines.append("- First seen: %s" % fmt_time(row.get("firstSeen")))
            lines.append("- Last seen: %s" % fmt_time(row.get("lastSeen")))
            lines.append("- Version: %s" % (row.get("version") or ""))
            lines.append("- Build: %s" % (row.get("build") or ""))
            lines.append("")
            lines.append("```")
            lines.append(str(row.get("message") or ""))
            if row.get("stack"):
                lines.append(str(row.get("stack")))
            lines.append("```")
            lines.append("")
    lines.append("## Recent log")
    lines.append("")
    log_lines = []
    source = None
    if issues:
        source = issues[-1].get("log")
    elif reports:
        source = reports[-1].get("log")
    for item in as_list(source):
        log_lines.append(str(item))
    if not log_lines:
        lines.append("None.")
    else:
        for item in log_lines:
            lines.append("- %s" % item)
    lines.append("")
    lines.append("Paste this at github.com/McwigglesGIT/Duelbook/issues/new")
    return "\n".join(lines)


def main(argv):
    parser = argparse.ArgumentParser(description="Print a DuelBook bug report from SavedVariables.")
    parser.add_argument("path", help="Path to DuelBook.lua SavedVariables")
    parser.add_argument("--description", default="", help="Optional player description")
    args = parser.parse_args(argv)
    if not os.path.isfile(args.path):
        print("File not found: %s" % args.path, file=sys.stderr)
        return 1
    db = load_saved_variables(args.path)
    print(format_report(db, args.description or None))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

#!/usr/bin/env python3
"""Renders the #Preview of a file to build/preview.png, without opening Xcode or the app.

  scripts/preview.py Superset/Features/Workouts/WorkoutsView.swift
  scripts/preview.py FILE --index 1               the second #Preview in the file
  scripts/preview.py FILE --device "iPhone 11 Pro"
  scripts/preview.py FILE --text "AX 1"           a text size: Small, Large, XXX Large, AX 1 to AX 5
  scripts/preview.py FILE --options               lists the devices and everything else to vary

It talks to the MCP server that comes with Xcode. That has 54 tools and we need this one. As a
script it works for every agent, without setup. The first time, Xcode asks for approval.
"""
import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import threading

ROOT = pathlib.Path(__file__).resolve().parent.parent
PICTURE = ROOT / "build" / "preview.png"


class XcodeError(Exception):
    pass


class Xcode:
    def __init__(self):
        self.process = subprocess.Popen(
            ["xcrun", "mcpbridge"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, text=True)
        self.last_id = 0
        # Never wait forever, for example for an approval nobody sees.
        timer = threading.Timer(240, self.process.kill)
        timer.daemon = True
        timer.start()
        self.ask("initialize", protocolVersion="2025-06-18", capabilities={},
                 clientInfo={"name": "superset-preview", "version": "1"})
        self.send(method="notifications/initialized")

    def send(self, **message):
        self.process.stdin.write(json.dumps({"jsonrpc": "2.0", **message}) + "\n")
        self.process.stdin.flush()

    def ask(self, method, **params):
        self.last_id += 1
        self.send(id=self.last_id, method=method, params=params)
        for line in self.process.stdout:
            answer = json.loads(line)
            if answer.get("id") == self.last_id:
                if "error" in answer:
                    raise XcodeError(answer["error"]["message"])
                return answer["result"]
        raise XcodeError("Xcode didn't answer. Is it waiting for your approval?")

    def call(self, tool, **arguments):
        result = self.ask("tools/call", name=tool, arguments=arguments)
        text = "\n".join(part.get("text", "") for part in result.get("content", []))
        if result.get("isError"):
            raise XcodeError(text)
        return result.get("structuredContent") or json.loads(text)


def open_project(xcode):
    return xcode.call("XcodeOpenWorkspace", path=str(ROOT / "Superset.xcodeproj"))["workspaceIdentifier"]


def render(xcode, options):
    project = open_project(xcode)
    arguments = {
        "workspaceIdentifier": project,
        "sourceFilePath": options.file,
        "previewDefinitionIndexInFile": options.index,
    }
    if options.device:
        arguments["preferredRenderDestination"] = {"deviceModelName": options.device}
    if options.text:
        arguments["previewVariantOverrides"] = {"Dynamic Type": options.text}
    try:
        return xcode.call("RenderPreview", **arguments)
    except XcodeError as error:
        if "UpdateSessionError" not in str(error):
            raise
        # Xcode patched this file into the last build, which fails for some correct views.
        # A freshly opened project is built properly.
        xcode.call("XcodeCloseWorkspace", workspaceIdentifier=project)
        arguments["workspaceIdentifier"] = open_project(xcode)
        return xcode.call("RenderPreview", **arguments)


def short(error):
    """Only the lines that say what's wrong: the whole report can be 50 KB."""
    lines = str(error).replace("\\n", "\n").replace("\\/", "/").splitlines()
    return "\n".join(dict.fromkeys(line.strip("| ") for line in lines if "rror:" in line and "SessionError" not in line))[:2000]


parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
parser.add_argument("file")
parser.add_argument("--index", type=int, default=0)
parser.add_argument("--device")
parser.add_argument("--text")
parser.add_argument("--options", action="store_true")
options = parser.parse_args()

try:
    result = render(Xcode(), options)
except XcodeError as error:
    sys.exit(short(error) or str(error)[:2000])
for error in result.get("errors", []):
    print(error["message"], file=sys.stderr)
if options.options:
    print(json.dumps(result.get("supportedOverrides"), indent=1))
if "snapshot" not in result:
    sys.exit("Xcode made no picture")
PICTURE.parent.mkdir(exist_ok=True)
shutil.copy(result["snapshot"]["path"], PICTURE)
device = result.get("renderedDestination", {}).get("deviceModelName", "unknown device")
print(f"{PICTURE.relative_to(ROOT)} ({result.get('displayName', '')}, {device})")

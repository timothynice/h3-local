#!/usr/bin/env python3
"""Local MCP stdio adapter for Stud0Gen. No network listener or inference dependency."""
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent.parent
FIELDS = {
    "id": {"type": "string", "description": "Optional UUID for this job."},
    "modelID": {"type": "string", "description": "ID returned by models."},
    "prompt": {"type": "string"},
    "negativePrompt": {"type": "string"},
    "width": {"type": "integer"}, "height": {"type": "integer"},
    "frames": {"type": "integer"}, "steps": {"type": "integer"},
    "guidance": {"type": "number"},
    "seed": {"type": "integer", "minimum": 0, "maximum": 4294967295},
    "inputImage": {"type": "string", "description": "Absolute path to a local reference image."},
    "mode": {"type": "string", "description": "H3 only: Fast · 4 steps or Base · 49 steps."},
}

def schema(properties=None, required=None):
    return {"type": "object", "properties": properties or {}, "required": required or [], "additionalProperties": False}

TOOLS = [
    {"name": "models", "description": "List local generation model IDs, defaults and required files.", "inputSchema": schema()},
    {"name": "doctor", "description": "Check native app and local control-library availability.", "inputSchema": schema()},
    {"name": "generate", "description": "Queue a local image or video generation in the native app. Returns a job ID; use status or wait. Never sends the prompt to a hosted inference service.", "inputSchema": schema(FIELDS, ["modelID", "prompt"])},
    {"name": "status", "description": "Read a job's current state and output paths.", "inputSchema": schema({"id": {"type": "string"}}, ["id"])},
    {"name": "wait", "description": "Wait up to 60 seconds for a job. A timeout leaves the job running; call again to continue waiting.", "inputSchema": schema({"id": {"type": "string"}, "timeout": {"type": "integer", "minimum": 1, "maximum": 60, "default": 30}}, ["id"])},
    {"name": "cancel", "description": "Request cancellation of a particular queued or active job.", "inputSchema": schema({"id": {"type": "string"}}, ["id"])},
]
for tool in TOOLS:
    tool["annotations"] = {"readOnlyHint": tool["name"] in ("models", "doctor", "status", "wait"), "destructiveHint": tool["name"] == "cancel", "idempotentHint": tool["name"] != "generate", "openWorldHint": False}

def executable():
    candidates = [os.environ.get("STUD0GEN_CLI"), "/Applications/Stud0Gen.app/Contents/MacOS/Stud0GenControl", str(ROOT / ".build/release/Stud0GenControl"), str(ROOT / ".build/debug/Stud0GenControl"), str(Path.home() / ".local/bin/stud0gen"), shutil.which("stud0gen")]
    for candidate in candidates:
        if candidate and os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return candidate
    raise RuntimeError("Stud0Gen CLI is missing. Install Stud0Gen or build: swift build -c release --product Stud0GenControl")

def call(name, args):
    if not isinstance(name, str):
        raise ValueError("Tool name must be a string")
    definition = next((tool for tool in TOOLS if tool["name"] == name), None)
    if definition is None:
        raise ValueError("Unknown tool: " + name)
    properties = definition["inputSchema"]["properties"]
    unknown = set(args) - set(properties)
    if unknown:
        raise ValueError("Unknown field(s): " + ", ".join(sorted(unknown)))
    for field in definition["inputSchema"]["required"]:
        if field not in args:
            raise ValueError(field + " is required")
    for field, value in args.items():
        rule = properties[field]
        kind = rule["type"]
        valid = (isinstance(value, str) if kind == "string" else
                 isinstance(value, int) and not isinstance(value, bool) if kind == "integer" else
                 isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value))
        if not valid:
            raise ValueError(field + " must be " + ("an " if kind == "integer" else "a ") + kind)
        if "minimum" in rule and value < rule["minimum"]:
            raise ValueError(field + " is below its minimum")
        if "maximum" in rule and value > rule["maximum"]:
            raise ValueError(field + " exceeds its maximum")
    stdin = None
    timeout = 20
    command = [executable()]
    library = os.environ.get("STUD0GEN_LIBRARY")
    if library:
        command += ["--library", library]
    if name == "generate":
        unknown = set(args) - set(FIELDS)
        if unknown:
            raise ValueError("Unknown generation field(s): " + ", ".join(sorted(unknown)))
        if not args.get("modelID") or not args.get("prompt"):
            raise ValueError("modelID and prompt are required")
        command += ["generate", "--request", "-"]
        stdin = json.dumps(args)
    elif name in ("status", "wait", "cancel"):
        if not isinstance(args.get("id"), str):
            raise ValueError("id is required")
        command += [name, args["id"]]
        if name == "wait":
            seconds = args.get("timeout", 30)
            if not isinstance(seconds, int) or not 1 <= seconds <= 60:
                raise ValueError("timeout must be an integer between 1 and 60 seconds")
            command += ["--timeout", str(seconds)]
            timeout = seconds + 10
    else:
        command += [name]
    result = subprocess.run(command, input=stdin, text=True, capture_output=True, timeout=timeout)
    try:
        data = json.loads(result.stdout) if result.stdout.strip() else None
    except json.JSONDecodeError:
        raise RuntimeError("The local CLI returned an invalid JSON response")
    if result.returncode not in (0, 2):
        if data is not None:
            return {"content": [{"type": "text", "text": json.dumps(data, indent=2)}], "isError": True}
        try:
            detail = json.loads(result.stderr).get("error", "Local command failed")
        except (ValueError, AttributeError):
            detail = result.stderr.strip() or "Local command failed"
        raise RuntimeError(detail)
    if result.returncode == 2:
        data = {"timedOut": True, "status": data, "detail": "The job continues running. Use status or wait again."}
    return {"content": [{"type": "text", "text": json.dumps(data, indent=2)}], "isError": False}

def dispatch(request):
    method = request.get("method")
    params = request.get("params") or {}
    if not isinstance(params, dict):
        raise ValueError("params must be an object")
    if method == "initialize":
        return {"protocolVersion": params.get("protocolVersion", "2024-11-05"), "capabilities": {"tools": {"listChanged": False}}, "serverInfo": {"name": "stud0gen", "version": "2.1.0"}, "instructions": "Generate locally through the native Stud0Gen app. List models and run doctor first. Wait in bounded intervals. Output paths are local files."}
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": TOOLS}
    if method == "tools/call":
        try:
            arguments = params.get("arguments") or {}
            if not isinstance(arguments, dict):
                raise ValueError("arguments must be an object")
            return call(params.get("name"), arguments)
        except (ValueError, RuntimeError, OSError, subprocess.TimeoutExpired) as error:
            return {"content": [{"type": "text", "text": str(error)}], "isError": True}
    raise LookupError("Method not found")

def main():
    for line in sys.stdin:
        try:
            request = json.loads(line)
            if not isinstance(request, dict):
                raise ValueError("Request must be an object")
            if "id" not in request:  # notifications, including initialized/cancelled
                continue
            try:
                response = {"jsonrpc": "2.0", "id": request["id"], "result": dispatch(request)}
            except LookupError:
                response = {"jsonrpc": "2.0", "id": request["id"], "error": {"code": -32601, "message": "Method not found"}}
        except (ValueError, TypeError):
            response = {"jsonrpc": "2.0", "id": None, "error": {"code": -32700, "message": "Invalid JSON-RPC request"}}
        print(json.dumps(response), flush=True)

if __name__ == "__main__":
    main()

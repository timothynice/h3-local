import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]

class MCPProtocolTests(unittest.TestCase):
    def test_handshake_queue_wait_and_errors_over_real_stdio(self):
        with tempfile.TemporaryDirectory() as folder:
            cli = Path(folder) / "stud0gen"
            cli.write_text('''#!/usr/bin/env python3
import json,sys
args=sys.argv[1:]
if args[0]=='generate':
 request=json.load(sys.stdin)
 print(json.dumps({'id':'job-id','state':'Queued','prompt':request['prompt']}))
elif args[0]=='wait':
 if args[1]=='failed-job':
  print(json.dumps({'id':args[1],'state':'Failed','detail':'Runtime exited'}));sys.exit(1)
 print(json.dumps({'id':args[1],'state':'Generating'}));sys.exit(2)
elif args[0]=='doctor':
 print(json.dumps({'error':'Engine missing'}),file=sys.stderr);sys.exit(1)
else: print(json.dumps({'models':['flux2-klein']}))
''')
            cli.chmod(0o700)
            requests = [
                {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26"}},
                {"jsonrpc": "2.0", "method": "notifications/initialized"},
                {"jsonrpc": "2.0", "id": 2, "method": "tools/list"},
                {"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": {"name": "generate", "arguments": {"modelID": "flux2-klein", "prompt": "Glass; $(never execute)\n'quoted'"}}},
                {"jsonrpc": "2.0", "id": 4, "method": "tools/call", "params": {"name": "wait", "arguments": {"id": "job-id", "timeout": 1}}},
                {"jsonrpc": "2.0", "id": 5, "method": "tools/call", "params": {"name": "doctor"}},
                {"jsonrpc": "2.0", "id": 6, "method": "unknown"},
                {"jsonrpc": "2.0", "id": 7, "method": "tools/call", "params": {"name": "wait", "arguments": {"id": "failed-job", "timeout": 1}}},
            ]
            result = subprocess.run([sys.executable, str(ROOT / "scripts/stud0gen-mcp.py")], input="\n".join(json.dumps(x) for x in requests)+"\n", text=True, capture_output=True, env={**os.environ, "STUD0GEN_CLI": str(cli), "STUD0GEN_LIBRARY": ""}, check=True)
            responses = [json.loads(line) for line in result.stdout.splitlines()]
            self.assertEqual(len(responses), 7)  # no response to notifications
            self.assertEqual(responses[0]["result"]["protocolVersion"], "2025-03-26")
            self.assertEqual({tool["name"] for tool in responses[1]["result"]["tools"]}, {"models", "doctor", "generate", "status", "wait", "cancel"})
            queued = json.loads(responses[2]["result"]["content"][0]["text"])
            self.assertEqual(queued["prompt"], requests[3]["params"]["arguments"]["prompt"])
            timed = json.loads(responses[3]["result"]["content"][0]["text"])
            self.assertTrue(timed["timedOut"])
            self.assertEqual(timed["status"]["state"], "Generating")
            self.assertTrue(responses[4]["result"]["isError"])
            self.assertIn("Engine missing", responses[4]["result"]["content"][0]["text"])
            self.assertEqual(responses[5]["error"]["code"], -32601)
            self.assertTrue(responses[6]["result"]["isError"])
            failed = json.loads(responses[6]["result"]["content"][0]["text"])
            self.assertEqual(failed["state"], "Failed")
            self.assertEqual(result.stderr, "")

    def test_strict_arguments_and_invalid_tool_name_do_not_crash_server(self):
        bad_calls = [
            ("models", {"unexpected": True}, "Unknown field"),
            ("wait", {"id": "job", "timeout": "60"}, "timeout must be an integer"),
            ("generate", {"modelID": "flux2-klein", "prompt": "A sphere", "seed": True}, "seed must be an integer"),
            ({"bad": "name"}, {}, "Tool name must be a string"),
        ]
        messages = [{"jsonrpc": "2.0", "id": i, "method": "tools/call", "params": {"name": name, "arguments": args}} for i, (name, args, _) in enumerate(bad_calls)]
        result = subprocess.run([sys.executable, str(ROOT / "scripts/stud0gen-mcp.py")], input="\n".join(json.dumps(x) for x in messages)+"\n", text=True, capture_output=True, check=True)
        responses = [json.loads(line) for line in result.stdout.splitlines()]
        self.assertEqual(len(responses), len(bad_calls))
        for response, (_, _, error) in zip(responses, bad_calls):
            self.assertTrue(response["result"]["isError"])
            self.assertIn(error, response["result"]["content"][0]["text"])
        self.assertEqual(result.stderr, "")

if __name__ == "__main__": unittest.main()

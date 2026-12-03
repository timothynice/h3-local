#!/usr/bin/env python3
"""Register the installed local MCP adapter with selected installed clients.
Existing unrelated servers/config values are preserved. No model API credentials are needed.
"""
import argparse,json,shutil,subprocess,sys
from datetime import datetime
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--codex',action='store_true');p.add_argument('--claude-code',action='store_true');p.add_argument('--claude-desktop',action='store_true');a=p.parse_args()
server=Path('/Applications/Stud0Gen.app/Contents/Resources/automation/stud0gen-mcp.py')
assert server.is_file(),'Install the current Stud0Gen app first.'
command=str(Path(sys.executable).resolve())
def cli(client,name,extra):
 binary=shutil.which(client)
 if not binary:print(f'{client}: not installed; skipped');return
 found=subprocess.run([binary,'mcp','get',name],capture_output=True,text=True)
 if found.returncode==0:
  if str(server) in found.stdout:print(f'{client}: already configured');return
  raise SystemExit(f'{client}: server {name} already exists with a different configuration; left untouched.')
 subprocess.run([binary,'mcp','add',*extra,name,'--',command,str(server)],check=True)
if a.codex:cli('codex','stud0gen',[])
if a.claude_code:cli('claude','stud0gen-local',['--scope','user'])
if a.claude_desktop:
 path=Path.home()/'Library/Application Support/Claude/claude_desktop_config.json'
 data=json.loads(path.read_text()) if path.exists() else {}
 desired={'command':command,'args':[str(server)]}
 current=data.setdefault('mcpServers',{}).get('stud0gen')
 if current and current!=desired:raise SystemExit('Claude Desktop: an unrelated stud0gen server already exists; left untouched.')
 if current!=desired:
  if path.exists():
   backup=Path.home()/'Library/Application Support/Stud0Gen Backups'/datetime.now().strftime('%Y%m%d-%H%M%S-client-config');backup.mkdir(parents=True,exist_ok=True,mode=0o700);backup.chmod(0o700);shutil.copy2(path,backup/path.name)
  data['mcpServers']['stud0gen']=desired;path.parent.mkdir(parents=True,exist_ok=True)
  temp=path.with_suffix('.json.stud0gen-tmp');temp.write_text(json.dumps(data,indent=2)+'\n');temp.chmod(0o600);temp.replace(path)
 print('Claude Desktop: configured. Restart Claude when convenient to load the local server.')
if not any(vars(a).values()):p.print_help()

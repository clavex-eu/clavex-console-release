import pathlib,hashlib,json,re,sys,subprocess
def check(ok):
 if not ok: raise SystemExit('Inventory or provenance mismatch')
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
inv=pathlib.Path('inventory.json')
check(digest(inv)=='60c3ce5fd3e6926289c03797d239ce5ba0b2de1d919923b27b9067654cb6b428')
entries=json.loads(inv.read_text())
names=set()
for e in entries:
 for sub in e['subjects']:
  n=sub['name']
  check(n not in names and re.fullmatch(r'ghcr.io/clavex-eu/clavex-frontend:(3\.2\.2|3\.1\.1|3\.0\.3)(#linux/(amd64|arm64))?',n))
  check(re.fullmatch('[a-f0-9]{64}',sub['digest']['sha256']))
  names.add(n)
 if len(sys.argv)==2:
  p=pathlib.Path(sys.argv[1])/e['statement']
  b=p.with_suffix('.json.sigstore.json')
  check(digest(p)==e['sha256'] and digest(b)==e['bundle'])
  check(json.loads(p.read_bytes())['subject']==e['subjects'])
  subprocess.run(['cosign','verify-blob','--bundle',str(b),'--certificate-identity','https://github.com/clavex-eu/clavex/.github/workflows/console-sign.yml@refs/heads/main','--certificate-oidc-issuer','https://token.actions.githubusercontent.com',str(p)],check=True)
check(len(names)==8 and len(sys.argv)<=2)
print('Verified provenance' if len(sys.argv)==2 else 'Inventory only. No release authorization.')

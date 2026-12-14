#!/bin/bash
# Runs security_test.sh and audit.sh against the running app and writes their REAL output
# into SECURITY.md under "Latest results". Run it again any time to refresh the section.
cd "$(dirname "$0")" || exit 1
[ -n "$ADMIN_PW" ] || { read -rsp "Admin password: " ADMIN_PW; echo; }
sudo -v || exit 1
T=$(ADMIN_USER="${ADMIN_USER:-admin}" ADMIN_PW="$ADMIN_PW" ./security_test.sh 2>&1)
A=$(./audit.sh 2>&1)
python3 - "$T" "$A" <<'PY'
import sys, datetime
t, a = sys.argv[1], sys.argv[2]
p = 'SECURITY.md'
s = open(p).read().split('\n## Latest results')[0].rstrip('\n') + '\n'
s += (f"\n## Latest results\n\nRecorded {datetime.datetime.now():%Y-%m-%d %H:%M} by `record_evidence.sh`.\n\n"
      f"### security_test.sh\n\n```\n{t}\n```\n\n### audit.sh\n\n```\n{a}\n```\n")
open(p, 'w').write(s)
PY
echo
echo "security_test.sh: $(echo "$T" | grep -c '^PASS') PASS, $(echo "$T" | grep -c '^FAIL') FAIL, $(echo "$T" | grep -c '^SKIP') SKIP"
echo "audit.sh:         $(echo "$A" | tail -1)"
echo "Results written to SECURITY.md"

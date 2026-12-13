#!/bin/bash
# Security audit for the ice-cream project. Run from the project root.
# Start the app first (for the runtime checks). It never prints secret values.
cd "$(dirname "$0")" || exit 1
B=http://localhost:8080
APP=src/main/resources/application.properties
P=0; W=0; F=0
pass(){ echo "PASS  $1"; P=$((P+1)); }
warn(){ echo "WARN  $1"; W=$((W+1)); }
fail(){ echo "FAIL  $1"; F=$((F+1)); }
hdr(){ printf '\n== %s ==\n' "$1"; }

hdr "1. Secrets in the working tree"
PAT='postgres123|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{30,}|(password|secret|api[_-]?key|token)[[:space:]]*[=:][[:space:]]*[^$[:space:]{][^[:space:]]{5,}'
HITS=$(grep -rIlE "$PAT" . --exclude-dir=.git --exclude-dir=target --exclude-dir=.idea --exclude-dir=.mvn --exclude=audit.sh --exclude=security_test.sh --exclude=SECURITY.md 2>/dev/null)
if [ -z "$HITS" ]; then pass "no passwords, keys or tokens found in files"
else for f in $HITS; do fail "possible secret in $f (open it and check)"; done; fi

hdr "2. Files that should not be in Git"
BADF=$(git ls-files 2>/dev/null | grep -E '(^|/)\.env|\.(pem|key|p12|jks|log)$|id_rsa|^(target|\.idea)/')
if [ -z "$BADF" ]; then pass "no env, key, log or build files are tracked"
else for f in $BADF; do fail "tracked file: $f"; done; fi
MISS=""; for t in .env server.pem server.key target/classes/x .idea/workspace.xml; do git check-ignore -q "$t" || MISS="$MISS $t"; done
[ -z "$MISS" ] && pass ".gitignore covers secrets and build folders" || warn ".gitignore does not ignore:$MISS"

hdr "3. Git history"
if git rev-parse --git-dir >/dev/null 2>&1; then
  EXC=(':(exclude)audit.sh' ':(exclude)security_test.sh' ':(exclude)SECURITY.md')
  for s in postgres123 'PRIVATE KEY' AKIA ghp_; do
    N=$(git log --all --oneline -S"$s" -- . "${EXC[@]}" | wc -l)
    if [ "$N" -gt 0 ]; then warn "'$s' appears in $N commit(s):"; git log --all --oneline -S"$s" -- . "${EXC[@]}" | sed 's/^/        /'
    else pass "'$s' never appears in history"; fi
  done
  HH=$(git grep -lIE "$PAT" $(git rev-list --all) -- . "${EXC[@]}" 2>/dev/null | cut -c1-9,41- | head -15)
  if [ -z "$HH" ]; then pass "no secret-like text in any old commit"
  else warn "secret-like text in old commits (commit:file). Check each, rotate anything real:"; echo "$HH" | sed 's/^/        /'; fi
else warn "this folder is not a Git repository"; fi

hdr "4. Configuration"
grep -qE '^spring\.datasource\.password=\$\{' "$APP" && pass "DB password comes from an environment variable" || fail "DB password is not read from an environment variable"
grep -qE '^spring\.jpa\.show-sql=true' "$APP" && fail "SQL logging is on" || pass "SQL logging is off"
grep -qE '^(debug|trace)=true' "$APP" && fail "debug mode is on" || pass "debug mode is off"
grep -qiE 'devtools|actuator|h2' pom.xml && warn "pom.xml mentions devtools, actuator or h2: remove them if unused" || pass "no devtools, actuator or h2 in pom.xml"
grep -rqE '@CrossOrigin|allowedOrigins|addCorsMappings' src && warn "CORS is configured: check the allowed origins" || pass "CORS is not enabled (same-origin only)"
grep -rqE 'csrf.*disable|AbstractHttpConfigurer::disable' src && fail "CSRF protection is disabled" || pass "CSRF protection is on"
grep -rq 'denyAll' src/main/java && pass "unknown URLs are denied by default" || warn "no deny-by-default rule found"
[ -f src/main/java/com/icecream/icecream/StaticIceCreamController.java ] && warn "demo controller StaticIceCreamController still exists" || pass "no leftover demo controller"

hdr "5. Running app ($B)"
if curl -s -o /dev/null --max-time 3 "$B/"; then
  HD=$(curl -s -D - -o /dev/null "$B/")
  for h in 'content-security-policy' 'x-content-type-options: nosniff' 'x-frame-options' 'referrer-policy: no-referrer'; do
    echo "$HD" | grep -qi "^$h" && pass "header present: $h" || fail "header missing: $h"
  done
  echo "$HD" | grep -qiE '^(x-powered-by|server):' && warn "response reveals server software" || pass "no server software in headers"
  CK=$(curl -s -D - -o /dev/null "$B/api/auth/csrf" | grep -i '^set-cookie')
  if [ -z "$CK" ]; then warn "no session cookie issued by /api/auth/csrf: check cookie flags in the browser after login"
  else
    echo "$CK" | grep -qi httponly && pass "session cookie is HttpOnly" || fail "session cookie is not HttpOnly"
    echo "$CK" | grep -qi 'samesite=strict' && pass "session cookie is SameSite=Strict" || fail "session cookie lacks SameSite=Strict"
    echo "$CK" | grep -qi '; secure' && pass "session cookie is Secure" || warn "session cookie is not Secure (fine on http://localhost, required on HTTPS)"
  fi
  curl -s -D - -o /dev/null -H 'Origin: https://evil.example' "$B/api/auth/csrf" | grep -qi '^access-control-allow-origin' && fail "CORS allows a foreign origin" || pass "foreign origins get no CORS permission"
  for p in /actuator /actuator/env /pom.xml /application.properties /.git/config /target/ /src/main/resources/application.properties /database/schema.sql /h2-console /swagger-ui.html /v3/api-docs /api/orders /api/icecreams; do
    c=$(curl -s -o /dev/null -w '%{http_code}' "$B$p")
    if [ "$c" = 200 ]; then fail "$p is publicly readable (200)"; else pass "$p is not public ($c)"; fi
  done
  c=$(curl -s --path-as-is -o /dev/null -w '%{http_code}' "$B/js/../../application.properties")
  [ "$c" = 200 ] && fail "path traversal returned 200" || pass "path traversal blocked ($c)"
  c=$(curl -s -o /dev/null -w '%{http_code}' -X TRACE "$B/")
  [ "$c" = 200 ] && fail "TRACE is enabled" || pass "TRACE not allowed ($c)"
  curl -s "$B/error" | grep -qiE 'exception|stacktrace|at com\.' && fail "error page leaks internals" || pass "error page leaks no internals"
else warn "app is not running on $B: start it and run this again for the runtime checks"; fi

hdr "6. Database"
if command -v psql >/dev/null 2>&1; then
  Q(){ sudo -u postgres psql -At "$@" 2>/dev/null; }
  SU=$(Q -c "select rolsuper or rolcreatedb or rolcreaterole from pg_roles where rolname='icecream_app'")
  [ "$SU" = f ] && pass "app DB user has no admin rights" || fail "app DB user is missing or has admin rights (got: '$SU')"
  LA=$(Q -c "show listen_addresses")
  case "$LA" in localhost|127.0.0.1|localhost,*) pass "PostgreSQL listens only on localhost";; *) warn "PostgreSQL listens on: $LA (should be localhost)";; esac
  if ss -ltn 2>/dev/null | awk '$4 ~ /:5432$/ {print $4}' | grep -qE '^(0\.0\.0\.0|\*|\[::\])'; then warn "port 5432 is open to the network"; else pass "port 5432 is not open to the network"; fi
  BAD=$(Q -d icecream_db <<'SQL'
select count(*) from app_user where left(password_hash,7) not in ('$2a$12$','$2b$12$','$2y$12$');
SQL
)
  if [ -z "$BAD" ]; then warn "could not read app_user (is the table created?)"
  elif [ "$BAD" = 0 ]; then pass "every stored password is a BCrypt cost-12 hash"
  else fail "$BAD stored password(s) are not BCrypt cost-12 hashes"; fi
  echo "INFO  admin accounts: $(Q -d icecream_db -c "select count(*) from app_user where role='ADMIN'")"
else warn "psql not found: skipped database checks"; fi

printf '\nSummary: %s passed, %s warnings, %s failed\n' "$P" "$W" "$F"
[ "$F" -eq 0 ]

#!/bin/bash
# Usage: ADMIN_USER=admin ADMIN_PW='your admin password' ./security_test.sh   (app must be running)
B=http://localhost:8080
U=$(mktemp); A=$(mktemp); trap 'rm -f $U $A' EXIT
ok(){ [ "$2" = "$3" ] && echo "PASS  $1" || echo "FAIL  $1 (expected $2, got $3)"; }
tok(){ curl -s -c "$1" -b "$1" $B/api/auth/csrf | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])"; }
req(){ local jar=$1 m=$2 p=$3 d=$4 ct=${5:-application/json}; local t; t=$(tok "$jar")
  curl -s -o /dev/null -w '%{http_code}' -c "$jar" -b "$jar" -X "$m" -H "X-CSRF-TOKEN: $t" -H "Content-Type: $ct" ${d:+-d "$d"} "$B$p"; }
reqb(){ local jar=$1 m=$2 p=$3 d=$4 ct=${5:-application/json}; local t; t=$(tok "$jar"); curl -s -c "$jar" -b "$jar" -X "$m" -H "X-CSRF-TOKEN: $t" -H "Content-Type: $ct" ${d:+-d "$d"} "$B$p"; }
V=$(mktemp); trap 'rm -f $U $A $V' EXIT
NAME=tester_$RANDOM; PW='correct-horse-battery-9'
ok "anonymous cannot read the menu"            401 "$(curl -s -o /dev/null -w '%{http_code}' $B/api/icecreams)"
ok "anonymous cannot read all orders"          401 "$(curl -s -o /dev/null -w '%{http_code}' $B/api/orders)"
ok "POST without CSRF token is rejected"       403 "$(curl -s -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{}' $B/api/auth/register)"
ok "register a user"                           201 "$(req $U POST /api/auth/register "{\"username\":\"$NAME\",\"password\":\"$PW\"}")"
ok "wrong password is rejected"                401 "$(req $U POST /api/auth/login "username=$NAME&password=wrong-password-1" application/x-www-form-urlencoded)"
ok "correct login works"                       200 "$(req $U POST /api/auth/login "username=$NAME&password=$PW" application/x-www-form-urlencoded)"
ok "user can read the menu"                    200 "$(req $U GET /api/icecreams)"
ok "user CANNOT add a flavour"                 403 "$(req $U POST /api/flavours '{"name":"Hacked"}')"
ok "user CANNOT delete an ice-cream"           403 "$(req $U DELETE /api/icecreams/1)"
ok "user CANNOT see all orders"                403 "$(req $U GET /api/orders)"
ok "user can place a valid order"              200 "$(req $U POST /api/orders '{"items":[{"iceCreamId":1,"quantity":2}]}')"
ok "order with quantity 0 is rejected"         400 "$(req $U POST /api/orders '{"items":[{"iceCreamId":1,"quantity":0}]}')"
ok "user can read own orders"                  200 "$(req $U GET /api/orders/mine)"
OID=$(reqb $U POST /api/orders '{"items":[{"iceCreamId":1,"quantity":1}]}' | python3 -c "import sys,json;print(json.load(sys.stdin)['id'])")
ok "user can cancel own NEW order"             200 "$(req $U POST /api/orders/$OID/cancel)"
ok "cancelling twice is refused"               409 "$(req $U POST /api/orders/$OID/cancel)"
OID2=$(reqb $U POST /api/orders '{"items":[{"iceCreamId":1,"quantity":1}]}' | python3 -c "import sys,json;print(json.load(sys.stdin)['id'])")
N2=tester_$RANDOM
req $V POST /api/auth/register "{\"username\":\"$N2\",\"password\":\"$PW\"}" >/dev/null
req $V POST /api/auth/login "username=$N2&password=$PW" application/x-www-form-urlencoded >/dev/null
ok "another user CANNOT cancel my order"       404 "$(req $V POST /api/orders/$OID2/cancel)"
if [ -n "$ADMIN_USER" ] && [ -n "$ADMIN_PW" ]; then
ok "admin login works"                         200 "$(req $A POST /api/auth/login "username=$ADMIN_USER&password=$ADMIN_PW" application/x-www-form-urlencoded)"
ok "admin can see all orders"                  200 "$(req $A GET /api/orders)"
ok "admin cannot reopen a cancelled order"     409 "$(req $A PATCH /api/orders/$OID/status '{"status":"PREPARING"}')"
ok "admin can mark an order PREPARING"         200 "$(req $A PATCH /api/orders/$OID2/status '{"status":"PREPARING"}')"
ok "user cannot cancel once PREPARING"         409 "$(req $U POST /api/orders/$OID2/cancel)"
ok "admin CANNOT place an order"               403 "$(req $A POST /api/orders '{"items":[{"iceCreamId":1,"quantity":1}]}')"
ok "script tag in a name is rejected"          400 "$(req $A POST /api/flavours '{"name":"<script>alert(1)</script>"}')"
ok "admin can add a valid flavour"             200 "$(req $A POST /api/flavours "{\"name\":\"Test $RANDOM\"}")"
else echo "SKIP  admin tests (set ADMIN_USER and ADMIN_PW)"; fi
C=0; for i in $(seq 1 12); do [ "$(req $U POST /api/auth/login 'username=x&password=y' application/x-www-form-urlencoded)" = 429 ] && C=$((C+1)); done
[ $C -gt 0 ] && echo "PASS  rate limit blocked $C of 12 rapid login attempts" || echo "FAIL  rate limit did not trigger"

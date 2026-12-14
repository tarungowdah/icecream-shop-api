# Security notes: Fortescue’s Frozen Grimoire

Scope: Spring Boot 4.2 REST API, PostgreSQL 16, static web interface served by the same app.

## Controls in place

| Risk | Control | Where |
|---|---|---|
| Leaked secrets | Database login and admin password are read from environment variables. Nothing sensitive is in the repository. `.env`, `*.pem`, `*.key` are git-ignored. | `application.properties`, `.gitignore` |
| Over-powerful database login | The app uses `icecream_app` (read and write on its tables only, no admin rights). PostgreSQL listens on localhost only. | `database/security.sql` |
| Password theft | Passwords are hashed with BCrypt, cost 12. Plain passwords are never stored or logged. Password length 10 to 72. | `SecurityConfig`, `AuthController` |
| Unauthorised access | Role-based rules (`ADMIN`, `USER`) and a final deny-by-default rule. | `SecurityConfig` |
| Seeing other people’s data | A customer’s orders are found from the login session, never from a value sent by the browser. Cancelling another user’s order returns "not found". | `OrderController` |
| Price tampering | Order prices are read from the database, not from the request. | `OrderController` |
| Race between cancel and prepare | Cancel and status changes are single atomic updates, so a cancelled order cannot be reopened. | `CustomerOrderRepository` |
| CSRF | CSRF token required on every POST, PATCH and DELETE. | Spring Security defaults, `app.js` |
| XSS and injection | Names are allow-listed (no `<` or `>`). The interface escapes all output and a Content-Security-Policy blocks inline scripts. Database access uses parameterised queries (JPA). | `IceCreamController`, `app.js`, `SecurityConfig` |
| Brute force and abuse | Rate limit per IP: 10 per minute for login and register, 120 per minute for the API. | `RateLimitFilter` |
| Session theft | Cookie is HttpOnly and SameSite=Strict, 30 minute timeout, new session id after login, Secure flag switched on with `COOKIE_SECURE=true`. | `application.properties` |
| Browser attacks | CSP, X-Content-Type-Options, X-Frame-Options, Referrer-Policy: no-referrer. | `SecurityConfig` |
| Cross-site API calls | CORS is not enabled. Page and API share one origin. | (no CORS config) |
| Information leaks | Debug off, SQL logging off, no stack traces, generic error messages, password hash never returned by the API. | `application.properties`, DTOs |

## Evidence

- `security_test.sh`: automated checks of login, roles, CSRF, validation, cancel rules and rate limiting. Every line must say PASS.
- `audit.sh`: configuration, headers, cookies, exposed files, Git history and database checks. The real output of both scripts is recorded under "Latest results" at the end of this file by `record_evidence.sh`.

## Known limits (honest list)

- The rate limiter is in memory and per IP. It resets on restart, and behind a proxy it would see the proxy’s address.
- No account lockout, email verification or two-factor login.
- Local development runs on plain HTTP. For deployment use HTTPS and set `COOKIE_SECURE=true`.
- No audit log of admin actions.
- Dependency vulnerabilities are not scanned automatically by Maven. Dependabot (`.github/dependabot.yml`) covers this on GitHub.
- An old local database password appears in early Git commits. It has been replaced and was never used outside this laptop.

## Latest results

Recorded 2026-12-14 09:36 by `record_evidence.sh`.

### security_test.sh

```
PASS  anonymous cannot read the menu
PASS  anonymous cannot read all orders
PASS  POST without CSRF token is rejected
PASS  register a user
PASS  wrong password is rejected
PASS  correct login works
PASS  user can read the menu
PASS  user CANNOT add a flavour
PASS  user CANNOT delete an ice-cream
PASS  user CANNOT see all orders
PASS  user can place a valid order
PASS  order with quantity 0 is rejected
PASS  user can read own orders
PASS  user can cancel own NEW order
PASS  cancelling twice is refused
PASS  another user CANNOT cancel my order
PASS  admin login works
PASS  admin can see all orders
PASS  admin cannot reopen a cancelled order
PASS  admin can mark an order PREPARING
PASS  user cannot cancel once PREPARING
PASS  admin CANNOT place an order
PASS  script tag in a name is rejected
PASS  admin can add a valid flavour
PASS  rate limit blocked 9 of 12 rapid login attempts
```

### audit.sh

```

== 1. Secrets in the working tree ==
PASS  no passwords, keys or tokens found in files

== 2. Files that should not be in Git ==
PASS  no env, key, log or build files are tracked
PASS  .gitignore covers secrets and build folders

== 3. Git history ==
WARN  'postgres123' appears in 2 commit(s):
        1dad90c Ignore secret files, add security audit
        8aefc62 Ice-cream shop REST API with Spring Boot and PostgreSQL
PASS  'PRIVATE KEY' never appears in history
PASS  'AKIA' never appears in history
PASS  'ghp_' never appears in history
WARN  secret-like text in old commits (commit:file). Check each, rotate anything real:
        c73372d15:src/main/resources/application.properties
        6d08b03d9:src/main/resources/application.properties
        8aefc62a2:src/main/resources/application.properties

== 4. Configuration ==
PASS  DB password comes from an environment variable
PASS  SQL logging is off
PASS  debug mode is off
PASS  no devtools, actuator or h2 in pom.xml
PASS  CORS is not enabled (same-origin only)
PASS  CSRF protection is on
PASS  unknown URLs are denied by default
PASS  no leftover demo controller

== 5. Running app (http://localhost:8080) ==
PASS  header present: content-security-policy
PASS  header present: x-content-type-options: nosniff
PASS  header present: x-frame-options
PASS  header present: referrer-policy: no-referrer
PASS  no server software in headers
PASS  session cookie is HttpOnly
PASS  session cookie is SameSite=Strict
WARN  session cookie is not Secure (fine on http://localhost, required on HTTPS)
PASS  foreign origins get no CORS permission
PASS  /actuator is not public (401)
PASS  /actuator/env is not public (401)
PASS  /pom.xml is not public (401)
PASS  /application.properties is not public (401)
PASS  /.git/config is not public (401)
PASS  /target/ is not public (401)
PASS  /src/main/resources/application.properties is not public (401)
PASS  /database/schema.sql is not public (401)
PASS  /h2-console is not public (401)
PASS  /swagger-ui.html is not public (401)
PASS  /v3/api-docs is not public (401)
PASS  /api/orders is not public (401)
PASS  /api/icecreams is not public (401)
PASS  path traversal blocked (400)
PASS  TRACE not allowed (405)
PASS  error page leaks no internals

== 6. Database ==
PASS  app DB user has no admin rights
PASS  PostgreSQL listens only on localhost
PASS  port 5432 is not open to the network
PASS  every stored password is a BCrypt cost-12 hash
INFO  admin accounts: 1

Summary: 42 passed, 3 warnings, 0 failed
```

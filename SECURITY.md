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
- `audit.sh`: configuration, headers, cookies, exposed files, Git history and database checks. Paste its summary here after running it.

## Known limits (honest list)

- The rate limiter is in memory and per IP. It resets on restart, and behind a proxy it would see the proxy’s address.
- No account lockout, email verification or two-factor login.
- Local development runs on plain HTTP. For deployment use HTTPS and set `COOKIE_SECURE=true`.
- No audit log of admin actions.
- Dependency vulnerabilities are not scanned automatically by Maven. Dependabot (`.github/dependabot.yml`) covers this on GitHub.
- An old local database password appears in early Git commits. It has been replaced and was never used outside this laptop.

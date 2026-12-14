# Fortescue’s Frozen Grimoire

An ice-cream shop web app with a **REST API**, a **PostgreSQL** database and a glass-style web interface.
Customers sign up, browse the menu, buy ice-cream and cancel an order until the kitchen starts it.
The admin sees every order arrive live, moves it through *New → Preparing → Done* and manages the menu.

Built as a university project to practise databases (tables, relationships, SQL), REST APIs, Spring Boot and web security.

## Features

- Sign up and sign in, with separate **user** and **admin** roles
- Menu of ice-creams, each with its flavours (many-to-many)
- Cart and checkout: an order is saved in PostgreSQL and appears on the admin screen within seconds
- Customers can cancel their own order while it is still **NEW**
- Admin screen: live orders, status buttons, revenue summary, add and delete flavours and ice-creams
- Lookups in both directions: all flavours of an ice-cream, and all ice-creams with a flavour
- Security hardening and an automated test and audit (see [SECURITY.md](SECURITY.md))

## Tech stack

| Layer | Technology |
|---|---|
| Backend | Java 21, Spring Boot 4.2, Spring Web, Spring Data JPA, Spring Security |
| Database | PostgreSQL 16 |
| Frontend | HTML, CSS and JavaScript (no framework), served by Spring Boot |
| Testing | `security_test.sh` (API and role checks), `audit.sh` (configuration audit), Postman |

## Database design

| Table | Purpose |
|---|---|
| `category` | Cone, Cup, Sundae, Kulfi |
| `ice_cream` | Menu items (name, price, category) |
| `flavour` | Vanilla, Chocolate, Mango, ... |
| `ice_cream_flavour` | Join table: ice-cream ↔ flavour |
| `app_user` | Accounts: username, BCrypt password hash, role |
| `customer_order` | One order per purchase: user, total, status, time |
| `order_item` | Lines of an order: name, unit price, quantity |

Relationships: **one-to-many** `category → ice_cream` (and **many-to-one** the other way), **many-to-many** `ice_cream ↔ flavour`, **one-to-many** `app_user → customer_order → order_item`.

## Run it locally

You need JDK 21 and PostgreSQL 16.

**1. Create the database, tables and a limited database user**

```bash
sudo -u postgres psql -c "CREATE DATABASE icecream_db;"
sudo -u postgres psql -c "CREATE ROLE icecream_app LOGIN PASSWORD 'choose-a-strong-password';"
sudo -u postgres psql -d icecream_db -f database/schema.sql
sudo -u postgres psql -d icecream_db -f database/security.sql
sudo -u postgres psql -d icecream_db -f database/demo_data.sql      # optional sample menu
sudo -u postgres psql -d icecream_db <<'SQL'
GRANT CONNECT ON DATABASE icecream_db TO icecream_app;
GRANT USAGE ON SCHEMA public TO icecream_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO icecream_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO icecream_app;
SQL
```

**2. Set the secrets as environment variables** (nothing secret is stored in the code)

| Variable | Meaning |
|---|---|
| `DB_URL` | `jdbc:postgresql://localhost:5432/icecream_db` |
| `DB_USERNAME` | `icecream_app` |
| `DB_PASSWORD` | the password you chose above |
| `ADMIN_USERNAME` | name of the first admin, for example `admin` |
| `ADMIN_PASSWORD` | 12 or more characters. Used once to create the admin, which is stored as a hash. |
| `COOKIE_SECURE` | optional: set to `true` when the site runs on HTTPS |

**3. Start the app**

```bash
export DB_URL=jdbc:postgresql://localhost:5432/icecream_db DB_USERNAME=icecream_app
export DB_PASSWORD='...' ADMIN_USERNAME=admin ADMIN_PASSWORD='...'
./mvnw spring-boot:run
```

Open <http://localhost:8080/>. The console prints `Admin account created.` the first time.

## Using the app

1. **Create account** on the login screen, then sign in. You land in the shop.
2. Add ice-creams to the cart and press **Buy now**. Cancel from *Your orders* while the status is NEW.
3. Sign in as the admin in a private window. The order appears under **Orders**. Press PREPARING, then DONE.
4. The **Menu** tab adds and deletes flavours and ice-creams.

## API

Every endpoint except the first four needs a signed-in session, and every POST, PATCH and DELETE needs the CSRF token from `GET /api/auth/csrf`.

| Method | Path | Who |
|---|---|---|
| GET | `/api/auth/csrf` | anyone |
| POST | `/api/auth/register`, `/api/auth/login` | anyone |
| POST | `/api/auth/logout` | signed in |
| GET | `/api/auth/me` | signed in |
| GET | `/api/icecreams`, `/api/flavours` | signed in |
| GET | `/api/icecreams/name/{name}`, `/api/flavours/name/{name}` | signed in |
| GET | `/api/icecreams/{name}/flavours` | signed in |
| GET | `/api/flavours/{name}/icecreams` | signed in |
| POST | `/api/icecreams`, `/api/flavours` | admin |
| DELETE | `/api/icecreams/{id}`, `/api/flavours/{id}` | admin |
| POST | `/api/orders` | user |
| GET | `/api/orders/mine` | user |
| POST | `/api/orders/{id}/cancel` | user, own order, status NEW only |
| GET | `/api/orders` | admin |
| PATCH | `/api/orders/{id}/status` | admin |

## Tests

With the app running:

```bash
ADMIN_USER=admin ADMIN_PW='your admin password' ./security_test.sh   # logins, roles, CSRF, validation, cancel rules, rate limit
./audit.sh                                                            # configuration, headers, cookies, exposed files, Git history, database
```

## Screenshots

Database tables and the two lookup queries (ice-cream to flavours, flavour to ice-creams):

![Database queries](screenshots/01-database-queries.png)

Early API testing in Postman, from before login was added (the API now requires a signed-in session):

![Add a flavour](screenshots/02-postman-add-flavour.png)
![Add an ice-cream](screenshots/03-postman-add-ice-cream.png)
![Ice-creams for a flavour](screenshots/04-postman-flavour-lookup.png)

Security audit run:

![Security audit](screenshots/05-security-audit.png)

![Login screen](screenshots/login.png)
![Shop](screenshots/shop.png)
![Admin orders](screenshots/admin.png)

## Project layout

```
database/         schema.sql, security.sql, demo_data.sql, cancel_migration.sql
src/main/java/    controllers, entities, repositories, security configuration, rate limiter
src/main/resources/static/   index.html, css/app.css, js/app.js
security_test.sh  automated API and role checks
audit.sh          configuration and exposure audit
SECURITY.md       security controls, evidence and known limits
```

## Known limits

Rate limiting is in memory and per IP. There is no email verification, account lockout or two-factor login, and local development runs on plain HTTP. See [SECURITY.md](SECURITY.md) for the full list.

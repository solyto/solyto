# solyto

<!--
This is your project context, loaded by the agent at the start of every session.
manigot is vendor-agnostic: it runs Claude Code or OpenCode against the same
project (`mg --profile claude-pro` vs `mg --profile zai`/`--profile
opencode-go`), and this one file serves both — manigot mounts it read-only
wherever the selected tool looks for it
(/workspace/AGENTS.md for OpenCode, /workspace/.claude/CLAUDE.md for Claude
Code). Those mount paths are read-only: to change this context, edit this
file (docs/AGENTS.md), never the mount paths.
The same global agents are available under @name either way, and custom
project agents in docs/agents/ work under both tools — write them in the
built-in format (name:, description:, tools: Read, Grep, ...), no per-tool
format needed. To make a custom agent read-only under OpenCode, add a
`permission:` frontmatter block (the built-in format manigot's conversion
passes through to OpenCode's schema — see the manigot README's agent section);
the read-only built-in agents' blocks deny the destructive git commands
(worktree management, branch -d/-D, reset, checkout, push, ...).
Custom agents that must commit (like the built-in developer/reviewer/quality)
declare `commit: true` in their frontmatter; agents that never commit declare
`commit: false` and get a read-only git mount. The default — no agent named,
file missing, or marker absent/unknown — is a writable git mount, so a
committing agent is never broken by a missing marker.
Agent sessions also restrict git to reading history and making commits (the
session git shim): worktree management, branch deletes, resets, checkouts,
pushes, and the other destructive subcommands are refused.
Keep this file tool-neutral — write it for "the agent", not for one vendor.
-->

solyto is a free, private, all-in-one personal management app: todos, calendar and contacts (with DAV sync), a markdown notebook, a news reader, music/book/game/recipe/quote/link libraries, check-in (mood/health), time tracking, finance tracking and a device-to-device clipboard — one login, one interface, no tracking, no subscriptions. It runs as a web app/PWA, ships as an Electron desktop app and a Capacitor Android app, and can be self-hosted.

This workspace is the solyto *orchestration* repository. It contains no application code itself: the root git repo tracks only top-level files (README.md, Makefile, LICENSE, .gitignore), and `make install` clones each component into a sibling directory — every component is its own git repository. This is the entry point for anyone contributing to or developing solyto across components.

## Stack
- Backend: Laravel 12 (PHP 8.4) JSON API under `/api/v1`, feature modules under `api/app/Api/`; SabreDAV for CalDAV/CardDAV sync; Sanctum auth incl. WebAuthn passkeys; queued background jobs; Laravel Pulse (and Telescope in dev).
- Frontend: SvelteKit 2 / Svelte 5 + TypeScript, Tailwind CSS v4, Vite 7 — the main PWA in `app/` (adapter-node), the marketing site in `landing-page/`; Electron wrapper in `desktop/`, Capacitor (Android) wrapper in `mobile/`; docs site is Astro Starlight (`documentation/`).
- Database: MariaDB (application data), PostgreSQL (DAV data), Redis (cache and queues).
- Key packages: Pest (API tests), Vitest + Testing Library (app tests), TipTap (rich-text notes), ECharts (dashboard), imgproxy (image resizing), Telegram bot + web push (notifications), integration clients for Discogs, Deezer, Goodreads/Hardcover.

## Architecture
The workspace orchestrates separate repositories that `make install` clones into sibling directories; the local dev stack is defined in `localdocker/`:

- `api/` — Laravel 12 backend. Routes: `/api/v1/*` (JSON API), `/dav/{path?}` (SabreDAV CalDAV/CardDAV, also on the `dav.` subdomain), `webhooks/telegram/solyto/{token}` (Telegram bot). Code is split into feature modules under `app/Api/<Feature>` (Calendars, Contacts, Todos, Notes, Libraries, Finances, CheckIn, Feeds, Clipboard, TimeTracking, Telegram, Notifications, Users, ...), plus `app/Dav/` (DAV backend with Postgres storage), `app/Bots/` (Telegram bot logic) and `app/OpenApi/` (OpenAPI spec). Tests are Pest.
- `app/` — the main frontend, a SvelteKit PWA (adapter-node). `src/routes/` mirrors the feature set (todos, calendar, contacts, notes, feeds, libraries, finances, check-in, time-tracking, clipboard, plus admin/settings/profile). Shared logic lives in `src/lib/`: services (ApiService, LocalStorageService, ...), state stores, i18n, themes, components; PWA behavior via a service worker. Tests are Vitest (unit / stores / components projects).
- `landing-page/` — SvelteKit marketing site for solyto.app.
- `desktop/` — Electron wrapper; `mobile/` — Capacitor (Android) wrapper around the app's frontend.
- `localdocker/` — Docker Compose stack for local dev: nginx (port 8000, serves the API, health check at `/api/v1/health`), api (php-fpm), app (5173), landing-page (5174), mariadb, postgres, redis, imgproxy (8088), mailpit (8025).
- `selfhosted/` — compose stack and setup script for users hosting solyto on their own servers; `dockerhub/` — Dockerfiles for the pre-built images; `deployment/` — Ansible playbooks (one per service) for production; `releases/` — release scripts; `documentation/` — the Astro Starlight docs site.

Key concept: frontend and backend stay in lockstep — each feature has a matching API module, route group and settings surface. External data (music from Discogs/Deezer, books from Goodreads/Hardcover, link saving via the Telegram bot) is only fetched on explicit user request; notifications go out via Telegram, email or web push.

## Commands
Run from this workspace root:
- `make install` — clone all component repos (if missing), create `localdocker/.env`, install dependencies, build the Docker images, start the stack and run migrations. Afterwards: app at http://localhost:5173, API via nginx at http://localhost:8000, landing page at http://localhost:5174.
- `make start` / `make stop` / `make restart` — start/stop/restart the Docker stack (wraps `docker compose` in `localdocker/`).
- `make build` — rebuild the Docker images.

Inside the component directories (each its own repo):
- API (`api/`): `composer test` (runs `php artisan test`, Pest), `composer audit`.
- App (`app/`): `npm test` (Vitest), `npm run check` (svelte-check), `npm run lint` (prettier + eslint), `npm run build` (production build), `npm run dev` (Vite dev server).
- Landing page (`landing-page/`): `npm run lint`, `npm run build`, `npm run dev`.
- Documentation (`documentation/`): `npm run dev`, `npm run build` (Astro).

## Hard rules
- NEVER modify files outside /workspace
- NEVER run database migrations without showing them first (`php artisan migrate` in `api/` also runs as part of `make install`)
- NEVER install packages without asking (`composer`/`npm` installs inside `api/`, `app/`, `landing-page/`, ...)
- NEVER commit or print secrets from `.env` files (`localdocker/.env`, `selfhosted/.env`) or `deployment/inventory/` and its `group_vars` — flag them instead
- Component directories are separate git repositories cloned by `make install`; commit changes in the correct repository, not in this workspace root
- The mounted context files `/workspace/AGENTS.md` and `/workspace/.claude/CLAUDE.md` are read-only — edit this file (`docs/AGENTS.md`) to change project context
- When scope is unclear: ask, don't guess
- Do not refactor things unrelated to the current task
- Do not add abstractions not already present in the codebase
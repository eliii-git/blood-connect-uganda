# BloodNet+

**BloodNet+** is a Uganda-focused blood-donation coordination software project developed by GamEl Co.'s founder. It is intended to help donors, hospitals and blood banks coordinate around blood requests and availability.

> **Important:** BloodNet+ is a software coordination tool. It is not a blood bank, blood supplier, medical service or substitute for professional clinical judgement. Hospitals, blood banks and authorised health professionals must verify donor eligibility, blood compatibility, stock, testing, allocation and transfusion decisions.

## Current project status

The repository contains a React and TypeScript web application using TanStack Start, Supabase and Tailwind CSS. The source code includes account authentication and role-related workflows, dashboards, emergency request screens, donor and facility views, inventory screens, notifications, and an SOS broadcast flow.

The presence of a screen or code path does not by itself mean that a feature has been fully tested, deployed, approved for clinical use or is production-ready. The live deployment and database permissions require separate testing and review.

### Features represented in the current code

- Account sign-in and registration flows backed by Supabase Auth.
- Role model for donors, hospitals, blood banks and administrators.
- Profile and organisation data access.
- Emergency blood-request creation and listing.
- Emergency response actions for eligible account roles.
- A hospital SOS flow that creates an emergency request and sends in-app notifications to registered profiles.
- Blood inventory views and stock-management code.
- Notifications and audit-log writes in selected workflows.
- Uganda-specific blood-group and location helpers, including East Africa Time formatting.

### Not yet confirmed as production-ready

The following should not be advertised as completed or clinically validated until separately implemented and tested:

- Reliable push/SMS/email delivery to users' phones.
- Accurate nearby-donor discovery and distance-based ranking.
- Clinically validated compatibility or donor-eligibility decisions.
- Live integration with official blood-bank inventory or national health systems.
- AI-generated clinical or dispatch recommendations.
- Complete role-by-role security testing and independent penetration testing.
- Full operational readiness for real patient or donor information.

Some of these ideas appear in earlier product requirements, but requirements are not proof of implementation.

## Technology

The current project uses:

- React and TypeScript
- TanStack Start and TanStack Router
- Supabase Auth and PostgreSQL
- TanStack Query
- Tailwind CSS
- Vite
- Lucide icons and supporting UI libraries

See `package.json` for the current dependency list.

## Run locally

### Requirements

- Node.js (use a current supported LTS release)
- npm
- A Supabase project for authentication and database-backed features

### Setup

1. Clone the repository.
2. Install dependencies.
3. Copy `.env.example` to `.env`.
4. Fill in the Supabase project URL, project ID and publishable key from your own Supabase project.
5. Start the development server.

```sh
git clone https://github.com/eliii-git/blood-connect-uganda.git
cd blood-connect-uganda
npm install
cp .env.example .env
npm run dev
```

The application uses these client-side environment variable names:

- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_PUBLISHABLE_KEY`
- `VITE_SUPABASE_PROJECT_ID`

The non-prefixed `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` and `SUPABASE_PROJECT_ID` variables may also be used by project tooling. Check the source configuration before changing environment variable names.

Never put a Supabase service-role key, database password, private API token or other secret in a `VITE_*` variable or in browser-side code. Do not commit your real `.env` file.

## Database

Database configuration and SQL migrations are in the `supabase/` directory. Review the migrations and Row Level Security policies before connecting real users or sensitive information. A local build or successful login is not proof that database access rules are safe.

Do not use real patient or donor information for development or testing. Use synthetic test data until access controls have been independently reviewed.

## Health and safety boundaries

- BloodNet+ must not decide whether a person is medically eligible to donate.
- BloodNet+ must not make final blood-compatibility, testing, allocation or transfusion decisions.
- Hospitals and authorised blood-bank personnel remain responsible for verifying information and handling blood safely.
- Do not use the platform as an emergency medical service. Users should contact the appropriate hospital or emergency service directly when urgent care is needed.

## Intellectual property and third-party software

BloodNet+ is intended to be maintained as proprietary software. The repository's `PROPRIETARY-NOTICE.md` provides a provisional notice; it is not a complete commercial licence or a legal determination of ownership.

Third-party libraries, tools and services remain subject to their own licences and terms. Review their notices before distributing or commercially deploying the application. Do not assume that this notice changes the licences of dependencies.

## Contributing and permissions

This repository is not offered as an open-source project. Do not copy, modify, redistribute or commercially use the original BloodNet+ project materials without permission from the rightful rights holder. Contact the project owner to discuss authorised access.

## Disclaimer

This project is under development. No guarantee is made that every feature is complete, secure, available or suitable for clinical use. Before any real-world healthcare deployment, obtain appropriate legal, privacy, security and clinical review, and confirm all required approvals with relevant Ugandan authorities and participating health institutions.

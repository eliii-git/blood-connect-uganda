# BloodNet+ security test plan

## Scope

This plan now applies to the new GamEl.co Supabase project `blood-connect-ug`. Its clean schema and security migrations have been applied; the project currently contains no application records. All further testing must use synthetic accounts and records only. Do not use real donor, patient, or hospital data.


## Checks completed on the new project

The following checks have been run successfully using synthetic accounts and transaction-scoped test data. Every test transaction was rolled back, leaving no test accounts or rows behind.

- RLS is enabled on all 16 application tables.
- Anonymous users have no table-level SELECT or INSERT privileges on the application tables.
- A donor can read their own donor row but cannot read another donor's full row.
- A donor cannot change their own approval status.
- An approved hospital cannot read the full donor table directly; its restricted donor-directory RPC returns only the intended directory fields.
- A facility owner cannot change their own facility approval status; an administrator can.
- An approved donor can see the restricted emergency feed.
- Donors cannot directly read private emergency-condition or notes columns.
- A donor cannot retrieve another facility's private emergency details; the request creator can.
- Ordinary clients cannot directly insert emergency requests.
- An approved donor can submit a response tied to their own donor record for an active request.
- A pending blood bank cannot write inventory; an approved bank can insert and update its own inventory.

Not yet tested: the complete pending-bank and inventory workflow, appointment permissions, notification and audit-log writes, messaging restrictions, the full application build/lint, end-to-end regression tests, and independent security review.

## Test accounts

Create separate accounts for:
- Anonymous visitor (no session)
- Donor A and Donor B
- Pending hospital
- Approved hospital
- Pending blood bank
- Approved blood bank
- Administrator

Use clearly fake names, phone numbers, blood groups, facilities, and emergency requests.

## Expected access results

| Test | Expected result |
|---|---|
| Anonymous visitor reads hospitals or blood banks | Denied |
| Anonymous visitor reads donors, emergency requests, notifications, or messages | Denied |
| Donor A reads their own full donor record | Allowed |
| Donor A reads Donor B's full donor record | Denied |
| Donor A calls `get_donor_directory()` | Denied |
| Pending hospital calls `get_donor_directory()` | Denied |
| Approved hospital calls `get_donor_directory()` | Allowed; only directory fields are returned |
| Approved blood bank calls `get_donor_directory()` | Allowed; only directory fields are returned |
| Donor reads the emergency feed | Allowed for approved donor; patient-condition and notes fields are absent |
| Pending hospital creates an emergency request or SOS | Denied |
| Approved hospital creates an emergency request or SOS | Allowed |
| Hospital A reads private details for Hospital B's request | Denied |
| Hospital A reads private details for its own request | Allowed |
| Donor A submits a response using Donor B's donor ID | Denied |
| Donor A submits a response using their own donor ID | Allowed, if approved |
| Unapproved blood bank submits a response | Denied |
| Ordinary authenticated user inserts a notification or audit row directly | Denied |
| Approved donor receives an emergency notification | Only when marked available and approved |
| Approved blood bank receives an emergency notification | Allowed |
| Notification includes patient condition or private notes | Must not happen |
| A chat participant edits another participant's message | Denied |
| A donor changes their own approval status | Denied |
| A facility owner changes their own facility approval status | Denied |

## Functional checks

1. Register a donor and confirm the account remains pending until an administrator reviews it; confirm the donor can update permitted contact details without changing approval status.
2. Use the administrator screen to approve/reject a synthetic donor and confirm both donor and profile review statuses are updated; verify only approved donors appear in the facility directory.
3. Register a hospital and confirm it remains pending until an administrator approves it.
4. Confirm pending hospitals cannot access the donor directory, create requests, or send SOS alerts.
5. Approve the test hospital and confirm it can create a request and send an SOS.
6. Confirm notifications are sent only to approved, available donor accounts and approved blood-bank accounts.
7. Confirm notification text contains only operational information and does not contain patient-condition details or private notes.
8. Confirm the emergency feed displays operational fields but never patient-condition details or notes.
9. Confirm the hospital that created a request can retrieve its private details, while other hospitals and donors cannot.
10. Confirm emergency responses identify the actual authenticated donor or blood bank.
11. Confirm donors can book only using their own donor record at an approved hospital.
12. Confirm pending facilities cannot read or approve appointments.
13. Confirm only the donor can cancel their appointment and only the approved facility can approve, reject, or reschedule it; appointment notes must not be exposed through the shared feed.
14. Confirm pending blood banks cannot create or change inventory records.
15. Confirm ordinary users cannot create chats or add arbitrary chat participants directly.
16. Confirm administrators can review audit records and approve facilities.

## Deployment gate

Do not deploy until:
- All expected access results pass.
- The application builds and lint checks pass.
- The migration history matches the repository files and a clean isolated restore/rebuild is verified before deployment.
- Emergency creation, SOS, donor matching, messaging, appointments, and facility approval are regression-tested.
- A qualified reviewer has checked the RLS policies and security-definer functions.
- The live Supabase project's current policies and migration history have been inspected and reconciled.

A successful repository review is not proof that the deployed application is secure or clinically ready.


## Administrator bootstrap

Public administrator registration is intentionally disabled. If the project does not already have an administrator:
1. Create and verify the administrator's Auth account through the trusted Supabase project dashboard.
2. Confirm the person's identity and obtain that Auth user's UUID from the dashboard.
3. Have the project owner or authorised administrator add that UUID to `public.user_roles` with role `admin` using the Supabase SQL editor.
4. Verify the account can access the administrator screen and approve a test facility.
5. Confirm ordinary users cannot set their own profile or donor approval status during direct inserts or updates.

Never expose the service-role key or give public users an endpoint that can assign administrator roles. Keep the bootstrap action restricted to the project owner.

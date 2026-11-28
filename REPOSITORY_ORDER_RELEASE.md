# Repository ordering — 28 November 2026

Authorized Repository Uploaders and Super Admin can arrange the videos within a selected class, rank and tier from Admin Content. Drag handles support mouse/touch; Move up/down buttons support keyboard use. Changes remain a draft until Save order succeeds. Cancel restores the saved order. Members see the saved order through the existing repository sort_order query.

Migration 101 is additive: an authenticated, uploader-scoped atomic RPC and a private audit table. It validates the complete tier and its expected prior positions before writing, rejects stale or incomplete saves, and does not change rank/tier placement, video identifiers, publication state or access rules. No messages are generated. Install and independently verify the migration before assigning the frontend release.

Validation: 1,035 application tests passed; desktop mouse and mobile touch dragging, explicit save, keyboard movement, failed-save retention and cancel passed. Synthetic PostgreSQL acceptance covered authorization, duplicates, omissions, cross-tier IDs, stale saves, no-op auditing, private audit permissions, metadata preservation and concurrent insertion. The local PostgreSQL cluster stopped afterward. A rollback-only production schema rehearsal preserved all 146 existing tables and original routine definitions/permissions.

Next.js 16.4.6 Webpack production build passed with fictional local configuration. Windows Turbopack failed to launch its CSS helper; the Linux CI and Vercel build remain required. Production dependency audit is clean. The complete dependency audit satisfies the existing policy without exceptions; eight moderate development-tool findings trace to minimatch and are not a production dependency finding.

This document records preparation, not proof of live deployment. Deployment/ledger receipts are retained separately. Staging, other release worktrees, existing backups and existing video order are preserved.

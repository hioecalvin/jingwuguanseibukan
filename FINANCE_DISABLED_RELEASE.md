# Finance disabled — 29 November 2026

Payments, subscriptions, settlement administration, fee adjustments, financial navigation and notifications are disabled. Existing records remain stored. Class enrollment, membership status/breaks, account claims, regular notifications and browser push subscriptions remain available.

Migration 102 revokes finance function execution, blocks financial table writes, holds financial queue items and removes billing side effects from break approvals. It preserves existing data and the prior routine definitions/permissions privately.

Local validation: 1,042 unit tests, type checking, lint, production build, 56 desktop/mobile browser checks, complete dependency audit and zero-vulnerability production audit passed. Independent source review found no blocker. Local database rehearsal passed finance write denial plus actual enrollment and break approval, with rollback and original data preservation.

Production application requires the exact guarded migration rehearsal, fresh encrypted backup, independent readback, exact-commit CI and candidate host checks. This document records the prepared change, not proof of deployment. Unrelated walls and official-document drafts are excluded.

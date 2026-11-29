import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";

const root = process.cwd();

function source(relativePath) {
  return fs.readFileSync(path.join(root, relativePath), "utf8");
}

function count(sourceText, pattern) {
  return [...sourceText.matchAll(pattern)].length;
}

test("grading keeps assessor requirements and serialized progression wired together", () => {
  const members = source("app/admin/members/page.tsx");
  const gradingMigration = source(
    "supabase/migrations/029_serialize_membership_promotions.sql",
  );

  const assessments = source("app/admin/assessments/page.tsx");
  assert.doesNotMatch(members, /"promote_membership"|Promote Tier/);
  assert.match(members, /Rank promotion is recorded through assessment/);
  assert.match(assessments, /prepare_bulk_assessment/);
  assert.match(assessments, /finalize_prepared_bulk_assessment/);
  assert.match(assessments, /assessor_member_id:/);
  const gradingBody = gradingMigration.match(
    /create or replace function public\.promote_membership[\s\S]*?as \$function\$([\s\S]*?)\$function\$;/i,
  )?.[1];
  assert.ok(gradingBody, "the grading migration must define promote_membership");
  assert.match(gradingBody, /for update/i);
  assert.ok(
    gradingBody.search(/for update/i) <
      gradingBody.search(/get_next_membership_promotion/i),
    "the membership row must be locked before calculating its next grade",
  );
  assert.match(gradingMigration, /promotion_effective_date < latest_effective_date/i);
});

test("title, certificate, archive and audit-history paths retain their historical records", () => {
  const members = source("app/admin/members/page.tsx");
  const certificates = source("app/admin/certificates/page.tsx");
  const archive = source("app/admin/archive/page.tsx");
  const reports = source("app/admin/reports/page.tsx");

  assert.match(members, /Only Super Admin can grant titles/);
  assert.match(members, /"grant_membership_title"/);
  assert.match(members, /"revoke_membership_title"/);
  assert.match(members, /A revoke reason is required/);
  assert.match(certificates, /"get_certificate_history"/);
  assert.match(certificates, /"get_certificate_print_log"/);
  assert.match(certificates, /retained for audit purposes/);
  assert.match(archive, /"search_document_archive"/);
  assert.match(reports, /"get_member_report_history"/);
});

test("all transfer rejection workflows stop blank reasons before mutation", () => {
  const transfers = source("app/admin/transfers/page.tsx");
  const atomicMigration = source(
    "supabase/migrations/020_enforce_admin_transfer_batch_atomicity.sql",
  );

  assert.equal(
    count(transfers, /"A rejection reason is required\."/g),
    3,
    "Member, individual Admin and Admin-batch rejection all need a reason",
  );
  assert.equal(count(transfers, /rejectionNote\s*=\s*reason\.trim\(\);/g), 3);
  assert.match(transfers, /"review_dojo_transfer"/);
  assert.match(transfers, /"review_admin_dojo_transfer"/);
  assert.match(transfers, /"review_admin_dojo_transfer_batch"/);
  assert.match(atomicMigration, /return public\.request_bulk_dojo_transfer\(/i);
  assert.match(atomicMigration, /revoke execute[\s\S]*from public, anon/i);
});

test("finance pages cannot invoke legacy payment RPCs",()=>{for(const file of ["app/admin/payments/page.tsx","app/admin/subscriptions/page.tsx"]){assert.match(source(file),/notFound\(\)/);assert.doesNotMatch(source(file),/\.rpc\(|createClient/);}});

test("settlement page cannot invoke legacy transfer RPCs",()=>{assert.match(source("app/admin/settlements/page.tsx"),/notFound\(\)/);assert.doesNotMatch(source("app/admin/settlements/page.tsx"),/\.rpc\(|createClient/);});

test("high-value administrative records remain exportable through the hardened shared exporter", () => {
  for (const page of [
    "app/admin/members/page.tsx",
    "app/admin/certificates/page.tsx",
    "app/admin/transfers/page.tsx",
    "app/admin/reports/page.tsx",
  ]) {
    const pageSource = source(page);
    assert.match(pageSource, /from "@\/lib\/exportExcel"/);
    assert.match(pageSource, /exportToExcel/);
  }

  const exporter = source("lib/exportExcel.ts");
  assert.match(exporter, /escapeSpreadsheetFormula/);
  assert.match(exporter, /\^\[\\s\]\*\[=\+\\-@\]/);
});

import { civilDate } from "./wall-celebrations";

/** Private, verified source input. Never accept these flags directly from a browser. */
type Source = {
  sourceId: string;
  memberRecordId: string;
  memberName: string;
  classId: string;
  className: string;
  dojoId: string | null;
  dojoName: string | null;
  eventDate: string | null;
  verified: boolean;
  revision: number;
};

export type EnrollmentSource = Source & {
  kind: "enrollment";
  transition: "first_js_join" | "additional_class" | "new_dojo" | "administrative_correction";
  effective: boolean;
  revoked: boolean;
};

export type PromotionSource = Source & {
  kind: "promotion";
  outcome: "pending" | "pass" | "fail" | "lost" | "skipped";
  confirmed: boolean;
  revoked: boolean;
  awardedGrade: string | null;
  /** Existing assessment announcement is the original post, including batch announcements. */
  announcementId: string | null;
  historicalDojoVerified: boolean;
};

export type WallProjection = {
  sourceKey: string;
  revision: number;
  originalAnnouncementId: string | null;
  state: "published" | "retracted";
  eventDate: string;
  title: string;
  description: string;
  memberRecordId: string;
  classId: string;
  dojoId: string;
  includeInHomeFeed: boolean;
  notify: boolean;
};

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function requiredId(value: string) {
  if (!uuid.test(value)) throw new Error("A permanent source record ID is required");
  return value.toLowerCase();
}

/**
 * Deterministic projection only; no writes or fanout. The eventual database writer
 * must enforce unique sourceKey, lock revisions and reuse originalAnnouncementId.
 * Never use today's date or current home dojo to fill gaps in historical evidence.
 */
export function projectWallEvent(
  source: EnrollmentSource | PromotionSource,
  mode: "live" | "historical",
): WallProjection | null {
  if (mode !== "live" && mode !== "historical") throw new Error("Invalid wall projection mode");
  if (!source.verified || !civilDate(source.eventDate) || !source.dojoId || !source.dojoName?.trim()) return null;
  if (!Number.isSafeInteger(source.revision) || source.revision < 1) throw new Error("Verified source revision required");
  if (!source.memberName.trim() || !source.className.trim()) return null;
  const sourceKey = `${source.kind}:${requiredId(source.sourceId)}`;
  const memberRecordId = requiredId(source.memberRecordId);
  const classId = requiredId(source.classId);
  const dojoId = requiredId(source.dojoId);
  let title: string;
  let description: string;
  let originalAnnouncementId: string | null = null;
  if (source.kind === "enrollment") {
    if (!source.effective || source.transition === "administrative_correction") return null;
    switch (source.transition) {
      case "first_js_join":
        title = `Welcome to ${source.dojoName}!`;
        description = `${source.memberName} has officially joined Jingwuguan Seibukan as a ${source.className} student at ${source.dojoName}.`;
        break;
      case "additional_class":
        title = "A New Martial Arts Journey!";
        description = `${source.memberName} has enrolled in ${source.className} at ${source.dojoName}.`;
        break;
      case "new_dojo":
        title = `Welcome to ${source.dojoName}!`;
        description = `${source.memberName} has joined ${source.dojoName} for ${source.className}.`;
        break;
      default: return null;
    }
  } else {
    if (!source.confirmed || source.outcome !== "pass" || !source.awardedGrade?.trim() || !source.historicalDojoVerified) return null;
    originalAnnouncementId = source.announcementId ? requiredId(source.announcementId) : null;
    title = "Congratulations on Your Promotion!";
    description = `${source.memberName} has officially been promoted to ${source.className} ${source.awardedGrade} at ${source.dojoName}.`;
  }
  return {
    sourceKey, revision: source.revision, originalAnnouncementId,
    state: source.revoked ? "retracted" : "published", eventDate: source.eventDate!,
    title, description, memberRecordId, classId, dojoId,
    includeInHomeFeed: mode === "live" && !source.revoked,
    // Existing announcement notification triggers own their delivery. Never send twice.
    notify: mode === "live" && source.revision === 1 && !source.revoked && originalAnnouncementId === null,
  };
}

export type WallAuthor = {
  appAccessAllowed: boolean;
  superAdmin: boolean;
  /** Only current explicit Dojo Admin appointments from the database. */
  assignedDojos: readonly { dojoId: string; classId: string }[];
};

/** UI/server preflight only. Database authorization must independently repeat this check. */
export function canAuthorWallPost(
  author: WallAuthor,
  scopes: readonly { dojoId: string; classId: string }[],
): boolean {
  if (!author.appAccessAllowed || scopes.length === 0 || scopes.length > 100) return false;
  if (scopes.some(scope => !uuid.test(scope.dojoId) || !uuid.test(scope.classId))) return false;
  return author.superAdmin || scopes.every(scope => author.assignedDojos.some(assignment =>
    assignment.dojoId.toLowerCase() === scope.dojoId.toLowerCase()
    && assignment.classId.toLowerCase() === scope.classId.toLowerCase()));
}

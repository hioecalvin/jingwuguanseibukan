/** Server-side celebration policy. Inputs must come from authorised private readers. */
export type CivilDate = { year: number; month: number; day: number };
export type CelebrationKind = "birthday" | "membership_anniversary" | "dojo_anniversary";
export type Celebration = {
  eventKey: string;
  kind: CelebrationKind;
  eventDate: string;
  title: string;
  description: string;
  dateLabel: string;
  completedYears?: number;
};

function leap(year: number) { return year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0); }
function monthDays(year: number, month: number) { return [31, leap(year) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]; }
export function civilDate(value: string | null): CivilDate | null {
  if (!value || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return null;
  const [year, month, day] = value.split("-").map(Number);
  if (year < 1 || month < 1 || month > 12 || day < 1 || day > monthDays(year, month)) return null;
  return { year, month, day };
}

export function schoolDate(now: Date, timezone: string): string {
  if (!timezone || !Number.isFinite(now.getTime())) throw new Error("School clock configuration is required");
  const parts = new Intl.DateTimeFormat("en-CA", { timeZone: timezone, year: "numeric", month: "2-digit", day: "2-digit" }).formatToParts(now);
  const value = (type: string) => parts.find(part => part.type === type)?.value;
  const date = `${value("year")}-${value("month")}-${value("day")}`;
  if (!civilDate(date)) throw new Error("Invalid school date");
  return date;
}

export function anniversaryMatches(source: CivilDate, today: CivilDate): boolean {
  return source.month === today.month && Math.min(source.day, monthDays(today.year, source.month)) === today.day;
}

function eventKey(kind: CelebrationKind, permanentId: string, year: number) {
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(permanentId)) {
    throw new Error("A permanent member or dojo record ID is required");
  }
  return `${kind}:${permanentId.toLowerCase()}:${year}`;
}

function dayMonth(date: CivilDate) {
  const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
  return `${date.day} ${months[date.month - 1]}`;
}
function ordinal(years: number) {
  if (years % 100 >= 11 && years % 100 <= 13) return `${years}th`;
  return `${years}${({ 1: "st", 2: "nd", 3: "rd" } as Record<number, string>)[years % 10] || "th"}`;
}

export type MemberCelebrationSource = {
  memberRecordId: string; // profiles.id survives account claiming; never substitute auth.users.id.
  name: string;
  accountStatus: string;
  deceased: boolean;
  memberships: { status: string; classActive: boolean }[];
  birthday: string | null;
  birthdayVisible: boolean;
  guardianConsentVerified: boolean;
  originalJsJoinedDate: string | null;
  originalJsJoinedDateVerified: boolean;
};

/** Returns today's events only. Full birth date, age and consent never leave this function. */
export function memberCelebrations(source: MemberCelebrationSource, now: Date, timezone: string): Celebration[] {
  const eventDate = schoolDate(now, timezone);
  const today = civilDate(eventDate)!;
  if (source.accountStatus !== "active" || source.deceased
    || !source.memberships.some(membership => membership.status === "active" && membership.classActive)) return [];
  const result: Celebration[] = [];
  const birthday = civilDate(source.birthday);
  if (birthday && source.birthday! <= eventDate && source.birthdayVisible && anniversaryMatches(birthday, today)) {
    const adult = today.year - birthday.year >= 18;
    if (adult || source.guardianConsentVerified) {
      result.push({ kind: "birthday", eventKey: eventKey("birthday", source.memberRecordId, today.year), eventDate,
        title: `Happy Birthday, ${source.name}!`, dateLabel: dayMonth(today),
        description: "Wishing you a wonderful birthday and another year of happiness, growth and martial arts training! From everyone at Jingwuguan Seibukan." });
    }
  }
  const joined = civilDate(source.originalJsJoinedDate);
  if (joined && source.originalJsJoinedDateVerified && today.year > joined.year && anniversaryMatches(joined, today)) {
    const years = today.year - joined.year;
    result.push({ kind: "membership_anniversary", eventKey: eventKey("membership_anniversary", source.memberRecordId, today.year), eventDate,
      title: `Happy ${ordinal(years)} JS Anniversary, ${source.name}!`, dateLabel: dayMonth(today), completedYears: years,
      description: `Congratulations on ${years} ${years === 1 ? "year" : "years"} with Jingwuguan Seibukan! Thank you for your dedication and contributions to our martial arts community.` });
  }
  return result;
}

export function dojoCelebration(source: { dojoRecordId: string; name: string; active: boolean; establishmentDate: string | null }, now: Date, timezone: string): Celebration | null {
  const eventDate = schoolDate(now, timezone);
  const today = civilDate(eventDate)!;
  const established = civilDate(source.establishmentDate);
  if (!source.active || !established || today.year <= established.year || !anniversaryMatches(established, today)) return null;
  const years = today.year - established.year;
  return { kind: "dojo_anniversary", eventKey: eventKey("dojo_anniversary", source.dojoRecordId, today.year), eventDate,
    title: `Happy ${ordinal(years)} Anniversary, ${source.name}!`, dateLabel: dayMonth(today), completedYears: years,
    description: `Celebrating ${years} ${years === 1 ? "year" : "years"} of training and martial arts development. Thank you to all instructors, students and members who have contributed to the dojo's journey.` };
}

/**
 * Static demo data layer for the GitHub Pages build.
 *
 * This file is NOT part of the original Zewail Nexus application. It loads the
 * project's own seed data (Database/Sample_Data.json) into memory so the
 * unchanged React frontend can run on a static host with no ASP.NET API and no
 * SQL Server behind it.
 *
 * Nothing here is persisted: reloading the page restores the seed.
 */
import seed from "../../../Database/Sample_Data.json";

export type Row = Record<string, any>;

/** Password accepted for every seeded account in the static demo. */
export const DEMO_PASSWORD = "NexusDemo2026";

/** Accounts advertised on the sign-in screen. */
export const DEMO_ACCOUNTS = [
  { role: "Student", email: "student1@example.edu", label: "Student" },
  { role: "Professor", email: "professor41@example.edu", label: "Professor" },
  { role: "Administrator", email: "admin@example.edu", label: "Administrator" },
];

const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value));

/** ISO timestamp with milliseconds and any zone suffix trimmed, like the API. */
export function apiDate(value: unknown): string | null {
  if (value == null || value === "") return null;
  const text = String(value);
  const match = /^(\d{4}-\d{2}-\d{2})(?:T(\d{2}:\d{2}:\d{2}))?/.exec(text);
  if (!match) return text;
  return match[1] + "T" + (match[2] || "00:00:00");
}

/** Normalise a date sent by the browser (datetime-local + Z, or date only). */
export function utc(value: unknown): string | null {
  if (value == null || value === "") return null;
  const text = String(value).replace(/Z$/, "");
  return apiDate(text);
}

export function buildStore() {
  const db: Record<string, Row[]> = clone(seed as any);

  for (const table of Object.keys(db)) {
    for (const row of db[table]) {
      for (const key of Object.keys(row)) {
        if (/(At|Date|Deadline)$/.test(key) && typeof row[key] === "string") {
          row[key] = apiDate(row[key]);
        }
      }
    }
  }

  // The seed ships students and professors only; the portal also needs one
  // administrator, which the original setup creates with a bootstrap command.
  db.UserAccount.push({
    UserID: 1000,
    UniversityEmail: "admin@example.edu",
    DisplayName: "Nexus Administrator",
    PasswordHash: "",
    Role: "Administrator",
    AccountStatus: "Active",
    CreatedAt: "2026-12-01T09:00:00",
  });

  for (const table of [
    "Department",
    "ResearchArea",
    "StudentProfile",
    "ProfessorProfile",
    "StudentSkill",
    "StudentResearchInterest",
    "ResearchProject",
    "ProjectArea",
    "ProjectRequirement",
    "ResearchApplication",
    "ResearchTeam",
    "TeamMembership",
    "Milestone",
    "Task",
    "TaskSubmission",
    "ProjectEvaluation",
  ]) {
    if (!db[table]) db[table] = [];
  }

  return db;
}

export const db: Record<string, Row[]> = buildStore();

/** Next identity value for a table whose primary key is `<Prefix>ID`. */
export function nextId(table: string, column: string): number {
  return db[table].reduce((max, row) => Math.max(max, Number(row[column]) || 0), 0) + 1;
}

export function resetStore() {
  const fresh = buildStore();
  for (const table of Object.keys(db)) delete db[table];
  for (const table of Object.keys(fresh)) db[table] = fresh[table];
}

export const tables = () => db;

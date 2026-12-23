import { useEffect, useState } from "react";
export type Role = "Student" | "Professor" | "Administrator";
export type Row = Record<string, string | number | boolean | null>;
export interface Account {
  userId: number;
  displayName: string;
  universityEmail: string;
  role: Role;
  accountStatus: string;
}
export interface Profile {
  account: Account;
  profile: Row | null;
  skills: Row[];
  researchInterests: Row[];
}
export interface Project {
  project: Row;
  areas: Row[];
  requirements: Row[];
}
export interface Workspace {
  project: Row;
  teams: Row[];
  memberships: Row[];
  milestones: Row[];
  tasks: Row[];
}
export type Data = Record<
  string,
  string | number | boolean | null | number[] | string[]
>;
export class ApiError extends Error {
  constructor(
    public status: number,
    message: string,
  ) {
    super(message);
  }
}
export function api<T>(
  path: string,
  method?: "GET",
  body?: undefined,
  signal?: AbortSignal,
): Promise<T>;
export function api<T>(
  path: string,
  method: string,
  body?: Data,
  signal?: AbortSignal,
): Promise<T | undefined>;
export async function api<T>(
  path: string,
  method = "GET",
  body?: Data,
  signal?: AbortSignal,
): Promise<T | undefined> {
  const response = await fetch("/api/" + path, {
    method,
    signal,
    credentials: "same-origin",
    cache: "no-store",
    headers: {
      "X-Nexus-Request": "portal",
      ...(body ? { "Content-Type": "application/json" } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!response.ok) {
    const err = await response.json().catch(() => ({}));
    if (
      response.status === 401 &&
      !path.startsWith("auth/") &&
      sessionStorage.getItem("signedIn")
    )
      window.dispatchEvent(new Event("expired"));
    throw new ApiError(
      response.status,
      err.detail ||
        Object.values(err.errors || {})
          .flat()
          .join(" ") ||
        (
          {
            401: "Sign in to continue.",
            403: "You do not have access to this record.",
            404: "This record is unavailable.",
            429: "Too many attempts. Try again in a minute.",
          } as Record<number, string>
        )[response.status] ||
        "Request failed. Please try again.",
    );
  }
  return response.status === 204 ? undefined : response.json();
}
export function useData<T>(path: string | null, revision = 0) {
  const [state, set] = useState<{ key: string; data?: T; error?: string }>({
    key: "",
  });
  const key = path + "#" + revision;
  useEffect(() => {
    if (!path) return;
    const ctl = new AbortController();
    api<T>(path, "GET", undefined, ctl.signal)
      .then((data) => set({ key, data }))
      .catch((e) => {
        if (!ctl.signal.aborted) set({ key, error: e.message });
      });
    return () => ctl.abort();
  }, [path, key]);
  return state.key === key ? state : { key };
}
export function qs(values: Record<string, string | number | null | undefined>) {
  const q = new URLSearchParams();
  for (const [k, v] of Object.entries(values))
    if (v !== "" && v != null) q.set(k, String(v));
  return "?" + q;
}
export const str = (r: Row | null | undefined, k: string) =>
  String(r?.[k] ?? "");
export const date = (value: unknown) =>
  value ? String(value).slice(0, 10) : "—";
export const label = (s: string) => s.replace(/([a-z])([A-Z])/g, "$1 $2");

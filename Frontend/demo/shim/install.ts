/**
 * Installs the static demo layer: a fetch interceptor for `/api/*` plus a small
 * banner and demo sign-in helper. Loaded before the original app entry.
 *
 * Not part of the original application. See demo/README.md.
 */
import { DEMO_ACCOUNTS, DEMO_PASSWORD } from "./data";
import { handle } from "./api";

const nativeFetch = window.fetch.bind(window);

function pause(ms: number, signal?: AbortSignal | null) {
  return new Promise<void>((resolve, reject) => {
    const timer = setTimeout(resolve, ms);
    signal?.addEventListener("abort", () => {
      clearTimeout(timer);
      reject(new DOMException("Aborted", "AbortError"));
    });
  });
}

function demoResponse(raw: string, init?: RequestInit, request?: Request): Promise<Response> {
  const url = new URL(raw, location.href);
  const marker = url.pathname.indexOf("/api/");
  if (marker < 0) return nativeFetch(raw, init);

  const path = url.pathname.slice(marker + 5);
  const method = String(init?.method || request?.method || "GET").toUpperCase();
  let body: any;
  if (init?.body && typeof init.body === "string") {
    try {
      body = JSON.parse(init.body);
    } catch {
      body = undefined;
    }
  }
  const signal = init?.signal ?? request?.signal;
  return pause(90, signal).then(() => {
    const result = handle(method, path, url.searchParams, body);
    if (result.status === 204) return new Response(null, { status: 204 });
    return new Response(JSON.stringify(result.body ?? {}), {
      status: result.status,
      headers: { "Content-Type": "application/json" },
    });
  });
}

(window as any).fetch = (input: any, init?: RequestInit) => {
  const raw = typeof input === "string" ? input : input instanceof URL ? input.href : input.url;
  if (!raw.includes("/api/")) return nativeFetch(input, init);
  return demoResponse(raw, init, input instanceof Request ? input : undefined);
};

/* ------------------------------------------------------------- demo banner */

const style = document.createElement("style");
style.textContent = `
body{padding-bottom:26px}
.nexus-demo-badge{position:fixed;left:0;right:0;bottom:0;z-index:55;display:flex;justify-content:center;align-items:center;gap:8px;
  padding:5px 12px;background:#082e42;color:#d8f6fb;font:600 11px/1.3 "Segoe UI",Arial,sans-serif;
  letter-spacing:.02em;pointer-events:none}
.nexus-demo-badge b{color:#7ee8f5;font-weight:700}
.nexus-demo{display:grid;gap:7px;margin:16px 0 4px;padding:13px 14px;border:1px dashed #9fd6dd;border-radius:12px;background:#f2fbfc}
.nexus-demo h2{margin:0;font-size:12px;letter-spacing:.09em;text-transform:uppercase;color:#006c77}
.nexus-demo p{margin:0;font-size:12.5px;color:#3b5b64}
.nexus-demo button{display:flex;justify-content:space-between;gap:10px;width:100%;padding:8px 10px;border:1px solid #cfe4e7;
  border-radius:9px;background:#fff;color:#123a44;font:600 12.5px/1.2 "Segoe UI",Arial,sans-serif;cursor:pointer;text-align:left}
.nexus-demo button:hover{border-color:#00b4d1;background:#eefafd}
.nexus-demo button span{color:#5b7c85;font-weight:500}
.nexus-demo small{font-size:11.5px;color:#5b7c85}
`;
document.head.append(style);

const badge = document.createElement("div");
badge.className = "nexus-demo-badge";
badge.setAttribute("role", "status");
badge.innerHTML = "<b>DEMO</b> static build · sample data, no server";
document.body.append(badge);

function signInWith(email: string) {
  const form = document.querySelector<HTMLFormElement>(".auth-box form");
  if (!form) return;
  const emailInput = form.querySelector<HTMLInputElement>('input[name="email"]');
  const passwordInput = form.querySelector<HTMLInputElement>('input[name="password"]');
  if (!emailInput || !passwordInput) return;
  emailInput.value = email;
  emailInput.dispatchEvent(new Event("input", { bubbles: true }));
  passwordInput.value = DEMO_PASSWORD;
  passwordInput.dispatchEvent(new Event("input", { bubbles: true }));
  form.requestSubmit();
}

function credentials() {
  const panel = document.createElement("div");
  panel.className = "nexus-demo";
  panel.dataset.demo = "credentials";
  const title = document.createElement("h2");
  title.textContent = "Demo accounts";
  const note = document.createElement("p");
  note.textContent = "Click a role to sign in, or type the email and password.";
  panel.append(title, note);
  for (const entry of DEMO_ACCOUNTS) {
    const button = document.createElement("button");
    button.type = "button";
    button.append(document.createTextNode(entry.label), Object.assign(document.createElement("span"), { textContent: entry.email }));
    button.addEventListener("click", () => signInWith(entry.email));
    panel.append(button);
  }
  const password = document.createElement("small");
  password.textContent = "Password for every demo account: " + DEMO_PASSWORD;
  panel.append(password);
  return panel;
}

function decorate() {
  const box = document.querySelector(".auth-box");
  if (!box || box.querySelector("[data-demo=credentials]")) return;
  const form = box.querySelector("form");
  const email = form?.querySelector('input[name="email"]');
  const password = form?.querySelector('input[name="password"]');
  const submit = form?.querySelector("button.primary");
  const isSignIn = email && password && /sign in/i.test(submit?.textContent || "");
  if (!isSignIn) return;
  const alternate = box.querySelector(".alternate");
  if (alternate) box.insertBefore(credentials(), alternate);
  else box.append(credentials());
}

new MutationObserver(decorate).observe(document.body, { childList: true, subtree: true });
decorate();

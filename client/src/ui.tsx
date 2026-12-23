import {
  useEffect,
  useRef,
  useState,
  type ReactNode,
  type FormEvent,
} from "react";
import {
  Mail,
  LockKeyhole,
  Eye,
  EyeOff,
  CircleAlert,
  LoaderCircle,
  ArrowRight,
  Inbox,
  ChevronLeft,
  ChevronRight,
  X,
} from "lucide-react";
import { api, label, str, type Data, type Row } from "./api";
export function State({ error }: { error?: string }) {
  return (
    <div className="state" role={error ? "alert" : "status"}>
      {error ? (
        <>
          <CircleAlert size={19} />
          {error}
        </>
      ) : (
        <>
          <img src="/seal.svg" alt="" />
          Loading research records…
          <div className="skeleton" aria-hidden="true">
            <i />
            <i />
            <i />
          </div>
        </>
      )}
    </div>
  );
}
export function Empty({ children }: { children?: ReactNode }) {
  return (
    <div className="empty">
      <Inbox size={25} />
      <span>{children || "No records match this view."}</span>
    </div>
  );
}
export function Tag({ value }: { value: unknown }) {
  return (
    <span className={"tag tag-" + String(value).toLowerCase()}>
      {label(String(value ?? "—"))}
    </span>
  );
}
export function Title({
  over,
  title,
  children,
}: {
  over: string;
  title: string;
  children?: ReactNode;
}) {
  return (
    <header className="page-title">
      <div>
        <div className="eyebrow">{over}</div>
        <h1>{title}</h1>
      </div>
      {children}
    </header>
  );
}
export function Panel({
  title,
  action,
  children,
}: {
  title: string;
  action?: ReactNode;
  children: ReactNode;
}) {
  return (
    <section className="panel">
      <div className="panel-head">
        <h2>{title}</h2>
        {action}
      </div>
      {children}
    </section>
  );
}
export function Grid({
  rows,
  cols,
  actions,
}: {
  rows: Row[];
  cols: [string, string][];
  actions?: (r: Row) => ReactNode;
}) {
  if (!rows.length) return <Empty />;
  return (
    <div className="scroll">
      <table>
        <thead>
          <tr>
            {cols.map(([k, l]) => (
              <th key={k}>{l}</th>
            ))}
            {actions && <th>Actions</th>}
          </tr>
        </thead>
        <tbody>
          {rows.map((r, i) => (
            <tr key={i}>
              {cols.map(([k, heading]) => (
                <td data-label={heading} key={k}>
                  {/Status|Visibility|Priority|Outcome/.test(k) ? (
                    <Tag value={r[k]} />
                  ) : /At$|Date$|Deadline$/.test(k) ? (
                    str(r, k).slice(0, 16).replace("T", " ") || "—"
                  ) : (
                    str(r, k) || "—"
                  )}
                </td>
              ))}
              {actions && (
                <td data-label="Actions">
                  <div className="actions">{actions(r)}</div>
                </td>
              )}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
export function Pager({
  page,
  set,
  count,
  size = 12,
}: {
  page: number;
  set: (n: number) => void;
  count: number;
  size?: number;
}) {
  return (
    <div className="pager">
      <button disabled={page === 1} onClick={() => set(page - 1)}>
        <ChevronLeft size={16} />
        Previous
      </button>
      <span>Page {page}</span>
      <button disabled={count < size} onClick={() => set(page + 1)}>
        Next
        <ChevronRight size={16} />
      </button>
    </div>
  );
}
export type Option = { value: string | number; label: string };
export type Field = {
  k: string;
  l: string;
  t?: string;
  opts?: Option[];
  init?: string | number | boolean | number[];
  optional?: boolean;
  min?: number;
  max?: number;
  step?: string;
  maxLength?: number;
  minLength?: number;
};
export const options = (xs: string[]): Option[] =>
  xs.map((value) => ({ value, label: label(value) }));
export const choices = (rows: Row[], id: string, name: string): Option[] =>
  rows.map((r) => ({ value: Number(r[id]), label: str(r, name) }));
export const select = (
  k: string,
  l: string,
  opts: Option[],
  init?: string | number,
  optional = false,
): Field => ({ k, l, t: "select", opts, init, optional });
export const field = (
  k: string,
  l: string,
  t = "text",
  init?: string | number,
  optional = false,
): Field => ({ k, l, t, init, optional });
export type Change = {
  title: string;
  path: string;
  method?: string;
  fields?: Field[];
  note?: string;
  submit?: string;
  transform?: (v: Data) => Data;
  after?: (v: { id?: number; message?: string }) => void;
};
export function Editor({
  spec,
  done,
  cancel,
  inline = false,
}: {
  spec: Change;
  done: () => void;
  cancel?: () => void;
  inline?: boolean;
}) {
  const [error, setError] = useState(""),
    [busy, setBusy] = useState(false);
  const [visible, setVisible] = useState(false);
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    if (!inline) dialog.current?.showModal();
  }, [inline]);
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setError("");
    const fd = new FormData(e.currentTarget),
      v: Data = {};
    for (const f of spec.fields || []) {
      const val = String(fd.get(f.k) ?? "");
      if (f.t === "multi") v[f.k] = fd.getAll(f.k).map(Number);
      else if (f.t === "checkbox") v[f.k] = fd.has(f.k);
      else if (!val && f.optional) v[f.k] = null;
      else if (
        f.t === "number" ||
        (f.t === "select" && f.opts?.some((o) => typeof o.value === "number"))
      )
        v[f.k] = Number(val);
      else if (f.t === "datetime-local") v[f.k] = val.slice(0, 16) + ":00Z";
      else if (f.t === "lines")
        v[f.k] = val
          .split("\n")
          .map((x) => x.trim())
          .filter(Boolean);
      else v[f.k] = val;
    }
    setBusy(true);
    try {
      const result = await api<{ id?: number; message?: string }>(
        spec.path,
        spec.method || "POST",
        spec.fields ? (spec.transform?.(v) ?? v) : undefined,
      );
      spec.after?.(result || {});
      done();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  }
  const form = (
    <form onSubmit={submit}>
      <div className="form-head">
        <h2>{spec.title}</h2>
        {cancel && (
          <button
            type="button"
            aria-label="Close dialog"
            disabled={busy}
            onClick={cancel}
          >
            <X size={18} />
          </button>
        )}
      </div>
      {spec.note && <p className="note">{spec.note}</p>}
      {(spec.fields || []).map((f) => (
        <label className={"field f-" + f.t} key={f.k}>
          {f.l}
          {f.t === "select" ? (
            <select
              name={f.k}
              defaultValue={String(f.init ?? "")}
              required={!f.optional}
            >
              <option value="">
                {f.optional ? "None" : "Select an option"}
              </option>
              {f.opts?.map((o) => (
                <option key={o.value} value={o.value}>
                  {o.label}
                </option>
              ))}
            </select>
          ) : f.t === "multi" ? (
            <span className="checklist">
              {f.opts?.map((o) => (
                <span key={o.value}>
                  <input
                    aria-label={o.label}
                    name={f.k}
                    type="checkbox"
                    value={o.value}
                    defaultChecked={
                      Array.isArray(f.init) && f.init.includes(Number(o.value))
                    }
                  />
                  {o.label}
                </span>
              ))}
            </span>
          ) : f.t === "checkbox" ? (
            <input
              type="checkbox"
              name={f.k}
              required={!f.optional}
              defaultChecked={f.init === true}
            />
          ) : f.t === "textarea" || f.t === "lines" ? (
            <textarea
              name={f.k}
              defaultValue={String(f.init ?? "")}
              required={!f.optional}
              maxLength={f.maxLength ?? 10000}
            />
          ) : (
            <span className="control">
              {inline && f.t === "email" && <Mail size={18} />}
              {inline && f.t === "password" && <LockKeyhole size={18} />}
              <input
                name={f.k}
                placeholder={
                  inline
                    ? f.t === "email"
                      ? "name@zewailcity.edu.eg"
                      : f.t === "password"
                        ? f.minLength === 12
                          ? "At least 12 characters"
                          : "Enter your password"
                        : undefined
                    : undefined
                }
                type={
                  inline && visible && f.t === "password"
                    ? "text"
                    : f.t || "text"
                }
                defaultValue={String(f.init ?? "")}
                required={!f.optional}
                min={f.min ?? (f.t === "number" ? 1 : undefined)}
                max={f.max}
                step={f.step}
                minLength={f.minLength}
                maxLength={
                  f.maxLength ?? (f.t === "password" ? 128 : undefined)
                }
                autoComplete={
                  f.t === "password"
                    ? f.k === "currentPassword" || spec.path === "auth/login"
                      ? "current-password"
                      : "new-password"
                    : undefined
                }
              />
              {inline && f.t === "password" && (
                <button
                  type="button"
                  aria-label={visible ? "Hide password" : "Show password"}
                  onClick={() => setVisible(!visible)}
                >
                  {visible ? <EyeOff size={18} /> : <Eye size={18} />}
                </button>
              )}
            </span>
          )}
        </label>
      ))}
      {error && (
        <div className="error" role="alert">
          {error}
        </div>
      )}
      <div className="form-actions">
        {cancel && (
          <button type="button" disabled={busy} onClick={cancel}>
            Cancel
          </button>
        )}
        <button className="primary" disabled={busy}>
          {busy ? "Saving…" : spec.submit || "Save changes"}
          {busy ? (
            <LoaderCircle className="spin" size={16} />
          ) : (
            <ArrowRight size={16} />
          )}
        </button>
      </div>
    </form>
  );
  return inline ? (
    form
  ) : (
    <dialog
      aria-label={spec.title}
      ref={dialog}
      onCancel={(e) => {
        e.preventDefault();
        if (!busy) cancel?.();
      }}
    >
      {form}
    </dialog>
  );
}

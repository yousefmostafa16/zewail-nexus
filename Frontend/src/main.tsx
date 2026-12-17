import { useState, useEffect } from "react";
import { createRoot } from "react-dom/client";
import {
  BrowserRouter,
  Routes,
  Route,
  NavLink,
  Link,
  Navigate,
  useLocation,
  useNavigate,
} from "react-router-dom";
import {
  PanelLeft,
  ChevronDown,
  CheckCircle2,
  X,
  LayoutDashboard,
  Compass,
  Files,
  ListChecks,
  Users,
  Library,
  ChartColumn,
  Contact,
  LogOut,
  Menu,
  ArrowUpRight,
  BookOpen,
} from "lucide-react";
import { api, ApiError, useData, type Profile, type Row } from "./api";
import {
  Editor,
  State,
  field,
  select,
  choices,
  type Change,
  type Field,
} from "./ui";
import { Portal } from "./session";
import { Dashboard, ProfilePage, Reports, UsersPage, Catalog } from "./pages";
import { Projects, ProjectPage, Applications } from "./projects";
import { WorkspacePage, Tasks, TaskPage } from "./workspace";
import "./style.css";
import "./nexus.css";
import { Wave } from "./motion";
const brand = (light = false) => (
  <>
    <img
      className="wordmark"
      width="893"
      height="174"
      src={light ? "/wordmark-light.svg" : "/wordmark.svg"}
      alt="Zewail City of Science, Technology and Innovation"
    />
  </>
);
function Auth({ login, message }: { login: () => void; message: string }) {
  const loc = useLocation(),
    nav = useNavigate(),
    register = loc.pathname === "/register";
  const [role, setRole] = useState("Student"),
    [note, setNote] = useState("");
  const ds = useData<Row[]>(register ? "catalog/departments" : null);
  const password: Field = {
    ...field("password", "Password", "password"),
    minLength: register ? 12 : 1,
  };
  const fields: Field[] = register
    ? [
        field("displayName", "Full name"),
        field("email", "University email", "email"),
        password,
        field("number", role === "Student" ? "Student number" : "Staff number"),
        select(
          "departmentId",
          "Department",
          choices(ds.data || [], "DepartmentID", "DepartmentName"),
        ),
        ...(role === "Student"
          ? [
              field("degreeProgram", "Degree program"),
              field("studyLevel", "Study level", "number", 1),
            ]
          : []),
      ]
    : [field("email", "University email", "email"), password];
  return (
    <main className="auth">
      <section className="auth-story">
        {brand(true)}
        <Wave />
        <div className="story-inner">
          <div className="eyebrow">Student research portal</div>
          <h1>
            Zewail <br />
            Nexus<span>.</span>
          </h1>
          <p>Student Research Management System</p>
        </div>
      </section>
      <section className="auth-side">
        <div
          key={loc.pathname}
          className={register ? "auth-box register" : "auth-box"}
        >
          <h1>{register ? "Create an account" : "Welcome back"}</h1>
          <p>
            {register
              ? "Choose your role and enter your academic details."
              : "Sign in to your research workspace."}
          </p>
          {(note || message) && (
            <p className="notice" role="status">
              {note || message}
            </p>
          )}
          {register && (
            <div className="tabs">
              {["Student", "Professor"].map((r) => (
                <button
                  aria-pressed={role === r}
                  className={role === r ? "selected" : ""}
                  onClick={() => setRole(r)}
                  key={r}
                >
                  {r}
                </button>
              ))}
            </div>
          )}
          {register && !ds.data ? (
            <State error={ds.error} />
          ) : (
            <Editor
              inline
              key={String(register) + role}
              spec={{
                title: register ? role + " registration" : "Account sign-in",
                path: register ? "auth/register" : "auth/login",
                fields,
                submit: register ? "Create account" : "Sign in",
                transform: (v) =>
                  register
                    ? { degreeProgram: "Faculty", studyLevel: 1, ...v, role }
                    : v,
                after: (r) => {
                  if (register) {
                    setNote(
                      r.message || "Account created. Sign in to continue.",
                    );
                    nav("/login");
                  } else login();
                },
              }}
              done={() => {}}
            />
          )}
          <p className="alternate">
            {register ? "Already registered?" : "New to Nexus?"}{" "}
            <Link
              to={register ? "/login" : "/register"}
              onClick={() => setNote("")}
            >
              {register ? "Sign in" : "Create an account"}{" "}
              <ArrowUpRight size={14} />
            </Link>
          </p>
        </div>
      </section>
    </main>
  );
}
function App() {
  const [me, setMe] = useState<Profile | null>(null),
    [ready, setReady] = useState(false),
    [err, setErr] = useState(""),
    [message, setMessage] = useState(""),
    [rev, setRev] = useState(0),
    [modal, setModal] = useState<Change | null>(null),
    [compact, setCompact] = useState(false),
    [menu, setMenu] = useState(false),
    [toast, setToast] = useState("");
  const nav = useNavigate(),
    loc = useLocation();
  function clear(msg: string) {
    sessionStorage.removeItem("signedIn");
    setMe(null);
    setModal(null);
    setMessage(msg);
    nav("/login", { replace: true });
  }
  async function load() {
    setErr("");
    try {
      const p = await api<Profile>("me");
      setMe(p);
      sessionStorage.setItem("signedIn", "1");
    } catch (e) {
      if (!(e instanceof ApiError && e.status === 401))
        setErr((e as Error).message);
    } finally {
      setReady(true);
    }
  }
  useEffect(() => {
    void load();
    const expired = () => clear("Your session ended. Sign in again.");
    window.addEventListener("expired", expired);
    return () => window.removeEventListener("expired", expired);
  }, []);
  useEffect(() => {
    setMenu(false);
    const close = (e: KeyboardEvent) => {
      if (e.key === "Escape") setMenu(false);
    };
    window.addEventListener("keydown", close);
    window.scrollTo(0, 0);
    return () => window.removeEventListener("keydown", close);
  }, [loc.pathname]);
  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(""), 4500);
    return () => clearTimeout(t);
  }, [toast]);
  if (err)
    return (
      <main className="offline">
        {brand()}
        <h1>Connection unavailable</h1>
        <State error={err} />
        <button onClick={load}>Retry connection</button>
      </main>
    );
  if (!ready) return <State />;
  if (!me)
    return (
      <Routes>
        <Route
          path="/register"
          element={<Auth login={load} message={message} />}
        />
        <Route
          path="/login"
          element={
            <Auth
              login={() => {
                void load();
                nav("/");
              }}
              message={message}
            />
          }
        />
        <Route path="*" element={<Navigate to="/login" replace />} />
      </Routes>
    );
  const role = me.account.role,
    admin = role === "Administrator",
    prof = role === "Professor";
  const routes = [
    ["/", "Overview", LayoutDashboard],
    ["/projects", prof ? "My projects" : "Opportunities", Compass],
    ["/applications", "Applications", Files],
    ["/tasks", "Research tasks", ListChecks],
    ...(admin
      ? [
          ["/users", "Accounts", Users],
          ["/catalog", "Academic catalog", Library],
        ]
      : []),
    ...(admin || prof ? [["/reports", "Research reports", ChartColumn]] : []),
    ["/profile", "My profile", Contact],
  ] as const;
  const refresh = () => {
    setRev((r) => r + 1);
    void load();
  };
  const denied = (
    <section>
      <h1>Access restricted</h1>
      <p>Your role does not have access to this page.</p>
      <Link to="/">Return to overview</Link>
    </section>
  );
  const logout = () =>
    setModal({
      title: "Sign out of Nexus?",
      path: "auth/logout",
      submit: "Sign out",
      after: () => clear("You have signed out."),
    });
  return (
    <Portal.Provider
      value={{ me, revision: rev, edit: setModal, refresh, logout }}
    >
      <div className={compact ? "shell compact" : "shell"}>
        {menu && (
          <button
            className="shade"
            aria-label="Close navigation"
            onClick={() => setMenu(false)}
          />
        )}
        <aside
          className={menu ? "open" : ""}
          onClick={(e) => {
            if ((e.target as HTMLElement).closest("a,button")) setMenu(false);
          }}
        >
          {brand()}
          <img src="/seal.svg" className="seal" alt="Zewail City" />
          <Link to="/" className="product">
            Zewail Nexus<span>Student Research Management System</span>
          </Link>
          <nav aria-label="Main navigation">
            {routes.map(([path, name, Icon]) => {
              const I = Icon as typeof BookOpen;
              return (
                <NavLink
                  key={String(path)}
                  to={String(path)}
                  title={String(name)}
                  aria-label={String(name)}
                  end={path === "/"}
                >
                  <I size={18} />
                  <span>{String(name)}</span>
                </NavLink>
              );
            })}
          </nav>
          <div className="aside-foot">
            <small>CSAI 202 · Academic project</small>
            <button onClick={logout} aria-label="Sign out" title="Sign out">
              <LogOut size={16} />
              <span>Sign out</span>
            </button>
          </div>
        </aside>
        <div className="body">
          <header className="topbar">
            <button
              className="collapse-nav"
              aria-expanded={!compact}
              aria-label={compact ? "Expand navigation" : "Collapse navigation"}
              onClick={() => setCompact(!compact)}
            >
              <PanelLeft size={19} />
            </button>
            <button
              className="hamb"
              aria-expanded={menu}
              aria-label="Toggle navigation"
              onClick={() => setMenu(!menu)}
            >
              {menu ? <X /> : <Menu />}
            </button>
            <span>
              Research workspace <b>/</b> {role} portal
            </span>
            <details
              className="account"
              key={loc.pathname}
              onBlur={(e) => {
                if (!e.currentTarget.contains(e.relatedTarget))
                  e.currentTarget.open = false;
              }}
              onKeyDown={(e) => {
                if (e.key === "Escape") {
                  e.currentTarget.open = false;
                  e.currentTarget.querySelector("summary")?.focus();
                }
              }}
            >
              <summary className="identity">
                <span className="avatar">
                  {me.account.displayName.charAt(0)}
                </span>
                <span>{me.account.displayName}</span>
                <ChevronDown size={15} />
              </summary>
              <div>
                <small>{role} portal</small>
                <Link
                  to="/profile"
                  onClick={(e) =>
                    (e.currentTarget.closest("details")!.open = false)
                  }
                >
                  <Contact size={16} />
                  My profile
                </Link>
                <button onClick={logout}>
                  <LogOut size={16} />
                  Sign out
                </button>
              </div>
            </details>
          </header>
          <main key={loc.pathname} className="content">
            <Routes>
              <Route index element={<Dashboard />} />
              <Route path="/projects" element={<Projects />} />
              <Route path="/projects/:id" element={<ProjectPage />} />
              <Route
                path="/projects/:id/workspace"
                element={<WorkspacePage />}
              />
              <Route path="/applications" element={<Applications />} />
              <Route path="/tasks" element={<Tasks />} />
              <Route path="/tasks/:id" element={<TaskPage />} />
              <Route path="/users" element={admin ? <UsersPage /> : denied} />
              <Route path="/catalog" element={admin ? <Catalog /> : denied} />
              <Route
                path="/reports"
                element={admin || prof ? <Reports /> : denied}
              />
              <Route
                path="/profile"
                element={
                  <ProfilePage
                    signedOut={() => clear("Password updated. Sign in again.")}
                  />
                }
              />
              <Route path="/login" element={<Navigate to="/" replace />} />
              <Route
                path="*"
                element={
                  <section>
                    <h1>Page unavailable</h1>
                    <Link to="/">Return to overview</Link>
                  </section>
                }
              />
            </Routes>
          </main>
          <footer>Zewail Nexus · Student Research Management System</footer>
        </div>
      </div>
      {modal && (
        <Editor
          spec={modal}
          cancel={() => setModal(null)}
          done={() => {
            setModal(null);
            if (sessionStorage.getItem("signedIn")) {
              refresh();
              setToast("Changes saved.");
            }
          }}
        />
      )}
      {toast && me && (
        <div className="toast" role="status">
          <CheckCircle2 size={18} /> {toast}
        </div>
      )}
    </Portal.Provider>
  );
}
createRoot(document.getElementById("root")!).render(
  <BrowserRouter>
    <App />
  </BrowserRouter>,
);

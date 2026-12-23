import { useState } from "react";
import { Link } from "react-router-dom";
import {
  ArrowUpRight,
  Users,
  Layers3,
  ScrollText,
  GraduationCap,
  Briefcase,
  ListChecks,
} from "lucide-react";
import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  ResponsiveContainer,
} from "recharts";
import { useData, qs, str, label, type Row } from "./api";
import { usePortal } from "./session";
import {
  Title,
  Panel,
  Grid,
  Empty,
  Tag,
  State,
  Pager,
  field,
  select,
  choices,
  options,
  type Field,
} from "./ui";
import { Count, Wave, useReducedMotion } from "./motion";
const icons: Record<string, typeof Users> = {
  Students: GraduationCap,
  Professors: Briefcase,
  Applications: ScrollText,
  CompletedTasks: ListChecks,
  CurrentStudentParticipants: Users,
  ActiveParticipants: Users,
};
export function Dashboard() {
  const reduced = useReducedMotion();
  const { me, revision } = usePortal(),
    role = me.account.role;
  const sum = useData<Row[]>("reports/summary", revision),
    recent = useData<Row[]>("projects?pageSize=4", revision);
  const metrics =
    role === "Professor"
      ? {
          Projects: sum.data?.length,
          Applications: sum.data?.reduce(
            (a, r) => a + Number(r.Applications),
            0,
          ),
          ActiveParticipants: sum.data?.reduce(
            (a, r) => a + Number(r.ActiveParticipants),
            0,
          ),
        }
      : sum.data?.[0];
  const chart = Object.entries(metrics || {}).map(([name, value]) => ({
    name: label(name),
    Icon: icons[name] || Layers3,
    value: Number(value),
  }));
  return (
    <>
      <Title over={role + " portal"} title="Research overview" />
      <div className="welcome">
        <div className="eyebrow">ZEWAIL NEXUS</div>
        <h2>Welcome, {me.account.displayName.split(" ")[0]}.</h2>
        <p>
          {role === "Student"
            ? "Discover research opportunities and follow your work with your team."
            : role === "Professor"
              ? "Manage your research opportunities, teams and student contributions."
              : "Monitor research participation and manage academic access."}
        </p>
        <Link to={role === "Administrator" ? "/users" : "/projects"}>
          {role === "Administrator" ? "Manage accounts" : "Explore projects"}{" "}
          <ArrowUpRight size={16} />
        </Link>
        <Wave />
      </div>
      {!sum.data ? (
        <State error={sum.error} />
      ) : (
        <div className="metrics">
          {chart.map((x, i) => (
            <div key={x.name} style={{ animationDelay: i * 55 + "ms" }}>
              <x.Icon size={18} />
              <Count value={x.value} />
              <span>{x.name}</span>
            </div>
          ))}
        </div>
      )}
      <div className="columns">
        <Panel
          title={
            role === "Professor"
              ? "My research projects"
              : "Research opportunities"
          }
          action={<Link to="/projects">View all →</Link>}
        >
          {!recent.data ? (
            <State error={recent.error} />
          ) : recent.data.length ? (
            recent.data.map((r) => (
              <Link
                className="item-link"
                key={str(r, "ProjectID")}
                to={"/projects/" + r.ProjectID}
              >
                <div>
                  <strong>{r.Title}</strong>
                  <small>{r.DepartmentName}</small>
                </div>
                <Tag value={r.ProjectStatus} />
              </Link>
            ))
          ) : (
            <Empty />
          )}
        </Panel>
        <Panel title="Participation at a glance">
          {!sum.data ? (
            <State error={sum.error} />
          ) : chart.length ? (
            <div className="chart">
              <ResponsiveContainer
                width="100%"
                height={230}
                initialDimension={{ width: 300, height: 230 }}
              >
                <BarChart
                  data={chart}
                  layout="vertical"
                  margin={{ left: 8, right: 22 }}
                >
                  <XAxis type="number" allowDecimals={false} />
                  <YAxis
                    type="category"
                    dataKey="name"
                    width={116}
                    axisLine={false}
                    tickLine={false}
                    tick={{ fontSize: 11 }}
                  />
                  <Tooltip
                    isAnimationActive={!reduced}
                    cursor={{ fill: "#eef7f9" }}
                  />
                  <Bar
                    dataKey="value"
                    fill="#087d8c"
                    barSize={14}
                    isAnimationActive={!reduced}
                    animationDuration={550}
                    animationBegin={0}
                    radius={[0, 6, 6, 0]}
                  />
                </BarChart>
              </ResponsiveContainer>
            </div>
          ) : (
            <Empty />
          )}
        </Panel>
      </div>
    </>
  );
}
export function ProfilePage({ signedOut }: { signedOut: () => void }) {
  const { me, edit, revision } = usePortal(),
    ds = useData<Row[]>("catalog/departments", revision),
    a = me.account,
    p = me.profile || {};
  const fields: Field[] = [
    field("displayName", "Full name", "text", a.displayName),
  ];
  if (a.role === "Student")
    fields.push(
      field("degreeProgram", "Degree program", "text", str(p, "DegreeProgram")),
      select(
        "departmentId",
        "Department",
        choices(ds.data || [], "DepartmentID", "DepartmentName"),
        str(p, "DepartmentID"),
      ),
      field("studyLevel", "Study level", "number", str(p, "StudyLevel")),
      {
        ...field("cgpa", "CGPA", "number", str(p, "CGPA"), true),
        min: 0,
        max: 4,
        step: "0.0001",
      },
      field("biography", "Biography", "textarea", str(p, "Biography"), true),
      field(
        "skills",
        "Skills (one per line)",
        "lines",
        me.skills.map((x) => x.Skill).join("\n"),
        true,
      ),
      field(
        "researchInterests",
        "Research interests (one per line)",
        "lines",
        me.researchInterests.map((x) => x.ResearchInterest).join("\n"),
        true,
      ),
    );
  if (a.role === "Professor")
    fields.push(
      field(
        "officeLocation",
        "Office location",
        "text",
        str(p, "OfficeLocation"),
        true,
      ),
      field(
        "researchBiography",
        "Research biography",
        "textarea",
        str(p, "ResearchBiography"),
        true,
      ),
    );
  return (
    <>
      <Title over="Account" title="My profile" />
      <Panel
        title={a.displayName}
        action={
          <button
            disabled={!ds.data}
            onClick={() =>
              edit({ title: "Edit profile", method: "PUT", path: "me", fields })
            }
          >
            Edit profile
          </button>
        }
      >
        <dl className="facts">
          {Object.entries({
            Email: a.universityEmail,
            Role: a.role,
            Status: a.accountStatus,
            ...Object.fromEntries(
              Object.entries(p).filter(([k]) => !k.endsWith("ID")),
            ),
            ...(a.role === "Student"
              ? {
                  Skills: me.skills.map((x) => x.Skill).join(", "),
                  ResearchInterests: me.researchInterests
                    .map((x) => x.ResearchInterest)
                    .join(", "),
                }
              : {}),
          }).map(([k, v]) => (
            <div key={k}>
              <dt>{label(k)}</dt>
              <dd>{String(v ?? "—") || "—"}</dd>
            </div>
          ))}
        </dl>
        {ds.error && <State error={ds.error} />}
      </Panel>
      <Panel title="Account security">
        <button
          onClick={() =>
            edit({
              title: "Change password",
              path: "auth/password",
              note: "You will need to sign in again.",
              fields: [
                field("currentPassword", "Current password", "password"),
                {
                  ...field("newPassword", "New password", "password"),
                  minLength: 12,
                },
              ],
              after: signedOut,
            })
          }
        >
          Change password
        </button>
      </Panel>
    </>
  );
}
export function Reports() {
  const { revision } = usePortal(),
    [n, set] = useState("1");
  const p = useData<Row[]>("reports/projects", revision),
    e = useData<Row[]>("reports/evaluations?minimumEvaluations=" + n, revision);
  return (
    <>
      <Title over="Research analytics" title="Research reports" />
      <Panel title="Project participation and completion">
        {p.data ? (
          <Grid
            rows={p.data}
            cols={[
              ["Title", "Research project"],
              ["ProjectStatus", "Status"],
              ["Applications", "Applications"],
              ["ActiveParticipants", "Participants"],
              ["TaskCount", "Tasks"],
              ["CompletedTasks", "Completed"],
            ]}
          />
        ) : (
          <State error={p.error} />
        )}
      </Panel>
      <Panel
        title="Evaluation outcomes"
        action={
          <label>
            Minimum evaluations{" "}
            <input
              type="number"
              min="1"
              max="100000"
              value={n}
              onChange={(e) => set(e.target.value || "1")}
            />
          </label>
        }
      >
        {e.data ? (
          <Grid
            rows={e.data}
            cols={[
              ["Title", "Project"],
              ["EvaluationCount", "Evaluations"],
              ["AverageScore", "Mean"],
              ["MinimumScore", "Minimum"],
              ["MaximumScore", "Maximum"],
            ]}
          />
        ) : (
          <State error={e.error} />
        )}
      </Panel>
    </>
  );
}
export function UsersPage() {
  const { revision, edit } = usePortal(),
    [search, setSearch] = useState(""),
    [status, setStatus] = useState(""),
    [role, setRole] = useState(""),
    [page, setPage] = useState(1);
  const data = useData<Row[]>(
      "admin/users" + qs({ search, status, role, page, pageSize: 12 }),
      revision,
    ),
    ds = useData<Row[]>("catalog/departments", revision);
  const roles = ["Student", "Professor", "Administrator"],
    statuses = ["Active", "Inactive", "Restricted"];
  return (
    <>
      <Title over="Administration" title="Account directory">
        <button
          className="primary"
          onClick={() =>
            edit({
              title: "Create administrator",
              path: "admin/administrators",
              fields: [
                field("displayName", "Full name"),
                field("email", "University email", "email"),
                {
                  ...field("password", "Initial password", "password"),
                  minLength: 12,
                },
              ],
            })
          }
        >
          Create administrator
        </button>
      </Title>
      <div className="filters">
        <label>
          Search
          <input
            value={search}
            onChange={(e) => {
              setSearch(e.target.value);
              setPage(1);
            }}
            placeholder="Name or email"
          />
        </label>
        <Filter
          title="Role"
          list={roles}
          value={role}
          set={(v) => {
            setRole(v);
            setPage(1);
          }}
        />
        <Filter
          title="Status"
          list={statuses}
          value={status}
          set={(v) => {
            setStatus(v);
            setPage(1);
          }}
        />
      </div>
      <Panel title="University accounts">
        {data.data ? (
          <>
            <Grid
              rows={data.data}
              cols={[
                ["DisplayName", "Name"],
                ["UniversityEmail", "Email"],
                ["Role", "Role"],
                ["AccountStatus", "Status"],
              ]}
              actions={(r) => (
                <button
                  onClick={() =>
                    edit({
                      title: "Manage account",
                      method: "PUT",
                      path: "admin/users/" + r.UserID,
                      note: "Academic role changes require a compatible profile. Activate a verified professor by setting status to Active.",
                      fields: [
                        field(
                          "displayName",
                          "Full name",
                          "text",
                          str(r, "DisplayName"),
                        ),
                        field(
                          "email",
                          "Email",
                          "email",
                          str(r, "UniversityEmail"),
                        ),
                        select("role", "Role", options(roles), str(r, "Role")),
                        select(
                          "accountStatus",
                          "Account status",
                          options(statuses),
                          str(r, "AccountStatus"),
                        ),
                        field(
                          "academicNumber",
                          "Academic number for a new academic role",
                          "text",
                          "",
                          true,
                        ),
                        select(
                          "departmentId",
                          "Department for a new academic role",
                          choices(
                            ds.data || [],
                            "DepartmentID",
                            "DepartmentName",
                          ),
                          "",
                          true,
                        ),
                        field(
                          "degreeProgram",
                          "New degree program",
                          "text",
                          "",
                          true,
                        ),
                      ],
                    })
                  }
                >
                  Manage
                </button>
              )}
            />
            <Pager page={page} set={setPage} count={data.data.length} />
          </>
        ) : (
          <State error={data.error} />
        )}
      </Panel>
    </>
  );
}
export function Filter({
  title,
  list,
  value,
  set,
}: {
  title: string;
  list: string[];
  value: string;
  set: (v: string) => void;
}) {
  return (
    <label>
      {title}
      <select value={value} onChange={(e) => set(e.target.value)}>
        <option value="">All</option>
        {list.map((v) => (
          <option key={v}>{v}</option>
        ))}
      </select>
    </label>
  );
}
export function Catalog() {
  const { revision, edit } = usePortal(),
    [tab, setTab] = useState("departments"),
    [search, setSearch] = useState(""),
    path = "catalog/" + tab,
    d = useData<Row[]>(path + qs({ search }), revision),
    dep = tab === "departments",
    id = dep ? "DepartmentID" : "AreaID",
    name = dep ? "DepartmentName" : "AreaName";
  function change(r?: Row) {
    edit({
      title: (r ? "Edit " : "Create ") + (dep ? "department" : "research area"),
      method: r ? "PUT" : "POST",
      path: path + (r ? "/" + r[id] : ""),
      fields: [
        field("name", "Name", "text", str(r, name)),
        ...(dep
          ? [field("code", "Department code", "text", str(r, "DepartmentCode"))]
          : []),
        field(
          "description",
          "Description",
          "textarea",
          str(r, "Description"),
          true,
        ),
      ],
    });
  }
  return (
    <>
      <Title over="Administration" title="Academic catalog" />
      <div className="tabs">
        {["departments", "areas"].map((t) => (
          <button
            key={t}
            className={tab === t ? "selected" : ""}
            onClick={() => {
              setTab(t);
              setSearch("");
            }}
          >
            {t === "areas" ? "Research areas" : "Departments"}
          </button>
        ))}
      </div>
      <div className="filters">
        <label>
          Search catalog
          <input value={search} onChange={(e) => setSearch(e.target.value)} />
        </label>
      </div>
      <Panel
        title={dep ? "Departments" : "Research areas"}
        action={
          <button className="primary" onClick={() => change()}>
            Add {dep ? "department" : "area"}
          </button>
        }
      >
        {d.data ? (
          <Grid
            rows={d.data}
            cols={[
              [name, "Name"],
              ...(dep ? [["DepartmentCode", "Code"] as [string, string]] : []),
              ["Description", "Description"],
            ]}
            actions={(r) => (
              <>
                <button onClick={() => change(r)}>Edit</button>
                <button
                  onClick={() =>
                    edit({
                      title: "Delete " + str(r, name) + "?",
                      method: "DELETE",
                      path: path + "/" + r[id],
                      submit: "Delete",
                      note: "Referenced academic history prevents deletion.",
                    })
                  }
                >
                  Delete
                </button>
              </>
            )}
          />
        ) : (
          <State error={d.error} />
        )}
      </Panel>
    </>
  );
}

import { useState } from "react";
import {
  Link,
  useNavigate,
  useParams,
  useSearchParams,
} from "react-router-dom";
import { ArrowUpRight, CalendarDays, MapPin } from "lucide-react";
import {
  useData,
  qs,
  str,
  date,
  type Row,
  type Project,
  type Workspace,
} from "./api";
import { usePortal } from "./session";
import {
  Title,
  Panel,
  Grid,
  Pager,
  State,
  Empty,
  Tag,
  field,
  select,
  options,
  choices,
  type Change,
  type Field,
} from "./ui";
import { Filter } from "./pages";
export function useCatalog() {
  const { revision } = usePortal();
  return {
    ds: useData<Row[]>("catalog/departments", revision),
    areas: useData<Row[]>("catalog/areas", revision),
  };
}
function projectForm(ds: Row[], areas: Row[], existing?: Project): Change {
  const r = existing?.project;
  return {
    title: existing ? "Edit research project" : "Create research project",
    path: existing ? "projects/" + r?.ProjectID : "projects",
    method: existing ? "PUT" : "POST",
    fields: [
      {
        ...field("title", "Project title", "text", str(r, "Title")),
        maxLength: 240,
      },
      field(
        "description",
        "Research description",
        "textarea",
        str(r, "Description"),
      ),
      select(
        "departmentId",
        "Department",
        choices(ds, "DepartmentID", "DepartmentName"),
        str(r, "DepartmentID"),
      ),
      field(
        "positionCapacity",
        "Research positions",
        "number",
        str(r, "PositionCapacity") || 1,
      ),
      field(
        "applicationDeadline",
        "Application deadline (UTC)",
        "datetime-local",
        str(r, "ApplicationDeadline").slice(0, 16),
        true,
      ),
      field(
        "startDate",
        "Start date",
        "date",
        str(r, "StartDate").slice(0, 10),
        true,
      ),
      field(
        "endDate",
        "End date",
        "date",
        str(r, "EndDate").slice(0, 10),
        true,
      ),
      {
        k: "areaIds",
        l: "Research areas",
        t: "multi",
        opts: choices(areas, "AreaID", "AreaName"),
        init: existing?.areas.map((a) => Number(a.AreaID)),
      },
    ],
  };
}
export function Projects() {
  const { me, revision, edit } = usePortal(),
    { ds, areas } = useCatalog(),
    nav = useNavigate();
  const [search, S] = useState(""),
    [criteria, C] = useState(""),
    [departmentId, D] = useState(""),
    [areaId, A] = useState(""),
    [status, T] = useState(""),
    [page, P] = useState(1);
  const list = useData<Row[]>(
    "projects" +
      qs({
        search,
        criteria,
        departmentId,
        areaId,
        status,
        page,
        pageSize: 12,
      }),
    revision,
  );
  function bound(set: (s: string) => void) {
    return (s: string) => {
      set(s);
      P(1);
    };
  }
  return (
    <>
      <Title
        over="Research directory"
        title={
          me.account.role === "Professor"
            ? "My research projects"
            : "Research opportunities"
        }
      >
        {me.account.role === "Professor" && (
          <button
            className="primary"
            disabled={!areas.data || !ds.data}
            onClick={() =>
              edit({
                ...projectForm(ds.data!, areas.data!),
                after: (r) => nav("/projects/" + r.id),
              })
            }
          >
            Create project
          </button>
        )}
      </Title>
      <div className="filters">
        <label>
          Search projects
          <input
            placeholder="Project title or description"
            value={search}
            onChange={(e) => bound(S)(e.target.value)}
          />
        </label>
        <label>
          Eligibility keyword
          <input value={criteria} onChange={(e) => bound(C)(e.target.value)} />
        </label>
        {[
          [
            ds.data,
            "DepartmentID",
            "DepartmentName",
            "Department",
            departmentId,
            D,
          ],
          [areas.data, "AreaID", "AreaName", "Research area", areaId, A],
        ].map((a, i) => {
          const [rows, id, name, title, val, set] = a;
          return (
            <label key={i}>
              {String(title)}
              <select
                value={String(val)}
                onChange={(e) => bound(set as typeof D)(e.target.value)}
              >
                <option value="">All</option>
                {choices((rows || []) as Row[], String(id), String(name)).map(
                  (o) => (
                    <option key={o.value} value={o.value}>
                      {o.label}
                    </option>
                  ),
                )}
              </select>
            </label>
          );
        })}
        <Filter
          title="Status"
          list={[
            "Draft",
            "Open",
            "Closed",
            "InProgress",
            "Completed",
            "Cancelled",
          ]}
          value={status}
          set={bound(T)}
        />
      </div>
      {ds.error || areas.error ? (
        <State error={ds.error || areas.error} />
      ) : null}
      {!list.data ? (
        <State error={list.error} />
      ) : (
        <>
          <div className="project-list">
            {list.data.map((r) => (
              <Link
                key={str(r, "ProjectID")}
                className="project-card"
                to={"/projects/" + r.ProjectID}
              >
                <div className="split">
                  <span className="eyebrow">{r.DepartmentName}</span>
                  <Tag value={r.ProjectStatus} />
                </div>
                <h2>{r.Title}</h2>
                <p>{r.Description}</p>
                <div className="card-foot">
                  <span>{r.AvailablePositions} open positions</span>
                  <ArrowUpRight size={19} />
                </div>
              </Link>
            ))}
          </div>
          {!list.data.length && <Empty />}
          <Pager page={page} set={P} count={list.data.length} />
        </>
      )}
    </>
  );
}
const transitions: Record<string, string[]> = {
  Draft: ["Open", "Cancelled"],
  Open: ["Closed", "InProgress", "Cancelled"],
  Closed: ["Open", "InProgress", "Cancelled"],
  InProgress: ["Completed", "Cancelled"],
};
export function ProjectPage() {
  const { id } = useParams(),
    { me, revision, edit } = usePortal(),
    { ds, areas } = useCatalog(),
    d = useData<Project>("projects/" + id, revision);
  if (!d.data) return <State error={d.error} />;
  const { project: r, requirements, areas: labels } = d.data,
    base = "projects/" + id,
    role = me.account.role,
    prof = role === "Professor" && me.account.userId === r.SupervisorUserID,
    status = str(r, "ProjectStatus");
  function criterion(row?: Row) {
    edit({
      title: row ? "Edit criterion" : "Add eligibility criterion",
      method: row ? "PUT" : "POST",
      path: base + "/requirements" + (row ? "/" + row.RequirementID : ""),
      fields: [
        select(
          "requirementType",
          "Criterion type",
          options(["Skill", "Academic", "Other"]),
          str(row, "RequirementType") || "Skill",
        ),
        field(
          "criterionText",
          "Criterion",
          "textarea",
          str(row, "CriterionText"),
        ),
        {
          k: "isMandatory",
          l: "Mandatory criterion",
          t: "checkbox",
          optional: true,
          init: row?.IsMandatory === true,
        },
      ],
    });
  }
  return (
    <>
      <Link to="/projects" className="back">
        ← Research directory
      </Link>
      <Title over={str(r, "DepartmentName")} title={str(r, "Title")} />
      <div className="ribbon">
        <Tag value={status} />
        <Tag value={r.Visibility} />
        {labels.map((a) => (
          <span className="chip" key={str(a, "AreaID")}>
            {a.AreaName}
          </span>
        ))}
      </div>
      <Panel title="Project brief">
        <p className="prose">{r.Description}</p>
        <div className="facts">
          <div>
            <dt>Supervisor</dt>
            <dd>{r.SupervisorName}</dd>
          </div>
          <div>
            <dt>Available / capacity</dt>
            <dd>
              {r.AvailablePositions} / {r.PositionCapacity}
            </dd>
          </div>
          <div>
            <dt>
              <CalendarDays size={14} /> Application deadline (UTC)
            </dt>
            <dd>{str(r, "ApplicationDeadline").replace("T", " ") || "—"}</dd>
          </div>
          <div>
            <dt>
              <MapPin size={14} /> Project dates
            </dt>
            <dd>
              {date(r.StartDate)} – {date(r.EndDate)}
            </dd>
          </div>
        </div>
        <div className="actions">
          {prof && (
            <>
              <button
                disabled={!ds.data || !areas.data}
                onClick={() => edit(projectForm(ds.data!, areas.data!, d.data))}
              >
                Edit project
              </button>
              {transitions[status]?.length > 0 && (
                <button
                  onClick={() =>
                    edit({
                      title: "Change project status",
                      path: base + "/status",
                      fields: [
                        select(
                          "status",
                          "New status",
                          options(transitions[status]),
                        ),
                      ],
                      note: "Opening recruitment publishes the project. Closing or cancelling affects new applications.",
                    })
                  }
                >
                  Change status
                </button>
              )}
            </>
          )}
          {role === "Administrator" && (
            <button
              onClick={() =>
                edit({
                  title: "Change project visibility",
                  note: "Hiding an open project closes recruitment. The supervisor must reopen recruitment after visibility is restored.",
                  path: "admin/projects/" + id + "/visibility",
                  method: "PUT",
                  fields: [
                    select(
                      "visibility",
                      "Visibility",
                      options(["Visible", "Hidden"]),
                      str(r, "Visibility"),
                    ),
                  ],
                })
              }
            >
              Moderate visibility
            </button>
          )}
          {role === "Student" &&
            status === "Open" &&
            r.Visibility === "Visible" &&
            Date.parse(str(r, "ApplicationDeadline").replace(/Z?$/, "Z")) >
              Date.now() && (
              <button
                className="primary"
                onClick={() =>
                  edit({
                    title: "Apply to project",
                    path: base + "/applications",
                    submit: "Submit application",
                    fields: [
                      field("motivation", "Motivation", "textarea"),
                      field(
                        "supportingDocumentUri",
                        "Supporting document URL",
                        "url",
                        "",
                        true,
                      ),
                    ],
                  })
                }
              >
                Apply to project
              </button>
            )}
          {role !== "Student" && (
            <>
              <Link className="button" to={"/" + base + "/workspace"}>
                Project workspace
              </Link>
              <Link className="button" to={"/applications?projectId=" + id}>
                View applications
              </Link>
            </>
          )}
        </div>
      </Panel>
      <Panel
        title="Eligibility criteria"
        action={
          prof && <button onClick={() => criterion()}>Add criterion</button>
        }
      >
        <Grid
          rows={requirements}
          cols={[
            ["RequirementType", "Type"],
            ["CriterionText", "Criterion"],
            ["IsMandatory", "Mandatory"],
          ]}
          actions={
            prof
              ? (r) => (
                  <>
                    <button onClick={() => criterion(r)}>Edit</button>
                    <button
                      onClick={() =>
                        edit({
                          title: "Remove eligibility criterion?",
                          method: "DELETE",
                          path: base + "/requirements/" + r.RequirementID,
                          submit: "Remove",
                        })
                      }
                    >
                      Remove
                    </button>
                  </>
                )
              : undefined
          }
        />
      </Panel>
    </>
  );
}
function Decision({ row, close }: { row: Row; close: () => void }) {
  const { revision, edit } = usePortal(),
    d = useData<Workspace>(
      "projects/" + row.ProjectID + "/workspace",
      revision,
    );
  function decide(accept: boolean) {
    const fields: Field[] = [
      field("decisionNote", "Decision note", "textarea"),
    ];
    if (accept)
      fields.push(
        select(
          "teamId",
          "Placement team",
          choices(
            (d.data?.teams || []).filter((x) => x.TeamStatus === "Active"),
            "TeamID",
            "TeamName",
          ),
        ),
        {
          k: "eligibilityConfirmed",
          l: "I verified all mandatory eligibility criteria",
          t: "checkbox",
        },
      );
    close();
    edit({
      title: accept ? "Accept applicant" : "Reject applicant",
      path: "applications/" + row.ApplicationID + "/decision",
      fields,
      submit: accept ? "Accept and place" : "Reject application",
      transform: (v) => ({ ...v, status: accept ? "Accepted" : "Rejected" }),
    });
  }
  return (
    <Panel
      title={"Review " + row.StudentName}
      action={<button onClick={close}>Close review</button>}
    >
      <p>{row.Motivation}</p>
      <div className="facts">
        <div>
          <dt>Program</dt>
          <dd>{row.DegreeProgram}</dd>
        </div>
        <div>
          <dt>CGPA</dt>
          <dd>{row.CGPA ?? "—"}</dd>
        </div>
      </div>
      {row.SupportingDocumentURI &&
        /^https?:\/\//i.test(String(row.SupportingDocumentURI)) && (
          <a
            href={str(row, "SupportingDocumentURI")}
            target="_blank"
            rel="noreferrer"
          >
            Supporting document ↗
          </a>
        )}
      {!d.data ? (
        <State error={d.error} />
      ) : (
        <div className="actions">
          <button
            className="primary"
            onClick={() => decide(true)}
            disabled={!d.data.teams.some((t) => t.TeamStatus === "Active")}
          >
            Accept and place
          </button>
          <button onClick={() => decide(false)}>Reject application</button>
          <Link to={"/projects/" + row.ProjectID + "/workspace"}>
            Manage placement teams
          </Link>
        </div>
      )}
    </Panel>
  );
}
export function Applications() {
  const { me, revision, edit } = usePortal(),
    [query] = useSearchParams(),
    [status, set] = useState(""),
    [page, P] = useState(1),
    [review, R] = useState<Row | null>(null),
    projectId = query.get("projectId"),
    d = useData<Row[]>(
      "applications" + qs({ projectId, status, page, pageSize: 12 }),
      revision,
    ),
    role = me.account.role;
  return (
    <>
      <Title over={role + " portal"} title="Applications" />
      <div className="filters">
        <Filter
          title="Decision status"
          value={status}
          set={(v) => {
            set(v);
            P(1);
          }}
          list={["Pending", "Accepted", "Rejected", "Withdrawn"]}
        />
        {projectId && <Link to="/applications">Show all projects</Link>}
      </div>
      {review && <Decision row={review} close={() => R(null)} />}
      <Panel
        title={role === "Student" ? "My applications" : "Application register"}
      >
        {!d.data ? (
          <State error={d.error} />
        ) : (
          <>
            <Grid
              rows={d.data}
              cols={[
                ["Title", "Project"],
                ["StudentName", "Student"],
                ["AppliedAt", "Applied (UTC)"],
                ["ApplicationStatus", "Decision"],
                ["DecisionNote", "Feedback"],
              ]}
              actions={(r) => (
                <>
                  {(r.ApplicationStatus === "Accepted" ||
                    role !== "Student") && (
                    <Link to={"/projects/" + r.ProjectID + "/workspace"}>
                      Workspace
                    </Link>
                  )}
                  {role === "Professor" &&
                    r.ApplicationStatus === "Pending" && (
                      <button
                        onClick={() => {
                          R(r);
                          window.scrollTo(0, 0);
                        }}
                      >
                        Review
                      </button>
                    )}
                  {role === "Student" && r.ApplicationStatus === "Pending" && (
                    <button
                      onClick={() =>
                        edit({
                          title: "Withdraw application?",
                          path: "applications/" + r.ApplicationID + "/withdraw",
                          submit: "Withdraw",
                        })
                      }
                    >
                      Withdraw
                    </button>
                  )}
                </>
              )}
            />
            <Pager page={page} set={P} count={d.data.length} />
          </>
        )}
      </Panel>
    </>
  );
}

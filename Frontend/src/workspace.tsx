import { useEffect, useState } from "react";
import { Link, useParams } from "react-router-dom";
import { api, useData, qs, str, type Row, type Workspace } from "./api";
import { usePortal } from "./session";
import {
  Title,
  Panel,
  Grid,
  State,
  Pager,
  Tag,
  Empty,
  field,
  select,
  choices,
  options,
  type Change,
} from "./ui";
function taskForm(w: Workspace, r?: Row): Change {
  const live = w.memberships.filter(
    (m) => !m.LeftAt || m.MembershipID === r?.MembershipID,
  );
  return {
    title: r ? "Edit task" : "Assign research task",
    path: r
      ? "tasks/" + r.TaskID
      : "projects/" + w.project.ProjectID + "/tasks",
    method: r ? "PUT" : "POST",
    fields: [
      field("title", "Task title", "text", str(r, "Title")),
      field(
        "description",
        "Instructions",
        "textarea",
        str(r, "Description"),
        true,
      ),
      select(
        "membershipId",
        "Team and assignee",
        live.map((m) => ({
          value: Number(m.MembershipID),
          label: m.TeamName + " · " + m.DisplayName,
        })),
        str(r, "MembershipID"),
      ),
      select(
        "milestoneId",
        "Milestone",
        choices(w.milestones, "MilestoneID", "Title"),
        str(r, "MilestoneID"),
        true,
      ),
      field(
        "dueAt",
        "Due date and time (UTC)",
        "datetime-local",
        str(r, "DueAt").slice(0, 16),
      ),
      select(
        "priority",
        "Priority",
        options(["Low", "Normal", "High"]),
        str(r, "Priority") || "Normal",
      ),
    ],
    transform: (v) => ({
      ...v,
      teamId: Number(
        live.find((m) => m.MembershipID === v.membershipId)?.TeamID,
      ),
    }),
  };
}
function taskStatus(r: Row): Change {
  return {
    title: "Change task status",
    path: "tasks/" + r.TaskID + "/status",
    fields: [
      select(
        "status",
        "Task status",
        options(["Assigned", "InProgress", "Completed", "Cancelled"]),
        str(r, "TaskStatus"),
      ),
    ],
  };
}
export function WorkspacePage() {
  const { id } = useParams(),
    { me, revision, edit } = usePortal(),
    base = "projects/" + id,
    d = useData<Workspace>(base + "/workspace", revision),
    prof = me.account.role === "Professor";
  const [students, S] = useState<Row[]>([]),
    [error, E] = useState("");
  useEffect(() => {
    if (!prof) return;
    const c = new AbortController();
    async function load() {
      const rows: Row[] = [];
      for (let page = 1; ; page++) {
        const part = await api<Row[]>(
          "applications" +
            qs({ projectId: id, status: "Accepted", page, pageSize: 100 }),
          "GET",
          undefined,
          c.signal,
        );
        rows.push(...part);
        if (part.length < 100) break;
      }
      S(rows);
      E("");
    }
    load().catch((e) => {
      if (!c.signal.aborted) E(e.message);
    });
    return () => c.abort();
  }, [id, revision, prof]);
  if (!d.data) return <State error={d.error} />;
  const w = d.data,
    can = prof && w.project.SupervisorUserID === me.account.userId;
  function milestone(r?: Row) {
    edit({
      title: r ? "Edit milestone" : "Add milestone",
      path: r ? "milestones/" + r.MilestoneID : base + "/milestones",
      method: r ? "PUT" : "POST",
      fields: [
        field("title", "Milestone title", "text", str(r, "Title")),
        field(
          "description",
          "Description",
          "textarea",
          str(r, "Description"),
          true,
        ),
        field(
          "dueAt",
          "Due date and time (UTC)",
          "datetime-local",
          str(r, "DueAt").slice(0, 16),
        ),
      ],
    });
  }
  return (
    <>
      <Link className="back" to={"/" + base}>
        ← Project brief
      </Link>
      <Title over="Project workspace" title={str(w.project, "Title")} />
      <Panel
        title="Research teams"
        action={
          can && (
            <button
              onClick={() =>
                edit({
                  title: "Create research team",
                  path: base + "/teams",
                  fields: [field("teamName", "Team name")],
                })
              }
            >
              Create team
            </button>
          )
        }
      >
        <Grid
          rows={w.teams}
          cols={[
            ["TeamName", "Team"],
            ["TeamStatus", "Status"],
            ["CreatedAt", "Created"],
          ]}
          actions={
            can
              ? (r) =>
                  r.TeamStatus === "Active" && (
                    <>
                      <button
                        onClick={() =>
                          edit({
                            title: "Place accepted student",
                            path: "teams/" + r.TeamID + "/memberships",
                            note: "Students with an active placement must leave their current membership before rejoining.",
                            fields: [
                              select(
                                "studentId",
                                "Accepted student",
                                choices(
                                  students,
                                  "StudentUserID",
                                  "StudentName",
                                ),
                              ),
                              select(
                                "membershipRole",
                                "Membership role",
                                options(["Member", "Leader"]),
                                "Member",
                              ),
                            ],
                          })
                        }
                      >
                        Add member
                      </button>
                      <button
                        onClick={() =>
                          edit({
                            title: "Archive this team?",
                            path: "teams/" + r.TeamID + "/archive",
                            submit: "Archive team",
                          })
                        }
                      >
                        Archive
                      </button>
                    </>
                  )
              : undefined
          }
        />
        {error && <State error={error} />}
      </Panel>
      <Panel title="Team members">
        <Grid
          rows={w.memberships}
          cols={[
            ["DisplayName", "Student"],
            ["TeamName", "Team"],
            ["MembershipRole", "Role"],
            ["JoinedAt", "Joined"],
            ["LeftAt", "Left"],
          ]}
          actions={
            can
              ? (r) =>
                  !r.LeftAt && (
                    <button
                      onClick={() =>
                        edit({
                          title: "End this membership?",
                          path: "memberships/" + r.MembershipID,
                          method: "DELETE",
                          submit: "End membership",
                          note: "The membership interval is closed and its research history is retained.",
                        })
                      }
                    >
                      End membership
                    </button>
                  )
              : undefined
          }
        />
      </Panel>
      <Panel
        title="Milestones"
        action={
          can && <button onClick={() => milestone()}>Add milestone</button>
        }
      >
        <Grid
          rows={w.milestones}
          cols={[
            ["Title", "Milestone"],
            ["Description", "Description"],
            ["DueAt", "Due (UTC)"],
            ["CompletedAt", "Completed (UTC)"],
          ]}
          actions={
            can
              ? (r) => (
                  <>
                    <button onClick={() => milestone(r)}>Edit</button>
                    {!r.CompletedAt && (
                      <button
                        onClick={() =>
                          edit({
                            title: "Complete this milestone?",
                            path: "milestones/" + r.MilestoneID + "/complete",
                            submit: "Complete milestone",
                          })
                        }
                      >
                        Complete
                      </button>
                    )}
                  </>
                )
              : undefined
          }
        />
      </Panel>
      <Panel
        title="Research tasks"
        action={
          can && <button onClick={() => edit(taskForm(w))}>Assign task</button>
        }
      >
        <Grid
          rows={w.tasks}
          cols={[
            ["Title", "Task"],
            ["TaskStatus", "Status"],
            ["DueAt", "Due (UTC)"],
            ["Priority", "Priority"],
          ]}
          actions={(r) => <Link to={"/tasks/" + r.TaskID}>Open task</Link>}
        />
      </Panel>
    </>
  );
}
export function Tasks() {
  const { revision } = usePortal(),
    [page, P] = useState(1),
    d = useData<Row[]>("tasks" + qs({ page, pageSize: 12 }), revision);
  return (
    <>
      <Title over="Research workspace" title="Research tasks" />
      <Panel title="Task register">
        {!d.data ? (
          <State error={d.error} />
        ) : (
          <>
            <Grid
              rows={d.data}
              cols={[
                ["Title", "Task"],
                ["ProjectTitle", "Project"],
                ["AssigneeName", "Assigned to"],
                ["TaskStatus", "Status"],
                ["DueAt", "Due (UTC)"],
              ]}
              actions={(r) => <Link to={"/tasks/" + r.TaskID}>Open task</Link>}
            />
            <Pager page={page} set={P} count={d.data.length} />
          </>
        )}
      </Panel>
    </>
  );
}
export function TaskPage() {
  const { id } = useParams(),
    { me, revision, edit } = usePortal(),
    base = "tasks/" + id,
    d = useData<Row>(base, revision),
    s = useData<Row[]>(base + "/submissions", revision),
    role = me.account.role,
    ws = useData<Workspace>(
      role === "Professor" && d.data
        ? "projects/" + d.data.ProjectID + "/workspace"
        : null,
      revision,
    );
  if (!d.data) return <State error={d.error} />;
  const r = d.data;
  return (
    <>
      <Link className="back" to={"/projects/" + r.ProjectID + "/workspace"}>
        ← Project workspace
      </Link>
      <Title over={str(r, "ProjectTitle")} title={str(r, "Title")} />
      <Panel title="Task brief">
        <div className="ribbon">
          <Tag value={r.TaskStatus} />
          <Tag value={r.Priority} />
        </div>
        <p className="prose">{r.Description}</p>
        <div className="facts">
          <div>
            <dt>Assigned to</dt>
            <dd>{r.AssigneeName}</dd>
          </div>
          <div>
            <dt>Due (UTC)</dt>
            <dd>{str(r, "DueAt").replace("T", " ")}</dd>
          </div>
          <div>
            <dt>Milestone</dt>
            <dd>{r.MilestoneTitle || "—"}</dd>
          </div>
        </div>
        {role === "Professor" && (
          <div className="actions">
            <button
              disabled={!ws.data}
              onClick={() => edit(taskForm(ws.data!, r))}
            >
              Edit task
            </button>
            <button onClick={() => edit(taskStatus(r))}>
              Change task status
            </button>
          </div>
        )}
      </Panel>
      <Panel
        title="Submission versions"
        action={
          role === "Student" &&
          r.StudentUserID === me.account.userId && (
            <button
              className="primary"
              onClick={() =>
                edit({
                  title: "Submit a version",
                  path: base + "/submissions",
                  submit: "Submit version",
                  fields: [
                    field("contentUri", "Artifact URL", "url"),
                    field(
                      "submissionNote",
                      "Research notes",
                      "textarea",
                      "",
                      true,
                    ),
                  ],
                })
              }
            >
              Submit version
            </button>
          )
        }
      >
        {!s.data ? (
          <State error={s.error} />
        ) : !s.data.length ? (
          <Empty>No versions submitted yet.</Empty>
        ) : (
          s.data.map((v) => (
            <article className="version" key={str(v, "SubmissionID")}>
              <div className="split">
                <h3>Version {v.RevisionNumber}</h3>
                <Tag value={v.Outcome || "Awaiting review"} />
              </div>
              <small>{str(v, "SubmittedAt").replace("T", " ")} UTC</small>
              <p>{v.SubmissionNote}</p>
              {/^https?:\/\//i.test(str(v, "ContentURI")) && (
                <a target="_blank" rel="noreferrer" href={str(v, "ContentURI")}>
                  Open submitted artifact ↗
                </a>
              )}
              {v.EvaluationID ? (
                <div className="feedback">
                  <strong>
                    Supervisor feedback{" "}
                    {v.Score != null ? " · " + v.Score + "/100" : ""}
                  </strong>
                  <p>{v.Feedback}</p>
                </div>
              ) : (
                role === "Professor" && (
                  <button
                    onClick={() =>
                      edit({
                        title: "Evaluate version " + v.RevisionNumber,
                        path: "submissions/" + v.SubmissionID + "/evaluation",
                        fields: [
                          select(
                            "outcome",
                            "Outcome",
                            options([
                              "Approved",
                              "RevisionRequested",
                              "NotApproved",
                            ]),
                          ),
                          field("feedback", "Supervisor feedback", "textarea"),
                          {
                            ...field(
                              "score",
                              "Score (0–100)",
                              "number",
                              "",
                              true,
                            ),
                            min: 0,
                            max: 100,
                            step: ".01",
                          },
                        ],
                      })
                    }
                  >
                    Evaluate version
                  </button>
                )
              )}
            </article>
          ))
        )}
      </Panel>
    </>
  );
}

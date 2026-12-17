# Zewail Nexus • local setup and discussion guide

## Prepare the demonstration computer

1. Install SQL Server 2022 Developer or Express, SSMS, the .NET 10 SDK and Node.js 24 LTS with npm. Extract the project ZIP into a writable folder. In PowerShell, run `dotnet --version`, `node --version` and `npm --version`.
2. Connect SSMS to your Database Engine using Windows Authentication. On a fresh instance, open `Database/Zewail_Nexus_Complete.sql` and execute it once. Alternatively, restore `Database/Zewail_Nexus.bak` as ZewailNexus. In SSMS select Databases → Restore Database → Device → Add, select the backup on the SQL Server computer, and adjust Files → Relocate all files to a folder writable by SQL Server. Use one installation method. Keep any existing project database intact.
3. Run `Database/05_Database_Validation.sql` in SSMS. Check the 17-table, 101-column result and the initial row counts. The supplied backup contains 1,024 rows. Bootstrap and demonstrations add rows.
4. In PowerShell at the extracted project root, configure the local instance. Use the following commands for Windows Authentication on a default instance. For Express replace `localhost` with `.\SQLEXPRESS`. For SQL login and environment-variable alternatives use Setup_Guide.md.
```powershell
Push-Location Backend/ZewailNexus.API
dotnet user-secrets set "ConnectionStrings:ZewailNexus" "Server=localhost;Database=ZewailNexus;Integrated Security=True;Encrypt=True;TrustServerCertificate=True"
Pop-Location
.\Scripts\Bootstrap-Administrator.ps1
.\Scripts\Start-Nexus.ps1
```
5. Bootstrap prompts privately for the first administrator password. Use 12–128 characters. If an administrator already exists, use that account. Open http://localhost:5080 in a browser. The API and the bundled production client share this origin. The development HTTP profile is for loopback demonstration. In production configure an HTTPS binding and a trusted certificate, run in Production and keep the API and static assets on the same origin.
6. For a clean client rebuild, stop the process with Ctrl+C and run `.\Scripts\Start-Nexus.ps1 -RebuildClient`. For live UI development start the backend normally, then in a second PowerShell window run `cd Frontend`, `npm ci`, `npm run dev`; open http://localhost:5173. The Vite proxy forwards /api. For a publish folder build the client first, then run `dotnet publish Backend/ZewailNexus.API -c Release -o <output-folder>` from the root. Set the runtime connection string separately.
7. Use three separate browser profiles or three different browsers to isolate session cookies. Two private windows of the same browser may share cookies. Register new synthetic Student and Professor identities using Create an account. Existing seed passwords were discarded. Keep demonstration credentials on the local machine.

## Ten-step research demonstration

| Step | Actor and screen | Action and observable result |
|---|---|---|
| 1 | Administrator → Accounts | Find the new professor by email. Manage → Active. The professor can now sign in. |
| 2 | Professor → My projects | Create a project with a future recruitment deadline, start date, positive capacity and at least one research area. Add eligibility criteria. Change status from Draft to Open. |
| 3 | Student → Opportunities | Search the title, inspect the brief, deadline and criteria. Apply with a motivation. Applications now shows Pending. |
| 4 | Professor → Project workspace | Create a placement team. Open Applications → Review. Select Accept and place, confirm eligibility, select the team and record a decision note. |
| 5 | Student → Applications | Refresh, open the accepted application's Workspace and identify the matching team membership. The acceptance transaction created this placement. |
| 6 | Professor → Project workspace | Add a milestone. Assign a task to the student’s team membership, choose the milestone and a future UTC due time. |
| 7 | Student → Research tasks | Open the task, submit an HTTP(S) artifact URL and notes. Submit a second version. The first version stays visible. |
| 8 | Professor → Research tasks | Inspect both versions, evaluate the second, give a score and feedback. Update task status when appropriate. |
| 9 | Student → Research tasks | Reload the task. Inspect the revision number, evaluation outcome, score and feedback. |
| 10 | Administrator → Research reports | Find the project in participation and evaluation reports. Compare the project row and minimum/maximum/mean scores with the records in SSMS. |

For a withdrawal demonstration use a second student and a pending application. Faculty can reject a pending application without allocating a team. Administrative role changes preserve existing academic history. A professor verifies eligibility manually before accepting. All due times entered in the portal are UTC.

## Verify persistence in SSMS

Select the correct DB and replace the ID with the project ID shown at the end of the project URL.

```sql
USE ZewailNexus;
DECLARE @ProjectID int = 1;
SELECT p.Title, a.ApplicationStatus, t.TeamName, m.StudentUserID,
       k.Title AS TaskTitle, s.RevisionNumber, e.Outcome, e.Score
FROM dbo.ResearchProject AS p
JOIN dbo.ResearchApplication AS a ON a.ProjectID = p.ProjectID
JOIN dbo.ResearchTeam AS t ON t.ProjectID = p.ProjectID
JOIN dbo.TeamMembership AS m ON m.TeamID = t.TeamID AND m.StudentUserID = a.StudentUserID
JOIN dbo.Task AS k ON k.MembershipID = m.MembershipID
JOIN dbo.TaskSubmission AS s ON s.TaskID = k.TaskID
LEFT JOIN dbo.ProjectEvaluation AS e ON e.SubmissionID = s.SubmissionID
WHERE p.ProjectID = @ProjectID
ORDER BY k.TaskID, s.RevisionNumber;
```

## Troubleshooting

- Empty register lists can be valid for a newly registered account. A database connection failure produces an error message.
- A 403 on professor login requires administrator activation. A 409 on acceptance can indicate full capacity, an existing decision or an incompatible placement.
- If the browser shows an unavailable page at the root, rebuild the client, stop the server and restart it. If restore fails, verify the backup location and SQL service permissions.
- The runtime uses single-instance session revocation. Restarting the backend invalidates sessions. Sign in again after a password change or session expiry.
- The demonstrations use real records. Run automated suites only on a dedicated restored or freshly installed demonstration database.

## التشغيل والديمو بالمصري

فكّ الـZIP الأول. افتح SSMS واتصل باسم الـinstance الفعلي عندك. على قاعدة جديدة شغّل ملف Zewail_Nexus_Complete.sql، أو اعمل Restore للـbackup. اختار طريقة واحدة. شغّل ملف الـvalidation وشوف عدد الجداول والصفوف.

من فولدر المشروع افتح PowerShell ونفّذ أوامر الإعداد اللي فوق. غيّر اسم السيرفر لو عندك SQL Express. سكربت Bootstrap هيطلب منك إيميل وباسورد للأدمن. بعد Start-Nexus افتح localhost:5080. لو هتعدّل في الواجهة، استخدم npm ci وبعدها npm run dev من فولدر Frontend.

افتح تلات browser profiles منفصلين. سجّل طالب وأستاذ بحسابات تجريبية من اختيارك. الأدمن يفعّل الأستاذ، والأستاذ ينشر المشروع ويعمل فريق. الطالب يقدّم، والأستاذ يقبل الطلب ويختار الفريق في نفس الخطوة. بعد كده الأستاذ يضيف milestone وtask. الطالب يرفع رابطين كنسختين، والأستاذ يقيّم النسخة التانية. ارجع بحساب الطالب وشوف الـfeedback، وبحساب الأدمن شوف التقرير. في الآخر اعرض نتيجة استعلام SSMS جنب رقم المشروع والنسخة عشان توضح إن التغيير اتسجّل فعلاً.


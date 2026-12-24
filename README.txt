SECRET SANTA — GitHub Pages + Supabase

SETUP
1. Create a Supabase project.
2. In Supabase Dashboard -> SQL Editor, run Secret_Santa_Supabase_Database.sql.
   This installs the employee roster, protected tables, and server-side RPCs that
   validate names and save draws atomically.
3. In index.html, set SUPABASE_URL to your project's URL and SUPABASE_ANON_KEY
   to the project's publishable anon key. These constants are near the start of
   the page's script.
4. Never put the Supabase service_role key in index.html or any public file.
5. Upload index.html to the root of a GitHub repository. In GitHub, open
   Settings -> Pages -> Deploy from a branch -> main -> /(root) -> Save.
6. Open the published Pages link. Employees choose their name and spin. The
   saved employee selection is restored on that browser, and the server checks
   for the same saved recipient after a refresh or return.

SHARED DRAWS AND SECURITY
All devices configured with the same Supabase project share its draw database.
The database validates that the submitted name is in the employee roster,
prevents self-draws and duplicate recipients, serializes concurrent draws, and
returns an employee's existing match on repeat requests. The draw is persisted
before the 15-second animation completes, so closing the page during the
animation does not lose the assigned match.

There is deliberately no PIN, password, OTP, email, or login. A submitted name
can be checked against the roster, but cannot be verified as the identity of
the person using the browser. Anyone who knows an employee's name can
impersonate them and view or create that employee's draw. Name-only access
cannot prevent this. Do not treat a name as a verified identity.

There are no public admin controls. Keep roster changes, draw inspection, and
other administration in the protected Supabase Dashboard. The anon key is
intended to be public and is restricted by the SQL grants and row-level
security; never publish the service_role key.

The page retains its Christmas animations, music, employee names, and shayari.
Music starts only after the visitor taps Music: Off. The Santa animation runs
for 15 seconds before revealing the database result.

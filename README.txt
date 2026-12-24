SECRET SANTA — GitHub Pages + Supabase

SETUP
1. Create a Supabase project.
2. In Supabase Dashboard -> SQL Editor, run Secret_Santa_Supabase_Database.sql.
   This installs the employee roster, protected tables, and server-side RPCs that
   validate names and save draws atomically.
   Rerun this SQL file after any database/RPC setup change; it explicitly replaces
   the draw functions and requests a PostgREST schema-cache reload.
   Phone setup: add SUPABASE_ACCESS_TOKEN in repository Settings -> Secrets and
   variables -> Actions, then open
   https://github.com/YogeshKomre/Santa_Secret_Hai/actions/workflows/setup-supabase.yml
   and press Run workflow. This automatically executes the SQL file.
3. If the existing employee table has a plaintext `pin` column, the updated SQL
   automatically hashes those PINs and drops the plaintext column. If it does
   not, set each employee's PIN hash in Supabase before participants use the
   page. Do not add PIN values to index.html or a repository file.
4. In index.html, set SUPABASE_URL to your project's URL and SUPABASE_ANON_KEY
   to the project's publishable anon key. These constants are near the start of
   the page's script.
5. Never put the Supabase service_role key in index.html or any public file.
6. Upload index.html to the root of a GitHub repository. In GitHub, open
   Settings -> Pages -> Deploy from a branch -> main -> /(root) -> Save.
7. Open the published Pages link. Employees choose their name, enter their PIN,
   and spin. The saved employee selection is restored on that browser; the PIN
   must be entered again to check or view the saved recipient.

SHARED DRAWS AND SECURITY
All devices configured with the same Supabase project share its draw database.
The database validates that the submitted name is in the employee roster,
prevents self-draws and duplicate recipients, serializes concurrent draws, and
returns an employee's existing match on repeat requests. The draw is persisted
before the 15-second animation completes, so closing the page during the
animation does not lose the assigned match.

PINs are stored as bcrypt hashes in Supabase and are never embedded in the
browser code. The PINs are only four digits, so they are not strong identity
verification; do not reuse important passwords. Keep the PIN list private and
change the PIN hashes in Supabase if the list is exposed.

There are no public admin controls. Keep roster changes, draw inspection, and
other administration in the protected Supabase Dashboard. The anon key is
intended to be public and is restricted by the SQL grants and row-level
security; never publish the service_role key.

The page retains its Christmas animations, music, employee names, and shayari.
Music starts only after the visitor taps Music: Off. The Santa animation runs
for 15 seconds before revealing the database result.

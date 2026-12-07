import { buildStatement, statementHtml, previousMonth } from "./activityStatement";
import { sendEmail } from "./email";
import { companyContacts } from "./contacts";

// Email each company's owners (and billing email) their statement for a month.
// Companies with no jobs that month are skipped. Returns a per-company summary.
// preview: true sends nothing and returns who would get what (for the "Send to everyone" check).
export async function sendMonthlyStatements(db, { month = previousMonth(), origin, onlyCompanyId, preview = false } = {}) {
  let q = db.from("companies").select("id, name, email, is_internal").eq("is_internal", false);
  if (onlyCompanyId) q = q.eq("id", onlyCompanyId);
  const { data: companies, error } = await q;
  if (error) throw error;
  const out = [];
  for (const c of companies || []) {
    const st = await buildStatement(db, c.id, month);
    if (!st.rows.length) { out.push({ company: c.name, skipped: "no jobs" }); continue; }
    const owners = await companyContacts(db, c.id, "statements");
    const to = [...new Set([...owners, c.email].filter(Boolean).map((e) => e.toLowerCase()))];
    if (!to.length) { out.push({ company: c.name, skipped: "no recipients" }); continue; }
    if (preview) { out.push({ company: c.name, jobs: st.totals.jobs, to }); continue; }
    const html = statementHtml(st, { portalUrl: origin ? `${origin}/statement?month=${month}` : null });
    const results = [];
    for (const addr of to) {
      try { const r = await sendEmail({ to: addr, subject: `${st.label} activity statement: ${c.name}`, html }); results.push({ to: addr, ok: !r.simulated }); }
      catch (e) { results.push({ to: addr, ok: false, error: e.message }); }
    }
    out.push({ company: c.name, jobs: st.totals.jobs, results });
  }
  return { month, companies: out };
}

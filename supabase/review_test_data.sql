-- House & Home Inspector Portal: REVIEW the data before go-live cleanup. READ-ONLY: changes nothing.
-- Paste into Supabase -> SQL Editor -> New query -> Run. One table comes back with everything in the
-- database (jobs, orders, payments, refunds, companies, people). "looks_like_test" flags the obvious ones:
-- practice (demo) jobs, and anything whose name, email, address or client mentions test / demo / sample /
-- example. Go down the list and note what should go and what must stay; the delete step comes after.

with t as (select '(test|demo|sample|example|fake|practice)' as pat)
select * from (
  -- Jobs
  select 1 as sort, 'Job' as kind, s.ref as item,
         coalesce(s.property_address, '') || ' | client: ' || coalesce(s.client_name, '') as details,
         coalesce(s.inspector_name, '') || ' @ ' || coalesce(c.name, 'no company') as who,
         s.status::text || ' / ' || s.payment_status::text || ' / $' || to_char(s.amount_cents / 100.0, 'FM999990.00') as status,
         s.submitted_at as created,
         case when s.is_demo then 'yes: practice (demo) job'
              when (coalesce(s.property_address,'') || ' ' || coalesce(s.client_name,'') || ' ' || coalesce(s.send_report_to,'') || ' ' || coalesce(c.name,'')) ~* (select pat from t) then 'maybe: name/address says test'
              else '' end as looks_like_test
  from public.submissions s left join public.companies c on c.id = s.company_id

  union all
  -- Orders (from the request form)
  select 2, 'Order', o.ref,
         coalesce(o.property_address, '') || ' | ' || coalesce(o.inspection_type, ''),
         coalesce(o.requester->>'company', '') || ' / ' || coalesce(o.requester->>'name', '') || ' / ' || coalesce(o.requester->>'email', ''),
         o.status, o.created_at,
         case when (coalesce(o.property_address,'') || ' ' || coalesce(o.requester::text,'') || ' ' || coalesce(o.comments,'')) ~* (select pat from t) then 'maybe: name/address says test' else '' end
  from public.orders o

  union all
  -- Payments (Stripe charges recorded in the portal)
  select 3, 'Payment', coalesce(s.ref, '(no job)'),
         p.method::text || ' $' || to_char(p.amount_cents / 100.0, 'FM999990.00') || coalesce(' | ' || p.stripe_payment_intent_id, ''),
         coalesce(c.name, 'no company'), p.status::text, p.created_at,
         case when s.is_demo then 'yes: on a practice job' when p.stripe_payment_intent_id like 'pi_%' and p.stripe_payment_intent_id ~* 'test' then 'maybe' else '' end
  from public.payments p left join public.submissions s on s.id = p.submission_id left join public.companies c on c.id = p.company_id

  union all
  -- Refunds
  select 4, 'Refund', coalesce(s.ref, '(no job)'),
         '$' || to_char(r.amount_cents / 100.0, 'FM999990.00') || coalesce(' | ' || r.reason, ''),
         coalesce(c.name, 'no company'), r.status, r.created_at,
         case when s.is_demo then 'yes: on a practice job' else '' end
  from public.refunds r left join public.submissions s on s.id = r.submission_id left join public.companies c on c.id = r.company_id

  union all
  -- Companies, with how many jobs and people each has
  select 5, 'Company', c.name,
         coalesce(c.email, '') || case when c.is_internal then ' | House & Home (internal)' else '' end,
         (select count(*) from public.profiles p where p.company_id = c.id)::text || ' people, '
           || (select count(*) from public.submissions s where s.company_id = c.id)::text || ' jobs',
         '', c.created_at,
         case when c.is_internal then '' when (c.name || ' ' || coalesce(c.email,'')) ~* (select pat from t) then 'maybe: name says test' else '' end
  from public.companies c

  union all
  -- People
  select 6, 'Person', p.email,
         coalesce(p.full_name, '') || ' | ' || coalesce(p.site_role::text, '') || ' ' || coalesce(p.company_role::text, ''),
         coalesce(c.name, 'no company'),
         case when p.active then 'active' else 'inactive' end, p.created_at,
         case when (p.email || ' ' || coalesce(p.full_name,'')) ~* (select pat from t) then 'maybe: name/email says test' else '' end
  from public.profiles p left join public.companies c on c.id = p.company_id
) everything
order by sort, created;

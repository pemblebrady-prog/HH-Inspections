-- House & Home Inspector Portal: PREVIEW of the test-data cleanup. READ-ONLY: changes nothing.
-- Paste into Supabase -> SQL Editor -> New query -> Run. It lists every row that
-- delete_test_data.sql would remove, plus each job's Google Drive folder link so you can
-- delete those folders by hand afterwards. Expect the 8 jobs you named plus every practice (demo)
-- job, 3 orders and 1 person, plus any payments, refunds and correction rounds on those jobs.

with
  jobs   as (select * from public.submissions where ref in ('HH-1001','HH-1002','HH-1003','HH-1005','HH-1006','HH-1007','HH-1008','HH-1012') or is_demo),
  ords   as (select * from public.orders where ref in ('OR-1001','OR-1002','OR-1003')),
  person as (select * from public.profiles where email ilike '%brady-test%' or full_name ilike '%brady-test%' or full_name ilike 'brady test'),
  pays   as (select * from public.payments where submission_id in (select id from jobs)),
  refs   as (select * from public.refunds where submission_id in (select id from jobs) or payment_id in (select id from pays))
select * from (
  select 1 as sort, 'Job' as kind, j.ref as item,
         case when j.is_demo then '[practice job] ' else '' end || coalesce(j.property_address, '') || ' | client: ' || coalesce(j.client_name, '') as details,
         coalesce(j.drive_link, '(no Drive folder)') as drive_folder
  from jobs j
  union all
  select 2, 'Correction round', j.ref, 'round on this job', ''
  from public.correction_rounds c join jobs j on j.id = c.submission_id
  union all
  select 3, 'Order', o.ref, coalesce(o.property_address, '') || ' | ' || coalesce(o.requester->>'name', ''), ''
  from ords o
  union all
  select 4, 'Payment', coalesce(j.ref, ''), p.method::text || ' $' || to_char(p.amount_cents / 100.0, 'FM999990.00') || ' ' || p.status::text, ''
  from pays p left join jobs j on j.id = p.submission_id
  union all
  select 5, 'Refund', coalesce(j.ref, ''), '$' || to_char(r.amount_cents / 100.0, 'FM999990.00') || ' ' || r.status, ''
  from refs r left join jobs j on j.id = r.submission_id
  union all
  select 6, 'Person', p.email, coalesce(p.full_name, ''), ''
  from person p
) everything
order by sort, item;

-- House & Home Inspector Portal: DELETE the test data Brady picked on Dec 6, 2026.
-- THIS CANNOT BE UNDONE. Run delete_test_data_preview.sql first and check its list.
--
-- Removes:
--   Jobs    HH-1001, 1002, 1003, 1005, 1006, 1007, 1008, 1012, and every practice (demo) job
--           (with their payments, refunds and correction rounds)
--   Orders  OR-1001, 1002, 1003
--   Person  Brady-test (their login too)
-- Keeps every company and everyone else.
--
-- Safety: it first counts what it found. If it doesn't find all 8 named jobs, 3 orders and
-- exactly 1 person, it stops with a message and deletes NOTHING. It only touches the database:
-- the jobs' Google Drive folders stay until you delete them (the preview lists the links).
-- Stripe is not touched either; test-mode charges stay in Stripe's test dashboard.

do $$
declare
  job_ids    uuid[];
  named      int;
  order_ids  uuid[];
  person_ids uuid[];
begin
  select count(*) into named from public.submissions
   where ref in ('HH-1001','HH-1002','HH-1003','HH-1005','HH-1006','HH-1007','HH-1008','HH-1012');
  select coalesce(array_agg(id), '{}') into job_ids from public.submissions
   where ref in ('HH-1001','HH-1002','HH-1003','HH-1005','HH-1006','HH-1007','HH-1008','HH-1012') or is_demo;
  select coalesce(array_agg(id), '{}') into order_ids from public.orders
   where ref in ('OR-1001','OR-1002','OR-1003');
  select coalesce(array_agg(id), '{}') into person_ids from public.profiles
   where email ilike '%brady-test%' or full_name ilike '%brady-test%' or full_name ilike 'brady test';

  if named <> 8 then
    raise exception 'Stopped, nothing deleted: expected the 8 named jobs, found %', named;
  end if;
  if cardinality(order_ids) <> 3 then
    raise exception 'Stopped, nothing deleted: expected 3 orders, found %', cardinality(order_ids);
  end if;
  if cardinality(person_ids) <> 1 then
    raise exception 'Stopped, nothing deleted: expected 1 person (Brady-test), found %', cardinality(person_ids);
  end if;

  -- Refunds first (they point at payments), then payments, then the jobs.
  delete from public.refunds
   where submission_id = any(job_ids)
      or payment_id in (select id from public.payments where submission_id = any(job_ids));
  delete from public.payments where submission_id = any(job_ids);
  delete from public.correction_rounds where submission_id = any(job_ids);
  delete from public.submissions where id = any(job_ids);
  delete from public.orders where id = any(order_ids);

  -- Deleting the login removes the profile with it. Any job of theirs that stays keeps
  -- its inspector name; only the link to the account is cleared.
  delete from auth.users where id = any(person_ids);

  raise notice 'Deleted % jobs (8 named plus practice jobs), 3 orders and 1 person.', cardinality(job_ids);
end $$;

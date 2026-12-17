-- Transporters never read the raw request row (Jean, 2026-12-17: "please go ahead").
--
-- `transportation_requests_select_dispatched` let any staff member of a
-- dispatched transporter SELECT the whole request row through
-- `can_view_request_via_dispatch(id)`. That row carries the buyer's
-- `price_per_ton`, the `rate` and the admin's notes; the transporter is only
-- ever meant to see its own price (CLAUDE.md §4, pricing / margin).
-- Measured before this ran: a Test Haulage Co user could read 2 raw rows,
-- both with a price on them.
--
-- The M3 app no longer needs the policy. Its transporter inbox reads
-- `list_transporter_dispatches` (20261214107000), which returns the dispatch
-- facts without the price. Every other app read of this table filters on
-- requesting_company_id, buyer_company_id or created_by, which the remaining
-- `transportation_requests_select` policy already covers. There are no views or
-- invoker-rights functions over the table, and no other policy uses the helper.
--
-- Known cost, accepted: the shipping app's transporter inbox still embeds this
-- table, so it shows no dispatched requests until it reads the RPC the same way.
--
-- `can_view_request_via_dispatch` itself is kept. It returns only a boolean,
-- and keeping it makes a rollback a single `create policy`.

drop policy if exists transportation_requests_select_dispatched
  on public.transportation_requests;

do $$
begin
  if exists (select 1 from pg_policies
              where schemaname = 'public'
                and tablename = 'transportation_requests'
                and policyname = 'transportation_requests_select_dispatched') then
    raise exception 'transportation_requests_select_dispatched is still present';
  end if;
end $$;

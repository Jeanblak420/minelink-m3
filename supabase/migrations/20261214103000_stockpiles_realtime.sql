-- The order's live fill is live.
--
-- `stockpiles` was never in the supabase_realtime publication, so the buyer's
-- and transporter's "live fill" (OrderFillLine) only changed when the page was
-- reloaded -- while the supervisor's +30 t "ready to collect" alert told them
-- to look. Realtime enforces the table's existing RLS on every change it
-- delivers (the linked buyer and the dispatched transporter may read the
-- order's pile; the mine reads its own), so publishing it widens nothing.
--
-- Approved by Jean 2026-12-14, applied from the M3 project.

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'stockpiles'
  ) then
    alter publication supabase_realtime add table public.stockpiles;
  end if;
end;
$$;

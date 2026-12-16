-- The buyer's rate no longer rides into the transaction the transporter reads.
--
-- accept_request_dispatch copied transportation_requests.rate into every new
-- transactions.metadata as 'rate'. transactions_select_company_staff lets the
-- transporter's staff read their own transactions, so the buyer's figure sat
-- one field away from the transporter's own price -- the admin's margin by
-- subtraction, which CLAUDE.md §4 says the transporter must never see.
-- Nothing reads metadata->'rate': no SQL function (checked pg_proc) and no
-- Dart in either app (checked both lib/ trees), 2026-12-14.
--
-- 1. accept_request_dispatch stops writing it (catalog patch, anchor asserted).
-- 2. The 3 transactions that already carry it lose the key.
--
-- This is the transaction half of Phase 5's "transporter can read the buyer's
-- rate". The request-row half (transportation_requests_select_dispatched) is
-- separate.
--
-- Approved by Jean 2026-12-14, applied from the M3 project.

do $mig$
declare
  v_def text;
  v_anchor text := $a$'rate', v_req.rate, $a$;
  v_hits int;
begin
  v_def := pg_get_functiondef('public.accept_request_dispatch(uuid,uuid[])'::regprocedure);
  v_hits := (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor);
  if v_hits <> 1 then
    raise exception 'accept_request_dispatch rate anchor found % times, expected 1', v_hits;
  end if;
  execute replace(v_def, v_anchor, '');
end;
$mig$;

update public.transactions
   set metadata = metadata - 'rate'
 where metadata ? 'rate';

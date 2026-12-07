-- Avoid a PL/pgSQL variable/column name collision in save_body_metrics.
begin;

create or replace function public.save_body_metrics(
  current_weight double precision,
  height double precision,
  target_weight double precision,
  goal_start double precision
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  insert into public.body_metrics (
    user_id, current_weight_kg, height_cm, target_weight_kg, goal_start_kg
  )
  values (v_user_id, current_weight, height, target_weight, goal_start)
  on conflict (user_id) do update set
    current_weight_kg = excluded.current_weight_kg,
    height_cm = excluded.height_cm,
    target_weight_kg = excluded.target_weight_kg,
    goal_start_kg = excluded.goal_start_kg,
    updated_at = now();

  insert into public.weight_logs (user_id, weight_kg)
  values (v_user_id, current_weight);
end;
$$;

revoke all on function public.save_body_metrics(
  double precision, double precision, double precision, double precision
) from public;
grant execute on function public.save_body_metrics(
  double precision, double precision, double precision, double precision
) to authenticated;

commit;

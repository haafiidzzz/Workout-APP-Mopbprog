begin;

create table if not exists public.user_challenges (
  user_id uuid not null references auth.users (id) on delete cascade,
  challenge_id text not null
    check (challenge_id in ('push-100', 'plank-300', 'squat-150')),
  joined_at timestamptz not null default now(),
  primary key (user_id, challenge_id)
);

alter table public.user_challenges enable row level security;

drop policy if exists "Users can view their challenge memberships"
  on public.user_challenges;
create policy "Users can view their challenge memberships"
  on public.user_challenges for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can join challenges"
  on public.user_challenges;
create policy "Users can join challenges"
  on public.user_challenges for insert to authenticated
  with check ((select auth.uid()) = user_id);

grant select, insert on public.user_challenges to authenticated;

create or replace function public.get_challenge_leaderboard(p_challenge_id text)
returns table (user_id uuid, username text, value bigint, joined_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_exercise_type text;
  v_target_days integer := 7;
begin
  v_exercise_type := case p_challenge_id
    when 'push-100' then 'pushUp'
    when 'plank-300' then 'plank'
    when 'squat-150' then 'squat'
    else null
  end;

  if v_exercise_type is null then
    raise exception 'Unknown challenge';
  end if;

  return query
    select uc.user_id,
      coalesce(p.username, 'unknown')::text,
      coalesce(sum(
        case
          when v_exercise_type = 'pushUp' then s.push_ups
          when v_exercise_type = 'plank' then s.hold_seconds
          else s.reps
        end
      ), 0)::bigint as value,
      uc.joined_at
    from public.user_challenges uc
    left join public.profiles p on p.id = uc.user_id
    left join public.workout_sessions s
      on s.user_id = uc.user_id
      and s.exercise_type = v_exercise_type
      and s.timestamp >= uc.joined_at
      and s.timestamp < uc.joined_at + make_interval(days => v_target_days)
      and s.timestamp <= now()
    where uc.challenge_id = p_challenge_id
    group by uc.user_id, p.username, uc.joined_at
    order by 3 desc, 4 asc
    limit 100;
end;
$$;

revoke all on function public.get_challenge_leaderboard(text) from public;
grant execute on function public.get_challenge_leaderboard(text) to authenticated;

commit;

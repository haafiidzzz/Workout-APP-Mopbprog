create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null default 'User',
  username text,
  avatar_path text,
  fitness_goal text not null default 'maintain',
  total_push_ups integer not null default 0 check (total_push_ups >= 0),
  total_pull_ups integer not null default 0 check (total_pull_ups >= 0),
  achievements integer not null default 0 check (achievements >= 0),
  daily_goal integer not null default 50 check (daily_goal > 0),
  weekly_goal integer not null default 300 check (weekly_goal > 0),
  weekly_workout_goal integer not null default 3
    check (weekly_workout_goal between 1 and 7),
  created_at timestamptz not null default now()
);

alter table public.profiles
  add column if not exists username text;
alter table public.profiles
  add column if not exists avatar_path text;
alter table public.profiles
  add column if not exists fitness_goal text not null default 'maintain';
update public.profiles
set username = 'user_' || substr(replace(id::text, '-', ''), 1, 12)
where username is null or btrim(username) = '';
alter table public.profiles
  alter column username set not null;
alter table public.profiles
  drop constraint if exists profiles_username_format_check;
alter table public.profiles
  add constraint profiles_username_format_check
  check (username = lower(username) and username ~ '^[a-z0-9._]{3,30}$');
alter table public.profiles
  drop constraint if exists profiles_fitness_goal_check;
alter table public.profiles
  add constraint profiles_fitness_goal_check
  check (fitness_goal in ('cut', 'bulk', 'maintain'));
create unique index if not exists profiles_username_unique_idx
  on public.profiles (lower(username));

alter table public.profiles
  add column if not exists weekly_workout_goal integer not null default 3
    check (weekly_workout_goal between 1 and 7);

create table if not exists public.workout_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  exercise_type text not null default 'pushUp'
    check (exercise_type in (
      'pushUp', 'pullUp', 'sitUp', 'squat', 'plank',
      'jumpingJack', 'gluteBridge', 'bicepsCurl',
      'kneePushUp', 'splitSquat', 'standingKneeRaise'
    )),
  push_ups integer not null default 0 check (push_ups >= 0),
  pull_ups integer not null default 0 check (pull_ups >= 0),
  reps integer not null default 0 check (reps >= 0),
  hold_seconds integer not null default 0 check (hold_seconds >= 0),
  duration text not null default '0m 0s',
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  timestamp timestamptz not null default now(),
  legacy_id text,
  unique (user_id, legacy_id)
);

alter table public.workout_sessions
  add column if not exists reps integer not null default 0 check (reps >= 0);
alter table public.workout_sessions
  add column if not exists hold_seconds integer not null default 0
    check (hold_seconds >= 0);
alter table public.workout_sessions
  drop constraint if exists workout_sessions_exercise_type_check;
alter table public.workout_sessions
  add constraint workout_sessions_exercise_type_check
  check (exercise_type in (
      'pushUp', 'pullUp', 'sitUp', 'squat', 'plank',
      'jumpingJack', 'gluteBridge', 'bicepsCurl',
      'kneePushUp', 'splitSquat', 'standingKneeRaise'
    ));

create index if not exists workout_sessions_user_timestamp_idx
  on public.workout_sessions (user_id, timestamp desc);

create table if not exists public.body_metrics (
  user_id uuid primary key references auth.users (id) on delete cascade,
  current_weight_kg double precision not null
    check (current_weight_kg between 30 and 300),
  height_cm double precision not null check (height_cm between 100 and 250),
  target_weight_kg double precision not null
    check (target_weight_kg between 30 and 300),
  goal_start_kg double precision not null
    check (goal_start_kg between 30 and 300),
  updated_at timestamptz not null default now()
);

create table if not exists public.weight_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  weight_kg double precision not null check (weight_kg between 30 and 300),
  timestamp timestamptz not null default now(),
  legacy_id text,
  unique (user_id, legacy_id)
);

create table if not exists public.user_challenges (
  user_id uuid not null references auth.users (id) on delete cascade,
  challenge_id text not null
    check (challenge_id in ('push-100', 'plank-300', 'squat-150')),
  joined_at timestamptz not null default now(),
  primary key (user_id, challenge_id)
);

create index if not exists weight_logs_user_timestamp_idx
  on public.weight_logs (user_id, timestamp desc);

alter table public.profiles enable row level security;
alter table public.workout_sessions enable row level security;
alter table public.body_metrics enable row level security;
alter table public.weight_logs enable row level security;
alter table public.user_challenges enable row level security;

drop policy if exists "Authenticated users can view leaderboard profiles"
  on public.profiles;
create policy "Authenticated users can view leaderboard profiles"
  on public.profiles for select to authenticated using (true);

drop policy if exists "Users can create their own profile" on public.profiles;
create policy "Users can create their own profile"
  on public.profiles for insert to authenticated
  with check ((select auth.uid()) = id);

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
  on public.profiles for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

revoke update on public.profiles from authenticated;
grant update (
  name, username, avatar_path, fitness_goal, daily_goal, weekly_goal,
  weekly_workout_goal
)
  on public.profiles to authenticated;
grant select, insert on public.profiles to authenticated;

drop policy if exists "Users can view their challenge memberships"
  on public.user_challenges;
create policy "Users can view their challenge memberships"
  on public.user_challenges for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists "Users can join challenges" on public.user_challenges;
create policy "Users can join challenges"
  on public.user_challenges for insert to authenticated
  with check ((select auth.uid()) = user_id);
grant select, insert on public.user_challenges to authenticated;

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', false)
on conflict (id) do update set public = false;

drop policy if exists "Authenticated users can view profile avatars"
  on storage.objects;
create policy "Authenticated users can view profile avatars"
  on storage.objects for select to authenticated
  using (bucket_id = 'avatars');
drop policy if exists "Users can upload their own profile avatars"
  on storage.objects;
create policy "Users can upload their own profile avatars"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists "Users can update their own profile avatars"
  on storage.objects;
create policy "Users can update their own profile avatars"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
drop policy if exists "Users can delete their own profile avatars"
  on storage.objects;
create policy "Users can delete their own profile avatars"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Users can manage their own workout sessions"
  on public.workout_sessions;
create policy "Users can manage their own workout sessions"
  on public.workout_sessions for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can manage their own body metrics"
  on public.body_metrics;
create policy "Users can manage their own body metrics"
  on public.body_metrics for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can manage their own weight logs"
  on public.weight_logs;
create policy "Users can manage their own weight logs"
  on public.weight_logs for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

grant select, insert, update, delete on public.workout_sessions to authenticated;
grant select, insert, update, delete on public.body_metrics to authenticated;
grant select, insert, update, delete on public.weight_logs to authenticated;

create or replace function public.create_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, name, username)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data ->> 'name', ''), 'User'),
    'user_' || substr(replace(new.id::text, '-', ''), 1, 12)
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.create_profile_for_new_user();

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

create or replace function public.increment_exercise_total(exercise_type text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  user_id uuid := auth.uid();
begin
  if user_id is null then
    raise exception 'Authentication required';
  end if;

  if exercise_type = 'pushUp' then
    update public.profiles
    set total_push_ups = total_push_ups + 1
    where id = user_id;
  elsif exercise_type = 'pullUp' then
    update public.profiles
    set total_pull_ups = total_pull_ups + 1
    where id = user_id;
  else
    raise exception 'Unsupported exercise type';
  end if;
end;
$$;

-- Saves one finished session exactly once. The client generates the id and
-- reuses it on retry, so a retried or double-tapped Finish never creates a
-- duplicate. Profile totals change in the same transaction, only when the row
-- is new, which keeps the all-time leaderboard consistent with the sessions.
create or replace function public.record_workout_session(
  p_session_id uuid,
  p_exercise_type text,
  p_reps integer,
  p_hold_seconds integer,
  p_duration_seconds integer
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_inserted integer;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_exercise_type not in (
      'pushUp', 'pullUp', 'sitUp', 'squat', 'plank',
      'jumpingJack', 'gluteBridge', 'bicepsCurl',
      'kneePushUp', 'splitSquat', 'standingKneeRaise'
    ) then
    raise exception 'Unsupported exercise type';
  end if;
  if p_reps < 0 or p_hold_seconds < 0 or p_duration_seconds < 0 then
    raise exception 'Workout values must not be negative';
  end if;

  insert into public.workout_sessions (
    id, user_id, exercise_type, push_ups, pull_ups, reps, hold_seconds,
    duration, duration_seconds
  )
  values (
    p_session_id,
    v_user_id,
    p_exercise_type,
    case when p_exercise_type = 'pushUp' then p_reps else 0 end,
    case when p_exercise_type = 'pullUp' then p_reps else 0 end,
    case when p_exercise_type = 'plank' then 0 else p_reps end,
    case when p_exercise_type = 'plank' then p_hold_seconds else 0 end,
    (p_duration_seconds / 60)::text || 'm ' || (p_duration_seconds % 60)::text || 's',
    p_duration_seconds
  )
  on conflict (id) do nothing;
  get diagnostics v_inserted = row_count;

  if v_inserted = 0 then
    if not exists (
      select 1 from public.workout_sessions
      where id = p_session_id and user_id = v_user_id
    ) then
      raise exception 'Session id already in use';
    end if;
    return false;
  end if;

  if p_exercise_type = 'pushUp' then
    update public.profiles
    set total_push_ups = total_push_ups + p_reps
    where id = v_user_id;
  elsif p_exercise_type = 'pullUp' then
    update public.profiles
    set total_pull_ups = total_pull_ups + p_reps
    where id = v_user_id;
  end if;
  return true;
end;
$$;

create or replace function public.get_pushup_leaderboard(
  start_time timestamptz default null
)
returns table (user_id uuid, name text, push_ups bigint)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.username,
    case
      when start_time is null then p.total_push_ups::bigint
      else coalesce(sum(s.push_ups), 0)::bigint
    end as push_ups
  from public.profiles p
  left join public.workout_sessions s
    on s.user_id = p.id
    and ($1 is null or s.timestamp >= $1)
  group by p.id, p.username, p.total_push_ups
  having case
    when $1 is null then p.total_push_ups > 0
    else coalesce(sum(s.push_ups), 0) > 0
  end
  order by push_ups desc
  limit 100;
$$;

revoke all on function public.get_pushup_leaderboard(timestamptz) from public;
grant execute on function public.get_pushup_leaderboard(timestamptz)
  to authenticated;
revoke all on function public.save_body_metrics(
  double precision, double precision, double precision, double precision
) from public;
grant execute on function public.save_body_metrics(
  double precision, double precision, double precision, double precision
) to authenticated;
revoke all on function public.record_workout_session(
  uuid, text, integer, integer, integer
) from public;
grant execute on function public.record_workout_session(
  uuid, text, integer, integer, integer
) to authenticated;
revoke all on function public.increment_exercise_total(text) from public;
grant execute on function public.increment_exercise_total(text) to authenticated;

create or replace function public.get_exercise_leaderboard(
  selected_start_time timestamptz default null,
  selected_exercise_type text default 'pushUp'
)
returns table (user_id uuid, name text, value bigint)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id,
    p.username,
    case selected_exercise_type
      when 'pushUp' then
        case when selected_start_time is null then p.total_push_ups::bigint
        else coalesce(sum(s.push_ups), 0)::bigint end
      when 'pullUp' then
        coalesce(sum(s.pull_ups), 0)::bigint
      when 'plank' then
        coalesce(sum(s.hold_seconds), 0)::bigint
      else
        coalesce(sum(s.reps), 0)::bigint
    end as value
  from public.profiles p
  left join public.workout_sessions s
    on s.user_id = p.id
    and s.exercise_type = selected_exercise_type
    and (
      selected_start_time is null
      or s.timestamp >= selected_start_time
    )
  group by p.id, p.username, p.total_push_ups
  having case selected_exercise_type
    when 'pushUp' then
      case when selected_start_time is null then p.total_push_ups > 0
      else coalesce(sum(s.push_ups), 0) > 0 end
    when 'pullUp' then coalesce(sum(s.pull_ups), 0) > 0
    when 'plank' then coalesce(sum(s.hold_seconds), 0) > 0
    else coalesce(sum(s.reps), 0) > 0
  end
  order by value desc
  limit 100;
$$;

revoke all on function public.get_exercise_leaderboard(timestamptz, text) from public;
grant execute on function public.get_exercise_leaderboard(timestamptz, text)
  to authenticated;

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  delete from storage.objects
  where bucket_id = 'avatars'
    and name like auth.uid()::text || '/%';
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;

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

do $$
begin
  alter publication supabase_realtime add table
    public.profiles, public.workout_sessions, public.body_metrics, public.weight_logs;
exception
  when duplicate_object then null;
  when undefined_object then null;
end;
$$;

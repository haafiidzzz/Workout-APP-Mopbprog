-- Add three equipment-free movements. Keep legacy exercise values for saved sessions.
begin;

alter table public.workout_sessions
  drop constraint if exists workout_sessions_exercise_type_check;
alter table public.workout_sessions
  add constraint workout_sessions_exercise_type_check
  check (exercise_type in (
    'pushUp', 'pullUp', 'sitUp', 'squat', 'plank',
    'jumpingJack', 'gluteBridge', 'bicepsCurl',
    'kneePushUp', 'splitSquat', 'standingKneeRaise'
  ));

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

commit;

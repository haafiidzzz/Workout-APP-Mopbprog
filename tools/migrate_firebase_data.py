import argparse
import os
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import firebase_admin
from firebase_admin import auth, credentials, firestore
from supabase import create_client


def value(record: Any, key: str, default: Any = None) -> Any:
    if isinstance(record, dict):
        return record.get(key, default)
    return getattr(record, key, default)


def integer(raw: Any, default: int = 0) -> int:
    return int(raw) if isinstance(raw, (int, float)) else default


def timestamp(raw: Any) -> str | None:
    if isinstance(raw, datetime):
        date = raw if raw.tzinfo else raw.replace(tzinfo=timezone.utc)
        return date.astimezone(timezone.utc).isoformat()
    if isinstance(raw, str):
        parsed = datetime.fromisoformat(raw.replace("Z", "+00:00"))
        date = parsed if parsed.tzinfo else parsed.replace(tzinfo=timezone.utc)
        return date.astimezone(timezone.utc).isoformat()
    return None


def batches(rows: list[dict[str, Any]], size: int = 500):
    for offset in range(0, len(rows), size):
        yield rows[offset : offset + size]


def supabase_users(client: Any) -> dict[str, str]:
    users_by_email: dict[str, str] = {}
    page = 1
    while True:
        users = client.auth.admin.list_users(page=page, per_page=1000)
        users = value(users, "users", users)
        if not users:
            break
        for user in users:
            email = value(user, "email")
            confirmed = value(user, "email_confirmed_at") or value(
                user, "confirmed_at"
            )
            if not email or not confirmed:
                continue
            normalized = email.strip().lower()
            if normalized in users_by_email:
                raise RuntimeError(
                    "More than one confirmed Supabase account uses the same email."
                )
            users_by_email[normalized] = str(value(user, "id"))
        if len(users) < 1000:
            break
        page += 1
    return users_by_email


def metric_value(data: dict[str, Any], camel: str, snake: str) -> Any:
    return data.get(camel, data.get(snake))


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Copy Firebase workout and progress data into Supabase."
    )
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Write the migration. Without this flag, only inspect and count.",
    )
    args = parser.parse_args()

    firebase_key = os.environ.get("FIREBASE_SERVICE_ACCOUNT")
    supabase_url = os.environ.get("SUPABASE_URL")
    service_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY")
    if not firebase_key or not supabase_url or not service_key:
        raise SystemExit(
            "Set FIREBASE_SERVICE_ACCOUNT (path), SUPABASE_URL, and "
            "SUPABASE_SERVICE_ROLE_KEY in the local environment."
        )
    if not Path(firebase_key).is_file():
        raise SystemExit("FIREBASE_SERVICE_ACCOUNT must point to a local JSON file.")

    firebase_admin.initialize_app(
        credentials.Certificate(firebase_key),
        {"projectId": os.environ.get("FIREBASE_PROJECT_ID", "pushx-app")},
    )
    firestore_db = firestore.client()
    supabase = create_client(supabase_url, service_key)
    users_by_email = supabase_users(supabase)

    profiles_count = 0
    sessions_count = 0
    metrics_count = 0
    weight_logs_count = 0
    unmatched_count = 0

    for user_doc in firestore_db.collection("users").stream():
        legacy_uid = user_doc.id
        profile = user_doc.to_dict() or {}
        try:
            email = auth.get_user(legacy_uid).email
        except auth.UserNotFoundError:
            email = None
        new_user_id = users_by_email.get(email.strip().lower()) if email else None
        if not new_user_id:
            unmatched_count += 1
            continue

        profile_row = {
            "id": new_user_id,
            "name": profile.get("name") or "User",
            "total_push_ups": integer(profile.get("totalPushUps")),
            "total_pull_ups": integer(profile.get("totalPullUps")),
            "achievements": integer(profile.get("achievements")),
            "daily_goal": max(1, integer(profile.get("dailyGoal"), 50)),
            "weekly_goal": max(1, integer(profile.get("weeklyGoal"), 300)),
        }

        sessions = []
        for session_doc in user_doc.reference.collection("sessions").stream():
            row = session_doc.to_dict() or {}
            session_time = timestamp(row.get("timestamp"))
            if session_time is None:
                continue
            push_ups = integer(row.get("pushUps"))
            pull_ups = integer(row.get("pullUps"))
            raw_duration = row.get("duration", "0m 0s")
            duration_seconds = integer(
                row.get("durationSeconds"),
                integer(raw_duration) if isinstance(raw_duration, (int, float)) else 0,
            )
            duration_text = (
                f"{duration_seconds // 60}m {duration_seconds % 60}s"
                if isinstance(raw_duration, (int, float))
                else str(raw_duration)
            )
            sessions.append(
                {
                    "user_id": new_user_id,
                    "legacy_id": session_doc.id,
                    "exercise_type": row.get("exerciseType")
                    or ("pullUp" if pull_ups > 0 else "pushUp"),
                    "push_ups": push_ups,
                    "pull_ups": pull_ups,
                    "duration": duration_text,
                    "duration_seconds": duration_seconds,
                    "timestamp": session_time,
                }
            )

        metrics = {
            "currentWeightKg": profile.get("currentWeightKg"),
            "heightCm": profile.get("heightCm"),
            "targetWeightKg": profile.get("targetWeightKg"),
            "weightGoalStartKg": profile.get("weightGoalStartKg"),
        }
        metrics_doc = (
            user_doc.reference.collection("progress").document("bodyMetrics").get()
        )
        if metrics_doc.exists:
            metrics.update(metrics_doc.to_dict() or {})

        weight_logs = []
        for log_doc in user_doc.reference.collection("weightLogs").stream():
            row = log_doc.to_dict() or {}
            weight = row.get("weightKg", row.get("weight_kg"))
            log_time = timestamp(row.get("timestamp"))
            if weight is None or log_time is None:
                continue
            weight_logs.append(
                {
                    "user_id": new_user_id,
                    "legacy_id": log_doc.id,
                    "weight_kg": float(weight),
                    "timestamp": log_time,
                }
            )

        current_weight = metric_value(metrics, "currentWeightKg", "current_weight_kg")
        height_cm = metric_value(metrics, "heightCm", "height_cm")
        target_weight = metric_value(metrics, "targetWeightKg", "target_weight_kg")
        goal_start = metric_value(
            metrics, "weightGoalStartKg", "goal_start_kg"
        ) or current_weight

        if args.apply:
            supabase.table("profiles").upsert(profile_row).execute()
            for batch in batches(sessions):
                supabase.table("workout_sessions").upsert(
                    batch, on_conflict="user_id,legacy_id"
                ).execute()
            for batch in batches(weight_logs):
                supabase.table("weight_logs").upsert(
                    batch, on_conflict="user_id,legacy_id"
                ).execute()
            if (
                current_weight is not None
                and height_cm is not None
                and target_weight is not None
                and goal_start is not None
            ):
                supabase.table("body_metrics").upsert(
                    {
                        "user_id": new_user_id,
                        "current_weight_kg": float(current_weight),
                        "height_cm": float(height_cm),
                        "target_weight_kg": float(target_weight),
                        "goal_start_kg": float(goal_start),
                    },
                    on_conflict="user_id",
                ).execute()

        profiles_count += 1
        sessions_count += len(sessions)
        weight_logs_count += len(weight_logs)
        if (
            current_weight is not None
            and height_cm is not None
            and target_weight is not None
            and goal_start is not None
        ):
            metrics_count += 1

    mode = "Migrated" if args.apply else "Ready to migrate"
    print(
        f"{mode}: {profiles_count} profiles, {sessions_count} sessions, "
        f"{metrics_count} body metric records, {weight_logs_count} weight logs."
    )
    if unmatched_count:
        print(
            f"Skipped {unmatched_count} Firebase users without a matching, "
            "confirmed Supabase account using the same email."
        )
    if not args.apply:
        print("No data was written. Re-run with --apply to import it.")


if __name__ == "__main__":
    main()

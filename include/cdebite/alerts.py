"""Failure / success notifications.

Posts to Slack when SLACK_WEBHOOK_URL is set. Without it the message is only
written to the task log, so the pipeline never breaks because of an alert.
"""

import os

import requests


def _post(text: str) -> None:
    print(text)
    url = os.getenv("SLACK_WEBHOOK_URL")
    if not url:
        return
    try:
        requests.post(url, json={"text": text}, timeout=10)
    except Exception as exc:  # an alert must never crash the pipeline
        print(f"Could not send Slack alert: {exc}")


def notify_failure(context) -> None:
    ti = context["task_instance"]
    run_id = context.get("run_id") or context["dag_run"].run_id
    _post(
        f":red_circle: CDEBite pipeline FAILED | dag={ti.dag_id} | task={ti.task_id} "
        f"| run={run_id} | attempt={ti.try_number}"
    )


def notify_success(context) -> None:
    dag_run = context["dag_run"]
    _post(
        f":white_check_mark: CDEBite pipeline succeeded | dag={dag_run.dag_id} | run={dag_run.run_id}"
    )

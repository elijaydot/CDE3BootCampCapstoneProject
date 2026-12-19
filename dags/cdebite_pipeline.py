"""CDEBite end-to-end pipeline.

    extract (postgres x6, s3, sheets)  ->  load raw into Redshift
        ->  dbt staging -> intermediate -> core -> marts  ->  quality checks

Best practices built in
  * Idempotent  : every task can be re-run for the same date and gives the same result
                  (deterministic lake paths, delete-then-COPY, dbt rebuilds).
  * Incremental : Postgres tables are pulled for the run's data interval only
                  (tick "full_refresh" when triggering by hand to pull everything).
  * Retries     : 3 retries with exponential back-off on every task.
  * Alerting    : failures (and the final success) go to Slack, if configured.
"""

from __future__ import annotations

from datetime import timedelta
from itertools import pairwise

import pendulum
from airflow.providers.standard.operators.bash import BashOperator
from airflow.providers.standard.operators.empty import EmptyOperator
from airflow.sdk import DAG, Param, TaskGroup
from airflow.timetables.interval import CronDataIntervalTimetable
from cdebite.alerts import notify_failure, notify_success

PY = "/home/airflow/pipeline_venv/bin/python"

# table -> is it extracted incrementally? (couriers has no change column: full copy)
POSTGRES_TABLES = {
    "couriers": False,
    "users": True,
    "restaurants": True,
    "orders": True,
    "payments": True,
    "order_items": True,
}

DEFAULT_ARGS = {
    "owner": "data-engineering",
    "retries": 3,
    "retry_delay": timedelta(minutes=2),
    "retry_exponential_backoff": True,
    "max_retry_delay": timedelta(minutes=15),
    "execution_timeout": timedelta(hours=1),
    "on_failure_callback": notify_failure,
}


def extract_postgres_cmd(table: str, incremental: bool) -> str:
    cmd = f"{PY} -m cdebite.extract_postgres {table} --load-date " + "{{ ds }}"
    if incremental:
        cmd += (
            " {% if not params.full_refresh %}"
            "--start {{ data_interval_start | ds }} --end {{ data_interval_end | ds }}"
            "{% endif %}"
        )
    return cmd


with DAG(
    dag_id="cdebite_pipeline",
    description="Source systems -> S3 raw lake -> Redshift -> dbt models -> quality checks",
    schedule=CronDataIntervalTimetable("0 6 * * *", timezone="UTC"),
    start_date=pendulum.datetime(2026, 12, 1, tz="UTC"),
    catchup=False,
    max_active_runs=1,
    default_args=DEFAULT_ARGS,
    params={
        "full_refresh": Param(
            False,
            type="boolean",
            description="Pull ALL rows from Postgres instead of just this run's interval.",
        )
    },
    on_success_callback=notify_success,
    tags=["cdebite", "capstone"],
) as dag:
    start = EmptyOperator(task_id="start")
    end = EmptyOperator(task_id="end")

    with TaskGroup("extract") as extract:
        for table, incremental in POSTGRES_TABLES.items():
            BashOperator(
                task_id=f"postgres_{table}",
                bash_command=extract_postgres_cmd(table, incremental),
            )
        BashOperator(task_id="s3_telemetry", bash_command=f"{PY} -m cdebite.extract_s3")
        BashOperator(task_id="google_sheets", bash_command=f"{PY} -m cdebite.extract_sheets")

    load_raw = BashOperator(
        task_id="load_raw_to_redshift",
        bash_command=f"{PY} -m cdebite.load_redshift load",
    )

    dbt_tasks = [
        BashOperator(
            task_id=f"dbt_build_{layer}",
            bash_command=f"{PY} -m cdebite.dbt_cli build --select {layer}",
        )
        for layer in ("staging", "intermediate", "core", "marts")
    ]

    quality_checks = BashOperator(
        task_id="dbt_quality_checks",
        bash_command=f"{PY} -m cdebite.dbt_cli test --select test_type:singular",
    )

    start >> extract >> load_raw >> dbt_tasks[0]
    for upstream, downstream in pairwise(dbt_tasks):
        upstream >> downstream
    dbt_tasks[-1] >> quality_checks >> end

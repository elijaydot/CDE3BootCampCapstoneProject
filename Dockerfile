# One image with everything the pipeline needs: Airflow + our Python code + dbt project.
FROM apache/airflow:3.1.8-python3.12

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends git \
    && rm -rf /var/lib/apt/lists/*
USER airflow

# Our extractors, loader and dbt live in their OWN virtualenv, so their
# dependencies can never clash with Airflow's.
COPY requirements.txt /tmp/requirements.txt
RUN python -m venv /home/airflow/pipeline_venv \
    && /home/airflow/pipeline_venv/bin/pip install --no-cache-dir -r /tmp/requirements.txt

ENV PYTHONPATH=/opt/airflow/include

# Code only. Secrets are NEVER baked in (see .dockerignore) - they arrive at run time.
COPY --chown=airflow:root include/ /opt/airflow/include/
COPY --chown=airflow:root dbt_cdebite/ /opt/airflow/dbt_cdebite/
COPY --chown=airflow:root dags/ /opt/airflow/dags/

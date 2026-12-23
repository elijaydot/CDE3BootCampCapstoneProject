# CDEBite Data Platform

> An end-to-end, cloud-based data pipeline for **CDEBite**, a food-delivery platform in Portugal. It ingests 12 raw data sources into a Parquet data lake, loads them into **Amazon Redshift Serverless**, models them with **dbt**, orchestrates everything with **Apache Airflow**, ships as a **Docker** image, and is deployed and checked with **GitHub Actions** and **Terraform**.

[![CI](https://github.com/elijaydot/CDE3BootCampCapstoneProject/actions/workflows/ci.yml/badge.svg)](https://github.com/elijaydot/CDE3BootCampCapstoneProject/actions/workflows/ci.yml)
[![CD](https://github.com/elijaydot/CDE3BootCampCapstoneProject/actions/workflows/cd.yml/badge.svg)](https://github.com/elijaydot/CDE3BootCampCapstoneProject/actions/workflows/cd.yml)
![Python](https://img.shields.io/badge/python-3.12-blue)
![dbt](https://img.shields.io/badge/dbt-1.11-orange)
![Airflow](https://img.shields.io/badge/airflow-3.1-017CEE)
![Terraform](https://img.shields.io/badge/terraform-IaC-7B42BC)

Capstone project for **Core Data Engineers (CDE) Bootcamp, Cohort 3**.
Docker image: [`pranadot/cdebite-pipeline`](https://hub.docker.com/r/pranadot/cdebite-pipeline) on Docker Hub.

### Documents for management

| Document | What it is |
|---|---|
| [Management presentation (Google Slides)](https://docs.google.com/presentation/d/1EuTrjxDP0C3Ojm-_2Yzs7px934mbvltncZX-v69i7QQ/edit?usp=sharing) | 13-slide summary for leadership: what was built, four findings, six actions. An editable PowerPoint copy is in [`docs/presentation/`](docs/presentation/CDEBite_management_presentation.pptx). |
| [Insights and recommendations (Google Doc)](https://docs.google.com/document/d/1B-XoaR1SKkM4bEh0Ub-_RdL5jr7aRbBBO4M19i5nVYs/edit?usp=sharing) | Detailed findings by area, six prioritised actions, and the assumptions behind them. A short version is in [section 15](#15-key-findings-for-management). |
| [Business definitions used](#8-business-rules-and-assumptions) | The definitions of late delivery, peak hours, margin and more, chosen where the brief is open. |
| [Interactive architecture blueprint](docs/architecture/cdebite_blueprint.html) | Clickable as-built diagram (download and open in a browser). |

---

## Table of contents

1. [What is this project? (plain English)](#1-what-is-this-project-plain-english)
2. [Architecture](#2-architecture)
3. [Tool choices and why](#3-tool-choices-and-why)
4. [Repository structure](#4-repository-structure)
5. [The 12 data sources](#5-the-12-data-sources)
6. [How the data flows, layer by layer](#6-how-the-data-flows-layer-by-layer)
7. [Data model (star schema)](#7-data-model-star-schema)
8. [Business rules and assumptions](#8-business-rules-and-assumptions)
9. [Data quality](#9-data-quality)
10. [Orchestration with Airflow](#10-orchestration-with-airflow)
11. [CI/CD with GitHub Actions](#11-cicd-with-github-actions)
12. [Infrastructure as code with Terraform](#12-infrastructure-as-code-with-terraform)
13. [Security and secrets](#13-security-and-secrets)
14. [Setup guide, step by step (Windows / PowerShell)](#14-setup-guide-step-by-step-windows--powershell)
15. [Key findings for management](#15-key-findings-for-management)
16. [Troubleshooting](#16-troubleshooting)
17. [Limitations and future improvements](#17-limitations-and-future-improvements)
18. [Glossary](#18-glossary)

---

## 1. What is this project? (plain English)

CDEBite is a food-delivery company. Customers order from restaurants, couriers deliver, and everything is recorded in many different systems: a production database, files in cloud storage, and spreadsheets kept by finance and operations. Management cannot answer simple questions because the data lives in twelve separate places and nobody trusts the numbers.

This project builds the **single, trusted place** for that data and the automated machinery that keeps it fresh.

Think of it as a **water treatment plant**:

| Water plant | This project |
|---|---|
| Rivers and wells (many sources) | Supabase Postgres, S3 files, Google Sheets |
| Intake pipes | Python extractors |
| Raw reservoir (water kept exactly as received) | **Raw layer**: Parquet files in S3 |
| Treatment stages (filter, clean, test) | **dbt**: staging, intermediate, core, marts |
| Clean water tank | **Amazon Redshift** warehouse |
| Taps in every building | Business-ready tables for analysts and dashboards |
| Control room with alarms | **Airflow** (schedule, retries, Slack alerts) |

### The four business problems it solves

| # | Pain point at CDEBite | What answers it |
|---|---|---|
| 1 | "Are we actually making money on each order?" | `mart_order_profitability`, `mart_labour_economics` |
| 2 | "Why are deliveries late, and where?" | `mart_delivery_performance` |
| 3 | "Do our promo codes pay for themselves?" | `mart_promo_performance` |
| 4 | "Where do customers drop off in the app?" | `mart_funnel_daily` |

A fifth mart, `mart_pipeline_reconciliation`, proves that no rows were lost between layers, and `dq_order_issues` lists orders with data problems instead of hiding them.

---

## 2. Architecture

### 2.1 The big picture (high-resolution)

[![CDEBite architecture overview](docs/architecture/cdebite_architecture.png)](docs/architecture/cdebite_architecture.png)

*Click the image to open it at full resolution (4980 x 3300 px).*

**Interactive version:** [`docs/architecture/cdebite_blueprint.html`](docs/architecture/cdebite_blueprint.html) is a clickable, as-built architecture explorer. Download it (or clone the repo) and open it in a browser; GitHub shows HTML files as source, so it will not render on the repository page. It has seven views: overview, ingestion, dbt modelling, data model, Airflow DAG, platform and delivery, and findings. Click any block to see what it is, why it exists, how it is built, its limits and the proof that it works.

### 2.2 Detailed flow (as built)

```mermaid
flowchart LR
    subgraph SRC["Sources (read-only)"]
        PG[("Supabase Postgres<br/>6 tables")]
        S3S[("S3 bucket<br/>2 Parquet entities<br/>app events, GPS pings")]
        GS[["Google Sheets<br/>4 sheets"]]
    end

    subgraph EXT["Extract (Python)"]
        E1["extract_postgres.py<br/>incremental watermark"]
        E2["extract_s3.py"]
        E3["extract_sheets.py"]
    end

    subgraph LAKE["Raw data lake (S3, Parquet)"]
        RAW[("raw/postgres/...<br/>raw/s3/...<br/>raw/sheets/...<br/>raw/_manifests/")]
    end

    subgraph DW["Amazon Redshift Serverless"]
        RD["raw_data"]
        STG["staging<br/>clean + typed"]
        INT["intermediate<br/>business logic"]
        CORE["core<br/>dims + facts"]
        MARTS["marts<br/>answers"]
        RD --> STG --> INT --> CORE --> MARTS
    end

    PG --> E1 --> RAW
    S3S --> E2 --> RAW
    GS --> E3 --> RAW
    RAW -- "COPY" --> RD

    AF{{"Apache Airflow<br/>daily 06:00 UTC<br/>retries + Slack alerts"}}
    AF -. orchestrates .-> EXT
    AF -. orchestrates .-> DW

    MARTS --> BI["Analysts, dashboards,<br/>management insights"]
```

**Supporting platform**

```mermaid
flowchart LR
    DEV["Developer pushes to GitHub"] --> CI["CI: ruff lint, dbt compile,<br/>terraform fmt, docker build"]
    CI -- "green on main" --> CD["CD: build + push image"]
    CD --> HUB[("Docker Hub<br/>pranadot/cdebite-pipeline")]
    TF["Terraform"] --> AWS["AWS: S3 lake, Redshift Serverless,<br/>VPC, IAM, budget"]
    TF --> STATE[("S3 remote state")]
```

Everything in AWS (bucket, warehouse, network, IAM roles and users, budget) is created by Terraform, never by clicking in the console. The one deliberate exception is the pipeline user's access key (see section 12).

---

## 3. Tool choices and why

| Layer | Tool | Why this tool |
|---|---|---|
| Source database | Supabase Postgres | Given by the brief (production-like OLTP data). |
| Extraction | Python 3.12, `psycopg2`, `boto3`, `gspread`, `pyarrow` | Simple, testable, no licence cost. Each extractor is a small command-line program. |
| Lake format | **Parquet** in S3 | Columnar, compressed, cheap, readable by almost every engine (Redshift, Athena, Spark). |
| Warehouse | **Amazon Redshift Serverless** | Standard AWS warehouse; serverless means no cluster to babysit; a daily usage cap (20 RPU-hours) protects the budget. It loads Parquet directly from S3 with `COPY`. |
| Transformation | **dbt** (core 1.11 + dbt-redshift) | SQL models in version control, built-in tests, automatic documentation and lineage. |
| Orchestration | **Apache Airflow 3.1** | Industry standard: schedules, retries, backfills, alerting, and a UI to see what ran. |
| Containers | **Docker** and Docker Compose | "Works on my machine" becomes "works everywhere". The image bundles Airflow plus the project code. |
| CI/CD | **GitHub Actions** | Lives next to the code. Free for public repos. |
| Infrastructure | **Terraform** | Repeatable, reviewable infrastructure; remote state in S3 with locking. |
| Registry | Docker Hub | Free, simple, public image for reviewers. |
| Alerts | Slack incoming webhook (optional) | Failures reach people where they work. |

**Why a lake *and* a warehouse?** The lake keeps an untouched, replayable copy of every source row (cheap, safe, can always be rebuilt). The warehouse holds the cleaned, modelled version that people query. If a business rule changes, we re-run dbt, not the extraction.

**Why not Airflow + Cosmos or dbt Cloud?** Fewer moving parts. Each dbt layer is one Airflow task (`BashOperator`), which is easy for a beginner to read. Cosmos is listed under future improvements.

---

## 4. Repository structure

```text
CDE3BootCampCapstoneProject/
├── README.md                    <- you are here
├── Dockerfile                   <- builds the pipeline + Airflow image
├── docker-compose.yml           <- runs Airflow locally (5 services)
├── requirements.txt             <- pinned Python dependencies
├── pyproject.toml               <- ruff (linter/formatter) settings
├── .env.example                 <- template of required settings (no secrets)
├── .gitignore / .dockerignore   <- keep secrets and junk out of Git and the image
│
├── include/cdebite/             <- the Python package (importable as `cdebite`)
│   ├── config.py                <- builds all connections from environment variables
│   ├── raw_writer.py            <- writes Parquet + metadata columns + manifests
│   ├── extract_postgres.py      <- one Postgres table -> raw lake (incremental)
│   ├── extract_s3.py            <- S3 telemetry -> raw lake
│   ├── extract_sheets.py        <- 4 Google Sheets -> raw lake
│   ├── load_redshift.py         <- create tables, COPY from lake, verify counts
│   ├── dbt_cli.py               <- runs dbt with credentials fetched securely
│   └── alerts.py                <- Slack notifications
│
├── dags/
│   └── cdebite_pipeline.py      <- the Airflow DAG (16 tasks)
│
├── dbt_cdebite/                 <- the dbt project
│   ├── dbt_project.yml          <- layers + business-rule variables
│   ├── profiles.yml             <- connection (reads env vars, no secrets)
│   ├── macros/                  <- reusable SQL (cleaning, time zones, peak hours)
│   ├── models/
│   │   ├── staging/             <- 12 stg_* models (one per source) + tests
│   │   ├── intermediate/        <- 7 int_* models (joins and business logic)
│   │   ├── core/                <- 4 dimensions + 6 facts
│   │   └── marts/               <- 7 business marts
│   └── tests/                   <- 6 singular (custom SQL) tests
│
├── docs/
│   ├── architecture/            <- architecture PNG and clickable blueprint (HTML)
│   └── presentation/            <- management presentation (editable PowerPoint)
│
├── infra/
│   ├── bootstrap/               <- Terraform stack 1: the state bucket
│   └── platform/                <- Terraform stack 2: lake, VPC, IAM, Redshift, budget
│
├── .github/workflows/
│   ├── ci.yml                   <- lint, compile, format-check, docker build
│   └── cd.yml                   <- build and push image to Docker Hub
│
└── scripts/
    *.py                        <- small helper scripts: check_sources, verify_lake,
                                    check_warehouse, check_marts, profile_raw, ...
```

---

## 5. The 12 data sources

| # | Entity | Origin | Grain / notes | Rows loaded |
|---|---|---|---|---|
| 1 | `users` | Supabase Postgres | one customer | 2,000 |
| 2 | `restaurants` | Supabase Postgres | one restaurant (commission, prep time, city) | 120 |
| 3 | `couriers` | Supabase Postgres | one courier (full copy each run) | 150 |
| 4 | `orders` | Supabase Postgres | one order | 15,500 |
| 5 | `order_items` | Supabase Postgres | one line on an order | 38,754 |
| 6 | `payments` | Supabase Postgres | one payment *attempt* | 17,327 |
| 7 | `app_events` | S3 Parquet | one app event (open, view, add, checkout, order) | 77,490 |
| 8 | `driver_gps_pings` | S3 Parquet | one GPS ping | 80,073 |
| 9 | restaurant commission contracts | Google Sheet | one contract version (history over time) | 240 |
| 10 | marketing campaigns / promos | Google Sheet | one promo code and its rule | 5 |
| 11 | courier shifts and incentives | Google Sheet | one courier shift | 3,472 |
| 12 | refund tickets | Google Sheet | one refund ticket | 662 |

The brief says "eleven entities" in one place and lists twelve in another; we ingest all twelve.

---

## 6. How the data flows, layer by layer

### 6.1 Raw layer: the lake (`S3`)

Rule number one: **keep the data exactly as received.** Nothing is cleaned or converted here.

- Every column is stored as **text** in Parquet. That means a bad value like `"N/A"` in a number column cannot crash an extraction; it is handled later, in dbt.
- Four **metadata columns** are added to every row:

| Column | Meaning |
|---|---|
| `_source` | `postgres`, `s3` or `sheets` |
| `_source_object` | table, file or sheet it came from |
| `_batch_id` | unique id of the extraction run |
| `_loaded_at` | UTC timestamp of the extraction |

- **Folder layout** (a deterministic path per entity and date):

```text
raw/postgres/<table>/load_date=YYYY-MM-DD/<table>.parquet
raw/s3/<entity>/year=YYYY/month=MM/day=DD/...
raw/sheets/<sheet_name>/load_date=YYYY-MM-DD/<sheet_name>.parquet
raw/_manifests/*.json            <- a receipt per run: what, how many rows, when
```

- **Idempotent**: running the same extraction twice for the same date writes the **same path**, so the file is overwritten, never duplicated.
- **Incremental**: Postgres tables are read with a **watermark** on `updated_at` (`order_items` uses `created_at`) plus a **1-day overlap** so late-arriving changes are never missed. `couriers` is small and is copied in full. Sheets and S3 are small and are re-read in full.

### 6.2 Warehouse load (`raw_data` schema in Redshift)

`load_redshift.py` creates one table per entity and fills it with `COPY ... FORMAT AS PARQUET`. Per entity it runs `DELETE` + `COPY` of the whole lake prefix **in a single transaction**, so a failed load leaves the old data intact and a repeat load gives identical results. After loading, `verify` compares row counts with the expected numbers.

> `raw` is a reserved word in Redshift, so the schema is called `raw_data`.

### 6.3 dbt layers

| Layer | Schema | Purpose |
|---|---|---|
| **staging** | `staging` | 1:1 with a source. Cast types, trim text, fix time zones, remove duplicates, rename columns. 12 models. |
| **intermediate** | `intermediate` | Joins and business logic that several outputs share (payments rolled up per order, refunds per order, contract in force at order time, courier shift matching, courier cost per order, delivery stage timings). |
| **core** | `core` | The **star schema**: conformed dimensions and facts. The "single source of truth". |
| **marts** | `marts` | Pre-aggregated, business-question tables ready for a BI tool. |

A custom macro `generate_schema_name` makes dbt write to exactly these schema names.

**Intermediate models:** `int_order_payments`, `int_order_refunds`, `int_order_contract`, `int_courier_shift_assignment`, `int_shift_costs`, `int_order_courier_cost`, `int_order_delivery`.

**Core models:** `dim_users`, `dim_restaurants`, `dim_couriers`, `dim_date`, `fct_orders`, `fct_order_items`, `fct_payments`, `fct_refunds`, `fct_app_events`, `fct_driver_gps_pings`.

**Marts:** `mart_order_profitability`, `mart_delivery_performance`, `mart_promo_performance`, `mart_funnel_daily`, `mart_labour_economics`, `mart_pipeline_reconciliation`, `dq_order_issues`.

---

## 7. Data model (star schema)

A simplified view (column lists are illustrative, see `dbt_cdebite/models/core/_core.yml` for the full documented columns).

```mermaid
erDiagram
    dim_users       ||--o{ fct_orders        : places
    dim_restaurants ||--o{ fct_orders        : receives
    dim_couriers    ||--o{ fct_orders        : delivers
    dim_date        ||--o{ fct_orders        : "order date"
    fct_orders      ||--|{ fct_order_items   : contains
    fct_orders      ||--o{ fct_payments      : "paid by"
    fct_orders      ||--o{ fct_refunds       : "may have"
    fct_orders      ||--o{ fct_driver_gps_pings : tracked_by
    fct_orders      ||--o{ fct_app_events    : "ends in"

    fct_orders {
        string order_id PK
        string user_id FK
        string restaurant_id FK
        string courier_id FK
        timestamp placed_at_utc
        numeric subtotal
        numeric discount
        numeric delivery_fee
        numeric commission
        numeric courier_cost
        numeric contribution_margin
        boolean is_late
        string delay_driver
    }
    dim_users {
        string user_id PK
        string email_hash
    }
    dim_restaurants {
        string restaurant_id PK
        string cuisine
        string city
    }
    dim_couriers {
        string courier_id PK
    }
```

`fct_orders` is the **wide fact**: one row per order, already carrying margin, delivery timing, delay driver and discount-variance columns, so most analysis needs no further joins.

---

## 8. Business rules and assumptions

The brief leaves some definitions open. These are the choices made here, stored as **dbt variables** in `dbt_project.yml` so they can be changed in one place and rebuilt. The same definitions appear on slide 12 of the management presentation and in the insights document, so every deliverable uses one set of rules.

| Topic | Rule used |
|---|---|
| **Late delivery** | Delivered more than **60 minutes** after being placed (`late_threshold_min`). |
| **Delay driver** | The stage that overshoots its benchmark the most: *dispatch wait* (benchmark 5 min), *restaurant prep* (benchmark = that restaurant's `avg_prep_time_mins`), or *courier transit* (benchmark 25 min). |
| **Peak hours** | 12:00-14:00 and 19:00-22:00, **Lisbon time**. |
| **Time zones** | All stored in UTC. Google Sheet timestamps have no zone, so they are read as **Europe/Lisbon** and converted to UTC. |
| **Contribution margin** | `commission` (rate × subtotal) `+ delivery fee − discount − approved refunds − courier cost`, for **delivered and paid orders only**. |
| **Courier cost per order** | The shift's base pay shared across the orders handled in that shift, plus any peak bonus. The shift is matched by courier and time overlap. |
| **Commission rate** | Contracts are versioned over time (slowly changing, "SCD type 2"). The rate in force on the **order date** is used. |
| **Failed payments** | An order can have several payment attempts. Only the successful one counts as revenue. |
| **Entities** | 12 sources are ingested: 6 Supabase tables, 2 S3 Parquet entities and 4 Google Sheets. |
| **Duplicates** | Duplicate GPS pings are removed in staging (832 removed: 80,073 → 79,241). |
| **Personal data (PII)** | Names, emails and phone numbers are **not** carried into the core layer; only an email hash is kept. |

---

## 9. Data quality

Quality is checked at four levels:

1. **Staging tests (40):** `unique`, `not_null`, `relationships`, `accepted_values` on keys and categories.
2. **Model tests** on the intermediate, core and marts layers (grain, keys, relationships). Every `dbt build` runs models and tests together; at the time of writing all layers pass with 0 failures.
3. **Singular tests (6):** custom SQL, e.g. totals reconcile, no negative durations. Two are *warn-level* source checks that flag but do not stop the pipeline. The DAG runs them in the last task, `dbt_quality_checks`.
4. **Reconciliation mart:** `mart_pipeline_reconciliation` compares row counts raw → staging → core for every entity. All match.

**Quarantine, not deletion.** `dq_order_issues` lists orders with problems so people can investigate them. Current findings:

| Issue | Orders | Meaning |
|---|---|---|
| `courier_without_shift_coverage` | 12,221 | Courier delivered outside any recorded shift hours. |
| `discount_differs_from_campaign_rule` | 3,508 | Applied discount does not match the campaign sheet. |

---

## 10. Orchestration with Airflow

The DAG `cdebite_pipeline` runs **every day at 06:00 UTC** and processes the previous data interval.

```mermaid
flowchart LR
    start --> PGX["extract: 6 x postgres_*"]
    start --> S3X["s3_telemetry"]
    start --> GSX["google_sheets"]
    PGX --> LOAD["load_raw_to_redshift"]
    S3X --> LOAD
    GSX --> LOAD
    LOAD --> STG["dbt_build_staging"]
    STG --> INT["dbt_build_intermediate"]
    INT --> CORE["dbt_build_core"]
    CORE --> MARTS["dbt_build_marts"]
    MARTS --> DQ["dbt_quality_checks"]
    DQ --> done["end"]
```

| Requirement | How it is met |
|---|---|
| **Idempotent** | Deterministic S3 paths; `DELETE`+`COPY` in one transaction; dbt rebuilds tables. Re-running any day gives the same result. |
| **Incremental** | Watermark on `updated_at` with 1-day overlap (Postgres). |
| **Retries** | 3 retries with exponential back-off on every task. |
| **Failure alerts** | A callback posts to Slack if `SLACK_WEBHOOK_URL` is set (it is skipped quietly otherwise). |
| **Backfill / reset** | Trigger with the `full_refresh` parameter to rebuild everything from scratch. |
| **Layer isolation** | Project code and dbt live in their own virtual environment inside the image, so Airflow's dependencies never clash with dbt's. |

For local development the UI runs without a login (`SimpleAuthManager`, all users admin). **Do not expose this setup to the internet.**

---

## 11. CI/CD with GitHub Actions

### CI (`.github/workflows/ci.yml`), runs on every push and pull request

| Job | What it checks |
|---|---|
| **Lint Python (ruff)** | Code style and common bugs; format check. |
| **dbt compile** | All models compile (uses dummy credentials, no database needed). |
| **Terraform fmt** | Infrastructure code is formatted. |
| **Docker build** | The image builds (not pushed). |

### CD (`.github/workflows/cd.yml`), runs after CI succeeds on `main`

Builds the image and pushes two tags to Docker Hub: `pranadot/cdebite-pipeline:latest` and `pranadot/cdebite-pipeline:<git-sha>`. The `<git-sha>` tag lets you roll back to an exact version.

**Repository secrets needed** (Settings → Secrets and variables → Actions): `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` (a Docker Hub *access token*, not your password).

```bash
docker pull pranadot/cdebite-pipeline:latest
```

---

## 12. Infrastructure as code with Terraform

Two small stacks. Splitting them avoids the chicken-and-egg problem of storing state in a bucket that does not exist yet.

| Stack | State | Creates |
|---|---|---|
| `infra/bootstrap` | local (one-off) | The S3 bucket that stores Terraform state. |
| `infra/platform` | **remote** (S3, with lockfile) | See below. |

**`infra/platform` creates:**

| File | Resources |
|---|---|
| `lake.tf` | Raw-lake S3 bucket (private, encrypted). |
| `network.tf` | VPC `10.20.0.0/16`, 3 subnets, internet gateway, route table, security group that allows port 5439 **only from your IP**. |
| `iam.tf` | A role Redshift assumes to read the lake (`COPY`). |
| `warehouse.tf` | Redshift Serverless namespace and workgroup (4 RPU), admin password stored in **AWS Secrets Manager**, daily usage limit (20 RPU-hours). |
| `pipeline_access.tf` | `cdebite-pipeline` **least-privilege IAM user** (lake read/write and read the warehouse secret only) and a **monthly cost budget** with email alerts at 80 % actual and 100 % forecast. |
| `outputs.tf` | Values you copy into `.env` (host, secret ARN, bucket name). |

### Why a separate pipeline user?

**Two identities, two jobs:** `cdebite-admin` (AdministratorAccess, AWS profile `platform`) is used only by a human to run Terraform, while `cdebite-pipeline` (AWS profile `cdebite-pipeline`) is the least-privilege identity the pipeline runs as, so a leaked pipeline key can touch one bucket and one secret, not the whole account.

The pipeline user can do only three things: list the lake bucket, read/write objects in it, and read one secret. Its access key is created by hand in the console so the **secret never appears in Terraform state**.

> **Which user am I?** `python scripts/check_warehouse.py` prints the *Redshift database* user (`cdebite_admin`), which is always the warehouse admin login and is unrelated to AWS users. To see the AWS identity in use, run `aws sts get-caller-identity --profile cdebite-pipeline`.

---

## 13. Security and secrets

> **Never commit keys.** This is the number-one rule of the project.

| Risk | Control |
|---|---|
| Secrets in Git | `.gitignore` excludes `.env`, `secrets/`, `*.json`, `*.pem`, `*.tfvars`, `*.tfstate*`, `logs/`. |
| Secrets in the Docker image | `.dockerignore` excludes the same files; the image contains code only. Credentials arrive at run time. |
| Warehouse exposed to the internet | Security group allows only `my_ip_cidr` (never `0.0.0.0/0`). |
| Over-powerful credentials | Pipeline uses the least-privilege `cdebite-pipeline` user. |
| Warehouse password | Generated by AWS and kept in Secrets Manager; never typed or stored in files. |
| Personal data | Masked in profiling scripts; excluded from `dim_users`. |
| Source database | Read-only access; the `auth.users` table is never touched. |
| Cost surprises | Redshift usage limit plus an AWS Budget alert. |
| Google Sheets | Copies live in a **private** Google account shared only with the service-account email. |

**Before every push**, run:

```powershell
git status
git diff --cached --name-only
```

and check that no `.env`, `.json` key, `.tfvars` or `.tfstate` file is listed.

---

## 14. Setup guide, step by step (Windows / PowerShell)

This guide assumes you have never seen the project. Allow about 2-3 hours the first time.

### 14.1 Prerequisites

| Tool | Check with | Install from |
|---|---|---|
| Git | `git --version` | git-scm.com |
| Python 3.12 | `python --version` | python.org |
| Docker Desktop | `docker --version` | docker.com |
| Terraform 1.11 or newer | `terraform -version` | developer.hashicorp.com/terraform |
| AWS CLI v2 | `aws --version` | aws.amazon.com/cli |
| VS Code (optional) | | code.visualstudio.com |

You also need: an **AWS account** with a payment method or credits (this project uses *your own* account for the lake and warehouse), a **Google account**, a **GitHub account**, a **Docker Hub account**, and the **source credentials** provided by the bootcamp (Supabase and the read-only S3 access).

### 14.2 Clone and create a virtual environment

```powershell
git clone https://github.com/elijaydot/CDE3BootCampCapstoneProject.git
cd CDE3BootCampCapstoneProject
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt
```

If PowerShell refuses to run the activate script: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

### 14.3 Configure AWS access

Create an IAM user for yourself with administrator rights (used only for Terraform), make an access key, then:

```powershell
aws configure --profile platform      # region: eu-central-1
aws sts get-caller-identity --profile platform
```

### 14.4 Create the infrastructure with Terraform

**Stack 1: state bucket (once)**

```powershell
cd infra\bootstrap
terraform init
terraform apply
cd ..\..
```

**Stack 2: platform**

Find your public IP (search "what is my ip"), then create `infra\platform\terraform.tfvars` (this file is git-ignored):

```hcl
my_ip_cidr   = "203.0.113.25/32"        # YOUR public IP followed by /32
budget_email = "you@example.com"        # where cost alerts go
```

Make sure the bucket name in `infra\platform\backend.tf` matches the state bucket created in stack 1, then:

```powershell
cd infra\platform
terraform init
terraform plan
terraform apply
terraform output
cd ..\..
```

Keep the outputs; you need them in step 14.6. If your home IP changes later, update `my_ip_cidr` and run `terraform apply` again.

**Pipeline user access key.** In the AWS console: **IAM → Users → `cdebite-pipeline` → Security credentials → Create access key (CLI)**. Then:

```powershell
aws configure --profile cdebite-pipeline    # region: eu-central-1
```

### 14.5 Set up Google Sheets access

1. Go to **console.cloud.google.com**, create a project, enable the **Google Sheets API** and **Google Drive API**.
2. **IAM & Admin → Service Accounts → Create**, then create a **JSON key** for it.
3. Save it as `secrets\google_service_account.json` (the folder is git-ignored).
4. Make **private copies** of the four source sheets in *your* Google account and **share each with the service account's email** (it looks like `name@project.iam.gserviceaccount.com`) as *Viewer*.
5. Copy each sheet's ID (the long string in its URL between `/d/` and `/edit`).

### 14.6 Create your `.env`

```powershell
Copy-Item .env.example .env
notepad .env
```

Fill in the values. **Never share or commit this file.**

| Variable | What it is |
|---|---|
| `AWS_REGION` | `eu-central-1` |
| `AWS_PLATFORM_PROFILE` | `cdebite-pipeline` (or `platform` while setting up) |
| `LAKE_BUCKET` | Your lake bucket (from `terraform output`) |
| `AWS_SOURCE_ACCESS_KEY_ID`, `AWS_SOURCE_SECRET_ACCESS_KEY` | Read-only keys for the bootcamp's source bucket |
| `SOURCE_BUCKET`, `SOURCE_PREFIX` | Source bucket and folder for the telemetry files |
| `SUPABASE_HOST`, `SUPABASE_PORT`, `SUPABASE_DB`, `SUPABASE_USER`, `SUPABASE_PASSWORD`, `SUPABASE_SCHEMA` | Source Postgres connection (use the **session pooler** host) |
| `GOOGLE_SA_FILE` | `secrets/google_service_account.json` |
| `SHEET_CONTRACTS_ID`, `SHEET_PROMOS_ID`, `SHEET_SHIFTS_ID`, `SHEET_REFUNDS_ID` | The four Google Sheet IDs |
| `REDSHIFT_HOST` | Workgroup endpoint, from `terraform output` |
| `REDSHIFT_SECRET_ARN` | Secret holding the admin password, from `terraform output` |
| `SLACK_WEBHOOK_URL` | *Optional*, enables Slack alerts |

### 14.7 Check that the sources are reachable

```powershell
python scripts/check_sources.py
python scripts/check_sheets.py
```

You should see a success message for Postgres, S3 and each sheet.

### 14.8 Extract to the raw lake

```powershell
$env:PYTHONPATH = "include"

# 6 Postgres tables
foreach ($t in "users","restaurants","couriers","orders","order_items","payments") {
    python -m cdebite.extract_postgres $t
}

python -m cdebite.extract_s3
python -m cdebite.extract_sheets
python scripts/verify_lake.py
```

`scripts/verify_lake.py` lists what landed in S3 and the row counts per entity.

### 14.9 Load into Redshift

```powershell
python scripts/check_warehouse.py                 # connection test
python -m cdebite.load_redshift create    # create schemas and raw tables
python -m cdebite.load_redshift load      # COPY from the lake
python -m cdebite.load_redshift verify    # compare to expected counts
```

Expected: **12 tables, all OK** (counts as in section 5). Run `load` a second time; the counts must not change (idempotency).

### 14.10 Run dbt

```powershell
python -m cdebite.dbt_cli debug          # all checks must pass
python -m cdebite.dbt_cli build          # build + test every layer
python -m cdebite.dbt_cli test --select test_type:singular
python scripts/check_marts.py                    # prints headline numbers from each mart
```

Expected: **all models and tests pass**. `dbt_cli` fetches the warehouse password from Secrets Manager for you; you never type it.

### 14.11 Run the whole pipeline in Airflow (Docker)

```powershell
docker compose up -d --build
docker compose ps
```

Open **http://localhost:8080** (if that port is taken, change the left side of the port mapping in `docker-compose.yml`, e.g. `8081:8080`). Un-pause the DAG `cdebite_pipeline`, then **Trigger** it (tick `full_refresh` the first time). Every task should turn green.

Stop everything with `docker compose down`.

### 14.12 Run the published image

```powershell
docker pull pranadot/cdebite-pipeline:latest
```

### 14.13 Enable CI/CD on your own fork

In GitHub → Settings → Secrets and variables → Actions, add `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN`. Push to `main`; CI runs, then CD publishes the image.

### 14.14 Clean up (to stop paying)

```powershell
cd infra\platform
terraform destroy
```

Empty the lake bucket first if Terraform complains it is not empty.

---

## 15. Key findings for management

Figures come from the marts built on the loaded data (15,500 orders; 12,402 delivered). The full write-up, with evidence and assumptions, is in the [insights and recommendations document](https://docs.google.com/document/d/1B-XoaR1SKkM4bEh0Ub-_RdL5jr7aRbBBO4M19i5nVYs/edit?usp=sharing), and the story for leadership is in the [management presentation](https://docs.google.com/presentation/d/1EuTrjxDP0C3Ojm-_2Yzs7px934mbvltncZX-v69i7QQ/edit?usp=sharing).

### 15.1 Delivery performance

- Median door-to-door time is **48 min**; 90 % of orders arrive within **64 min**; the slowest took **88 min**.
- Under the 60-minute rule, **1,928 of 12,402 delivered orders (15.5 %)** are late.
- By city: **Porto 17.8 %**, Coimbra 16.0 %, Braga 15.9 %, **Lisbon 12.9 %**.
- Peak hours (14.7 %) are *not* worse than off-peak (15.8 %).
- **The main cause is courier transit**: 1,566 late orders (vs 336 for restaurant prep and only 26 for dispatch wait). Restaurants prepare food close to their stated time; only 1.4 % run 10+ minutes over.

### 15.2 Courier labour and profitability

- Margin before courier cost is **€193.6k**; after all shift pay it is **−€98.5k**.
- **46 % of shifts (1,607 of 3,472) had zero orders**, costing about **€127.8k (44 % of shift pay)**.
- Productivity is **0.81 orders per shift** and 0.59 orders per paid hour. **Coimbra is the weakest** (0.37 orders per hour, −€43k).
- Margin attributed directly to delivered orders is about **€56.5k** (Porto €17.9k, Lisbon €17.6k, Braga €15.1k, Coimbra €5.9k). By cuisine, **Burger** earns most per order (€7.20) and **Indian** least (€2.72).

### 15.3 Promotions

- Every promo behaves the same: about **10 % of the subtotal, capped at €7.00** (2,978 of 4,283 promo orders hit exactly €7).
- The campaign sheet says something different (WELCOME15, LUNCH10, WEEKEND5 at 15 %; SAVE20 and VIP25 at €5 fixed). **3,508 promo orders differ from the documented rule.**
- Margin per redemption: **VIP25 −€1.34**, WEEKEND5 +€1.55, SAVE20 +€1.46, LUNCH10 +€0.84, WELCOME15 +€0.12.

### 15.4 Payments and refunds

- About **17 % of payment attempts fail**, evenly across card, wallet, bank transfer and cash on delivery (2,925 of 17,327). Every order is eventually paid.
- 662 refund tickets: 336 approved (about €13.6k) and **326 still pending (about €13.5k)**. Late and on-time orders are refunded at the same rate (5.4 % vs 5.3 %), so lateness is not what drives refunds.

### 15.5 App funnel

- Every one of the 15,500 tracked sessions ends in an order, so **real drop-off cannot be measured**: sessions without an order are not being recorded. Conversion even slightly exceeds 100 % because a few `app_opened` events are missing.

### 15.6 Recommendations

1. **Right-size the courier roster** by city and time of day; idle shift pay is the largest controllable cost.
2. **Align promo configuration with the campaign sheet** and review VIP25, the only code losing money per use.
3. **Investigate transit times in Porto and Coimbra** (routing, zones, courier allocation).
4. **Investigate the 17 % payment failure rate**, which is the same across methods and so suggests a systemic cause.
5. **Clear the €13.5k pending refund backlog** and agree an SLA.
6. **Fix funnel instrumentation** so abandoned sessions are tracked.

---

## 16. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `pip install` fails with an SSL error while downloading dbt | Unpinned `dbt-redshift` pulled a beta `dbt-core` that downloads from GitHub, blocked on some networks. | Use the pinned versions in `requirements.txt` (`dbt-core==1.11.17`, `dbt-redshift==1.11.2`). |
| `dbt build` fails with "read operation timed out" after about 30 s | `connect_timeout` is used as a socket timeout. | `profiles.yml` sets it to `1800`. |
| `FeatureNotSupported` when querying `information_schema` | It lives on the leader node, so some functions (`listagg`) are not allowed. | Fetch plain rows and group in Python (done in `scripts/describe_raw.py`). |
| Redshift: syntax error near `raw` | `raw` is a reserved word. | The schema is named `raw_data`. |
| Cannot connect to Redshift (timeout) | Your public IP changed. | Update `my_ip_cidr` in `terraform.tfvars` and `terraform apply`. |
| Airflow `google_sheets` task: `FileNotFoundError: secrets/...json` | Relative path does not exist inside the container. | `docker-compose.yml` sets `GOOGLE_SA_FILE: /opt/airflow/secrets/google_service_account.json`. |
| Port 8080 already in use | Another program uses it. | Map `8081:8080` in `docker-compose.yml`. |
| `terraform apply`: invalid security group description | Apostrophes and some special characters are not allowed. | Use plain letters, digits, spaces and basic punctuation. |
| `git add -A` committed `logs/` | Not ignored. | `git rm -r --cached logs`, add `logs/` to `.gitignore`, commit. Check nothing sensitive was in them. |
| CI "Lint Python" fails on `B905` | `zip()` without `strict=`. | Write `zip(a, b, strict=True)`. |
| CI fails on formatting | Code not formatted. | Run `ruff format .` and commit. |
| CD shows "skipped" | CD only runs after CI succeeds. | Fix CI first. |
| CI "Terraform fmt" fails | Unformatted `.tf` files. | `terraform fmt -recursive infra`. |

---

## 17. Limitations and future improvements

**Known limitations**

- Redshift loads reload each entity fully (fast at this size; an incremental `MERGE` would suit larger data).
- Courier cost uses shift base pay and a peak bonus; real payroll and per-delivery fees would refine it. Only 19 % of orders with a courier fall inside recorded shift hours, so shift-to-order matching is approximate.
- Airflow runs locally with a single executor and no authentication (development only).
- Funnel drop-off cannot be measured because abandoned sessions are absent.
- The definitions of "late" and "peak" are assumptions (section 8), not official CDEBite figures.

**Future improvements**

- Run Airflow in the cloud (MWAA or Kubernetes) with real authentication and a secrets backend.
- Use **Cosmos** to turn each dbt model into its own Airflow task for finer retries.
- Track restaurant and contract changes with **dbt snapshots**.
- Add GPS-based milestones (pickup, arrival) to refine transit analysis.
- Connect a **BI dashboard** (Metabase, QuickSight, Power BI) to the marts.
- Add role-based access control in Redshift (analyst vs engineer roles).
- Add dbt `source freshness` checks and data contracts.
- Add a data-observability package such as **dbt Elementary** for anomaly detection and a test-results dashboard. It was left out on purpose: dbt tests, singular tests, the reconciliation mart and `dq_order_issues` already cover quality for this scope.

---

## 18. Glossary

| Term | Meaning |
|---|---|
| **ETL / ELT** | Extract, Transform, Load. Here we **load first** (raw), then transform inside the warehouse (ELT). |
| **Data lake** | Cheap file storage (S3) holding raw data. |
| **Data warehouse** | A database built for analysis (Redshift). |
| **Parquet** | A compressed, column-based file format. |
| **Idempotent** | Running twice gives the same result as running once. |
| **Incremental load** | Only fetching rows that changed since last time. |
| **Watermark** | The "last seen" timestamp used for incremental loads. |
| **Star schema** | Facts (events with numbers) surrounded by dimensions (who, what, where, when). |
| **SCD2** | Slowly Changing Dimension type 2: keeps every historical version of a record. |
| **dbt** | A tool that runs SQL models in order and tests them. |
| **DAG** | Directed Acyclic Graph: Airflow's name for a workflow of tasks. |
| **CI / CD** | Continuous Integration (check every change) / Continuous Delivery (publish automatically). |
| **IaC** | Infrastructure as Code: describing cloud resources in files. |
| **RPU** | Redshift Processing Unit, the billing unit of Redshift Serverless. |
| **PII** | Personally identifiable information (names, emails, phone numbers). |

---

## Author

**Elijah Aremu**, Core Data Engineers Bootcamp, Cohort 3.
Repository: <https://github.com/elijaydot/CDE3BootCampCapstoneProject>

Built with AWS, dbt, Airflow, Docker, GitHub Actions and Terraform.

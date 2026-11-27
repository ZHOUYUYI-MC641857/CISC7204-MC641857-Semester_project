# CISC7204 Class B - Team 02: Final Project Archive

Submission package for the CISC7204 semester data-science project (Class B, Team 02).
Unzip `cisc7204-Class_B-Team_02-FinalProjectArchive.zip` into a folder and start from this
`README.md`. The extracted folder is self-contained: data, code, notebook, figures, reports and
both dashboards are included.

- **Submission deadline:** 2026-12-05 23:00 (Asia/Shanghai)
- **Archive name:** `cisc7204-Class_B-Team_02-FinalProjectArchive.zip`
- **Project topic:** Morning tidal imbalance of shared bicycles in Xiamen (2020-12-21 to 2020-12-25, 06:00-10:00)
- **Data source:** Zenodo record [10.5281/zenodo.17415891](https://doi.org/10.5281/zenodo.17415891), CC BY-NC 4.0
- **GitHub repository (public):** https://github.com/ZHOUYUYI-MC641857/CISC7204-MC641857-Semester_project.git

> This package merges two source folders that were developed in parallel: the analysis project
> (`semester project code/`) and the real-time streaming dashboard (`bike/`). The two components
> are integrated here with one shared copy of the data.
>
> **Size note (Moodle 200 MB upload cap).** The original `Shared bicycle data.zip` is *not* bundled
> because it duplicates the complete extracted data tree in `raw/` and alone would exceed the
> upload limit. All full data sets are present under `raw/`; the original archive can be retrieved
> from the Zenodo DOI above or the public repository once its URL has been filled in
> (see `data/DOWNLOAD.md`).

---

## 1. What is entailed in this submission

| Deliverable required by the course | Where it is in this archive |
|---|---|
| README with installation / test-run guide | `README.md` (this file), plus `dashboard/README.md` and `dashboard/README_full_notes.md` for the streaming dashboard |
| Full data sets with a short description | `raw/` (complete extracted data tree: orders, fences, trajectories, weather, algorithm artefacts), `docs/DATA_DESCRIPTION.md`, `raw/README.md` (data dictionary), `data/DOWNLOAD.md` (source/DOI of the original archive) |
| Jupyter Notebooks (IPYNBs) | `Xiamen_SharedBicycle_Analysis.ipynb` - narrative notebook, M1-M11, with all figures embedded |
| Codebook | `docs/CODEBOOK.md` (variables, derived measures, module map, artifact index), `docs/Xiamen_Project_Agent_Spec.md` (original project specification) |
| Visuals interpreting the results | `figures/fig_*.png` (11 figures), `figures/folium_tidal_map.html` (interactive map), `figures/FINAL_REPORT.md` (full write-up), `dash_app.py` (Plotly-Dash dashboard), `dashboard/` (real-time streaming dashboard) |
| Zipped file, unzips into one folder | `cisc7204-Class_B-Team_02-FinalProjectArchive.zip` at the top level of the workspace |
| GitHub URL of the public repository | See the **GitHub repository (public)** line near the top of this README. |

Directory map:

```
cisc7204-Class_B-Team_02-FinalProjectArchive/
├── README.md                        installation and reproduction guide (start here)
├── Xiamen_SharedBicycle_Analysis.ipynb   the Jupyter notebook (all figures embedded)
├── xm_core.py                       analysis pipeline, modules M0-M11
├── run_pipeline.py                  one-command pipeline entry point
├── dash_app.py                      Plotly-Dash dashboard (port 8050)
├── tools/                           notebook / report generators, installer helper
├── .pylibs/                         bundled optional Python libraries (offline fallback)
├── docs/                            CODEBOOK.md, DATA_DESCRIPTION.md, original specification,
│                                    EXPECTED_OUTPUTS.md, REPRODUCIBILITY.md, FINAL_REPORT.md
├── data/                            DOWNLOAD.md - source/DOI of the original Zenodo archive
├── raw/                             full extracted data sets (orders, fences, trajectories, weather, algorithm artefacts)
├── figures/                         CSV/JSON results, PNG figures, interactive map, reports
└── dashboard/                       Kafka -> Spark -> MySQL -> FastAPI -> Leaflet/ECharts live dashboard
    ├── README.md                    quick start for the live dashboard
    ├── README_full_notes.md         original detailed Chinese notes
    ├── docker-compose.yml           Kafka, Zookeeper, MySQL, Redis
    ├── api/  producer/  spark/  frontend/  mysql/  scripts/
```

Regenerable runtime caches (`.cache/`, `.tmp/`, `tmp_mode_700/`, `__pycache__/`) and the duplicate
copy of the raw data that shipped inside `bike/` are deliberately **not** included: the same data
are present once under `raw/`.

---

## 2. Installation guide - analysis pipeline and notebook

Tested with Python 3.10-3.11 and Jupyter. All paths are relative to the extracted folder.

```bash
# 1. Go to the extracted archive folder
cd cisc7204-Class_B-Team_02-FinalProjectArchive

# 2. Create an isolated environment (optional but recommended)
python -m venv .venv
# Windows: .venv\Scripts\activate
# macOS/Linux: source .venv/bin/activate

# 3. Install the main dependencies
python -m pip install --upgrade pip
python -m pip install numpy pandas scipy matplotlib openpyxl joblib plotly dash jupyter

# 4. Run the full analysis pipeline (M0 -> M11); writes everything into figures/
python run_pipeline.py

#    Resume from a later stage with warm caches:
#    python run_pipeline.py --skip-to M8

# 5. Open and run the notebook
jupyter notebook            # or: jupyter lab
# Open Xiamen_SharedBicycle_Analysis.ipynb and choose Kernel > Restart & Run All.
# The PNG figures are already embedded, so the notebook also renders without execution.

# 6. Interactive dashboard (local web app)
python dash_app.py
# Open http://127.0.0.1:8050
```

Optional libraries (`networkx`, `scikit-learn`, `folium`, etc.) are bundled in `.pylibs/`;
`xm_core.py` prepends that directory to `sys.path` automatically. If they are already installed
in the active environment, the bundled copies are ignored. No file outside the project folder is
modified; `.cache/` is created on demand for parsed workbooks.

Useful checks:

```bash
python tools/make_notebook.py   # regenerate the narrative notebook from figures/
python tools/make_report.py     # regenerate figures/FINAL_REPORT.md
```

> The notebook includes a dedicated markdown section, **"Visual design review - Alberto Cairo's
> five qualities"**, which answers the five required questions for the visuals (design
> guidelines, truthfulness, functionality, beauty and insight). The same section is written by
> `tools/make_notebook.py`, so regenerating the notebook does not remove it.

---

## 3. Installation guide - real-time streaming dashboard (optional)

`dashboard/` replays the historical orders as a Kafka stream, aggregates them with Spark
Structured Streaming, stores results in MySQL and pushes them to a Leaflet + ECharts live screen.
It is independent of the analysis pipeline but reads the **same** data from `../raw/`.

Prerequisites: Docker Desktop (Kafka/Zookeeper/MySQL/Redis), Java 17, Spark 3.5.9 built for
Hadoop 3, and a Python 3.10 environment. On Windows, Hadoop/WinUtils is needed by Spark.

```bash
conda create -n bike_env python=3.10
conda activate bike_env
python -m pip install pyspark==3.5.9 pandas kafka-python redis findspark shapely \
    openpyxl mysql-connector-python chardet fastapi uvicorn websockets

# Terminal 1 - Docker services
docker compose -f dashboard/docker-compose.yml up -d
docker ps                        # zookeeper, kafka, mysql, redis

# Terminal 2 - Spark consumer (start first so no batch is missed)
bash dashboard/scripts/run_consumer.sh       # add --reset to recompute from the beginning

# Terminal 3 - Kafka producer (historical replay)
bash dashboard/scripts/run_producer.sh --date 2020-12-22
# bash dashboard/scripts/run_producer.sh                 # all five days
# bash dashboard/scripts/run_producer.sh --dry-run       # validate without sending

# Terminal 4 - FastAPI backend + static frontend
bash dashboard/scripts/run_api.sh

# Browser
# http://127.0.0.1:8000
```

The `run_*.sh` scripts contain machine-specific absolute paths (`JAVA_HOME`, `SPARK_HOME`,
`HADOOP_HOME`, and the Python interpreter). Edit those five lines to match the local installation
before first use; the remainder of the configuration is portable. The MySQL schema is applied
automatically on first container start from `dashboard/mysql/init/01_schema.sql`. Front-end
dependencies (Leaflet, ECharts) are vendored in `dashboard/frontend/vendor/`, so no CDN is needed
for the charts; map tiles still require internet access.

If MySQL already contains aggregated results, the live view can be started with only Terminals 1
and 4. See `dashboard/README.md` and `dashboard/README_full_notes.md` for the full API list,
architecture diagram and troubleshooting notes.

---

## 4. Research questions and headline results

| RQ | Short answer | Main visual(s) |
|---|---|---|
| RQ1 | The morning tide is two-sided and spatially clustered (Moran's I = 0.123, p = 0.001), with the sink peak at 08:00-08:30; rebalancing must work at fence granularity. | `fig_tidal_map.png`, `fig_tidal_evolution.png`, `fig_tidal_box.png` |
| RQ2 | The detour factor omega is not a constant: mean 1.493, median 1.299 over 29,668 rides; 73.5% of rides fall below the borrowed 1.529, and zone/hour differences are significant. | `fig_omega_dist.png`, `fig_omega_by_zone.png`, `fig_omega_by_hour.png` |
| RQ3 | Flow-based Louvain communities (7 groups, modularity 0.716) are about 3.9x better net-flow balanced than the paper-style affinity partition. | `fig_community_map.png` |
| RQ4 | Leave-one-day-out gradient boosting reaches MAE 3.730 / R2 0.430; on a genuinely unseen morning MAE 2.734 / R2 0.704. History features dominate. | `fig_pred_scatter.png`, `fig_feature_importance.png` |

Full method, results, limitations and a fourteen-item list of documented deviations from the
specification are in `figures/FINAL_REPORT.md`. Weather is treated strictly as a control
variable, **not** a causal effect.

---

## 5. Submission checklist (for the submitting member)

1. Fill in the **GitHub repository (public)** line near the top of this README before submitting.
   Upload this archive as it is.
2. Every team member submits the same archive individually from his or her own account on the
   class-labelled UMMoodle site (Class B), selecting the group under his or her **own name**.
   Do not submit from the main CISC7204 Moodle site. Otherwise the score is not counted.
3. Upload `cisc7204-Class_B-Team_02-FinalProjectArchive.zip`. After unzipping, the folder
   `cisc7204-Class_B-Team_02-FinalProjectArchive/` must contain this README and all deliverables.
4. Deadline: 2026-12-05, 23:00 - check it once more before uploading.

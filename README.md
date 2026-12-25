# 🏙️ Urban Pulse — Citizen Complaint Intelligence & Resolution Analytics

An end-to-end analytics project on **NYC 311 service requests**: API extraction, data cleaning, statistical analysis, MySQL storage, 15 SQL analyst investigations and an interactive **Streamlit** dashboard with five KPIs.

---

## 📌 Problem Statement

City departments receive large volumes of citizen requests through the 311 system. These records show recurring concerns, demand peaks, agency workload, geographic concentration and time to closure. The raw data is large, inconsistent and incomplete. Urban Pulse prepares, stores, analyses and presents these patterns.

## 🎯 Business Use Cases

- Understand the volume and mix of incoming requests
- Compare workload across agencies and boroughs
- Find demand peaks by weekday and hour to inform staffing
- Examine closure and resolution-duration patterns
- Explore the geographic concentration of complaints

---

## 🛠️ Tech Stack

| Area | Tools |
|---|---|
| Extraction | Python, `requests`, NYC Open Data (Socrata) API |
| Cleaning & EDA | `pandas`, `numpy`, `matplotlib` |
| Storage & SQL | MySQL 8.0, MySQL Workbench |
| Dashboard | Streamlit, Plotly |
| Environment | Google Colab, Google Drive |

## 🔄 Pipeline

```
NYC Open Data API → Python extraction (pagination, 20 × 5,000 rows)
→ raw snapshot saved to Google Drive
→ cleaning + derived fields → statistics & outlier review
→ cleaned CSV → MySQL load + validation
→ 15 SQL analyst tasks → Streamlit dashboard (5 KPIs)
→ findings & limitations
```

---

## 📂 Project Structure

```
Urban_Pulse/
├── README.md
├── notebooks/
│   └── UrbanPulse_NYC311_Analysis.ipynb      # extraction, cleaning, EDA, statistics
├── sql/
│   └── urban_pulse_queries.sql               # Part A: table creation, LOAD DATA, load validation
│                                             # Part B: 15 analyst tasks
├── dashboard/
│   └── app.py                                # Streamlit dashboard
├── data/
│   ├── data_dictionary.csv
│   └── (urban_pulse_raw.csv and NYC_311_Final_Cleaned_Dataset.csv are not uploaded because of their size)
├── images/                                   # dashboard screenshots
└── requirements.txt
```

---

## 📊 Dataset

- **Source:** [NYC Open Data — 311 Service Requests from 2020 to Present](https://data.cityofnewyork.us/Social-Services/311-Service-Requests-from-2020-to-Present/erm2-nwe9)
- **API endpoint:** `https://data.cityofnewyork.us/resource/erm2-nwe9.json`
- **Extracted:** 100,000 records, 10 source fields, ordered by newest first
- **Coverage:** 8 Dec 2026 00:30 – 17 Dec 2026 02:05
- **Snapshot:** the raw extract is saved once to Google Drive and reused, so results stay reproducible even though the live dataset changes daily

**Derived fields:** `resolution_hours`, `invalid_closure`, `outlier_flag`, `year`, `month`, `year_month`, `weekday`, `hour`. See `data/data_dictionary.csv` for every field.

---

## 🧹 Data Cleaning & Validation

| Check | Result |
|---|---|
| Total records | 100,000 |
| Duplicate request IDs | 0 |
| Missing closed dates | 32,769 (kept as NULL — not closed) |
| Invalid closures (closed before created) | 62 (flagged, not deleted) |
| Missing coordinates | 1,449 |
| Coordinates outside NYC | 0 |
| Valid resolution records | 67,169 |

**MySQL load validation:** row count, unique IDs, date range, valid resolutions (67,169), outliers (8,917) and invalid closures (62) all match the Python results.

## 📈 Statistics (resolution hours)

| Mean | Median | Mode | Q1 | Q3 | IQR | Std Dev | Skewness |
|---|---|---|---|---|---|---|---|
| 19.63 | 2.87 | 0.00 | 0.80 | 23.01 | 22.21 | 33.53 | 2.22 |

- **IQR outliers:** 8,917 (13.28%) above 56.33 hrs. They were retained as genuine long cases.
- **Distribution:** 61.8% closed within 6 hrs, 75.6% within 24 hrs, 9.4% took more than 72 hrs.

---

## 🔍 15 Analyst Tasks

| # | Task | Key result |
|---|---|---|
| 1 | Total distinct requests | 100,000 |
| 2 | Top 10 complaint categories | Illegal Parking 16,943 · Heat/Hot Water 12,883 · Noise – Residential 8,706 |
| 3 | Agency workload | NYPD 39.4% · HPD 30.5% (≈ 70% together) |
| 4 | Volume by borough | Brooklyn 31.4% · Queens 22.6% · Manhattan 21.8% · Bronx 20.8% · Staten Island 3.4% |
| 5 | Monthly trend | One month in the sample (Dec 2026), so a daily trend is shown |
| 6 | Weekday × hour demand | Busiest: Monday 10 AM (1,658); 6 of the top 10 slots are Monday 8 AM – 1 PM |
| 7 | Status distribution | Closed 64.9% · In Progress 31.2% · Open 3.6% |
| 8 | Resolution statistics | Median 2.87 hrs · Mean 19.63 hrs |
| 9 | Median by category | Slowest: Curb Condition, Sidewalk Condition, Door/Window (3–6 days) |
| 10 | Median by agency | HPD 68.49 hrs (slowest major agency) |
| 11 | IQR outliers | 8,917 (13.28%); ~48% are Heat/Hot Water |
| 12 | Skewness & distribution | Skewness 2.22 — strongly right-skewed |
| 13 | Geographic concentration | Hotspots in the Bronx and upper/lower Manhattan |
| 14 | Closure-rate comparison | Overall 67.2% · NYPD 99.2% · HPD 31.0% |
| 15 | High volume + long median | Heat/Hot Water: 12,883 requests, median 66.45 hrs |

---

## 🖥️ Streamlit Dashboard

**Five KPIs:** Total requests · Recorded closure % · Open requests · Median resolution (hrs) · Over 72 hours %

**Pages:** KPI Dashboard · Volume & Trends · Resolution Analysis · Geography · Record Preview

**Filters:** created date, borough, complaint type. The dashboard also has empty-state and connection-error handling and a CSV download.

### Screenshots

**KPI Dashboard**
![KPI Dashboard](<img width="822" height="3078" alt="kpi_dashboard" src="https://github.com/user-attachments/assets/bf530442-4d45-4fa7-a8d5-60f823457b37" />
)

**Volume & Trends**
![Volume & Trends](<img width="822" height="2552" alt="volume_trends" src="https://github.com/user-attachments/assets/0307a602-666c-405d-99d5-fdc570446263" />
)

**Resolution Analysis**
![Resolution Analysis](<img width="822" height="3486" alt="resolution_analysis" src="https://github.com/user-attachments/assets/134a1ebc-ebab-490f-a107-f89d0804ee9c" />
)

**Geography**
![Geography](<img width="823" height="1089" alt="geography" src="https://github.com/user-attachments/assets/d8d2cc96-33ce-4cfa-b8fa-204ec137a8b0" />
)

> Recorded closure is based on closure status and does not measure citizen satisfaction. The 72-hour threshold is a project-defined cut-off, not an official service-level standard.

---

## ▶️ How to Run

### 1. Notebook (Google Colab)
1. Put `urban_pulse_raw.csv` in `Google Drive/MyDrive/Urban_Pulse/`.
2. Open `UrbanPulse_NYC311_Analysis.ipynb` in Colab and keep `RUN_API = False`. With that setting the notebook loads the saved snapshot instead of calling the API.
3. **Runtime → Run all** and allow Drive access. The notebook exports `NYC_311_Final_Cleaned_Dataset.csv`.

Set `RUN_API = True` only to pull a fresh extract. The data will then change.

### 2. MySQL
1. In MySQL, run `SET GLOBAL local_infile = 1;`. In Workbench, add `OPT_LOCAL_INFILE=1` under **Edit Connection → Advanced → Others**.
2. Open `sql/urban_pulse_queries.sql`, update the CSV path and run **Part A** once to create and load `service_requests`.
3. Run the **Part B** analyst queries one at a time (Ctrl + Enter). Do not run the whole file again: Part A drops and recreates the table.

### 3. Dashboard
```bash
pip install -r requirements.txt
streamlit run dashboard/app.py
```
The app reads MySQL first, using the `MYSQL_HOST`, `MYSQL_PORT`, `MYSQL_USER`, `MYSQL_PASSWORD` and `MYSQL_DB` environment variables. If MySQL is not available, it falls back to `NYC_311_Final_Cleaned_Dataset.csv`. To run the dashboard in Colab, use the cloudflared tunnel cells in the notebook.

---

## 💡 Key Findings

1. **Two agencies carry most of the workload:** NYPD and HPD handle about 70% of requests.
2. **Parking and housing dominate:** the top three categories make up about 38.5% of all requests.
3. **Demand peaks on weekday mornings,** especially Monday 8 AM – 1 PM.
4. **Most requests close fast, but a long tail remains:** median 2.87 hrs vs mean 19.63 hrs.
5. **Housing repairs are the main bottleneck:** HPD has a median of 68.49 hrs and a closure rate of 31%. Heat/Hot Water combines high volume with a median of about 66 hrs.
6. **Hotspots** are dense residential areas in the Bronx and Manhattan.

## ⚠️ Limitations

- The sample covers only **10 days in December**. Monthly trends are not possible, and winter complaints such as heating are over-represented.
- Resolution times use **closed requests only**, so agencies with many open cases are likely slower than shown.
- 311 data records **reported** requests, not the full extent of urban problems.
- **Recorded closure ≠ satisfaction** or verified resolution.
- About 2,300 records have a closed date but a status other than "Closed".
- Agency comparisons reflect different case types and complexity.

---

## 👤 Author

**Rajeswari K** — [LinkedIn](https://www.linkedin.com/in/rajeswarik-sivashankaran) · [GitHub](https://github.com/Raje6496)

"""
URBAN PULSE — Citizen Complaint Intelligence & Resolution Analytics
Streamlit dashboard for NYC 311 service requests.

Data source (in this order):
  1. MySQL  -> database urban_pulse_db, table service_requests
     Connection settings come from environment variables:
     MYSQL_HOST, MYSQL_PORT, MYSQL_USER, MYSQL_PASSWORD, MYSQL_DB
  2. CSV fallback -> path in env var URBANPULSE_CSV (default: NYC_311_Final_Cleaned_Dataset.csv)

Run:  streamlit run app.py
"""

import os

import numpy as np
import pandas as pd
import plotly.express as px
import streamlit as st

st.set_page_config(page_title="Urban Pulse — NYC 311", page_icon="🏙️", layout="wide")

OVER_HOURS = 72  # project-defined analytical threshold (not an official SLA)
COLUMNS = [
    "unique_key", "created_date", "closed_date", "due_date", "agency",
    "complaint_type", "borough", "status", "latitude", "longitude",
]


# ----------------------------------------------------------------------------
# 1. DATA LOADING
# ----------------------------------------------------------------------------
@st.cache_data(ttl=600, show_spinner="Loading data from MySQL…")
def load_from_mysql() -> pd.DataFrame:
    from sqlalchemy import create_engine
    from sqlalchemy.engine import URL

    url = URL.create(
        "mysql+pymysql",
        username=os.getenv("MYSQL_USER", "root"),
        password=os.getenv("MYSQL_PASSWORD", ""),
        host=os.getenv("MYSQL_HOST", "localhost"),
        port=int(os.getenv("MYSQL_PORT", "3306")),
        database=os.getenv("MYSQL_DB", "urban_pulse_db"),
    )
    engine = create_engine(url, pool_pre_ping=True)
    with engine.connect() as conn:
        return pd.read_sql("SELECT * FROM service_requests", conn)


@st.cache_data(show_spinner="Loading data from CSV…")
def load_from_csv(path: str) -> pd.DataFrame:
    return pd.read_csv(path, low_memory=False)


def prepare(df: pd.DataFrame) -> pd.DataFrame:
    """Parse dates and build derived fields if the pipeline didn't already."""
    df = df.copy()
    for col in ["created_date", "closed_date", "due_date"]:
        if col in df.columns:
            df[col] = pd.to_datetime(df[col], errors="coerce")
    for col in ["latitude", "longitude"]:
        if col in df.columns:
            df[col] = pd.to_numeric(df[col], errors="coerce")
    for col in ["agency", "complaint_type", "borough", "status"]:
        if col in df.columns:
            df[col] = df[col].astype("string").str.strip().fillna("Unspecified")

    if "is_closed" not in df.columns:
        df["is_closed"] = df["closed_date"].notna()
    df["is_closed"] = df["is_closed"].astype(bool)

    if "resolution_hours" not in df.columns:
        hrs = (df["closed_date"] - df["created_date"]).dt.total_seconds() / 3600
        df["resolution_hours"] = hrs.where(hrs >= 0)  # negative = invalid -> NaN
    else:
        df["resolution_hours"] = pd.to_numeric(df["resolution_hours"], errors="coerce")
        df.loc[df["resolution_hours"] < 0, "resolution_hours"] = np.nan

    df["created_month"] = df["created_date"].dt.to_period("M").dt.to_timestamp()
    df["created_weekday"] = df["created_date"].dt.day_name()
    df["created_hour"] = df["created_date"].dt.hour
    return df


def get_data():
    """Try MySQL first, then CSV. Returns (df, source_label, error_message)."""
    mysql_error = None
    try:
        return prepare(load_from_mysql()), "MySQL · urban_pulse_db.service_requests", None
    except Exception as e:  # connection / driver / table errors
        mysql_error = str(e).splitlines()[0][:200]

    csv_path = os.getenv("URBANPULSE_CSV", "NYC_311_Final_Cleaned_Dataset.csv")
    if os.path.exists(csv_path):
        return prepare(load_from_csv(csv_path)), f"CSV · {csv_path}", mysql_error
    return None, None, mysql_error


df_all, source, load_error = get_data()

if df_all is None:
    st.title("🏙️ Urban Pulse — NYC 311 Dashboard")
    st.error(
        "Could not load data.\n\n"
        f"**MySQL error:** {load_error}\n\n"
        "Check your MYSQL_* environment variables, or put a cleaned CSV at "
        "`NYC_311_Final_Cleaned_Dataset.csv` (or set URBANPULSE_CSV)."
    )
    st.stop()


# ----------------------------------------------------------------------------
# 2. SIDEBAR — NAVIGATION + FILTERS
# ----------------------------------------------------------------------------
st.sidebar.title("🏙️ Urban Pulse")
page = st.sidebar.radio(
    "Pages",
    ["📊 KPI Dashboard", "📈 Volume & Trends", "⏱️ Resolution Analysis",
     "🗺️ Geography", "🔎 Record Preview"],
)

st.sidebar.markdown("---")
st.sidebar.subheader("Filters")

min_d = df_all["created_date"].min().date()
max_d = df_all["created_date"].max().date()
date_range = st.sidebar.date_input("Created date", (min_d, max_d), min_value=min_d, max_value=max_d)

boroughs = sorted(df_all["borough"].dropna().unique())
sel_boroughs = st.sidebar.multiselect("Borough", boroughs, placeholder="All boroughs")

top_types = df_all["complaint_type"].value_counts().index.tolist()
sel_types = st.sidebar.multiselect("Complaint type", top_types, placeholder="All complaint types")

st.sidebar.caption(f"Source: {source}")
if load_error:
    st.sidebar.warning("MySQL unavailable — showing CSV data.")

# apply filters
df = df_all
if isinstance(date_range, tuple) and len(date_range) == 2:
    start, end = pd.Timestamp(date_range[0]), pd.Timestamp(date_range[1]) + pd.Timedelta(days=1)
    df = df[(df["created_date"] >= start) & (df["created_date"] < end)]
if sel_boroughs:
    df = df[df["borough"].isin(sel_boroughs)]
if sel_types:
    df = df[df["complaint_type"].isin(sel_types)]

if df.empty:
    st.title("🏙️ Urban Pulse — NYC 311 Dashboard")
    st.info("No records match these filters. Try widening the date range or clearing a filter.")
    st.stop()

valid_res = df["resolution_hours"].dropna()


# ----------------------------------------------------------------------------
# 3. FIVE KPIs (shown at the top of every page)
# ----------------------------------------------------------------------------
def kpi_row(d: pd.DataFrame, res: pd.Series):
    total = d["unique_key"].nunique() if "unique_key" in d.columns else len(d)
    closed_pct = d["is_closed"].mean() * 100
    open_cnt = int((~d["is_closed"]).sum())
    median_res = res.median() if not res.empty else np.nan
    over_pct = (res > OVER_HOURS).mean() * 100 if not res.empty else np.nan

    c1, c2, c3, c4, c5 = st.columns(5)
    c1.metric("Total requests", f"{total:,}")
    c2.metric("Recorded closure", f"{closed_pct:.1f}%")
    c3.metric("Open requests", f"{open_cnt:,}")
    c4.metric("Median resolution", "—" if np.isnan(median_res) else f"{median_res:.1f} hrs")
    c5.metric(f"Over {OVER_HOURS} hours", "—" if np.isnan(over_pct) else f"{over_pct:.1f}%")


st.title("🏙️ Urban Pulse — NYC 311 Dashboard")
kpi_row(df, valid_res)
st.markdown("---")


# ----------------------------------------------------------------------------
# 4. PAGES
# ----------------------------------------------------------------------------
if page == "📊 KPI Dashboard":
    left, right = st.columns(2)

    top10 = df["complaint_type"].value_counts().head(10).reset_index()
    top10.columns = ["complaint_type", "requests"]
    left.subheader("Top 10 complaint categories")
    left.plotly_chart(px.bar(top10, x="requests", y="complaint_type", orientation="h")
                      .update_layout(yaxis={"categoryorder": "total ascending"}), use_container_width=True)

    by_boro = df["borough"].value_counts().reset_index()
    by_boro.columns = ["borough", "requests"]
    right.subheader("Requests by borough")
    right.plotly_chart(px.bar(by_boro, x="borough", y="requests"), use_container_width=True)

    left, right = st.columns(2)
    agency = df["agency"].value_counts().head(10).reset_index()
    agency.columns = ["agency", "requests"]
    left.subheader("Agency workload (top 10)")
    left.plotly_chart(px.pie(agency, names="agency", values="requests", hole=0.4), use_container_width=True)

    status = df["status"].value_counts().reset_index()
    status.columns = ["status", "requests"]
    right.subheader("Request status distribution")
    right.plotly_chart(px.bar(status, x="status", y="requests"), use_container_width=True)

    st.caption(
        "Recorded closure is based on closure status, not citizen satisfaction. "
        f"The {OVER_HOURS}-hour threshold is a project-defined cut-off, not an official service standard."
    )

elif page == "📈 Volume & Trends":
    span_days = (df["created_date"].max() - df["created_date"].min()).days
    if span_days < 60:  # short window -> daily trend is more meaningful than monthly
        st.subheader("Daily request trend")
        trend = df.groupby(df["created_date"].dt.date).size().reset_index(name="requests")
        trend.columns = ["date", "requests"]
        st.plotly_chart(px.line(trend, x="date", y="requests", markers=True), use_container_width=True)
        st.caption(f"Data covers {span_days + 1} days, so the trend is shown by day instead of by month.")
    else:
        st.subheader("Monthly request trend")
        trend = df.groupby("created_month").size().reset_index(name="requests")
        st.plotly_chart(px.line(trend, x="created_month", y="requests", markers=True), use_container_width=True)

    st.subheader("Demand by weekday and hour")
    order = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    heat = (df.groupby(["created_weekday", "created_hour"]).size()
              .unstack(fill_value=0).reindex(order).fillna(0))
    st.plotly_chart(px.imshow(heat, aspect="auto", labels={"x": "Hour of day", "y": "Weekday", "color": "Requests"},
                              color_continuous_scale="Blues"), use_container_width=True)

    st.subheader("Closure rate by borough")
    cr = df.groupby("borough")["is_closed"].mean().mul(100).round(1).reset_index(name="closure_%")
    st.plotly_chart(px.bar(cr, x="borough", y="closure_%"), use_container_width=True)

elif page == "⏱️ Resolution Analysis":
    if valid_res.empty:
        st.info("No valid resolution durations in the filtered data.")
        st.stop()

    q1, q3 = valid_res.quantile([0.25, 0.75])
    iqr = q3 - q1
    low, high = q1 - 1.5 * iqr, q3 + 1.5 * iqr
    outliers = valid_res[(valid_res < low) | (valid_res > high)]

    st.subheader("Descriptive statistics (resolution hours)")
    stats = pd.DataFrame({
        "Statistic": ["Count", "Mean", "Median", "Std dev", "Min", "Q1", "Q3", "IQR", "Max",
                      "Skewness", "Outliers (IQR rule)"],
        "Value": [len(valid_res), valid_res.mean(), valid_res.median(), valid_res.std(), valid_res.min(),
                  q1, q3, iqr, valid_res.max(), valid_res.skew(), len(outliers)],
    })
    stats["Value"] = stats["Value"].map(lambda v: f"{v:,.2f}")
    c1, c2 = st.columns([1, 2])
    c1.dataframe(stats, hide_index=True, use_container_width=True)
    c2.plotly_chart(px.histogram(valid_res.clip(upper=valid_res.quantile(0.99)), nbins=60,
                                 labels={"value": "Resolution hours (capped at 99th pct)"})
                    .update_layout(showlegend=False), use_container_width=True)
    st.caption(f"Outlier bounds: below {low:,.1f} or above {high:,.1f} hours. "
               "Outliers are prompts for investigation, not errors — long cases may be legitimate.")

    st.subheader("Median resolution by complaint category vs agency")
    c1, c2 = st.columns(2)
    by_cat = (df.dropna(subset=["resolution_hours"]).groupby("complaint_type")["resolution_hours"]
                .agg(["median", "count"]).query("count >= 30").nlargest(10, "median").reset_index())
    c1.plotly_chart(px.bar(by_cat, x="median", y="complaint_type", orientation="h",
                           labels={"median": "Median hours"}, title="Slowest categories (n ≥ 30)")
                    .update_layout(yaxis={"categoryorder": "total ascending"}), use_container_width=True)
    by_ag = (df.dropna(subset=["resolution_hours"]).groupby("agency")["resolution_hours"]
               .median().sort_values(ascending=False).head(10).reset_index())
    c2.plotly_chart(px.bar(by_ag, x="agency", y="resolution_hours",
                           labels={"resolution_hours": "Median hours"}, title="Median by agency"),
                    use_container_width=True)

    st.subheader("High volume and slow resolution")
    combo = (df.dropna(subset=["resolution_hours"]).groupby("complaint_type")["resolution_hours"]
               .agg(requests="count", median_hours="median").reset_index())
    combo = combo[combo["requests"] >= 30]
    st.plotly_chart(px.scatter(combo, x="requests", y="median_hours", hover_name="complaint_type",
                               size="requests", log_x=True,
                               labels={"requests": "Requests (log scale)", "median_hours": "Median hours"}),
                    use_container_width=True)
    st.caption("Top-right = categories with both many requests and long median resolution.")

elif page == "🗺️ Geography":
    geo = df.dropna(subset=["latitude", "longitude"])
    geo = geo[geo["latitude"].between(40.4, 41.0) & geo["longitude"].between(-74.3, -73.6)]
    st.write(f"Usable coordinates: **{len(geo):,}** of {len(df):,} filtered rows "
             f"({len(geo) / len(df) * 100:.1f}%).")
    if geo.empty:
        st.info("No usable coordinates in the filtered data.")
    else:
        sample = geo.sample(min(len(geo), 20000), random_state=1)
        st.plotly_chart(px.density_mapbox(sample, lat="latitude", lon="longitude", radius=6, zoom=9,
                                          center={"lat": 40.71, "lon": -73.95}, mapbox_style="carto-positron",
                                          height=600), use_container_width=True)
        st.caption("Map shows a sample of up to 20,000 points for speed.")

elif page == "🔎 Record Preview":
    st.subheader("Filtered records")
    show = [c for c in COLUMNS + ["resolution_hours", "is_closed"] if c in df.columns]
    st.dataframe(df[show].sort_values("created_date", ascending=False).head(1000),
                 hide_index=True, use_container_width=True)
    st.caption(f"Showing up to 1,000 of {len(df):,} filtered rows.")
    st.download_button("⬇️ Download filtered data (CSV)", df[show].to_csv(index=False).encode(),
                       "urbanpulse_filtered.csv", "text/csv")

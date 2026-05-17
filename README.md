<p align="center">
  <img src="assets/banner.svg" alt="Argos — E-Commerce Marketing Analysis"/>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Python-3776AB?style=flat&logo=python&logoColor=white"/>
  &nbsp;
  <img src="https://img.shields.io/badge/MySQL-4479A1?style=flat&logo=mysql&logoColor=white"/>
  &nbsp;
  <img src="https://img.shields.io/badge/Power%20BI-F2C811?style=flat&logo=powerbi&logoColor=black"/>
  &nbsp;
  <img src="https://img.shields.io/badge/Status-Complete-2E7D32?style=flat"/>
</p>

---

<p align="center">
  📄 <a href="https://github.com/utkarshisatwork/argos-ecommerce-marketing-analysis/raw/main/docs/Argos_Marketing_Analysis_Report.pdf"><strong>Download Full Project Report (PDF)</strong></a>
</p>

## Table of Contents

1. [Project Overview](#project-overview)
2. [Business Context and Problem Statement](#business-context-and-problem-statement)
3. [Data Overview](#data-overview)
4. [Project Structure](#project-structure)
5. [Tools and Technologies](#tools-and-technologies)
6. [Methods](#methods)
7. [Key Insights](#key-insights)
8. [Results and Conclusion](#results-and-conclusion)
9. [Dashboard Preview](#dashboard-preview)
10. [How to Run the Project](#how-to-run-the-project)
11. [Author](#author)

---

## Project Overview

An end-to-end e-commerce marketing analysis for Argos, a UK-based retailer,
covering 4.5 years of transactional and behavioural data from January 2020 to
June 2024. The project follows a complete analytical pipeline — data preparation
and view creation in MySQL, exploratory analysis and visualisation in Python, and
an interactive four-page business intelligence report built in Power BI.

## Business Context and Problem Statement

Argos generates revenue across multiple acquisition channels and serves a diverse
customer base across 17 countries. This project analyses the full customer journey
to answer:

- Where in the purchase funnel are customers dropping off and which device or channel combination is performing worst?
- Does conversion rate vary meaningfully by device or acquisition channel, and is there a structural problem on any platform?
- Are customers returning after their first purchase and at what rate across the M1, M3, M6, and M12 checkpoints?
- Which acquisition channels produce the most loyal long-term customers measured at the six-month retention benchmark?
- Which customers are the most commercially valuable and which segments represent the highest reactivation opportunity?
- Where should CRM and retention investment be focused to maximise revenue recovery?
- Is the business growing, flat, or declining in revenue across the 4.5-year analysis window?

## Data Overview

- **6 raw source tables:** `customers`, `sessions`, `events`, `orders`, `order_items`, `products`
- **4 master analytical views built in MySQL:** `customer_master`, `cohort_base`, `funnel_base`, `rfm_base`
- **19 CSV files exported** from SQL and used as inputs for Python and Power BI
- **Analysis period:** January 2020 – June 2024
- **Scale:** 20,000 customers · 92,369 sessions · 584,805 events · 25,716 orders · 1,197 products

## Project Structure

```
argos-ecommerce-marketing-analysis/
│
├── README.md
├── .gitignore
│
├── assets/
│   ├── banner.svg                              # Project banner
│   └── Page1_Overview_Analysis.png             # Dashboard preview screenshot
│
├── data/
│   ├── raw/                                    # 6 original source CSV files
│   └── outputs/                                # 23 SQL-exported analytical CSVs
│
├── notebooks/
│   ├── 01_etl_and_setup.ipynb                  # Data loading, cleaning, validation
│   ├── 02_funnel_analysis.ipynb                # Funnel CVR, abandonment, trend charts
│   ├── 03_cohort_retention.ipynb               # Retention heatmap, benchmarks, curves
│   └── 04_rfm_segmentation.ipynb               # RFM scoring, segments, profiles
│
├── sql/
│   ├── 01_setup_and_base_tables.sql            # Schema, data loading, views, derived columns
│   ├── 02_funnel.sql                           # Funnel CVR and abandonment queries
│   ├── 03_cohort.sql                           # Cohort retention matrix and benchmarks
│   └── 04_rfm.sql                              # RFM scoring and segment profiling
│
├── powerbi/
│   └── Argos_BI_Report.pbix                    # Interactive 4-page Power BI report
│
└── docs/
    └── Argos_Marketing_Analysis_Report.pdf     # Full project analytics report
```

## Tools and Technologies

- **Python** - Pandas, Matplotlib, Seaborn
- **MySQL** - Schema design, data ingestion, window functions, CTEs, analytical views, bulk exports
- **Power BI** - Data modelling, DAX measures, conditional formatting, interactive visualisations

## Methods

- **ETL Pipeline** - raw CSV ingestion into MySQL, duplicate removal (73 rows removed from
  `order_items`), derived column engineering (`order_month`, `order_quarter`, `is_discounted`,
  `country_region`, `session_month`), and export of 19 analytical CSV files for downstream use

- **Funnel Analysis** - session-level conversion rate measurement across four stages
  (page view → add to cart → checkout → purchase), segmented by device and acquisition
  source to identify the highest-impact drop-off points and worst-performing device-channel
  combinations

- **Cohort Retention Analysis** - customers grouped by first purchase month into 54 monthly
  cohorts, with cumulative retention tracked across periods 1–53 using a self-join methodology.
  M1, M3, M6, and M12 benchmark rates calculated for every cohort and averaged across all 54

- **RFM Segmentation** - every purchasing customer scored 1–5 on Recency, Frequency, and
  Monetary dimensions using NTILE quintile scoring in SQL, then assigned to one of six named
  business segments (Champions, Loyal Customers, Potential Loyalists, At Risk,
  Cannot Lose Them, Lost) based on score combination rules

- **Power BI Data Modelling** - 13 active data tables connected via 10 relationships,
  one calculated Date table, one DAX helper table, and 23 custom measures across five
  display folders powering a four-page interactive executive report

## Key Insights

- **£2,711,160 total revenue** generated across 25,716 orders from 14,505 purchasing
  customers over 4.5 years — with a rolling revenue trend that is entirely flat,
  confirming the business has not grown meaningfully since January 2020

- **27.84% overall session-to-purchase CVR** has not improved across 54 months —
  the CVR plateau represents an untapped CRO opportunity worth an estimated 2,800+
  additional purchases per 3 percentage point improvement

- **58.95% cart abandonment rate** is the single largest revenue leakage point —
  over half of all customers who add to cart never complete a purchase.
  Tablet + Email is the worst combination at **63.28% cart abandonment**

- **Referral** is the highest-converting acquisition source at **28.64% CVR** and
  also produces the most loyal customers at **13.94% M6 retention** — the only
  channel that leads on both conversion and retention simultaneously

- **51.13% repeat purchase rate** with average M12 retention of **21.94%** —
  customers who return once keep returning, making the first repeat purchase
  the single most important retention intervention point (M1 at just 2.14%)

- **Champions + Loyal Customers generate 57.03% of total revenue** from only
  34.84% of the customer base — confirming extreme revenue concentration
  in the top two segments

- **Cannot Lose Them segment: £366 average revenue per customer, 1,072 days
  since last purchase** — near-Champion spending profiles completely silent
  for nearly 3 years, representing the highest-ROI reactivation opportunity
  in the entire customer base

- **Lost segment: 36.14% of all customers, only 21.18% of revenue** — the
  largest segment by headcount generating the lowest revenue per customer,
  signalling severe misallocation risk if retention spend is distributed evenly

## Results and Conclusion

The analysis reveals a business generating stable but stagnant revenue — £2.71M
across 4.5 years with no meaningful growth trend. The flat CVR and flat revenue
line confirm that neither conversion optimisation nor customer acquisition has
improved materially in this period. The primary growth levers are not acquisition
volume but conversion rate improvement and targeted customer retention.

The funnel analysis identifies cart abandonment at 58.95% as the highest-priority
intervention point, with Email traffic consistently underperforming across both CVR
and retention metrics. Redirecting email campaigns toward dedicated landing pages
aligned to the cart experience could recover significant revenue from the
Tablet + Email combination which currently loses 63.28% of cart sessions.

The RFM analysis identifies the Cannot Lose Them segment as the single most
urgent CRM action — 738 customers with near-Champion revenue profiles absent
for nearly three years. A targeted win-back campaign for this segment, combined
with a post-purchase onboarding sequence for new customers to address the
critically low 2.14% M1 retention rate, would represent the highest expected
return on CRM investment across the entire customer base.

## Dashboard Preview

![Overview Analysis](assets/Page1_Overview_Analysis.png)

## How to Run the Project

### MySQL
1. Install MySQL and MySQL Workbench if not already installed
2. Open MySQL Workbench and create a new connection to your local server
3. Run scripts in order from `sql/`:
   - `01_setup_and_base_tables.sql` — creates the database, all tables, derived columns, and 4 analytical views
   - `02_funnel.sql` — funnel CVR and abandonment analysis
   - `03_cohort.sql` — cohort retention matrix and benchmarks
   - `04_rfm.sql` — RFM scoring and segment profiling
4. After running each SQL file, export the results as CSVs to `data/outputs/` as specified in each file's NEXT STEPS comment

### Python
1. Clone the repository
2. Install dependencies:
   ```
   pip install pandas matplotlib seaborn jupyter
   ```
3. Open Jupyter Notebook or JupyterLab
4. Run notebooks in order from `notebooks/`:
   - `01_etl_and_setup.ipynb`
   - `02_funnel_analysis.ipynb`
   - `03_cohort_retention.ipynb`
   - `04_rfm_segmentation.ipynb`

### Power BI
1. Install Power BI Desktop if not already installed (free from Microsoft)
2. Open `powerbi/Argos_BI_Report.pbix` in Power BI Desktop
3. If prompted, update the file paths for the CSV data sources to match
   the location of your local `data/outputs/` folder
4. Click Refresh All to reload all data tables

## Author

**Utkarsh Pandey**<br>
Data Analyst

[![GitHub](https://img.shields.io/badge/GitHub-Profile-181717?style=flat&logo=github&logoColor=white)](https://github.com/utkarshisatwork)

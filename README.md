# CSE 5720 Project 2 — Case 6

## Local Food Rescue and Distribution Network

### Project Overview

This PostgreSQL database supports a local food-rescue network that connects food donors with partner sites. The database stores donors, food categories, food offers, partner sites, drivers, pickups, allocations, and deliveries. It is designed to help coordinators track available food, distribute offers across partner sites, monitor delivered quantities, and identify partially allocated or unclaimed offers.

The database also includes an `allocation_summary` view that shows each food offer, its original quantity, and the total quantity currently allocated.

### How to Run (Docker)

You only need Docker Desktop installed and open.

- Unzip the project and open a terminal in the folder:

  `cd CSE5720_Project2`

- Start it:

  `docker compose up --build`

- Open http://localhost:5001

  - Find Food: search and filter food offers
  - Claim Food: claim an offer for a partner site

### Results

After running `01_schema.sql` and `02_data.sql`, the database should contain:

| Table | Expected Rows |
| :---- | ----: |
| donor | 5 |
| food\_category | 6 |
| partner\_site | 5 |
| driver | 5 |
| food\_offer | 15 |
| allocation | 23 |
| pickup | 10 |
| delivery | 20 |

The seed data includes the required Case 6 edge cases, including an unclaimed offer, partially allocated offers, expired offers, repeat donors, and a partner site.

### Assumptions and Design Decisions

- All names and transaction data are fabricated and are used only for testing.  
- An unclaimed offer is defined as a food offer with no allocation rows assigned to a partner site.  
- Only deliveries with a status of `delivered` are counted in completed-delivery totals.  
- Dates in the seed data use `CURRENT_DATE` so expiration and upcoming-offer examples remain relative to the date the scripts are run.  
- A food offer may be split between multiple partner sites through the `allocation` table.  
- Individual allocation quantities must be positive.  
- The current database does not automatically stop total allocations from going over the amount offered. Instead, the backend checks remaining quantity before a claim, and `05_tests.sql` checks for over-allocation.

### How the Database Helps the Client

The database gives food-rescue coordinators one organized place to track food offers from donors and how those offers are distributed to partner sites. Coordinators can identify food that has not yet been claimed, see how much of an offer remains available, review delivery activity, and compare the amount of food received by different partner sites.

The required queries also support management decisions. Staff can identify offers that still need allocation, determine which sites are receiving the most food, identify high-contributing donors, and find partially allocated offers that still have food available. The tests in `05_tests.sql` provide evidence that important database constraints reject invalid data and that the supplied test data supports the required client scenarios.

### Team Contributions

- Rofael Ibrahim  
  Normalization & Theory  
  Functional dependencies, anomaly, candidate keys, closure, 1NF to BCNF normalization, Problem/Assumptions/Limitations/AI Provenance sections of the report

- Amro Srouji  
  Schema, DDL & Seed Data  
  ERD, `01_schema.sql`, `02_data.sql`

- Kevin Olea  
  SQL Queries & B-Tree Indexes  
  `03_indexes.sql`, EXPLAIN ANALYZE index analysis, `04_queries.sql`

- Alexander Morse  
  Backend API & Integration  
  Flask API (`backend/app.py`), read and claim endpoints, API testing

- Charlene Calderon  
  Frontend UI, QA & Demo, Connect to Docker, Connect backend to frontend, Merge all branches to main  
  Two frontend screens, connecting frontend to backend, `05_tests.sql`, Docker setup, README, final report and demo video

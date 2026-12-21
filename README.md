# Colynex — Enterprise HR, Attendance, Payroll & Expenses Suite

Welcome to the official **Colynex** release and installation repository.  
Colynex is an all-in-one enterprise management platform built for Algerian businesses, covering HR administration, time & attendance, statutory payroll, operational expenses, procurement, and team collaboration.

---

## Key Use Cases & What You Can Do

### 1. Human Resources & Employee Dossiers
- Maintain complete digital employee files, departments, job positions, and work shifts.
- Create, revise, extend, suspend, or terminate employment contracts compliant with **Loi 90-11**.
- Generate and print official documents in **Arabic, French, and English**: Employment Contracts, *PV d'installation*, Work Certificates, Leave Attestations, and Employee Dossiers.
- Track employee onboarding, trainings (*Formations*), medical visits (*Médecine du Travail*), and offboarding (*Solde de Tout Compte*).

### 2. Time, Attendance & Biometrics
- Collect employee clock-ins and clock-outs from the built-in **Web & QR Kiosk** or physical biometric terminals (**ZKTeco**, **Dahua**, **Hikvision**).
- Automatically calculate regular hours, late arrivals, overtime (50% / 100%), and daily work-time compliance.
- Manage annual leaves, sick/maternity leaves, compensatory rest (*Récupération*), **Exit Permits (*Bon de sortie*)**, and **Mission Orders (*Ordre de mission*)**.

### 3. Algerian Statutory Payroll
- Run monthly payroll with built-in **CNAS (9% / 26%)**, **Article 104 CIDTA IRG**, **SNMG**, **IEP**, and **PRI** rules.
- Use the **Net-to-Gross Reverse Salary Calculator** to find the exact gross salary needed for a target take-home pay.
- Track salary advances and employee product purchases, print payslips, and export **ABEF / RIB / ISO 20022** bank transfer files.

### 4. Expenses & Procurement
- Record operational expenses, recurring bills, and approved suppliers (with **NIF, NIS, AI, RC**).
- Issue and print **Purchase Orders (*Bon de commande*)**, **Delivery Notes (*Bon de livraison*)**, Supplier Invoices (**0%, 9%, 19% TVA**), and Expense Vouchers.
- Monitor monthly company burn rate (operational spend + payroll cost) and budget alerts.

### 5. Collaboration, AI Assistant & Governance
- Chat with your team in real time using the built-in **Messenger** and receive instant alerts for approvals, attendance, and contract renewals.
- Use the optional **AI Copilot** (with automatic personal-data redaction) to answer HR and payroll questions.
- Control user access with roles, two-factor authentication, hardware security keys, and tamper-evident audit logs.

---

## Installation Guide

> **Database Requirement:** Colynex supports **PostgreSQL** and **Microsoft SQL Server**. (SQLite is not supported.)

### Option A: Docker (Recommended for Most Servers & Local Testing)
Run this single command on **Linux / macOS / VPS**:
```bash
curl -fsSL https://raw.githubusercontent.com/MrGreullr/colynex-releases/main/install.sh | bash -s -- --mode docker --db postgres
```

Or on **Windows (PowerShell)**:
```powershell
irm https://raw.githubusercontent.com/MrGreullr/colynex-releases/main/install.ps1 | iex
```
This automatically generates secure `.env` credentials, starts PostgreSQL, pulls the latest Colynex image, and launches the app at `http://localhost:8080`.

### Option B: Linux VPS (Direct Systemd Service)
For **PostgreSQL**:
```bash
curl -fsSL https://raw.githubusercontent.com/MrGreullr/colynex-releases/main/install.sh | sudo bash -s -- --mode vps --db postgres
```
For **SQL Server**:
```bash
curl -fsSL https://raw.githubusercontent.com/MrGreullr/colynex-releases/main/install.sh | sudo bash -s -- --mode vps --db sqlserver --conn "Server=YOUR_HOST,1433;Database=ColynexDb;User Id=sa;Password=YOUR_PASSWORD;TrustServerCertificate=True;"
```

### Option C: Windows Local / Server
Download and run `install.ps1` with parameters:
```powershell
.\install.ps1 -Mode local -Db postgres
# Or for SQL Server:
.\install.ps1 -Mode local -Db sqlserver -ConnectionString "Server=localhost,1433;Database=ColynexDb;User Id=sa;Password=YOUR_PASSWORD;TrustServerCertificate=True;"
```

### Release Channels
- `--channel stable` *(Default)*: Official tested releases for production.
- `--channel canary`: Latest builds from `main` for testing new features.

---

## How to Update Colynex

### In-App Update Control (Recommended)
1. Sign in as an Administrator and open **Settings → System Updates**.
2. Choose your **Release Channel** (`Stable` or `Canary`) and **Update Policy**:
   - **Fully Automatic:** Downloads and applies updates automatically (self-hosted VPS/local).
   - **Manual Approval (1-Click):** Notifies you when an update is ready and installs it when you click **Install Update**.
   - **Notifications Only:** Alerts you about new releases with release notes.
3. If running in **Docker**, copy the displayed `docker pull ... && docker compose up -d` command and run it on your server.

### Terminal Update (Docker)
```bash
docker compose pull && docker compose up -d
```

---

## Licensing & Support
Colynex is commercial enterprise software. Features and modules are activated via your organization's license in **Settings → License & Modules**.

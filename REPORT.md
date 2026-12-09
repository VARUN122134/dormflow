# UCE IT — Hostel Management System

## Full Project Report

**Project Name:** DormFlow — Hostel Management System  
**Author:** Varun C  
**Institution:** University College of Engineering Ariyalur (UCE), IT Department  
**Date:** July 2026  
**Version:** 3.0.9  
**Deployment:** Web (Vite) + Android APK (Capacitor)

---

## Table of Contents

1. Introduction
2. System Architecture
3. Technology Stack
4. Features in Detail
5. Database Design
6. Implementation Details
7. Usage Guide
8. Results & Conclusion
9. Future Scope
10. References

---

## 1. Introduction

### Problem Statement
Managing a hostel manually — room allocation, attendance tracking, complaint handling, mess operations, and outpass management — is inefficient and error-prone. UCE Ariyalur needed a centralized, digital system to streamline these operations with role-based access and real-time updates.

### Objectives
- Digitize all hostel management workflows
- Provide role-specific dashboards (Student, Caretaker, Gate, Admin, Mess)
- Implement QR-based outpass system for secure gate entry/exit
- Enable real-time announcements, polls, and notifications
- Deliver a mobile-first experience with Android APK support
- Ensure audit logging and role-based access control

---

## 2. System Architecture

```
┌─────────────────────────────────────────────┐
│                Client Layer                  │
│  ┌───────────────────────────────────────┐  │
│  │  Vite Dev Server → Built Web App      │  │
│  │  Capacitor → Android WebView (APK)    │  │
│  └───────────────────────────────────────┘  │
├─────────────────────────────────────────────┤
│              SPA Router (hash-based)         │
│  ┌──────┐ ┌──────────┐ ┌──────┐ ┌────────┐ │
│  │Auth  │ │ Student  │ │Admin │ │Caretaker│ │
│  │Pages │ │ Dashboard│ │Panel │ │Panel    │ │
│  └──────┘ └──────────┘ └──────┘ └────────┘ │
│  ┌──────┐ ┌──────────┐ ┌──────┐            │
│  │Gate  │ │ Mess     │ │Splash│            │
│  │Panel │ │ Panel    │ │      │            │
│  └──────┘ └──────────┘ └──────┘            │
├─────────────────────────────────────────────┤
│           State & API Layer                  │
│  ┌──────────┐ ┌──────────┐ ┌─────────────┐ │
│  │ Store.js │ │ Auth.js  │ │ Supabase.js  │ │
│  │ (state)  │ │ (session)│ │ (client)     │ │
│  └──────────┘ └──────────┘ └─────────────┘ │
├─────────────────────────────────────────────┤
│           Backend / Database                 │
│  ┌───────────────────────────────────────┐  │
│  │  Supabase Platform                    │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────┐  │  │
│  │  │PostgreSQL│ │Realtime  │ │Auth  │  │  │
│  │  │Database  │ │Subscriber│ │      │  │  │
│  │  └──────────┘ └──────────┘ └──────┘  │  │
│  └───────────────────────────────────────┘  │
└─────────────────────────────────────────────┘
```

---

## 3. Technology Stack

| Technology | Purpose |
|------------|---------|
| **JavaScript (Vanilla ES6)** | Core application logic, modular architecture |
| **Supabase** | Backend-as-a-Service: PostgreSQL database, Auth, Realtime subscriptions |
| **PostgreSQL** | Relational database with Row-Level Security (RLS) |
| **Vite** | Fast build tool and dev server (v8) |
| **Capacitor** | Native Android wrapper for APK deployment (v8) |
| **Chart.js** | Dashboard charts and analytics |
| **html2pdf.js** | PDF generation for reports and outpass |
| **html5-qrcode** | QR code scanning for gate staff |
| **QRCode.js** | QR code generation for outpass |
| **@supabase/supabase-js** | Supabase client library |
| **@fontsource/inter** | Inter font family |
| **@fontsource/material-icons-outlined** | Material icons |

### Rationale
- **Supabase** eliminates backend management while providing PostgreSQL, real-time, and auth out of the box
- **Capacitor** converts the web app into a native Android APK with minimal overhead
- **Vite** offers fast HMR and optimized production builds
- **Chart.js** is lightweight and sufficient for dashboard analytics

---

## 4. Features in Detail

### 4.1 Student Module
- **Dashboard** — Overview of attendance, pending leaves, mess feedback, announcements
- **Leave Requests** — Apply for leave with date range and reason; view status
- **QR Outpass** — Generate a time-bound QR code for gate exit/re-entry
- **Mess** — View daily menu, submit ratings and feedback
- **Announcements** — View hostel-wide notices in real time
- **Polls** — Participate in hostel polls
- **Complaints** — File and track complaints (electric, plumbing, cleanliness, etc.)

### 4.2 Caretaker Module
- **Dashboard** — Pending requests, attendance summary, resident count
- **Residents** — View and manage student resident list
- **Requests** — Approve/reject leave and outpass requests
- **Attendance** — Mark and view daily attendance
- **Auto-Attendance Scheduler** — Automated attendance on a schedule

### 4.3 Gate Staff Module
- **Dashboard** — Recent entries/exits
- **History** — Searchable entry/exit logs
- **In-House Status** — View currently in-house students
- **QR Scanner** — Scan student outpass QR codes for validation

### 4.4 Admin Module
- **User Management** — Create, edit, disable users; assign roles
- **Leave Management** — Oversee all leave requests
- **Audit Logs** — Full action history with timestamps
- **Config** — System-wide settings (hostel name, timing, etc.)
- **Mess Management** — Configure mess staff, menu templates
- **Complaints** — Resolve and track complaint status

### 4.5 Mess Staff Module
- **Dashboard** — Menu overview, meal statistics
- **Menu Management** — Create and update daily/weekly menus
- **Ratings** — View student feedback and ratings

### 4.6 QR Outpass System
- Students generate QR codes (time-bound, single-use)
- Gate staff scan codes using device camera
- Validation against database with expiry check
- Automatic entry/exit logging

### 4.7 Security & Reliability
- **Row-Level Security (RLS)** in PostgreSQL per role
- **Rate Limiting** on API endpoints
- **Audit Logging** on all state-changing operations
- **Session Management** via Supabase Auth

---

## 5. Database Design

The system uses a PostgreSQL database hosted on Supabase with the following core tables (managed via migration files `dormflow_migration_v2` through `v6`):

- **profiles** — Extended user profiles with role assignment
- **rooms** — Room inventory and allocation
- **attendance** — Daily attendance records
- **leaves** — Leave request records
- **outpass** — QR outpass records with validity
- **complaints** — Complaint tickets
- **mess_menu** — Daily/weekly menu items
- **mess_ratings** — Student ratings and feedback
- **announcements** — Hostel-wide notices
- **polls** — Poll questions and responses
- **audit_logs** — Immutable action history

RLS policies enforce data isolation per role and per user.

---

## 6. Implementation Details

### Router (`src/router.js`)
Hash-based SPA router that maps URL hashes to page rendering functions. Includes guards for authentication and role-based access.

### State Store (`src/store.js`)
Centralized reactive state management using a simple observer pattern. Holds current user, session, and app configuration.

### Supabase Integration (`src/supabase.js`)
Initializes the Supabase client with environment variables, sets up real-time subscriptions, and exports helper functions for common queries.

### QR System (`src/qr.js`)
Generates QR codes using `qrcode` library and scans using `html5-qrcode`. Each outpass includes a unique token, user ID, and expiry timestamp.

### Auto-Attendance Scheduler
Uses Supabase cron-like scheduling (pg_cron extension) to automate attendance marking at predefined times.

---

## 7. Usage Guide

### Web
1. Run `npm run dev` to start the development server
2. Navigate to `http://localhost:5173`
3. Login with assigned credentials
4. Role-based dashboard appears on successful login

### Android APK
1. Run `npm run build` to build the web app
2. Run `npx cap sync` to sync with Capacitor
3. Open `android/` in Android Studio
4. Build APK and install on device

### Environment
- Supabase URL and anon key must be set in `.env`
- Database migrations are in `supabase/` and `dormflow_migration_v*.sql`

---

## 8. Results & Conclusion

The Hostel Management System successfully digitizes all major hostel operations at UCE Ariyalur. The mobile-first design with Android APK support ensures accessibility for students and staff. Supabase provides a robust, scalable backend with zero server management overhead.

Key metrics:
- 5 distinct user roles with granular permissions
- Real-time announcements and notifications
- QR-based outpass with validation and expiry
- Automated attendance scheduling
- Full audit trail for compliance

The project is version 3.0.9, indicating iterative development and refinement based on real-world usage.

---

## 9. Future Scope

- **Biometric Integration** — Fingerprint/face recognition for attendance
- **Payment Gateway** — Hostel fee collection
- **Parent Portal** — Parent notification and communication
- **Visitor Management** — Digital visitor log
- **Inventory Management** — Track hostel assets and supplies
- **AI-based Anomaly Detection** — Suspicious outpass or attendance patterns
- **Multi-hostel Support** — Scale to multiple hostel buildings

---

## 10. References

- [Supabase Documentation](https://supabase.com/docs)
- [Vite Documentation](https://vitejs.dev/)
- [Capacitor Documentation](https://capacitorjs.com/)
- [Chart.js Documentation](https://www.chartjs.org/)
- [html2pdf.js](https://ekoopmans.github.io/html2pdf.js/)
- [html5-qrcode](https://github.com/mebjas/html5-qrcode)
- [QRCode.js](https://github.com/davidshimjs/qrcodejs)

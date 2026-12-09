# UCE IT — Hostel Management System

A full-featured Hostel Management System for **University College of Engineering Ariyalur (UCE)**. Manages room allocation, attendance, complaints, notifications, mess operations, and QR-based outpass. Built as a mobile-first web app with Android APK via Capacitor.

## Tech Stack

![JavaScript](https://img.shields.io/badge/JavaScript-F7DF1E?style=flat&logo=javascript&logoColor=black)
![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?style=flat&logo=supabase&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?style=flat&logo=postgresql&logoColor=white)
![Vite](https://img.shields.io/badge/Vite-646CFF?style=flat&logo=vite&logoColor=white)
![Capacitor](https://img.shields.io/badge/Capacitor-119EFF?style=flat&logo=capacitor&logoColor=white)
![Chart.js](https://img.shields.io/badge/Chart.js-FF6384?style=flat&logo=chart.js&logoColor=white)
![html2pdf](https://img.shields.io/badge/html2pdf.js-FF4136?style=flat)
![QRCode](https://img.shields.io/badge/QRCode.js-000000?style=flat)

## Key Features

### Roles
- **Student** — Dashboard, Leave requests, QR Outpass, Mess menu & feedback, Announcements, Polls, Complaints
- **Caretaker** — Dashboard, Requests management, Resident directory, Attendance, Auto-Attendance Scheduler
- **Gate Staff** — Dashboard, Entry/Exit history, In-House status
- **Admin** — User management, Leave approvals, Audit logs, System config & settings, Mess management, Complaint resolution
- **Mess Staff** — Dashboard, Menu management, Ratings & feedback

### Core Modules
- **QR Outpass System** — Generate and scan QR codes for student outpass with validation
- **Auto-Attendance Scheduler** — Automated attendance marking via scheduler
- **Audit Logging** — Full audit trail of all system actions
- **Rate Limiting** — API rate limiting for security
- **Role-Based Access Control** — Granular permissions per role
- **Supabase Real-Time** — Live updates for announcements, notifications, and attendance

## Setup

### Prerequisites
- Node.js (v18+)
- A Supabase project (URL and anon key)

### Installation

```bash
git clone <repo-url>
cd "hostel management system"
npm install
```

### Environment Variables

Copy `.env.example` to `.env` and fill in your Supabase credentials:

```
VITE_SUPABASE_URL=https://your-project.supabase.co
VITE_SUPABASE_ANON_KEY=your-anon-key
```

### Development

```bash
npm run dev
```

### Build

```bash
npm run build
```

### Android APK (Capacitor)

```bash
npx cap sync
npx cap open android
```
Then build the APK in Android Studio.

## Project Structure

```
├── src/
│   ├── assets/
│   ├── pages/
│   │   ├── admin/
│   │   ├── caretaker/
│   │   ├── gate/
│   │   ├── mess/
│   │   ├── student/
│   │   ├── login.js
│   │   ├── register.js
│   │   └── splash.js
│   ├── styles/
│   ├── auth.js
│   ├── main.js
│   ├── router.js
│   ├── store.js
│   ├── qr.js
│   ├── helpers.js
│   └── supabase.js
├── supabase/           — Migrations & setup SQL
├── public/
├── android/            — Capacitor Android project
├── capacitor.config.json
├── vite.config.js
└── package.json
```

## Author

**Varun C** — UCE Ariyalur, IT Department

# Online GST Calculator India (FY 2026-27) - Multi-Page Platform

A modern, high-performance, and audit-ready **Multi-Page Online GST Calculator Platform for India (FY 2026-27)** inspired by leading fintech interfaces (like Wise) and tailored for Indian tax compliance.

---

## 📄 Dedicated Separate Pages Architecture

| Page | File | Key Features |
| :--- | :--- | :--- |
| **Main Calculator Hub** | `index.html` | Full interactive GST calculator, live formulas, Indian words converter, copy/print statements. |
| **GST Rate Slabs** | `gst-rates.html` | In-depth breakdown of 0%, 3%, 5%, 12%, 18%, 28% slabs + interactive cross-slab impact matrix. |
| **Calculation Formulas** | `gst-formulas.html` | Add GST (Exclusive), Remove GST (Inclusive), Intra-state (CGST+SGST) and Inter-state (IGST) math equations. |
| **HSN & SAC Code Finder** | `hsn-sac-finder.html` | Searchable database of goods and commercial services with one-click rate application to the calculator. |
| **Comprehensive GST Guide** | `gst-guide.html` | Dual GST architecture, Input Tax Credit (ITC) utilization hierarchy, and Reverse Charge Mechanism (RCM). |
| **Blog, Real Stats & Case Studies** | `blog.html` | Official Ministry of Finance revenue collection stats (₹20.18+ Lakh Crore) & empirical business case studies. |
| **Frequently Asked Questions** | `faq.html` | Snippet-ready answers (AEO/AIO) with expandable accordion and Schema.org `FAQPage` structured data. |

---

## 🎯 SEO, GEO, AIO, AEO & Google E-E-A-T Compliance

- **Focus Keyword:** `"gst calculator"`
  - Included across every separate page in **H1**, **H2**, **H3**, the **opening text of the first paragraph**, and image **alt attributes** (`alt="gst calculator"`).
- **Inter-Linking Structure:**
  - Robust network of internal navigation links between all 7 pages and anchor targets.
- **External Authority Links:**
  - Official links to [gst.gov.in](https://www.gst.gov.in), [cbic-gst.gov.in](https://cbic-gst.gov.in), [gstcouncil.gov.in](https://gstcouncil.gov.in/), and [pib.gov.in](https://pib.gov.in).
- **Structured Data (Schema.org):**
  - `WebApplication`, `Blog`, `BlogPosting`, `Article`, `HowTo`, `FAQPage`, and `BreadcrumbList` JSON-LD schemas.
- **Privacy & Compliance:**
  - Fully anonymous, institutional brand identity without personal names or private telephone numbers.

---

## 📂 Project Structure

```text
Gst calculator/
├── index.html            # Main calculator hub
├── gst-rates.html        # Separate page: Statutory GST Rate Slabs (0%-28%)
├── gst-formulas.html     # Separate page: Add/Remove GST Mathematical Formulas
├── hsn-sac-finder.html   # Separate page: HSN & SAC Code Directory & Rate Search
├── gst-guide.html        # Separate page: Dual GST Model & Input Tax Credit Guide
├── blog.html             # Separate page: Official Stats & Empirical Case Studies
├── faq.html              # Separate page: Frequently Asked Questions
├── admin.html            # Standalone visual CMS Admin Control Center
├── server.ps1            # Lightweight native PowerShell REST API & file server
├── start-admin.bat       # 1-Click launcher for Admin Panel & local server
├── logo.png              # Primary transparent logo (Light theme)
├── logo-dark.png         # Contrast-optimized transparent logo (Dark theme & Footer)
├── gst-calculator-flow.svg # Visual vector infographic diagram
├── style.css             # Unified responsive stylesheet (Dark/Light mode, Print)
├── app.js                # Multi-page safe JavaScript calculation engine
├── robots.txt            # Search engine & AI crawler instructions
├── sitemap.xml           # Multi-page XML sitemap with image extensions
├── llms.txt              # Standard machine-readable AI context (llmstxt.org)
├── llms-full.txt         # Comprehensive knowledge base for LLM ingestion
└── README.md             # Platform documentation
```

---

## 🎛️ Admin Panel (CMS)

A full-featured CMS admin panel is built right into the platform to allow you to **edit, update, create, and delete content and pages**:

### How to Launch the Admin Panel:
1. **Option 1 (Recommended - 1-Click Launch)**: Double-click [`start-admin.bat`](start-admin.bat). This starts the local server and automatically opens `http://localhost:8080/admin.html` in your browser.
2. **Option 2 (Direct Browser Mode)**: Double-click [`admin.html`](admin.html) directly in Chrome or Edge, click **"📁 Connect Site Folder"**, and select your project folder. The browser directly saves edits to your hard drive using the native File System Access API!

### Admin Panel Capabilities:
- 📊 **Dashboard Overview**: Real-time stats on active pages, word count, and SEO health.
- 📑 **Page Manager**: View all pages, file sizes, last modified times, and quick edit links.
- ✏️ **Visual & Section Editor**:
  - Edit Page Title, Meta Description, Focus Keyword (`gst calculator`), and Canonical URLs.
  - Edit Main `H1` Heading, Hero Subtitle, and Opening Paragraph (with live compliance validation).
  - Raw HTML Editor with instant live split-screen preview.
- 📰 **Case Studies Manager**: Add, edit, or remove empirical business case studies on `blog.html`.
- ❓ **FAQ Manager**: Add, edit, or delete questions and answers on `faq.html`. Automatically synchronizes both the visible accordion and Google Schema.org `FAQPage` JSON-LD!
- ➕ **Create New Page Wizard**: Generate fully styled, responsive new pages that automatically inherit site headers, footers, theme toggle, and register in `sitemap.xml`.
- 🗑️ **Delete Pages**: Safely delete or archive custom pages with trash backups. Core pages are protected from accidental removal.
- 🗄️ **Automatic Revisions & Backups**: Every save automatically creates a timestamped `.bak` snapshot in `/backups/` with one-click restore.

---

## 💻 How to Run Website Locally

Simply double-click `index.html` or any of the separate HTML files to open the platform in any web browser. All styles, logic, and calculations run 100% offline without dependencies.

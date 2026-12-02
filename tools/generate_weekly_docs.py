import struct
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SCREENSHOTS = ROOT / "docs" / "weeks" / "screenshots"
OUTPUT = ROOT / "docs" / "weeks"

WEEKLY_CONTENT = {
    13: {
        "title": "Automation Foundation — SA7",
        "objective": "Build a bounded consultation workflow that prevents booking conflicts, queues reminders, and releases cancelled appointments.",
        "implemented": [
            "The API implements transactional booking, overlap checks, cancellation, wait-list promotion, and reminder queue records.",
            "The Flutter web client supports sign-in, consultation requests, cancellation, and faculty availability.",
        ],
        "validation": [
            "The Flutter widget suite passed 2 tests; the API suite passed 4 tests.",
            "The API health endpoint reported MySQL connected. The current database contained 3 available slots, 1 cancelled appointment, and no wait-list records.",
            "An earlier session reported a live database-backed booking; conflict concurrency and reminder delivery were not re-tested for this report.",
        ],
        "limitations": "Reminder records are queued, but no email/SMS delivery worker is included. Concurrent booking and full wait-list integration still need dedicated database-backed tests.",
    },
    14: {
        "title": "Secure Integration — SA8 and IA5",
        "objective": "Protect the API boundary, validate user input, minimize exposed account data, and restrict actions by role.",
        "implemented": [
            "Student registration hashes passwords with bcrypt. Login returns a two-hour signed token; the Flutter client keeps it in memory only.",
            "Faculty slot publishing and student booking are role-gated. Appointment reads and cancellations are scoped to the signed-in user or faculty member, with staff access for support.",
            "Parameterized SQL, request-size limits, helmet headers, explicit CORS origin, authentication rate limits, and safe error responses are configured.",
            "Dedicated Faculty and Staff demo accounts are provisioned in the local database; public registration continues to create student accounts only.",
        ],
        "validation": [
            "Both Faculty and Staff demo account logins were verified. The API test suite passed 4 tests, including malformed registration, authentication enforcement, and signing-secret validation.",
            "The local database currently contains student, faculty, and staff role records. Production HTTPS and an external security assessment were not performed.",
        ],
        "limitations": "There is no in-app role-administration screen; privileged role assignment remains an administrator operation. Production TLS, secret management, and external review remain deployment responsibilities.",
    },
    15: {
        "title": "Testing and Hardening — IA6",
        "objective": "Maintain traceable checks for core UI behavior, invalid inputs, authentication boundaries, and regressions.",
        "implemented": [
            "Flutter widget tests cover the offline preview and the signed-in consultation request flow.",
            "Node API tests cover invalid registration, unauthenticated appointment access, JWT-secret configuration, and a simulated database outage.",
            "Booking code returns explicit conflict responses for occupied slots and overlapping student appointments; database transactions protect concurrent booking attempts.",
        ],
        "validation": [
            "Flutter tests passed: 2. Backend tests passed: 4. Flutter analysis reported no issues, and the Flutter release web build completed successfully.",
            "The local website returned HTTP 200 and the live API health check reported the database connected.",
            "Database-concurrency, wait-list, reminder-delivery, accessibility, and formal security tests were not part of this verification.",
        ],
        "limitations": "Passing automated tests is not a security certification. Add repeatable database-backed integration and concurrency tests before claiming those paths are fully hardened.",
    },
    16: {
        "title": "Performance, Reliability and Deployment Evaluation",
        "objective": "Evaluate runtime behavior under ordinary and peak workload, operational health, deployment configuration, and recovery readiness.",
        "implemented": [
            "The API exposes a database health check, uses a bounded MySQL connection pool, and limits appointment/slot queries to 100 results.",
            "Database, JWT, port, and browser-origin settings are environment-configured; the repository includes a local setup template.",
            "The Flutter client reports API availability and explicitly labels unsaved preview data when the API cannot be reached.",
            "A release web build is served locally on port 5000 and the API on port 3000.",
        ],
        "validation": [
            "At report time, the website returned HTTP 200 and the API health endpoint reported MySQL connected.",
            "No load/performance run, resource profile, production HTTPS check, backup/restore rehearsal, or rollback exercise was completed.",
        ],
        "limitations": "The verified deployment is local, not public production hosting. Production readiness still requires HTTPS, monitoring, workload measurements, backup/restore and rollback evidence.",
    },
    17: {
        "title": "UAT Documentation and Evaluation — SA9 and AS3",
        "objective": "Prepare representative student, faculty, and support scenarios with clear evidence capture and dispositions.",
        "implemented": [
            "The interface exposes student account, slot request, cancellation, and faculty availability workflows through the MySQL API.",
            "UAT cases are prepared for student booking, duplicate/overlapping requests, faculty availability publishing, cancellation, and wait-list promotion.",
            "Faculty and Staff demo account sign-ins were verified; expected outcomes and known limitations are recorded in this report.",
        ],
        "validation": [
            "The live database health check succeeded and the current database had 3 available slots.",
            "Formal UAT sessions, participant findings, acceptance dispositions, and defect retesting have not been conducted.",
        ],
        "limitations": "This is a UAT preparation record, not a sign-off. Capture participant, date, controlled data, actual result, defect ID, disposition, and retest result before acceptance.",
    },
    18: {
        "title": "Final Examination and Technical Defense — E3",
        "objective": "Prepare a truthful end-to-end demonstration and concise defense of architecture, automation, security, testing, deployment, and recovery decisions.",
        "implemented": [
            "Architecture: Flutter web client → Express REST API → MySQL. The API owns validation, role checks, transactions, scheduling records, and reminder queue entries.",
            "Demonstration sequence: sign in as student, inspect available slots, request a consultation, verify the record, cancel it, and explain wait-list promotion. Faculty slot publishing requires a Faculty account.",
            "The six milestone screenshots and feature-specific source selections are packaged with the weekly reports.",
        ],
        "validation": [
            "The release web build and local website were verified; Flutter tests passed 2 and backend tests passed 4. Faculty and Staff demo logins were verified.",
            "A prior session reported one live database-backed booking. The complete booking/cancellation/wait-list demonstration and oral defense were not repeated as part of this report.",
        ],
        "limitations": "Final defense status: preparation in progress. Complete witnessed live workflow testing, UAT sign-off, performance/deployment evidence, recovery rehearsal, and maintenance planning before final examination.",
    },
}

WEEKLY_SOURCE = {
    13: [
        "lib/main.dart",
        "backend/src/app.js",
        "backend/src/db.js",
        "backend/schema.sql",
    ],
    14: [
        "lib/main.dart",
        "backend/src/app.js",
        "backend/src/db.js",
        "backend/schema.sql",
    ],
    15: [
        "test/widget_test.dart",
        "backend/test/app.test.js",
        "lib/main.dart",
        "backend/src/app.js",
    ],
    16: [
        "backend/src/server.js",
        "backend/src/db.js",
        "backend/src/app.js",
        "backend/.env.example",
        "lib/main.dart",
    ],
    17: [
        "test/widget_test.dart",
        "backend/test/app.test.js",
        "lib/main.dart",
        "backend/src/app.js",
    ],
    18: [
        "lib/main.dart",
        "backend/src/app.js",
        "backend/src/server.js",
        "test/widget_test.dart",
        "backend/test/app.test.js",
    ],
}

WEEKLY_EVIDENCE = {
    13: {
        "purpose": "Prove the core consultation workflow is safe to automate: only open slots are booked, overlapping appointments are rejected, and cancellation handles the slot or waiting queue.",
        "description": "A student selects a faculty-published slot and enters a consultation topic. The API validates the request, locks the database rows, checks conflicts, creates the appointment and reminder record, then confirms the transaction. Cancellation either releases the slot or promotes the earliest waiting student.",
        "checks": [
            {
                "name": "Student request UI regression",
                "input": "Widget test uses a mock student login (student@example.test), slot ID 17, and topic “Project planning”.",
                "expected": "The mock API receives one appointment request and the interface shows “Consultation requested and saved.”",
                "observed": "Passed in the Flutter widget suite. This is a mock-client UI test, not a live database booking test.",
            },
            {
                "name": "Live service health",
                "input": "GET http://127.0.0.1:3000/api/health",
                "expected": "HTTP 200 with database status connected.",
                "observed": "The endpoint returned status ok and database connected.",
            },
            {
                "name": "Concurrent slot conflict",
                "input": "Two students attempt to confirm the same available slot at the same time.",
                "expected": "At most one booking is confirmed; the other receives a conflict response.",
                "observed": "Not exercised in this documentation run; include a database-backed concurrency test before claiming verified behavior.",
            },
        ],
        "commands": [
            "flutter test",
            "Set-Location backend; npm test",
            "curl.exe -i http://127.0.0.1:3000/api/health",
        ],
        "snippets": [
            ("backend/src/app.js", 190, 216, "Student booking validation and row locking"),
            ("backend/src/app.js", 231, 246, "Appointment, slot, reminder, and transaction commit"),
            ("backend/src/app.js", 290, 319, "Wait-list promotion or slot release on cancellation"),
        ],
    },
    14: {
        "purpose": "Show how the system authenticates users and limits sensitive operations to the correct role.",
        "description": "Registration validates the name, email, and password and always creates a student account. Passwords are hashed; successful login issues a short-lived signed token containing the assigned role. Faculty-only and student-only endpoints use server-side role checks. Staff accounts are provisioned by an administrator, not by public registration.",
        "checks": [
            {
                "name": "Invalid registration input",
                "input": "POST /api/auth/register with name “A”, email “not-an-email”, and password “short”.",
                "expected": "HTTP 400 with a validation error, before any database insert.",
                "observed": "Passed in the backend API test suite.",
            },
            {
                "name": "Unauthenticated appointment access",
                "input": "GET /api/appointments without an Authorization bearer token.",
                "expected": "HTTP 401 and an authentication-required error.",
                "observed": "Passed in the backend API test suite.",
            },
            {
                "name": "Faculty and Staff sign-in",
                "input": "Sign in with each locally provisioned demo account.",
                "expected": "The API returns the account’s assigned role in the authenticated user record.",
                "observed": "Both local demo logins were verified. Passwords are intentionally omitted from the evidence report.",
            },
        ],
        "commands": [
            "Set-Location backend; npm test",
            "curl.exe -i http://127.0.0.1:3000/api/appointments",
        ],
        "snippets": [
            ("backend/src/app.js", 33, 54, "Registration validation, password hashing, and student-only assignment"),
            ("backend/src/app.js", 60, 85, "Credential verification and role-bearing signed token"),
            ("backend/src/app.js", 373, 379, "Server-side role guard"),
        ],
    },
    15: {
        "purpose": "Provide repeatable checks that catch regressions in the interface, request validation, authentication, and outage handling.",
        "description": "The test suite separates Flutter widget behavior from Express API behavior. UI tests use a fake API, while API tests use an in-memory server and controlled pool responses. This makes the tests repeatable without changing live database records.",
        "checks": [
            {
                "name": "Flutter widget tests",
                "input": "Run flutter test, including the preview test and the mock sign-in/request flow.",
                "expected": "Both widget tests complete successfully.",
                "observed": "2 tests passed.",
            },
            {
                "name": "Backend API tests",
                "input": "Run npm test from the backend folder.",
                "expected": "Validation, authentication, signing-secret, and simulated database-outage cases pass.",
                "observed": "4 tests passed. The simulated outage expects HTTP 503; it is not evidence that the live database is down.",
            },
            {
                "name": "Static checks and web build",
                "input": "Run flutter analyze and flutter build web --release with the local API base URL.",
                "expected": "No analyzer issues and a completed release web build.",
                "observed": "Analyzer reported no issues and the release web build completed.",
            },
        ],
        "commands": [
            "flutter test",
            "Set-Location backend; npm test",
            "flutter analyze",
            "flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:3000/api",
        ],
        "snippets": [
            ("test/widget_test.dart", 19, 42, "Mocked sign-in and appointment-request regression"),
            ("backend/test/app.test.js", 24, 34, "Invalid registration API test input and expected 400"),
            ("backend/test/app.test.js", 52, 64, "Simulated database outage and expected 503"),
        ],
    },
    16: {
        "purpose": "Assess whether the local system can start, report dependencies, and serve the web client reliably—and identify what remains before production.",
        "description": "The API reads database settings from environment configuration, uses a bounded MySQL pool, and exposes a health endpoint. The web build is served locally on port 5000 and calls the API on port 3000. No load or recovery exercise is implied by a successful health check.",
        "checks": [
            {
                "name": "Database readiness",
                "input": "GET http://127.0.0.1:3000/api/health.",
                "expected": "HTTP 200 while MySQL is reachable; HTTP 503 if the database query fails.",
                "observed": "Returned HTTP 200 with status ok and database connected.",
            },
            {
                "name": "Website availability",
                "input": "GET http://127.0.0.1:5000/.",
                "expected": "HTTP 200 and the Flutter web application is served.",
                "observed": "Returned HTTP 200.",
            },
            {
                "name": "Load and recovery",
                "input": "Load test, backup/restore, and rollback rehearsal.",
                "expected": "Measured response times and documented successful recovery.",
                "observed": "Not performed; no performance or recovery claim is made.",
            },
        ],
        "commands": [
            "curl.exe -i http://127.0.0.1:3000/api/health",
            "curl.exe -I http://127.0.0.1:5000/",
        ],
        "snippets": [
            ("backend/src/app.js", 23, 31, "Database health endpoint"),
            ("backend/src/db.js", 3, 20, "Environment validation and bounded MySQL connection pool"),
            ("backend/src/server.js", 1, 13, "API startup and graceful shutdown wiring"),
        ],
    },
    17: {
        "purpose": "Record user-acceptance scenarios, actual outcomes, defects, and sign-off instead of treating a screenshot as UAT evidence.",
        "description": "The following scenarios are ready for a student, faculty member, and staff reviewer. Record the test account role (never its password), starting database state, input, expected result, observed result, evidence filename, defect/disposition, and retest. Automated checks and demo-account login verification are supporting evidence, not formal participant acceptance.",
        "checks": [
            {
                "name": "Student books an open slot",
                "input": "Student test account; choose a listed available slot and enter a consultation topic.",
                "expected": "Appointment is confirmed, the slot becomes booked, and a reminder row is queued.",
                "observed": "Automated UI behavior is covered with a mock API. Formal live UAT result: NOT RUN.",
            },
            {
                "name": "Faculty publishes availability",
                "input": "Faculty test account; submit a future start/end time that does not overlap another slot.",
                "expected": "Slot is saved and appears in availability; overlapping time is rejected.",
                "observed": "Faculty sign-in was verified; this scenario has not been run as formal UAT.",
            },
            {
                "name": "Cancellation with waiting student",
                "input": "Cancel a confirmed appointment while one student is waiting for its slot.",
                "expected": "Earliest waiting student is promoted; otherwise the slot is released.",
                "observed": "Not run as formal UAT. Record actual database rows and screen evidence when tested.",
            },
            {
                "name": "Staff cross-role review",
                "input": "Staff test account views appointment records for the support workflow.",
                "expected": "Authorized staff can access the records allowed by the API; unauthorized roles are denied.",
                "observed": "Staff sign-in was verified; workflow acceptance remains pending.",
            },
        ],
        "commands": [
            "flutter test",
            "Set-Location backend; npm test",
            "Evidence to capture: dated scenario sheet, redacted screen capture, actual result, defect ID, disposition, and retest.",
        ],
        "snippets": [
            ("test/widget_test.dart", 19, 42, "Automated student request scenario using a fake API"),
            ("backend/test/app.test.js", 37, 43, "Authentication-boundary test"),
        ],
    },
    18: {
        "purpose": "Prepare a reproducible final demonstration and explain the client/API/database architecture with honest test and deployment limits.",
        "description": "The Flutter web application calls the Express API, which validates requests, enforces roles, and uses MySQL for consultation records. The API queues reminder records but does not deliver email or SMS. The steps below reproduce the local website; they do not deploy it publicly.",
        "checks": [
            {
                "name": "Local startup",
                "input": "Start MySQL in XAMPP, run npm start in backend, build Flutter web with the local API URL, and serve build/web on port 5000.",
                "expected": "API health reports database connected and the website opens at http://127.0.0.1:5000.",
                "observed": "Website returned HTTP 200 and API health reported status ok/database connected.",
            },
            {
                "name": "Automated regression suite",
                "input": "Run flutter test and npm test.",
                "expected": "2 Flutter tests and 4 backend tests pass.",
                "observed": "Both suites passed with those counts.",
            },
            {
                "name": "End-to-end demonstration",
                "input": "Sign in as student, book an open slot, inspect the appointment, cancel, then demonstrate faculty availability and wait-list behavior.",
                "expected": "Each change is reflected in MySQL and role restrictions behave as specified.",
                "observed": "A previous session reported one live database-backed booking. The complete demonstration and oral defense were not repeated for this report.",
            },
        ],
        "commands": [
            "Set-Location backend; npm start",
            "Set-Location <project-root>; flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:3000/api",
            "npx --yes serve build\\web -l 5000",
        ],
        "snippets": [
            ("lib/main.dart", 1, 10, "Configurable API URL used by the web client"),
            ("backend/src/server.js", 1, 13, "Express API and MySQL pool startup"),
            ("backend/src/app.js", 190, 216, "Role-gated transactional booking path"),
        ],
    },
}


NS = {
    "w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
    "r": "http://schemas.openxmlformats.org/officeDocument/2006/relationships",
    "wp": "http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing",
    "a": "http://schemas.openxmlformats.org/drawingml/2006/main",
    "pic": "http://schemas.openxmlformats.org/drawingml/2006/picture",
    "rel": "http://schemas.openxmlformats.org/package/2006/relationships",
    "ct": "http://schemas.openxmlformats.org/package/2006/content-types",
}

for prefix, uri in NS.items():
    ET.register_namespace(prefix if prefix != "rel" and prefix != "ct" else "", uri)


def element(parent, tag, attributes=None):
    return ET.SubElement(parent, tag, attributes or {})


def paragraph(parent, text, *, bold=False, size=22):
    p = element(parent, f"{{{NS['w']}}}p")
    ppr = element(p, f"{{{NS['w']}}}pPr")
    element(ppr, f"{{{NS['w']}}}spacing", {f"{{{NS['w']}}}after": "120"})
    run = element(p, f"{{{NS['w']}}}r")
    rpr = element(run, f"{{{NS['w']}}}rPr")
    if bold:
        element(rpr, f"{{{NS['w']}}}b")
    element(rpr, f"{{{NS['w']}}}sz", {f"{{{NS['w']}}}val": str(size)})
    text_node = element(run, f"{{{NS['w']}}}t")
    text_node.text = text
    return p


def bullet(parent, text):
    return paragraph(parent, f"•  {text}", size=19)


def code_paragraph(parent, line_number, text):
    p = element(parent, f"{{{NS['w']}}}p")
    ppr = element(p, f"{{{NS['w']}}}pPr")
    element(ppr, f"{{{NS['w']}}}spacing", {f"{{{NS['w']}}}after": "0"})
    run = element(p, f"{{{NS['w']}}}r")
    rpr = element(run, f"{{{NS['w']}}}rPr")
    element(
        rpr,
        f"{{{NS['w']}}}rFonts",
        {
            f"{{{NS['w']}}}ascii": "Consolas",
            f"{{{NS['w']}}}hAnsi": "Consolas",
        },
    )
    element(rpr, f"{{{NS['w']}}}sz", {f"{{{NS['w']}}}val": "16"})
    display_text = f"{line_number:>4} | {text or ' '}" if line_number else text
    text_node = element(p, f"{{{NS['w']}}}t", {
        "{http://www.w3.org/XML/1998/namespace}space": "preserve",
    })
    text_node.text = display_text
    return p


def source_excerpt(parent, source_path, start_line, end_line, label):
    paragraph(
        parent,
        f"{label} — {source_path}:{start_line}-{end_line}",
        bold=True,
        size=19,
    )
    lines = (ROOT / source_path).read_text(encoding="utf-8").splitlines()
    for line_number in range(start_line, end_line + 1):
        code_paragraph(parent, line_number, lines[line_number - 1])


def image_paragraph(parent, image_path):
    with image_path.open("rb") as image_file:
        image_file.seek(16)
        pixel_width, pixel_height = struct.unpack(">II", image_file.read(8))
    width_emu = 5_700_000
    height_emu = round(width_emu * pixel_height / pixel_width)
    p = element(parent, f"{{{NS['w']}}}p")
    run = element(p, f"{{{NS['w']}}}r")
    drawing = element(run, f"{{{NS['w']}}}drawing")
    inline = element(
        drawing,
        f"{{{NS['wp']}}}inline",
        {"distT": "0", "distB": "0", "distL": "0", "distR": "0"},
    )
    element(inline, f"{{{NS['wp']}}}extent", {"cx": str(width_emu), "cy": str(height_emu)})
    element(inline, f"{{{NS['wp']}}}docPr", {"id": "1", "name": image_path.name})
    graphic = element(inline, f"{{{NS['a']}}}graphic")
    graphic_data = element(graphic, f"{{{NS['a']}}}graphicData", {"uri": NS["pic"]})
    picture = element(graphic_data, f"{{{NS['pic']}}}pic")
    nv_pic = element(picture, f"{{{NS['pic']}}}nvPicPr")
    element(nv_pic, f"{{{NS['pic']}}}cNvPr", {"id": "0", "name": image_path.name})
    element(nv_pic, f"{{{NS['pic']}}}cNvPicPr")
    fill = element(picture, f"{{{NS['pic']}}}blipFill")
    element(fill, f"{{{NS['a']}}}blip", {f"{{{NS['r']}}}embed": "rId1"})
    stretch = element(fill, f"{{{NS['a']}}}stretch")
    element(stretch, f"{{{NS['a']}}}fillRect")
    shape = element(picture, f"{{{NS['pic']}}}spPr")
    xfrm = element(shape, f"{{{NS['a']}}}xfrm")
    element(xfrm, f"{{{NS['a']}}}off", {"x": "0", "y": "0"})
    element(xfrm, f"{{{NS['a']}}}ext", {"cx": str(width_emu), "cy": str(height_emu)})
    geometry = element(shape, f"{{{NS['a']}}}prstGeom", {"prst": "rect"})
    element(geometry, f"{{{NS['a']}}}avLst")
    return p


def build_document(week, details, screenshot, source_files, evidence):
    document = ET.Element(f"{{{NS['w']}}}document")
    body = element(document, f"{{{NS['w']}}}body")
    paragraph(body, f"Week {week} — {details['title']}", bold=True, size=34)
    paragraph(body, "Faculty Consultation Scheduler  |  Project 13  |  Evidence record  |  2026-12-02", size=18)
    paragraph(body, "Purpose — what this week is for", bold=True, size=24)
    paragraph(body, details["objective"])
    paragraph(body, evidence["purpose"])
    paragraph(body, "Description of the work", bold=True, size=24)
    paragraph(body, evidence["description"])
    paragraph(body, "Work completed and outputs", bold=True, size=24)
    for item in details["implemented"]:
        bullet(body, item)
    paragraph(body, "Evidence checks: inputs, expected result, and observed result", bold=True, size=24)
    for check in evidence["checks"]:
        paragraph(body, check["name"], bold=True, size=20)
        bullet(body, f"Input: {check['input']}")
        bullet(body, f"Expected: {check['expected']}")
        bullet(body, f"Observed: {check['observed']}")
    paragraph(body, "Commands used / steps to reproduce", bold=True, size=24)
    for command in evidence["commands"]:
        code_paragraph(body, 0, command)
    paragraph(body, "Test and service status", bold=True, size=24)
    for item in details["validation"]:
        bullet(body, item)
    paragraph(body, "Code evidence excerpts", bold=True, size=24)
    paragraph(body, "The following excerpts are taken directly from the current source files. Line numbers identify their location in the included source bundle.")
    for source_path, start_line, end_line, label in evidence["snippets"]:
        source_excerpt(body, source_path, start_line, end_line, label)
    paragraph(body, "Screenshot — running Flutter web application", bold=True, size=24)
    image_paragraph(body, screenshot)
    paragraph(body, f"Captured from the Week {week} milestone view. The screenshot supports the written, test, and source evidence; it is not the only evidence.")
    paragraph(body, "Related source files included in the weekly bundle", bold=True, size=24)
    paragraph(body, "These files are selected from the current integrated source tree; they are not historical snapshots from the original week.")
    for source_file in source_files:
        bullet(body, source_file)
    paragraph(body, "Limitations / next steps", bold=True, size=24)
    paragraph(body, details["limitations"])
    sect = element(body, f"{{{NS['w']}}}sectPr")
    element(
        sect,
        f"{{{NS['w']}}}pgSz",
        {f"{{{NS['w']}}}w": "12240", f"{{{NS['w']}}}h": "15840"},
    )
    element(
        sect,
        f"{{{NS['w']}}}pgMar",
        {
            f"{{{NS['w']}}}top": "720",
            f"{{{NS['w']}}}right": "850",
            f"{{{NS['w']}}}bottom": "720",
            f"{{{NS['w']}}}left": "850",
            f"{{{NS['w']}}}header": "360",
            f"{{{NS['w']}}}footer": "360",
            f"{{{NS['w']}}}gutter": "0",
        },
    )
    return ET.tostring(document, encoding="utf-8", xml_declaration=True)


def create_docx(week, details, screenshot, source_files, evidence):
    output = OUTPUT / f"week-{week}-evidence.docx"
    content_types = ET.Element(f"{{{NS['ct']}}}Types")
    element(content_types, f"{{{NS['ct']}}}Default", {"Extension": "rels", "ContentType": "application/vnd.openxmlformats-package.relationships+xml"})
    element(content_types, f"{{{NS['ct']}}}Default", {"Extension": "xml", "ContentType": "application/xml"})
    element(content_types, f"{{{NS['ct']}}}Default", {"Extension": "png", "ContentType": "image/png"})
    element(content_types, f"{{{NS['ct']}}}Override", {"PartName": "/word/document.xml", "ContentType": "application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"})

    relationships = ET.Element(f"{{{NS['rel']}}}Relationships")
    element(
        relationships,
        f"{{{NS['rel']}}}Relationship",
        {
            "Id": "rId1",
            "Type": "http://schemas.openxmlformats.org/officeDocument/2006/relationships/image",
            "Target": "media/screenshot.png",
        },
    )

    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as docx:
        docx.writestr("[Content_Types].xml", ET.tostring(content_types, encoding="utf-8", xml_declaration=True))
        docx.writestr("_rels/.rels", b'<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>')
        docx.writestr(
            "word/document.xml",
            build_document(week, details, screenshot, source_files, evidence),
        )
        docx.writestr("word/_rels/document.xml.rels", ET.tostring(relationships, encoding="utf-8", xml_declaration=True))
        docx.write(screenshot, "word/media/screenshot.png")
    return output


def create_deliverable_archive():
    archive_path = OUTPUT / "weekly-docs-source-evidence.zip"
    readme = (
        "Faculty Consultation Scheduler — Weeks 13–18\n\n"
        "This archive contains one detailed evidence DOCX report and a curated source-code set for each week.\n"
        "Source files are copied from the current integrated project. They are grouped by\n"
        "milestone feature and are not historical snapshots of the code at each original week.\n"
        "No local .env file, database password, JWT secret, or demo-account password is included.\n"
        "See each source/week-NN/SOURCE-NOTES.txt for the included files.\n"
    )
    with zipfile.ZipFile(archive_path, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("README.txt", readme)
        for week, source_files in WEEKLY_SOURCE.items():
            archive.write(
                OUTPUT / f"week-{week}-evidence.docx",
                f"documents/week-{week}-evidence.docx",
            )
            notes = (
                f"Week {week} feature source selection\n\n"
                "The files below are copied from the current integrated source tree. "
                "They are relevant to this milestone, but are not historical weekly snapshots.\n\n"
                + "\n".join(source_files)
                + "\n"
            )
            archive.writestr(f"source/week-{week}/SOURCE-NOTES.txt", notes)
            for source_file in source_files:
                archive.write(ROOT / source_file, f"source/week-{week}/{source_file}")
    return archive_path


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    missing = []
    for week, details in WEEKLY_CONTENT.items():
        screenshot = SCREENSHOTS / f"week-{week}.png"
        if not screenshot.is_file():
            missing.append(str(screenshot))
        for source_file in WEEKLY_SOURCE[week]:
            if not (ROOT / source_file).is_file():
                missing.append(str(ROOT / source_file))
        for source_path, start_line, end_line, _label in WEEKLY_EVIDENCE[week]["snippets"]:
            source_file = ROOT / source_path
            if source_file.is_file():
                line_count = len(source_file.read_text(encoding="utf-8").splitlines())
                if start_line < 1 or end_line > line_count:
                    missing.append(f"{source_file}:{start_line}-{end_line} (invalid line range)")
    if missing:
        print("Missing required screenshots, source files, or valid code excerpts:")
        print("\n".join(missing))
        return 1
    for week, details in WEEKLY_CONTENT.items():
        print(create_docx(
            week,
            details,
            SCREENSHOTS / f"week-{week}.png",
            WEEKLY_SOURCE[week],
            WEEKLY_EVIDENCE[week],
        ))
    print(create_deliverable_archive())
    return 0


if __name__ == "__main__":
    sys.exit(main())

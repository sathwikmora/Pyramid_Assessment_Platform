# Software Requirements Specification (SRS)

## Multi-College Online Assessment Platform

**Version:** 1.0\
**Status:** Initial baseline\
**Date:** 6 December 2026

------------------------------------------------------------------------

## 1. Purpose

This document defines the functional and non-functional requirements for
a multi-college online assessment platform used by an organization that
conducts campus-placement assessments. The platform enables
administrators to manage colleges, students, question banks,
assessments, coding tests, evaluation, results, analytics, and reports.

## 2. Product Scope

The platform supports multiple colleges in one centrally managed system
with strict data isolation between colleges. Assessments may be assigned
to an entire college, a batch, or selected students.

The system supports: - Multiple-choice questions (MCQs) across aptitude,
reasoning, verbal, and technical categories. - Programming assessments
with browser-based code editing and automated hidden-test-case
evaluation. - MCQ-only, coding-only, and mixed assessments. - Assessment
scheduling, attempts, timing, autosave, session recovery, scoring,
result publication, analytics, and downloadable reports.

**Explicit exclusion:** The product has no trainer role, trainer
workflow, trainer dashboard, or trainer-related module.

## 3. Users and Roles

### 3.1 Super Admin

Platform-level operator who can: - Create, update, deactivate, and
manage colleges. - Configure verified college email domains. - Create
and manage Admin accounts. - View platform-wide operational information
and audit logs. - Configure global platform settings. - Access tenant
data only through authorized platform-level workflows.

### 3.2 Admin

College-authorized or organization-authorized administrator who can: -
Manage permitted college records, departments, batches, and students. -
Review student registrations and approve or reject them. - Import
students using CSV or Excel files. - Create and maintain questions and
question banks. - Create, schedule, assign, and manage assessments. -
Configure attempts, duration, scoring, and result publication. - Monitor
assessment activity and view results. - Export reports for authorized
data.

### 3.3 Student

A registered student who can: - Register using an approved college email
domain. - Verify their email using OTP. - Complete their profile and
await approval where required. - View assigned assessments and
instructions. - Start and submit eligible assessments. - Answer MCQs and
write/execute code in the browser IDE. - Resume an eligible interrupted
session according to assessment rules. - View results only when
publication rules permit.

## 4. Assumptions and Constraints

-   The platform language is English only.
-   Initial expected concurrency is approximately 100--300 simultaneous
    users; capacity must be validated through load testing.
-   Email delivery depends on a configured email provider.
-   Coding evaluation uses an isolated execution service such as Judge0
    or an equivalent sandbox.
-   Student-submitted code must never execute inside the main
    application process or on the primary API server.
-   The platform uses a modular-monolith application architecture
    initially, with code execution isolated as a separate service.
-   All application timestamps are stored in UTC.
-   Tenant access is determined by authenticated server-side identity
    and authorization, not by a tenant identifier supplied by the
    client.

## 5. Functional Requirements

### FR-01: Authentication and Email OTP

1.  Users shall authenticate using email-based one-time passwords.
2.  OTPs shall have configurable expiry and resend limits.
3.  OTP values shall be stored securely, preferably as hashes.
4.  The system shall enforce rate limits and prevent brute-force
    attempts.
5.  The system shall support logout and session/token revocation.
6.  Role and college authorization shall be checked server-side on
    protected operations.

### FR-02: Student Registration and Approval

1.  Students shall register using their college email address.
2.  The system shall validate the email domain against the configured
    domains for the selected college.
3.  Students shall verify ownership of the email address using OTP.
4.  Registration may require Admin approval before the student can
    access assessments.
5.  Admins shall be able to approve, reject, suspend, or reactivate
    student accounts.
6.  The system shall record registration and approval history.

### FR-03: College and Tenant Management

1.  Super Admins shall create and manage colleges.
2.  Each college may have one or more verified email domains.
3.  Admin access shall be scoped to the colleges explicitly assigned to
    that Admin.
4.  College-owned records shall be isolated from other colleges.
5.  Cross-college access shall be denied unless explicitly authorized
    through a platform-level role and audited.

### FR-04: Department, Batch, and Student Management

1.  Admins shall manage departments and batches within their authorized
    colleges.
2.  Students may be associated with a college, department, and batch.
3.  Admins shall search, filter, view, and update authorized student
    records.
4.  Admins shall import students through CSV or Excel templates.
5.  Import processing shall validate rows and report successes,
    duplicates, and errors.
6.  Import jobs shall be auditable and support downloadable error
    reports.

### FR-05: Question Bank

1.  Admins shall create, edit, archive, search, and categorize
    questions.
2.  MCQ categories shall include aptitude, reasoning, verbal, and
    technical.
3.  Questions shall support topics, difficulty, marks, negative marks,
    and optional explanations.
4.  MCQs shall support configurable options and one or more correct
    answers according to question type.
5.  Coding questions shall support problem statements, constraints,
    input/output descriptions, starter code, and test cases.
6.  Hidden coding test cases and answer keys shall never be returned by
    student-facing APIs.
7.  Published or attempted assessment question versions shall remain
    immutable; edits shall create a new version.

### FR-06: Assessment Creation and Configuration

1.  Admins shall create MCQ, coding, or mixed assessments.
2.  An assessment shall support title, description, instructions,
    availability window, duration, marks, and status.
3.  The assessment shall use one overall timer; section-level timers are
    not supported.
4.  Maximum attempts shall be configurable by an Admin for each
    assessment.
5.  Assessment sections may organize questions but shall not have
    independent timers.
6.  Admins shall configure question order and optional randomization.
7.  Admins shall configure scoring rules, including negative marking
    where applicable.
8.  Assessment configuration shall be validated before publishing or
    assigning.

### FR-07: Assessment Assignment

1.  Admins shall assign an assessment to one of:
    -   A college
    -   A batch
    -   Individual students
2.  Each assignment shall have exactly one target type.
3.  Assignments shall support start and end availability times.
4.  The system shall verify that the student is eligible for the
    assignment before allowing an attempt.
5.  Assignment changes shall be audited.

### FR-08: Student Assessment Experience

1.  Students shall see assessments assigned to them and their
    availability status.
2.  The system shall show instructions and require an explicit start
    action.
3.  The server shall determine the attempt start time, deadline, and
    remaining time.
4.  The timer shall be enforced server-side; changing the browser clock
    shall not extend an attempt.
5.  MCQ answers and coding drafts shall autosave.
6.  The interface shall indicate save status and connectivity/session
    state.
7.  A student shall be able to recover an eligible in-progress attempt
    after refresh or temporary disconnection.
8.  The system shall prevent unauthorized access to another student's
    attempt.
9.  The system shall enforce submission at the deadline.
10. Submission shall be idempotent so repeated requests do not create
    duplicate results.

### FR-09: Coding Assessment and Execution

1.  The coding interface shall use a browser-based editor such as
    Monaco.
2.  Supported languages shall be C, C++, Java, Python, and JavaScript.
3.  Students shall be able to write code and run it against permitted
    sample/custom input where configured.
4.  Final evaluation shall run against server-controlled test cases,
    including hidden test cases.
5.  Code execution shall occur in an isolated sandbox service.
6.  Execution shall enforce CPU, wall-clock, memory, process,
    output-size, and concurrency limits.
7.  Network access shall be disabled by default for submitted code.
8.  Execution jobs shall be queued and processed asynchronously.
9.  The API shall expose safe execution status and permitted output,
    never hidden test inputs or expected outputs.
10. The system shall record language, source snapshot, execution status,
    resource usage where available, and evaluation outcome.

### FR-10: Attempt and Submission Management

1.  The system shall create an attempt when an eligible student starts
    an assessment.
2.  Attempt creation and attempt-limit enforcement shall be
    transactional.
3.  Attempt states shall include at least IN_PROGRESS, SUBMITTED,
    EXPIRED, and EVALUATED.
4.  The system shall enforce the configured maximum number of attempts.
5.  The server shall be authoritative for start time, end time, and
    submission time.
6.  The system shall preserve answer and code snapshots required for
    evaluation and audit.
7.  Admins shall be able to inspect attempt status within their
    authorization scope.

### FR-11: Evaluation and Scoring

1.  MCQ answers shall be evaluated automatically.
2.  Coding submissions shall be evaluated using configured test cases
    and scoring rules.
3.  Mixed assessments shall combine applicable MCQ and coding scores.
4.  Evaluation shall be repeat-safe and idempotent.
5.  The system shall store total score, maximum score, percentage,
    status, and question-level breakdowns.
6.  The system shall distinguish pending, completed, and failed
    evaluation states.
7.  Manual score adjustments, if implemented, shall require
    authorization, a reason, and an audit record.

### FR-12: Result Publication

Each assessment shall support one configurable publication mode: -
`ADMIN_ONLY`: results remain visible only to authorized Admins. -
`PUBLISH_ON_APPROVAL`: results become visible to students after an Admin
explicitly approves publication. - `PUBLISH_AUTOMATICALLY`: results
become visible automatically when evaluation is complete and the
configured publication condition is met.

The platform shall record publication events, actor, timestamp, and
publication mode. Student APIs shall not reveal unpublished results.

### FR-13: Analytics and Reports

1.  Admins shall view assessment-level and student-level performance
    analytics within their scope.
2.  Reports shall support filters such as college, department, batch,
    assessment, date range, and status where applicable.
3.  Admins shall download reports in CSV and/or Excel format.
4.  Reports shall include aggregate metrics and question-level
    performance where authorized.
5.  Super Admins may access platform-wide aggregates according to
    policy.
6.  Export actions shall be audited.

### FR-14: Notifications

1.  The system shall send relevant email notifications for OTP,
    registration status, assessment assignment, and result publication.
2.  Notification delivery shall be asynchronous.
3.  Delivery status and failures shall be recorded.
4.  Notification retries shall be bounded and idempotent.

### FR-15: Audit Logging

1.  Security-sensitive and administrative actions shall be logged.
2.  Audit entries shall include actor, action, target, timestamp, and
    relevant metadata.
3.  Logs shall be protected from unauthorized modification.
4.  Access to audit logs shall be role- and tenant-scoped.

### FR-16: Operational Administration

1.  Authorized operators shall monitor queues, execution jobs,
    notification failures, and system health.
2.  The system shall support configurable retention and backup policies.
3.  Secrets shall be stored outside source control.
4.  Separate development, staging, and production environments shall be
    maintained.

## 6. Non-Functional Requirements

### NFR-01: Security

-   Enforce least-privilege access and server-side authorization.
-   Use TLS for network traffic and encryption at rest where supported.
-   Hash OTPs and credentials/tokens as appropriate.
-   Apply rate limiting, input validation, secure headers, and CSRF
    protections where applicable.
-   Never expose correct answers, hidden test cases, or other students'
    data to student clients.
-   Never execute arbitrary code in the API process.
-   Keep secrets out of Git and logs.

### NFR-02: Tenant Isolation

-   Every tenant-owned record shall have an explicit college/tenant
    ownership path.
-   Queries shall be scoped using authenticated server-side context.
-   Cross-tenant references shall be prevented using database
    constraints and/or transactional validation.
-   Automated tests shall verify that one college cannot access another
    college's records.

### NFR-03: Performance and Scalability

-   The system shall be designed for an initial target of 100--300
    concurrent users.
-   Frequently used queries shall be indexed and measured.
-   Long-running tasks shall use background queues.
-   Code execution concurrency shall be independently capped and scaled.
-   Capacity assumptions shall be validated through load and stress
    tests.

### NFR-04: Reliability and Recovery

-   Autosaved answers shall survive ordinary page refreshes and
    recoverable network interruptions.
-   Submission and scoring operations shall be idempotent.
-   Database backups and restoration procedures shall be tested.
-   Queue jobs shall support retries and dead-letter/failure handling.

### NFR-05: Usability and Accessibility

-   The user interface shall be responsive for desktop and common
    tablet/mobile browsers.
-   Assessment controls shall provide clear status and error messages.
-   Keyboard navigation and accessible labels shall be supported for
    core workflows.
-   The platform shall be English-only in the initial release.

### NFR-06: Maintainability

-   Use typed APIs and consistent validation.
-   Keep domain modules separated within the modular monolith.
-   Include unit, integration, authorization, and end-to-end tests.
-   Maintain API and database migration documentation.

### NFR-07: Observability

-   Centralize application logs and error reporting.
-   Monitor API latency, database health, queue depth, execution
    capacity, and notification failures.
-   Avoid logging OTPs, secrets, full sensitive payloads, or hidden test
    data.

## 7. Proposed Technology Stack

  Layer                Proposed technology
  -------------------- -----------------------------------------------------
  Frontend             Next.js, React, TypeScript, Tailwind CSS, shadcn/ui
  Backend              NestJS, TypeScript
  Database             PostgreSQL
  ORM and migrations   Prisma
  Authentication       Email OTP with secure session/token handling
  Queue and cache      Redis with BullMQ
  Code editor          Monaco Editor
  Code execution       Judge0 or equivalent isolated execution service
  File storage         AWS S3 or compatible object storage
  Hosting              AWS ECS Fargate, RDS, ElastiCache, ALB, CloudFront
  Monitoring           Sentry and CloudWatch
  CI/CD                GitHub Actions

Technology choices may be revised during architecture review without
changing the product requirements.

## 8. High-Level Architecture

-   Next.js frontend communicates with the NestJS API over authenticated
    HTTPS.
-   NestJS contains modules for identity, colleges, students, question
    bank, assessments, assignments, attempts, evaluation, results,
    reporting, notifications, and audit.
-   PostgreSQL stores transactional platform data.
-   Redis/BullMQ handles asynchronous jobs such as imports,
    notifications, report generation, and code execution orchestration.
-   A separate code-execution integration dispatches jobs to isolated
    workers or a managed judge service.
-   Object storage holds import files, exports, and other permitted
    documents.
-   Monitoring and centralized logging cover all runtime components.

Start with a modular monolith. Do not split ordinary business modules
into microservices prematurely. Keep code execution isolated because it
has a materially different security and resource profile.

## 9. Delivery Phases

1.  Repository, architecture, environments, CI, frontend/backend
    skeleton, database connection.
2.  Authentication, OTP, roles, college tenancy, and authorization.
3.  College, department, batch, student registration, approval, and bulk
    import.
4.  Question bank, categories, versions, and coding problem authoring.
5.  Assessment creation, configuration, scheduling, and assignment.
6.  Student assessment UI, server timer, autosave, recovery, and
    submission.
7.  Coding editor, execution integration, sandbox controls, and hidden
    test evaluation.
8.  Automated scoring, result workflows, and publication modes.
9.  Analytics, downloadable reports, notifications, and audit
    improvements.
10. Security review, load testing, backup/restore testing, and
    production deployment.

## 10. MVP Acceptance Criteria

The MVP is acceptable when: - Super Admin can create colleges and
configure verified email domains. - Admin access is restricted to
assigned colleges. - Students can register, verify email by OTP, and
complete approval workflow. - Admin can import students and review
import errors. - Admin can create MCQ and coding questions and build
MCQ, coding, and mixed assessments. - Admin can assign assessments to
colleges, batches, and individual students. - Students can take
assessments with an overall server-controlled timer, autosave, and
recoverable sessions. - Coding evaluation runs in an isolated service
for C, C++, Java, Python, and JavaScript. - The system enforces attempt
limits and evaluates submissions automatically. - Admin can configure
result publication mode per assessment. - Authorized users can view
analytics and export reports. - Tenant-isolation and security tests
pass.

## 11. Decisions and Constraints to Preserve

-   No trainer role or trainer-related functionality.
-   English only.
-   Email OTP authentication.
-   Overall assessment timer only; no section timers.
-   Admin-configurable maximum attempts.
-   Result publication configurable per assessment.
-   Coding languages: C, C++, Java, Python, JavaScript.
-   Expected initial concurrency: 100--300 users, subject to load
    testing.
-   Never run student code on the main application backend.

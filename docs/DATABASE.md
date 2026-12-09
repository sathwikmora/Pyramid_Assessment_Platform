# Database Design

## Multi-College Online Assessment Platform

**Version:** 1.0\
**Status:** Initial logical design\
**Date:** 6 December 2026

------------------------------------------------------------------------

## 1. Design Principles

1.  PostgreSQL is the primary transactional database.
2.  Use UUID primary keys for application entities.
3.  Store timestamps as `TIMESTAMPTZ` in UTC.
4.  Use `NUMERIC` for marks, scores, and percentages where precision
    matters.
5.  Use `JSONB` only for flexible configuration and immutable
    snapshots---not as a replacement for relational constraints.
6.  Every tenant-owned record must be traceable to a college.
7.  Tenant context must be derived from the authenticated server-side
    identity. Never trust a college ID supplied by the browser as
    authorization.
8.  Use database constraints, composite foreign keys, and transactional
    service validation to prevent cross-college references.
9.  Never return answer keys or hidden coding test cases through
    student-facing APIs.
10. Keep code execution isolated from the main application backend.

## 2. Conventions and Common Fields

Recommended common fields: - `id UUID PRIMARY KEY` -
`created_at TIMESTAMPTZ NOT NULL DEFAULT now()` -
`updated_at TIMESTAMPTZ NOT NULL DEFAULT now()` - `created_by UUID NULL`
where actor attribution is relevant - `deleted_at TIMESTAMPTZ NULL` only
where soft deletion is appropriate

Use explicit status columns with constrained values or PostgreSQL enums.
Prefer deactivation/archive for records referenced by historical
attempts.

## 3. Entity Relationship Overview

``` mermaid
erDiagram
    COLLEGES ||--o{ COLLEGE_DOMAINS : verifies
    COLLEGES ||--o{ DEPARTMENTS : contains
    COLLEGES ||--o{ BATCHES : contains
    COLLEGES ||--o{ STUDENT_PROFILES : owns
    USERS ||--o| STUDENT_PROFILES : has
    USERS ||--o{ USER_ROLES : assigned
    ROLES ||--o{ USER_ROLES : grants
    USERS ||--o{ USER_COLLEGE_ACCESS : scoped
    COLLEGES ||--o{ USER_COLLEGE_ACCESS : grants

    QUESTION_CATEGORIES ||--o{ QUESTIONS : groups
    QUESTIONS ||--o{ QUESTION_VERSIONS : versions
    QUESTION_VERSIONS ||--o{ QUESTION_OPTIONS : offers
    QUESTION_VERSIONS ||--o{ CODING_TEST_CASES : tests

    ASSESSMENTS ||--o{ ASSESSMENT_SECTIONS : contains
    ASSESSMENT_SECTIONS ||--o{ ASSESSMENT_QUESTIONS : includes
    QUESTION_VERSIONS ||--o{ ASSESSMENT_QUESTIONS : references
    ASSESSMENTS ||--o{ ASSESSMENT_ASSIGNMENTS : assigned
    USERS ||--o{ TEST_ATTEMPTS : takes
    ASSESSMENTS ||--o{ TEST_ATTEMPTS : attempted
    TEST_ATTEMPTS ||--o{ STUDENT_ANSWERS : records
    TEST_ATTEMPTS ||--o{ CODING_SUBMISSIONS : records
    TEST_ATTEMPTS ||--o{ ASSESSMENT_RESULTS : produces
    CODING_SUBMISSIONS ||--o{ EXECUTION_JOBS : queues
    EXECUTION_JOBS ||--o{ EXECUTION_RESULTS : returns
```

## 4. Core Identity and Access Tables

### 4.1 `users`

Stores all platform identities.

  Column                   Type               Notes
  ------------------------ ------------------ --------------------------------------
  id                       UUID PK            User ID
  email                    CITEXT UNIQUE      Normalized email
  full_name                VARCHAR(200)       Display name
  phone                    VARCHAR(30) NULL   Optional
  status                   VARCHAR(30)        PENDING, ACTIVE, SUSPENDED, DISABLED
  email_verified_at        TIMESTAMPTZ NULL   Verification timestamp
  last_login_at            TIMESTAMPTZ NULL   Last successful login
  created_at, updated_at   TIMESTAMPTZ        Audit timestamps

### 4.2 `roles`

Seed with `SUPER_ADMIN`, `ADMIN`, and `STUDENT`. Do not add trainer
roles.

  Column   Type                 Notes
  -------- -------------------- --------------
  id       UUID PK              
  code     VARCHAR(40) UNIQUE   Role code
  name     VARCHAR(100)         Display name

### 4.3 `user_roles`

  Column       Type                 Notes
  ------------ -------------------- -------
  user_id      UUID FK users        
  role_id      UUID FK roles        
  created_at   TIMESTAMPTZ          
  **PK**       (user_id, role_id)   

### 4.4 `user_college_access`

Maps Admins and other authorized users to their permitted colleges.

  Column         Type               Notes
  -------------- ------------------ ----------------------------------
  id             UUID PK            
  user_id        UUID FK users      
  college_id     UUID FK colleges   
  access_level   VARCHAR(30)        ADMIN or READ_ONLY as applicable
  created_at     TIMESTAMPTZ        

Unique constraint: `(user_id, college_id)`.

### 4.5 `email_otp_tokens`

  Column          Type                 Notes
  --------------- -------------------- -------------------------------------
  id              UUID PK              
  user_id         UUID FK users NULL   May be null before account creation
  email           CITEXT               Target email
  purpose         VARCHAR(30)          SIGN_IN, REGISTRATION, EMAIL_CHANGE
  otp_hash        TEXT                 Never store raw OTP
  expires_at      TIMESTAMPTZ          
  consumed_at     TIMESTAMPTZ NULL     
  attempt_count   INTEGER DEFAULT 0    
  created_at      TIMESTAMPTZ          

Index `(email, purpose, created_at DESC)` and `expires_at`. Apply rate
limits in the application and expire/delete old records through
scheduled cleanup.

## 5. College and Student Tables

### 5.1 `colleges`

  Column                   Type                 Notes
  ------------------------ -------------------- -----------------------------
  id                       UUID PK              
  name                     VARCHAR(250)         
  code                     VARCHAR(60) UNIQUE   Internal unique code
  status                   VARCHAR(30)          ACTIVE, INACTIVE
  address                  JSONB NULL           Optional structured address
  created_at, updated_at   TIMESTAMPTZ          

### 5.2 `college_domains`

  Column        Type                    Notes
  ------------- ----------------------- --------------------
  id            UUID PK                 
  college_id    UUID FK colleges        
  domain        CITEXT                  e.g. `college.edu`
  is_verified   BOOLEAN DEFAULT false   
  verified_at   TIMESTAMPTZ NULL        
  created_at    TIMESTAMPTZ             

Unique constraint: `(college_id, domain)`. Enforce globally unambiguous
domain ownership unless an explicit exception process is designed.

### 5.3 `departments`

  Column                   Type               Notes
  ------------------------ ------------------ -------
  id                       UUID PK            
  college_id               UUID FK colleges   
  name                     VARCHAR(180)       
  code                     VARCHAR(50) NULL   
  status                   VARCHAR(30)        
  created_at, updated_at   TIMESTAMPTZ        

Unique `(college_id, name)`.

### 5.4 `batches`

  Column                   Type               Notes
  ------------------------ ------------------ --------------------------
  id                       UUID PK            
  college_id               UUID FK colleges   
  department_id            UUID NULL          Same-college FK required
  name                     VARCHAR(120)       
  academic_year            VARCHAR(30) NULL   
  graduation_year          SMALLINT NULL      
  status                   VARCHAR(30)        
  created_at, updated_at   TIMESTAMPTZ        

Unique `(college_id, name)`. Use a composite FK or transactional
validation to ensure `department_id` belongs to the same college.

### 5.5 `student_profiles`

  Column                   Type                   Notes
  ------------------------ ---------------------- ----------------------------------
  id                       UUID PK                
  user_id                  UUID UNIQUE FK users   
  college_id               UUID FK colleges       
  department_id            UUID NULL              Same-college FK
  batch_id                 UUID NULL              Same-college FK
  roll_number              VARCHAR(80) NULL       
  registration_status      VARCHAR(30)            PENDING, APPROVED, REJECTED
  approved_by              UUID NULL FK users     
  approved_at              TIMESTAMPTZ NULL       
  profile_data             JSONB NULL             Optional non-critical attributes
  created_at, updated_at   TIMESTAMPTZ            

Unique `(college_id, roll_number)` where roll number is not null. Ensure
department and batch belong to the profile's college.

## 6. Question Bank Tables

### 6.1 `question_categories`

  Column      Type                               Notes
  ----------- ---------------------------------- --------------------
  id          UUID PK                            
  parent_id   UUID NULL FK question_categories   Optional hierarchy
  code        VARCHAR(60) UNIQUE                 
  name        VARCHAR(120)                       
  status      VARCHAR(30)                        

Seed categories for Aptitude, Reasoning, Verbal, and Technical. Topics
may be represented as child categories or in a separate `topics` table.

### 6.2 `topics`

  Column        Type                          Notes
  ------------- ----------------------------- -------
  id            UUID PK                       
  category_id   UUID FK question_categories   
  name          VARCHAR(150)                  
  status        VARCHAR(30)                   

Unique `(category_id, name)`.

### 6.3 `questions`

Represents the stable identity of a question.

  -----------------------------------------------------------------------
  Column                  Type                    Notes
  ----------------------- ----------------------- -----------------------
  id                      UUID PK                 

  owner_college_id        UUID NULL FK colleges   Null for platform-wide
                                                  shared questions

  created_by              UUID FK users           

  question_type           VARCHAR(30)             MCQ or CODING

  category_id             UUID FK                 
                          question_categories     

  topic_id                UUID NULL FK topics     

  difficulty              VARCHAR(20)             EASY, MEDIUM, HARD

  status                  VARCHAR(30)             DRAFT, ACTIVE, ARCHIVED

  current_version_id      UUID NULL               Set after version
                                                  creation

  created_at, updated_at  TIMESTAMPTZ             
  -----------------------------------------------------------------------

A shared question (`owner_college_id IS NULL`) must be editable only by
authorized platform administrators. College-owned questions must be
scoped to that college.

### 6.4 `question_versions`

Immutable content versions.

  Column           Type                     Notes
  ---------------- ------------------------ ----------------------------
  id               UUID PK                  
  question_id      UUID FK questions        
  version_number   INTEGER                  
  prompt           TEXT                     Question/problem statement
  explanation      TEXT NULL                
  marks            NUMERIC(8,2)             
  negative_marks   NUMERIC(8,2) DEFAULT 0   
  content          JSONB                    Type-specific content
  created_by       UUID FK users            
  created_at       TIMESTAMPTZ              

Unique `(question_id, version_number)`. Once referenced by a published
assessment or attempt, do not mutate the version; create a new one.

### 6.5 `question_options`

  Column                Type                        Notes
  --------------------- --------------------------- -------------------
  id                    UUID PK                     
  question_version_id   UUID FK question_versions   
  option_key            VARCHAR(20)                 e.g. A, B, C
  option_text           TEXT                        
  is_correct            BOOLEAN                     Server-only field
  display_order         INTEGER                     

Unique `(question_version_id, option_key)`. Never expose `is_correct` to
student APIs.

### 6.6 `coding_test_cases`

  Column                Type                        Notes
  --------------------- --------------------------- -----------
  id                    UUID PK                     
  question_version_id   UUID FK question_versions   
  input_data            TEXT                        Protected
  expected_output       TEXT                        Protected
  is_sample             BOOLEAN DEFAULT false       
  weight                NUMERIC(8,2) DEFAULT 1      
  display_order         INTEGER                     
  created_at            TIMESTAMPTZ                 

Hidden test case data must remain server-side and must never be included
in student DTOs, browser payloads, logs, or downloadable student
artifacts.

## 7. Assessment Tables

### 7.1 `assessments`

  --------------------------------------------------------------------------
  Column                     Type                    Notes
  -------------------------- ----------------------- -----------------------
  id                         UUID PK                 

  owner_college_id           UUID NULL FK colleges   Null for centrally
                                                     owned assessment

  title                      VARCHAR(250)            

  description                TEXT NULL               

  instructions               TEXT NULL               

  assessment_type            VARCHAR(20)             MCQ, CODING, MIXED

  duration_seconds           INTEGER                 Overall timer only

  max_attempts               INTEGER                 Admin-configurable;
                                                     positive

  starts_at                  TIMESTAMPTZ NULL        Optional availability

  ends_at                    TIMESTAMPTZ NULL        Optional availability

  result_publication_mode    VARCHAR(40)             ADMIN_ONLY,
                                                     PUBLISH_ON_APPROVAL,
                                                     PUBLISH_AUTOMATICALLY

  negative_marking_enabled   BOOLEAN                 

  randomize_questions        BOOLEAN                 

  status                     VARCHAR(30)             DRAFT, PUBLISHED,
                                                     ARCHIVED

  created_by                 UUID FK users           

  created_at, updated_at     TIMESTAMPTZ             
  --------------------------------------------------------------------------

Validate `duration_seconds > 0`, `max_attempts > 0`, and
`ends_at > starts_at` when both are set.

### 7.2 `assessment_sections`

Optional organizational sections. They do not have independent timers.

  Column          Type                  Notes
  --------------- --------------------- -------
  id              UUID PK               
  assessment_id   UUID FK assessments   
  title           VARCHAR(180)          
  display_order   INTEGER               
  instructions    TEXT NULL             

### 7.3 `assessment_questions`

  -----------------------------------------------------------------------
  Column                  Type                    Notes
  ----------------------- ----------------------- -----------------------
  id                      UUID PK                 

  section_id              UUID FK                 
                          assessment_sections     

  question_version_id     UUID FK                 
                          question_versions       

  display_order           INTEGER                 

  marks_override          NUMERIC(8,2) NULL       

  is_required             BOOLEAN DEFAULT true    

  question_snapshot       JSONB NULL              Optional immutable
                                                  delivery snapshot;
                                                  secrets stay
                                                  server-side
  -----------------------------------------------------------------------

Unique `(section_id, display_order)` and appropriate uniqueness rules to
prevent accidental duplicate question inclusion. Snapshot must preserve
the exact version and scoring configuration used for the assessment.

### 7.4 `assessment_assignments`

  Column            Type                            Notes
  ----------------- ------------------------------- -------------------------
  id                UUID PK                         
  assessment_id     UUID FK assessments             
  target_type       VARCHAR(20)                     COLLEGE, BATCH, STUDENT
  college_id        UUID NULL FK colleges           
  batch_id          UUID NULL FK batches            
  student_id        UUID NULL FK student_profiles   
  available_from    TIMESTAMPTZ NULL                
  available_until   TIMESTAMPTZ NULL                
  assigned_by       UUID FK users                   
  created_at        TIMESTAMPTZ                     

A database CHECK constraint must ensure exactly one target is populated
and it matches `target_type`: - COLLEGE: `college_id` only - BATCH:
`batch_id` only - STUDENT: `student_id` only

Validate that the target belongs to the assessment's authorized tenant
scope. Add indexes on `assessment_id`, `college_id`, `batch_id`, and
`student_id` as appropriate.

### 7.5 `assessment_publication_logs`

  Column             Type                  Notes
  ------------------ --------------------- ----------------------------------
  id                 UUID PK               
  assessment_id      UUID FK assessments   
  action             VARCHAR(30)           APPROVED, PUBLISHED, UNPUBLISHED
  publication_mode   VARCHAR(40)           
  actor_id           UUID FK users NULL    Null for automated action
  occurred_at        TIMESTAMPTZ           
  metadata           JSONB NULL            

## 8. Attempt and Answer Tables

### 8.1 `test_attempts`

  -----------------------------------------------------------------------
  Column                  Type                    Notes
  ----------------------- ----------------------- -----------------------
  id                      UUID PK                 

  assessment_id           UUID FK assessments     

  student_id              UUID FK                 
                          student_profiles        

  attempt_number          INTEGER                 1..max_attempts

  status                  VARCHAR(30)             IN_PROGRESS, SUBMITTED,
                                                  EXPIRED, EVALUATING,
                                                  EVALUATED

  started_at              TIMESTAMPTZ             Server assigned

  deadline_at             TIMESTAMPTZ             Server assigned

  submitted_at            TIMESTAMPTZ NULL        Server assigned

  last_activity_at        TIMESTAMPTZ NULL        

  submission_key          UUID NULL               Idempotency support

  created_at, updated_at  TIMESTAMPTZ             
  -----------------------------------------------------------------------

Unique `(assessment_id, student_id, attempt_number)`. Add indexes for
`(student_id, status)` and `(assessment_id, status)`. Enforce attempt
count transactionally under a lock or equivalent concurrency-safe
strategy; do not rely only on a prior count query.

### 8.2 `student_answers`

  ------------------------------------------------------------------------
  Column                   Type                    Notes
  ------------------------ ----------------------- -----------------------
  id                       UUID PK                 

  attempt_id               UUID FK test_attempts   

  assessment_question_id   UUID FK                 
                           assessment_questions    

  selected_option_ids      UUID\[\] or normalized  Selected options
                           child table             

  answer_text              TEXT NULL               For supported text
                                                   responses

  is_marked_for_review     BOOLEAN DEFAULT false   

  saved_at                 TIMESTAMPTZ             

  created_at, updated_at   TIMESTAMPTZ             
  ------------------------------------------------------------------------

Unique `(attempt_id, assessment_question_id)`. If using UUID arrays,
validate selected options belong to the referenced question version. A
normalized `student_answer_options` join table provides stronger
referential integrity for multi-select answers.

### 8.3 `coding_drafts`

  Column                   Type                           Notes
  ------------------------ ------------------------------ ----------------------------------
  id                       UUID PK                        
  attempt_id               UUID FK test_attempts          
  assessment_question_id   UUID FK assessment_questions   
  language                 VARCHAR(30)                    C, CPP, JAVA, PYTHON, JAVASCRIPT
  source_code              TEXT                           Autosaved draft
  saved_at                 TIMESTAMPTZ                    

Unique `(attempt_id, assessment_question_id, language)` as appropriate.

### 8.4 `coding_submissions`

  Column                   Type                           Notes
  ------------------------ ------------------------------ ------------------------------------
  id                       UUID PK                        
  attempt_id               UUID FK test_attempts          
  assessment_question_id   UUID FK assessment_questions   
  language                 VARCHAR(30)                    
  source_code              TEXT                           Immutable submitted snapshot
  status                   VARCHAR(30)                    QUEUED, RUNNING, COMPLETED, FAILED
  submitted_at             TIMESTAMPTZ                    
  idempotency_key          VARCHAR(120) NULL              
  created_at               TIMESTAMPTZ                    

Index `(attempt_id, assessment_question_id, submitted_at DESC)`.

### 8.5 `assessment_events`

Records important attempt events.

  -----------------------------------------------------------------------
  Column                  Type                    Notes
  ----------------------- ----------------------- -----------------------
  id                      UUID PK                 

  attempt_id              UUID FK test_attempts   

  event_type              VARCHAR(50)             STARTED, ANSWER_SAVED,
                                                  CODE_SAVED, SUBMITTED,
                                                  EXPIRED, etc.

  occurred_at             TIMESTAMPTZ             

  metadata                JSONB NULL              Avoid secrets and
                                                  answer keys
  -----------------------------------------------------------------------

## 9. Code Execution Tables

### 9.1 `execution_jobs`

  Column                 Type                         Notes
  ---------------------- ---------------------------- ------------------------------------
  id                     UUID PK                      
  coding_submission_id   UUID FK coding_submissions   
  provider_job_id        VARCHAR(160) NULL            External judge ID
  status                 VARCHAR(30)                  QUEUED, RUNNING, COMPLETED, FAILED
  priority               SMALLINT DEFAULT 0           
  retry_count            INTEGER DEFAULT 0            
  requested_at           TIMESTAMPTZ                  
  started_at             TIMESTAMPTZ NULL             
  completed_at           TIMESTAMPTZ NULL             
  failure_code           VARCHAR(80) NULL             Safe internal code

### 9.2 `execution_results`

  -----------------------------------------------------------------------
  Column                  Type                    Notes
  ----------------------- ----------------------- -----------------------
  id                      UUID PK                 

  execution_job_id        UUID FK execution_jobs  

  test_case_id            UUID FK                 Never expose hidden
                          coding_test_cases NULL  case
                                                  identifiers/details to
                                                  students

  status                  VARCHAR(30)             ACCEPTED, WRONG_ANSWER,
                                                  TIME_LIMIT,
                                                  MEMORY_LIMIT,
                                                  RUNTIME_ERROR,
                                                  COMPILE_ERROR

  stdout                  TEXT NULL               Apply output-size
                                                  limits

  stderr                  TEXT NULL               Sanitize before display

  execution_time_ms       INTEGER NULL            

  memory_kb               INTEGER NULL            

  score_awarded           NUMERIC(8,2) DEFAULT 0  

  evaluated_at            TIMESTAMPTZ             
  -----------------------------------------------------------------------

Store only the safe result fields required by the product. Do not expose
hidden input or expected output to student-facing APIs.

## 10. Results and Reporting Tables

### 10.1 `assessment_results`

  Column                   Type                           Notes
  ------------------------ ------------------------------ ----------------------------
  id                       UUID PK                        
  attempt_id               UUID UNIQUE FK test_attempts   
  student_id               UUID FK student_profiles       
  assessment_id            UUID FK assessments            
  total_score              NUMERIC(10,2)                  
  maximum_score            NUMERIC(10,2)                  
  percentage               NUMERIC(6,2)                   
  evaluation_status        VARCHAR(30)                    PENDING, COMPLETED, FAILED
  publication_status       VARCHAR(30)                    HIDDEN, PUBLISHED
  evaluated_at             TIMESTAMPTZ NULL               
  published_at             TIMESTAMPTZ NULL               
  created_at, updated_at   TIMESTAMPTZ                    

Unique attempt relation ensures one final result record per attempt.
Result visibility must be checked against the assessment publication
mode and publication log.

### 10.2 `result_question_breakdowns`

  Column                   Type                           Notes
  ------------------------ ------------------------------ ---------------------------------
  id                       UUID PK                        
  assessment_result_id     UUID FK assessment_results     
  assessment_question_id   UUID FK assessment_questions   
  score_awarded            NUMERIC(8,2)                   
  maximum_score            NUMERIC(8,2)                   
  evaluation_detail        JSONB NULL                     Do not include hidden test data

Unique `(assessment_result_id, assessment_question_id)`.

## 11. Notifications, Audit, and Imports

### 11.1 `notifications`

  Column                Type                Notes
  --------------------- ------------------- -----------------------
  id                    UUID PK             
  user_id               UUID FK users       
  channel               VARCHAR(20)         EMAIL
  template_code         VARCHAR(80)         
  status                VARCHAR(30)         PENDING, SENT, FAILED
  provider_message_id   VARCHAR(180) NULL   
  retry_count           INTEGER DEFAULT 0   
  scheduled_at          TIMESTAMPTZ NULL    
  sent_at               TIMESTAMPTZ NULL    
  failure_detail        TEXT NULL           Sanitized
  created_at            TIMESTAMPTZ         

### 11.2 `audit_logs`

  -----------------------------------------------------------------------
  Column                  Type                    Notes
  ----------------------- ----------------------- -----------------------
  id                      UUID PK                 

  actor_user_id           UUID NULL FK users      

  college_id              UUID NULL FK colleges   Tenant context when
                                                  relevant

  action                  VARCHAR(120)            

  entity_type             VARCHAR(100)            

  entity_id               UUID NULL               

  occurred_at             TIMESTAMPTZ             

  ip_address              INET NULL               Apply privacy policy

  user_agent              TEXT NULL               

  metadata                JSONB NULL              Never store OTPs,
                                                  secrets, or full
                                                  sensitive payloads
  -----------------------------------------------------------------------

Restrict update/delete permissions for the application role. Consider
append-only storage or external log archival for high-assurance audit
requirements.

### 11.3 `bulk_import_jobs`

  Column                   Type                Notes
  ------------------------ ------------------- ---------------------------------------
  id                       UUID PK             
  college_id               UUID FK colleges    
  uploaded_by              UUID FK users       
  file_object_key          TEXT                Object-storage key, not public URL
  file_name                VARCHAR(255)        
  status                   VARCHAR(30)         QUEUED, PROCESSING, COMPLETED, FAILED
  total_rows               INTEGER NULL        
  success_rows             INTEGER DEFAULT 0   
  error_rows               INTEGER DEFAULT 0   
  error_report_key         TEXT NULL           
  created_at, updated_at   TIMESTAMPTZ         

Process imports asynchronously. Validate file type/size, scan uploads
where appropriate, and provide row-level error reports without leaking
other tenant data.

## 12. Important Constraints and Indexes

Recommended indexes: - `users(email)` unique. -
`college_domains(domain)` unique where domain ownership must be globally
unique. - `student_profiles(college_id, batch_id)`. -
`student_profiles(college_id, roll_number)` unique when roll number is
present. - `questions(owner_college_id, category_id, status)`. -
`question_versions(question_id, version_number)` unique. -
`assessments(owner_college_id, status, starts_at)`. -
`assessment_assignments(assessment_id, target_type)`. -
`test_attempts(assessment_id, student_id, attempt_number)` unique. -
`test_attempts(student_id, status)`. -
`execution_jobs(status, requested_at)`. -
`assessment_results(assessment_id, publication_status)`. -
`audit_logs(college_id, occurred_at DESC)`.

Use partial indexes for active records and unconsumed OTPs where useful.
Review query plans using realistic data volumes.

## 13. Tenant Isolation Strategy

-   Derive allowed college IDs from the authenticated user and
    server-side access records.
-   Scope every tenant-owned read and write query to those authorized
    IDs.
-   Never treat a client-provided `college_id` as proof of access.
-   Use composite foreign keys where practical. For example, make
    `(id, college_id)` unique on tenant-owned parent tables and
    reference both columns from child tables.
-   Where composite constraints are impractical, enforce same-tenant
    relationships in a transaction and cover them with integration
    tests.
-   PostgreSQL Row-Level Security (RLS) may provide defense in depth.
    Set tenant context only from trusted server-side transaction code;
    do not let clients set arbitrary session variables.
-   Super Admin cross-tenant access must be explicit and audited.
-   Test negative cases: a user from College A must not read, update,
    export, or infer College B data.

## 14. Assessment Snapshot and Answer-Key Security

At assessment publication or first attempt creation, preserve the exact
question version, marks, ordering, and applicable configuration needed
for consistent evaluation.

The server-side snapshot may contain: - Question content and options. -
Correct option identifiers. - Marking configuration. - Coding test-case
references and hidden expected outputs.

The student-facing assessment payload must contain only: - Prompt and
permitted options. - Public sample input/output where configured. - Safe
instructions and language choices.

It must not contain: - Correct-answer flags or answer keys. - Hidden
test-case input or expected output. - Private evaluator configuration or
secrets.

Never serialize internal snapshot JSON directly into a student API
response.

## 15. Attempt, Timer, and Submission Transactions

1.  Starting an assessment must verify user status, assignment
    eligibility, availability window, and remaining attempt count.
2.  Lock the relevant student/assessment attempt-limit record or use a
    serializable/appropriately locked transaction to prevent
    simultaneous starts from exceeding the limit.
3.  Create the attempt with server-generated `started_at` and
    `deadline_at`.
4.  The browser countdown is informational. The server determines
    whether an answer save or submission is within the allowed period.
5.  Autosave endpoints must verify attempt ownership and IN_PROGRESS
    state.
6.  Submission must be idempotent and transition the attempt exactly
    once.
7.  At expiry, the server closes the attempt and queues evaluation
    according to policy.
8.  Recovery returns the existing in-progress attempt; it must not
    create a fresh attempt.

## 16. Coding Execution Security and Reliability

-   Dispatch student code to an isolated judge/sandbox service, never
    execute it in the NestJS process or on the primary API host.
-   Use ephemeral containers or equivalent isolation with strict CPU,
    memory, wall-clock, process, disk, and output limits.
-   Disable network access by default.
-   Use non-root execution, read-only base filesystems where practical,
    and per-job temporary storage.
-   Restrict concurrency and queue execution jobs.
-   Do not mount application secrets or database credentials into
    sandboxes.
-   Apply provider timeouts, bounded retries, idempotency keys, and
    dead-letter handling.
-   Keep hidden test cases on the trusted evaluation side.
-   Load test compiler concurrency separately from ordinary web
    concurrency.

## 17. Backup, Retention, and Privacy

-   Define database backup frequency, point-in-time recovery, retention,
    and restoration objectives before production.
-   Test restoration regularly.
-   Define retention for OTP records, raw import files, exports,
    execution logs, and audit data.
-   Remove or expire temporary files and sensitive artifacts according
    to policy.
-   Avoid placing personal data in application logs and analytics
    events.
-   Restrict access to exports and use expiring, authorized download
    links.

## 18. Suggested Prisma Modeling Order

1.  Users, roles, user roles, OTP tokens.
2.  Colleges, domains, user-college access, departments, batches,
    student profiles.
3.  Categories, topics, questions, question versions, options, coding
    test cases.
4.  Assessments, sections, assessment questions, assignments,
    publication logs.
5.  Attempts, answers, coding drafts, coding submissions, events.
6.  Execution jobs and results.
7.  Assessment results and question breakdowns.
8.  Notifications, audit logs, and bulk import jobs.

Generate migrations in small, reviewable steps. Add database constraints
that Prisma cannot fully express using reviewed SQL migrations.

## 19. Implementation Notes and Open Design Choices

-   Decide whether questions are centrally shared, college-owned, or
    both; the proposed `owner_college_id` supports both.
-   Decide whether students may belong to more than one batch over time.
    If so, replace the single `batch_id` field with a dated
    student-batch membership table.
-   Decide whether assessment assignment targets may overlap (for
    example, a student assigned individually and through a batch).
    Define deduplication and eligibility precedence.
-   Decide whether manual score adjustments are in MVP scope.
-   Define data retention and privacy requirements with the organization
    before production.
-   Confirm the code execution provider and its supported
    language/runtime versions.
-   Confirm whether PostgreSQL RLS is required in addition to
    application-level tenant scoping.
-   Validate all indexes and constraints against actual query patterns
    and expected data volume.

## 20. Non-Negotiable Product Rules

-   No trainer role, tables, routes, screens, or workflows.
-   Only Super Admin, Admin, and Student roles in the initial product.
-   Email OTP authentication.
-   College email-domain verification and registration approval
    workflow.
-   Overall assessment timer only; no section timers.
-   Admin-configurable maximum attempts.
-   Result publication mode configurable per assessment.
-   Supported coding languages: C, C++, Java, Python, JavaScript.
-   Hidden test cases and correct answers remain server-side.
-   Tenant isolation is mandatory.
-   Student code runs only in an isolated execution environment.

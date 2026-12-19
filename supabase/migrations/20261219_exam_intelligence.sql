-- ChemBuddy Exam Intelligence — Production Database Schema with Row-Level Security
-- Applies safely alongside existing ChemBuddy Supabase tables.

create table if not exists public.exam_intelligence_projects (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  exam_name text not null,
  subject text not null,
  university text not null default '',
  degree text not null default 'MSc Chemistry',
  semester text not null default 'Semester 1',
  target_year integer not null default extract(year from now()),
  total_marks integer not null default 70,
  duration_minutes integer not null default 180,
  syllabus_text text not null default '',
  pattern_notes text not null default '',
  analysis jsonb,
  probable_questions jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.exam_intelligence_documents (
  id uuid primary key,
  project_id uuid not null references public.exam_intelligence_projects(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  filename text not null,
  storage_path text not null default '',
  category text not null check (category in ('previousYearPaper', 'answerKey', 'studyMaterial', 'syllabus')),
  file_size_bytes bigint not null default 0,
  page_count integer not null default 0,
  stage text not null default 'uploaded',
  inferred_year integer,
  error_message text,
  uploaded_at timestamptz not null default now()
);

create table if not exists public.exam_intelligence_papers (
  id uuid primary key,
  project_id uuid not null references public.exam_intelligence_projects(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  paper_index integer not null,
  strategy text not null,
  title text not null,
  total_marks integer not null,
  duration_minutes integer not null,
  questions jsonb not null default '[]'::jsonb,
  model_used text not null default 'deterministic-hybrid',
  generated_at timestamptz not null default now()
);

create table if not exists public.exam_intelligence_attempts (
  id uuid primary key,
  project_id uuid not null references public.exam_intelligence_projects(id) on delete cascade,
  paper_id uuid not null references public.exam_intelligence_papers(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  answers jsonb not null default '{}'::jsonb,
  question_scores jsonb not null default '{}'::jsonb,
  total_estimated_marks numeric(6,2) not null default 0,
  max_marks integer not null default 70,
  weak_topics jsonb not null default '[]'::jsonb,
  started_at timestamptz not null default now(),
  submitted_at timestamptz not null default now()
);

create table if not exists public.exam_intelligence_daily_quota (
  user_id uuid not null references auth.users(id) on delete cascade,
  quota_date date not null default current_date,
  papers_generated integer not null default 0 check (papers_generated >= 0 and papers_generated <= 2),
  updated_at timestamptz not null default now(),
  primary key (user_id, quota_date)
);

create index if not exists idx_ei_projects_user on public.exam_intelligence_projects(user_id, updated_at desc);
create index if not exists idx_ei_docs_project on public.exam_intelligence_documents(project_id);
create index if not exists idx_ei_papers_project on public.exam_intelligence_papers(project_id);
create index if not exists idx_ei_attempts_project on public.exam_intelligence_attempts(project_id);

alter table public.exam_intelligence_projects enable row level security;
alter table public.exam_intelligence_documents enable row level security;
alter table public.exam_intelligence_papers enable row level security;
alter table public.exam_intelligence_attempts enable row level security;
alter table public.exam_intelligence_daily_quota enable row level security;

create policy "Users manage own exam projects"
  on public.exam_intelligence_projects for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "Users manage own exam documents"
  on public.exam_intelligence_documents for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "Users manage own generated papers"
  on public.exam_intelligence_papers for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "Users manage own exam attempts"
  on public.exam_intelligence_attempts for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "Users view own daily quota"
  on public.exam_intelligence_daily_quota for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

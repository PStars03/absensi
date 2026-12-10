-- 09_strict_exam_mode.sql
-- PRD: Fitur Ujian Terproteksi & Manajemen Modul (Strict Exam Mode)
-- Mengikuti Supabase Postgres Best Practices (RLS subselect caching, FK indexes, SECURITY DEFINER RPCs)

-- ============================================================
-- 1. Helper Role Check (Super Admin = 'admin' / 'superadmin')
-- ============================================================
CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = (SELECT auth.uid())
      AND role IN ('admin', 'superadmin')
  );
$$;

CREATE OR REPLACE FUNCTION public.is_exam_participant()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = (SELECT auth.uid())
      AND role = 'student'
  );
$$;

-- ============================================================
-- 2. Tables
-- ============================================================

-- Master paket ujian & konfigurasi keamanan
CREATE TABLE IF NOT EXISTS public.exams (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT,
  subject_name TEXT,
  start_at TIMESTAMPTZ NOT NULL,
  end_at TIMESTAMPTZ NOT NULL,
  duration_minutes INTEGER NOT NULL DEFAULT 60 CHECK (duration_minutes > 0),
  passing_score INTEGER NOT NULL DEFAULT 70 CHECK (passing_score >= 0 AND passing_score <= 100),
  access_token TEXT,
  is_strict_mode BOOLEAN NOT NULL DEFAULT true,
  max_violations INTEGER NOT NULL DEFAULT 3 CHECK (max_violations >= 0),
  violation_action TEXT NOT NULL DEFAULT 'lock' CHECK (violation_action IN ('lock', 'auto_submit')),
  shuffle_questions BOOLEAN NOT NULL DEFAULT false,
  shuffle_options BOOLEAN NOT NULL DEFAULT false,
  show_score_immediately BOOLEAN NOT NULL DEFAULT true,
  is_published BOOLEAN NOT NULL DEFAULT false,
  created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Modul pembelajaran yang terhubung ke paket ujian
CREATE TABLE IF NOT EXISTS public.exam_modules (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  exam_id UUID NOT NULL REFERENCES public.exams(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  content_type TEXT NOT NULL CHECK (content_type IN ('text', 'pdf', 'video')),
  content_body TEXT,
  file_url TEXT,
  sort_order INTEGER NOT NULL DEFAULT 1,
  is_prerequisite BOOLEAN NOT NULL DEFAULT true,
  is_published BOOLEAN NOT NULL DEFAULT true,
  min_read_seconds INTEGER NOT NULL DEFAULT 0 CHECK (min_read_seconds >= 0),
  created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Progres baca modul per peserta
CREATE TABLE IF NOT EXISTS public.module_progress (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  module_id UUID NOT NULL REFERENCES public.exam_modules(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'not_started' CHECK (status IN ('not_started', 'completed')),
  completed_at TIMESTAMPTZ,
  UNIQUE (module_id, user_id)
);

-- Bank soal dan kunci jawaban (terproteksi: hanya Super Admin via REST)
CREATE TABLE IF NOT EXISTS public.exam_questions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  exam_id UUID NOT NULL REFERENCES public.exams(id) ON DELETE CASCADE,
  question_type TEXT NOT NULL CHECK (question_type IN ('multiple_choice', 'multiple_select', 'true_false', 'essay')),
  question_text TEXT NOT NULL,
  options_json JSONB,
  correct_answer TEXT,
  score_weight INTEGER NOT NULL DEFAULT 10 CHECK (score_weight > 0),
  sort_order INTEGER NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Sesi pengerjaan ujian oleh peserta (timer server UTC)
CREATE TABLE IF NOT EXISTS public.exam_attempts (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  exam_id UUID NOT NULL REFERENCES public.exams(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  device_id TEXT NOT NULL,
  started_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  expires_at TIMESTAMPTZ NOT NULL,
  submitted_at TIMESTAMPTZ,
  status TEXT NOT NULL DEFAULT 'in_progress' CHECK (status IN ('in_progress', 'locked', 'submitted')),
  violation_count INTEGER NOT NULL DEFAULT 0,
  final_score INTEGER,
  extra_minutes INTEGER NOT NULL DEFAULT 0,
  unlock_note TEXT,
  is_preview BOOLEAN NOT NULL DEFAULT false,
  UNIQUE (exam_id, user_id)
);

-- Jawaban peserta (mendukung auto-save dan tandai ragu-ragu)
CREATE TABLE IF NOT EXISTS public.exam_answers (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  attempt_id UUID NOT NULL REFERENCES public.exam_attempts(id) ON DELETE CASCADE,
  question_id UUID NOT NULL REFERENCES public.exam_questions(id) ON DELETE CASCADE,
  answer_value TEXT NOT NULL DEFAULT '',
  is_flagged BOOLEAN NOT NULL DEFAULT false,
  is_correct BOOLEAN,
  points_awarded INTEGER,
  updated_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL,
  UNIQUE (attempt_id, question_id)
);

-- Log pelanggaran keamanan ujian
CREATE TABLE IF NOT EXISTS public.exam_violation_logs (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  attempt_id UUID NOT NULL REFERENCES public.exam_attempts(id) ON DELETE CASCADE,
  violation_type TEXT NOT NULL,
  device_info TEXT,
  occurred_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Audit trail aktivitas/intervensi Super Admin
CREATE TABLE IF NOT EXISTS public.exam_audit_logs (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  exam_id UUID REFERENCES public.exams(id) ON DELETE CASCADE,
  actor_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  action TEXT NOT NULL,
  details JSONB,
  created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- ============================================================
-- 3. Indexes (FK & RLS Performance)
-- ============================================================
CREATE INDEX IF NOT EXISTS exams_published_schedule_idx ON public.exams (is_published, start_at, end_at);
CREATE INDEX IF NOT EXISTS exam_modules_exam_order_idx ON public.exam_modules (exam_id, sort_order);
CREATE INDEX IF NOT EXISTS module_progress_user_module_idx ON public.module_progress (user_id, module_id);
CREATE INDEX IF NOT EXISTS exam_questions_exam_order_idx ON public.exam_questions (exam_id, sort_order);
CREATE INDEX IF NOT EXISTS exam_attempts_exam_user_idx ON public.exam_attempts (exam_id, user_id);
CREATE INDEX IF NOT EXISTS exam_attempts_user_status_idx ON public.exam_attempts (user_id, status);
CREATE INDEX IF NOT EXISTS exam_answers_attempt_idx ON public.exam_answers (attempt_id);
CREATE INDEX IF NOT EXISTS exam_violation_logs_attempt_time_idx ON public.exam_violation_logs (attempt_id, occurred_at DESC);
CREATE INDEX IF NOT EXISTS exam_audit_logs_exam_time_idx ON public.exam_audit_logs (exam_id, created_at DESC);

-- ============================================================
-- 4. Row Level Security (Strict RBAC)
-- ============================================================
ALTER TABLE public.exams ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exam_modules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.module_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exam_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exam_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exam_answers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exam_violation_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exam_audit_logs ENABLE ROW LEVEL SECURITY;

-- EXAMS: Super Admin CRUD penuh; Peserta hanya lihat ujian terbit; Pengajar (teacher) tidak ada akses
CREATE POLICY "Super admin manages exams" ON public.exams
  FOR ALL TO authenticated
  USING ((SELECT public.is_super_admin()))
  WITH CHECK ((SELECT public.is_super_admin()));

CREATE POLICY "Participants view published exams" ON public.exams
  FOR SELECT TO authenticated
  USING (is_published = true AND (SELECT public.is_exam_participant()));

-- EXAM MODULES: Super Admin CRUD penuh; Peserta hanya baca modul terbit SAAT tidak sedang ujian aktif
CREATE POLICY "Super admin manages exam modules" ON public.exam_modules
  FOR ALL TO authenticated
  USING ((SELECT public.is_super_admin()))
  WITH CHECK ((SELECT public.is_super_admin()));

CREATE POLICY "Participants view modules outside active exam" ON public.exam_modules
  FOR SELECT TO authenticated
  USING (
    is_published = true
    AND (SELECT public.is_exam_participant())
    AND NOT EXISTS (
      SELECT 1 FROM public.exam_attempts a
      WHERE a.exam_id = exam_modules.exam_id
        AND a.user_id = (SELECT auth.uid())
        AND a.status IN ('in_progress', 'locked')
    )
  );

-- MODULE PROGRESS: Super Admin lihat semua; Peserta kelola progres sendiri di luar sesi ujian
CREATE POLICY "Super admin views module progress" ON public.module_progress
  FOR SELECT TO authenticated
  USING ((SELECT public.is_super_admin()));

CREATE POLICY "Participants manage own module progress" ON public.module_progress
  FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()) AND (SELECT public.is_exam_participant()))
  WITH CHECK (user_id = (SELECT auth.uid()) AND (SELECT public.is_exam_participant()));

-- EXAM QUESTIONS: Eksklusif Super Admin (Peserta mengakses soal tanpa kunci jawaban via RPC)
CREATE POLICY "Super admin manages exam questions" ON public.exam_questions
  FOR ALL TO authenticated
  USING ((SELECT public.is_super_admin()))
  WITH CHECK ((SELECT public.is_super_admin()));

-- EXAM ATTEMPTS: Super Admin kelola semua; Peserta lihat milik sendiri
CREATE POLICY "Super admin manages exam attempts" ON public.exam_attempts
  FOR ALL TO authenticated
  USING ((SELECT public.is_super_admin()))
  WITH CHECK ((SELECT public.is_super_admin()));

CREATE POLICY "Participants view own exam attempts" ON public.exam_attempts
  FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

-- EXAM ANSWERS: Super Admin kelola semua; Peserta lihat milik sendiri
CREATE POLICY "Super admin manages exam answers" ON public.exam_answers
  FOR ALL TO authenticated
  USING ((SELECT public.is_super_admin()))
  WITH CHECK ((SELECT public.is_super_admin()));

CREATE POLICY "Participants view own exam answers" ON public.exam_answers
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.exam_attempts a
      WHERE a.id = exam_answers.attempt_id
        AND a.user_id = (SELECT auth.uid())
    )
  );

-- EXAM VIOLATION LOGS: Super Admin lihat semua; Peserta lihat log milik sendiri
CREATE POLICY "Super admin views violation logs" ON public.exam_violation_logs
  FOR SELECT TO authenticated
  USING ((SELECT public.is_super_admin()));

CREATE POLICY "Participants view own violation logs" ON public.exam_violation_logs
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.exam_attempts a
      WHERE a.id = exam_violation_logs.attempt_id
        AND a.user_id = (SELECT auth.uid())
    )
  );

-- EXAM AUDIT LOGS: Eksklusif Super Admin
CREATE POLICY "Super admin manages audit logs" ON public.exam_audit_logs
  FOR ALL TO authenticated
  USING ((SELECT public.is_super_admin()))
  WITH CHECK ((SELECT public.is_super_admin()));

-- ============================================================
-- 5. Helper Penilaian Otomatis (Server-Side)
-- ============================================================
CREATE OR REPLACE FUNCTION public._compute_exam_attempt_score(p_attempt_id UUID)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_exam_id UUID;
  v_total_weight INTEGER := 0;
  v_earned_points INTEGER := 0;
  v_has_essay BOOLEAN := false;
  v_q RECORD;
  v_ans RECORD;
  v_is_correct BOOLEAN;
  v_pts INTEGER;
  v_ans_norm TEXT;
  v_key_norm TEXT;
BEGIN
  SELECT exam_id INTO v_exam_id FROM public.exam_attempts WHERE id = p_attempt_id;
  IF v_exam_id IS NULL THEN
    RETURN NULL;
  END IF;

  FOR v_q IN
    SELECT id, question_type, correct_answer, score_weight
    FROM public.exam_questions
    WHERE exam_id = v_exam_id
  LOOP
    v_total_weight := v_total_weight + COALESCE(v_q.score_weight, 10);

    SELECT id, answer_value, points_awarded
    INTO v_ans
    FROM public.exam_answers
    WHERE attempt_id = p_attempt_id AND question_id = v_q.id;

    IF v_q.question_type = 'essay' THEN
      v_has_essay := true;
      IF v_ans.id IS NOT NULL AND v_ans.points_awarded IS NOT NULL THEN
        v_earned_points := v_earned_points + v_ans.points_awarded;
      END IF;
    ELSE
      v_ans_norm := lower(trim(COALESCE(v_ans.answer_value, '')));
      v_key_norm := lower(trim(COALESCE(v_q.correct_answer, '')));

      IF v_q.question_type = 'multiple_select' THEN
        -- Bandingkan daftar item terurut dipisah '||'
        SELECT string_agg(val, '||' ORDER BY val) INTO v_ans_norm
        FROM (SELECT lower(trim(x)) AS val FROM unnest(string_to_array(COALESCE(v_ans.answer_value, ''), '||')) AS x WHERE trim(x) <> '') s;

        SELECT string_agg(val, '||' ORDER BY val) INTO v_key_norm
        FROM (SELECT lower(trim(x)) AS val FROM unnest(string_to_array(COALESCE(v_q.correct_answer, ''), '||')) AS x WHERE trim(x) <> '') k;
      END IF;

      v_is_correct := COALESCE(v_key_norm, '') <> '' AND COALESCE(v_ans_norm, '') = v_key_norm;
      v_pts := CASE WHEN v_is_correct THEN COALESCE(v_q.score_weight, 10) ELSE 0 END;
      v_earned_points := v_earned_points + v_pts;

      IF v_ans.id IS NOT NULL THEN
        UPDATE public.exam_answers
        SET is_correct = v_is_correct,
            points_awarded = v_pts
        WHERE id = v_ans.id;
      ELSE
        INSERT INTO public.exam_answers (attempt_id, question_id, answer_value, is_correct, points_awarded)
        VALUES (p_attempt_id, v_q.id, '', false, 0);
      END IF;
    END IF;
  END LOOP;

  IF v_has_essay THEN
    -- Jika seluruh esai sudah memiliki points_awarded, hitung nilai akhir; jika belum, return NULL
    IF EXISTS (
      SELECT 1
      FROM public.exam_questions q
      LEFT JOIN public.exam_answers a ON a.question_id = q.id AND a.attempt_id = p_attempt_id
      WHERE q.exam_id = v_exam_id
        AND q.question_type = 'essay'
        AND a.points_awarded IS NULL
    ) THEN
      RETURN NULL;
    END IF;
  END IF;

  IF v_total_weight <= 0 THEN
    RETURN 0;
  END IF;

  RETURN round((v_earned_points::numeric / v_total_weight::numeric) * 100)::integer;
END;
$$;

-- ============================================================
-- 6. RPC Terproteksi untuk Peserta & Super Admin
-- ============================================================

-- Mulai / lanjutkan sesi ujian dengan waktu server UTC
CREATE OR REPLACE FUNCTION public.start_exam_session(
  p_exam_id UUID,
  p_device_id TEXT,
  p_token TEXT DEFAULT NULL,
  p_is_preview BOOLEAN DEFAULT false
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_is_admin BOOLEAN := (SELECT public.is_super_admin());
  v_is_student BOOLEAN := (SELECT public.is_exam_participant());
  v_exam public.exams%ROWTYPE;
  v_attempt public.exam_attempts%ROWTYPE;
  v_now TIMESTAMPTZ := timezone('utc'::text, now());
  v_expires TIMESTAMPTZ;
  v_missing_modules INTEGER;
  v_score INTEGER;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION '401 Unauthorized';
  END IF;

  IF p_is_preview AND NOT v_is_admin THEN
    RAISE EXCEPTION '403 Forbidden: Hanya Super Admin yang dapat melakukan mode preview';
  END IF;

  IF NOT p_is_preview AND NOT v_is_student THEN
    RAISE EXCEPTION '403 Forbidden: Hanya Peserta Ujian yang diizinkan';
  END IF;

  SELECT * INTO v_exam FROM public.exams WHERE id = p_exam_id;
  IF v_exam.id IS NULL THEN
    RAISE EXCEPTION 'Ujian tidak ditemukan';
  END IF;

  IF NOT p_is_preview THEN
    IF NOT v_exam.is_published THEN
      RAISE EXCEPTION 'Ujian belum dipublikasikan';
    END IF;

    IF v_now < v_exam.start_at THEN
      RAISE EXCEPTION 'Ujian belum dimulai';
    END IF;

    IF v_now > v_exam.end_at THEN
      RAISE EXCEPTION 'Jadwal ujian telah berakhir';
    END IF;

    -- Cek prasyarat modul wajib
    SELECT COUNT(*) INTO v_missing_modules
    FROM public.exam_modules m
    WHERE m.exam_id = p_exam_id
      AND m.is_published = true
      AND m.is_prerequisite = true
      AND NOT EXISTS (
        SELECT 1 FROM public.module_progress mp
        WHERE mp.module_id = m.id
          AND mp.user_id = v_uid
          AND mp.status = 'completed'
      );

    IF v_missing_modules > 0 THEN
      RAISE EXCEPTION 'Selesaikan seluruh modul prasyarat terlebih dahulu sebelum memulai ujian';
    END IF;
  END IF;

  -- Cek apakah sudah ada attempt sebelumnya
  SELECT * INTO v_attempt
  FROM public.exam_attempts
  WHERE exam_id = p_exam_id AND user_id = v_uid;

  IF v_attempt.id IS NOT NULL THEN
    IF p_is_preview AND v_attempt.is_preview THEN
      DELETE FROM public.exam_attempts WHERE id = v_attempt.id;
      v_attempt.id := NULL;
    ELSIF v_attempt.status = 'submitted' THEN
      RAISE EXCEPTION 'Anda sudah mengumpulkan ujian ini';
    ELSIF v_attempt.status = 'locked' THEN
      RAISE EXCEPTION 'Sesi ujian Anda terkunci karena pelanggaran keamanan. Hubungi Super Admin untuk membuka kunci.';
    ELSE
      -- Status in_progress: cek grace period 2 menit
      IF v_now > v_attempt.expires_at + interval '2 minutes' THEN
        v_score := public._compute_exam_attempt_score(v_attempt.id);
        UPDATE public.exam_attempts
        SET status = 'submitted',
            submitted_at = v_now,
            final_score = v_score
        WHERE id = v_attempt.id;
        RAISE EXCEPTION 'Waktu pengerjaan ujian telah habis dan jawaban telah dikumpulkan';
      END IF;

      -- Single Active Session check
      IF v_attempt.device_id <> p_device_id AND NOT p_is_preview THEN
        INSERT INTO public.exam_violation_logs (attempt_id, violation_type, device_info)
        VALUES (v_attempt.id, 'multi_device', p_device_id);

        UPDATE public.exam_attempts
        SET violation_count = violation_count + 1
        WHERE id = v_attempt.id
        RETURNING * INTO v_attempt;

        IF v_exam.is_strict_mode AND v_attempt.violation_count >= GREATEST(v_exam.max_violations, 1) THEN
          IF v_exam.violation_action = 'auto_submit' THEN
            v_score := public._compute_exam_attempt_score(v_attempt.id);
            UPDATE public.exam_attempts
            SET status = 'submitted', submitted_at = v_now, final_score = v_score
            WHERE id = v_attempt.id;
            RAISE EXCEPTION 'Terdeteksi login di perangkat lain. Sesi dihentikan otomatis.';
          ELSE
            UPDATE public.exam_attempts
            SET status = 'locked'
            WHERE id = v_attempt.id;
            RAISE EXCEPTION 'Terdeteksi login di perangkat lain. Sesi dikunci oleh sistem keamanan.';
          END IF;
        END IF;

        RAISE EXCEPTION 'Akun sedang aktif mengerjakan ujian di perangkat lain';
      END IF;

      RETURN jsonb_build_object(
        'attempt', to_jsonb(v_attempt),
        'server_now', v_now
      );
    END IF;
  END IF;

  -- Validasi token untuk attempt baru
  IF NOT p_is_preview AND COALESCE(NULLIF(trim(v_exam.access_token), ''), '') <> '' THEN
    IF trim(COALESCE(p_token, '')) <> trim(v_exam.access_token) THEN
      RAISE EXCEPTION 'Token akses ujian tidak valid';
    END IF;
  END IF;

  v_expires := v_now + make_interval(mins => v_exam.duration_minutes);
  IF NOT p_is_preview AND v_expires > v_exam.end_at THEN
    v_expires := v_exam.end_at;
  END IF;

  INSERT INTO public.exam_attempts (
    exam_id, user_id, device_id, started_at, expires_at, status, is_preview
  ) VALUES (
    p_exam_id, v_uid, p_device_id, v_now, v_expires, 'in_progress', p_is_preview
  )
  RETURNING * INTO v_attempt;

  RETURN jsonb_build_object(
    'attempt', to_jsonb(v_attempt),
    'server_now', v_now
  );
END;
$$;

-- Ambil daftar soal untuk peserta (tanpa correct_answer selama ujian masih aktif!)
CREATE OR REPLACE FUNCTION public.get_student_exam_questions(p_exam_id UUID)
RETURNS TABLE (
  id UUID,
  exam_id UUID,
  question_type TEXT,
  question_text TEXT,
  options_json JSONB,
  correct_answer TEXT,
  score_weight INTEGER,
  sort_order INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_is_admin BOOLEAN := (SELECT public.is_super_admin());
  v_attempt_status TEXT;
  v_show_score BOOLEAN := false;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION '401 Unauthorized';
  END IF;

  SELECT a.status INTO v_attempt_status
  FROM public.exam_attempts a
  WHERE a.exam_id = p_exam_id AND a.user_id = v_uid;

  IF NOT v_is_admin AND v_attempt_status IS NULL THEN
    RAISE EXCEPTION '403 Forbidden: Sesi ujian belum dimulai';
  END IF;

  SELECT e.show_score_immediately INTO v_show_score
  FROM public.exams e
  WHERE e.id = p_exam_id;

  RETURN QUERY
  SELECT
    q.id,
    q.exam_id,
    q.question_type,
    q.question_text,
    q.options_json,
    CASE
      WHEN v_is_admin THEN q.correct_answer
      WHEN v_attempt_status = 'submitted' AND v_show_score THEN q.correct_answer
      ELSE NULL
    END AS correct_answer,
    q.score_weight,
    q.sort_order
  FROM public.exam_questions q
  WHERE q.exam_id = p_exam_id
  ORDER BY q.sort_order ASC, q.created_at ASC;
END;
$$;

-- Auto-save jawaban peserta
CREATE OR REPLACE FUNCTION public.save_exam_answer(
  p_attempt_id UUID,
  p_question_id UUID,
  p_answer_value TEXT,
  p_is_flagged BOOLEAN DEFAULT false
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_attempt public.exam_attempts%ROWTYPE;
  v_now TIMESTAMPTZ := timezone('utc'::text, now());
BEGIN
  SELECT * INTO v_attempt FROM public.exam_attempts WHERE id = p_attempt_id;
  IF v_attempt.id IS NULL OR v_attempt.user_id <> v_uid THEN
    RAISE EXCEPTION '403 Forbidden';
  END IF;

  IF v_attempt.status <> 'in_progress' THEN
    RAISE EXCEPTION 'Sesi ujian tidak aktif';
  END IF;

  IF v_now > v_attempt.expires_at + interval '2 minutes' THEN
    RAISE EXCEPTION 'Waktu pengerjaan ujian telah berakhir';
  END IF;

  INSERT INTO public.exam_answers (attempt_id, question_id, answer_value, is_flagged, updated_at)
  VALUES (p_attempt_id, p_question_id, COALESCE(p_answer_value, ''), COALESCE(p_is_flagged, false), v_now)
  ON CONFLICT (attempt_id, question_id)
  DO UPDATE SET
    answer_value = EXCLUDED.answer_value,
    is_flagged = EXCLUDED.is_flagged,
    updated_at = v_now;
END;
$$;

-- Catat pelanggaran & terapkan penalti otomatis jika mencapai batas
CREATE OR REPLACE FUNCTION public.record_exam_violation(
  p_attempt_id UUID,
  p_violation_type TEXT,
  p_device_info TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_attempt public.exam_attempts%ROWTYPE;
  v_exam public.exams%ROWTYPE;
  v_now TIMESTAMPTZ := timezone('utc'::text, now());
  v_score INTEGER;
  v_threshold INTEGER;
BEGIN
  SELECT * INTO v_attempt FROM public.exam_attempts WHERE id = p_attempt_id;
  IF v_attempt.id IS NULL OR v_attempt.user_id <> v_uid THEN
    RAISE EXCEPTION '403 Forbidden';
  END IF;

  IF v_attempt.status <> 'in_progress' OR v_attempt.is_preview THEN
    RETURN to_jsonb(v_attempt);
  END IF;

  SELECT * INTO v_exam FROM public.exams WHERE id = v_attempt.exam_id;

  INSERT INTO public.exam_violation_logs (attempt_id, violation_type, device_info, occurred_at)
  VALUES (p_attempt_id, p_violation_type, p_device_info, v_now);

  UPDATE public.exam_attempts
  SET violation_count = violation_count + 1
  WHERE id = p_attempt_id
  RETURNING * INTO v_attempt;

  IF v_exam.is_strict_mode THEN
    v_threshold := GREATEST(v_exam.max_violations, 1);
    IF v_attempt.violation_count >= v_threshold THEN
      IF v_exam.violation_action = 'auto_submit' THEN
        v_score := public._compute_exam_attempt_score(p_attempt_id);
        UPDATE public.exam_attempts
        SET status = 'submitted',
            submitted_at = v_now,
            final_score = v_score
        WHERE id = p_attempt_id
        RETURNING * INTO v_attempt;
      ELSE
        UPDATE public.exam_attempts
        SET status = 'locked'
        WHERE id = p_attempt_id
        RETURNING * INTO v_attempt;
      END IF;
    END IF;
  END IF;

  RETURN to_jsonb(v_attempt);
END;
$$;

-- Submit final jawaban peserta
CREATE OR REPLACE FUNCTION public.submit_exam_attempt(p_attempt_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_attempt public.exam_attempts%ROWTYPE;
  v_now TIMESTAMPTZ := timezone('utc'::text, now());
  v_score INTEGER;
BEGIN
  SELECT * INTO v_attempt FROM public.exam_attempts WHERE id = p_attempt_id;
  IF v_attempt.id IS NULL OR (v_attempt.user_id <> v_uid AND NOT (SELECT public.is_super_admin())) THEN
    RAISE EXCEPTION '403 Forbidden';
  END IF;

  IF v_attempt.status = 'submitted' THEN
    RETURN to_jsonb(v_attempt);
  END IF;

  IF v_attempt.status = 'locked' AND NOT (SELECT public.is_super_admin()) THEN
    RAISE EXCEPTION 'Sesi terkunci karena pelanggaran. Hubungi Super Admin.';
  END IF;

  v_score := public._compute_exam_attempt_score(p_attempt_id);

  UPDATE public.exam_attempts
  SET status = 'submitted',
      submitted_at = v_now,
      final_score = v_score
  WHERE id = p_attempt_id
  RETURNING * INTO v_attempt;

  RETURN to_jsonb(v_attempt);
END;
$$;

-- Intervensi Super Admin: Unlock Sesi
CREATE OR REPLACE FUNCTION public.admin_unlock_exam_attempt(
  p_attempt_id UUID,
  p_note TEXT DEFAULT 'Dibuka kembali oleh Super Admin',
  p_extra_minutes INTEGER DEFAULT 5
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_attempt public.exam_attempts%ROWTYPE;
  v_now TIMESTAMPTZ := timezone('utc'::text, now());
  v_new_expires TIMESTAMPTZ;
BEGIN
  IF NOT (SELECT public.is_super_admin()) THEN
    RAISE EXCEPTION '403 Forbidden: Hanya Super Admin yang dapat membuka kunci sesi';
  END IF;

  SELECT * INTO v_attempt FROM public.exam_attempts WHERE id = p_attempt_id;
  IF v_attempt.id IS NULL THEN
    RAISE EXCEPTION 'Sesi ujian tidak ditemukan';
  END IF;

  v_new_expires := GREATEST(v_attempt.expires_at, v_now) + make_interval(mins => GREATEST(COALESCE(p_extra_minutes, 0), 0));

  UPDATE public.exam_attempts
  SET status = 'in_progress',
      violation_count = 0,
      expires_at = v_new_expires,
      extra_minutes = extra_minutes + GREATEST(COALESCE(p_extra_minutes, 0), 0),
      unlock_note = p_note
  WHERE id = p_attempt_id
  RETURNING * INTO v_attempt;

  INSERT INTO public.exam_audit_logs (exam_id, actor_id, action, details)
  VALUES (
    v_attempt.exam_id,
    (SELECT auth.uid()),
    'UNLOCK_SESSION',
    jsonb_build_object('attempt_id', p_attempt_id, 'user_id', v_attempt.user_id, 'note', p_note, 'extra_minutes', p_extra_minutes)
  );

  RETURN to_jsonb(v_attempt);
END;
$$;

-- Intervensi Super Admin: Tambah Waktu
CREATE OR REPLACE FUNCTION public.admin_extend_exam_time(
  p_attempt_id UUID,
  p_extra_minutes INTEGER
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_attempt public.exam_attempts%ROWTYPE;
  v_now TIMESTAMPTZ := timezone('utc'::text, now());
BEGIN
  IF NOT (SELECT public.is_super_admin()) THEN
    RAISE EXCEPTION '403 Forbidden: Hanya Super Admin yang dapat menambah waktu';
  END IF;

  SELECT * INTO v_attempt FROM public.exam_attempts WHERE id = p_attempt_id;
  IF v_attempt.id IS NULL THEN
    RAISE EXCEPTION 'Sesi ujian tidak ditemukan';
  END IF;

  UPDATE public.exam_attempts
  SET expires_at = GREATEST(expires_at, v_now) + make_interval(mins => p_extra_minutes),
      extra_minutes = extra_minutes + p_extra_minutes
  WHERE id = p_attempt_id
  RETURNING * INTO v_attempt;

  INSERT INTO public.exam_audit_logs (exam_id, actor_id, action, details)
  VALUES (
    v_attempt.exam_id,
    (SELECT auth.uid()),
    'EXTEND_TIME',
    jsonb_build_object('attempt_id', p_attempt_id, 'user_id', v_attempt.user_id, 'extra_minutes', p_extra_minutes)
  );

  RETURN to_jsonb(v_attempt);
END;
$$;

-- Intervensi Super Admin: Force Submit
CREATE OR REPLACE FUNCTION public.admin_force_submit_attempt(p_attempt_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_attempt public.exam_attempts%ROWTYPE;
  v_now TIMESTAMPTZ := timezone('utc'::text, now());
  v_score INTEGER;
BEGIN
  IF NOT (SELECT public.is_super_admin()) THEN
    RAISE EXCEPTION '403 Forbidden: Hanya Super Admin yang dapat melakukan force submit';
  END IF;

  SELECT * INTO v_attempt FROM public.exam_attempts WHERE id = p_attempt_id;
  IF v_attempt.id IS NULL THEN
    RAISE EXCEPTION 'Sesi ujian tidak ditemukan';
  END IF;

  v_score := public._compute_exam_attempt_score(p_attempt_id);

  UPDATE public.exam_attempts
  SET status = 'submitted',
      submitted_at = v_now,
      final_score = v_score
  WHERE id = p_attempt_id
  RETURNING * INTO v_attempt;

  INSERT INTO public.exam_audit_logs (exam_id, actor_id, action, details)
  VALUES (
    v_attempt.exam_id,
    (SELECT auth.uid()),
    'FORCE_SUBMIT',
    jsonb_build_object('attempt_id', p_attempt_id, 'user_id', v_attempt.user_id, 'final_score', v_score)
  );

  RETURN to_jsonb(v_attempt);
END;
$$;

-- Intervensi Super Admin: Nilai Esai / Nilai Akhir
CREATE OR REPLACE FUNCTION public.admin_grade_exam_attempt(
  p_attempt_id UUID,
  p_final_score INTEGER
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_attempt public.exam_attempts%ROWTYPE;
BEGIN
  IF NOT (SELECT public.is_super_admin()) THEN
    RAISE EXCEPTION '403 Forbidden: Hanya Super Admin yang dapat memberi nilai';
  END IF;

  UPDATE public.exam_attempts
  SET final_score = LEAST(GREATEST(p_final_score, 0), 100)
  WHERE id = p_attempt_id
  RETURNING * INTO v_attempt;

  INSERT INTO public.exam_audit_logs (exam_id, actor_id, action, details)
  VALUES (
    v_attempt.exam_id,
    (SELECT auth.uid()),
    'GRADE_ATTEMPT',
    jsonb_build_object('attempt_id', p_attempt_id, 'final_score', v_attempt.final_score)
  );

  RETURN to_jsonb(v_attempt);
END;
$$;

-- ============================================================
-- 7. Storage Bucket untuk Modul PDF / Gambar Ujian
-- ============================================================
INSERT INTO storage.buckets (id, name, public)
VALUES ('exam-modules', 'exam-modules', true)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Authenticated read exam modules storage" ON storage.objects
  FOR SELECT TO authenticated
  USING (bucket_id = 'exam-modules');

CREATE POLICY "Super admin manages exam modules storage" ON storage.objects
  FOR ALL TO authenticated
  USING (bucket_id = 'exam-modules' AND (SELECT public.is_super_admin()))
  WITH CHECK (bucket_id = 'exam-modules' AND (SELECT public.is_super_admin()));

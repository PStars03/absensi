-- 12_homework_tasks.sql
-- Fitur Tugas Harian / PR untuk Guru & Admin (target Angkatan / Kelas / Murid),
-- lampiran file, pengumpulan siswa, dan penilaian 0-100 + feedback.

-- ============================================================
-- 1. Helper Functions (SECURITY DEFINER + search_path kosong)
-- ============================================================
CREATE OR REPLACE FUNCTION public.is_teacher_or_admin()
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
      AND role IN ('admin', 'superadmin', 'teacher')
  );
$$;

CREATE OR REPLACE FUNCTION public.can_access_homework(
  p_target_type TEXT,
  p_target_level TEXT,
  p_target_class_id UUID,
  p_target_student_id UUID
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    LEFT JOIN public.classes c ON c.id = p.class_id
    WHERE p.id = (SELECT auth.uid())
      AND p.role = 'student'
      AND (
        p_target_type = 'all'
        OR (p_target_type = 'student' AND p_target_student_id = p.id)
        OR (p_target_type = 'class' AND p.class_id = p_target_class_id)
        OR (p_target_type = 'level' AND c.level = p_target_level)
      )
  );
$$;

REVOKE ALL ON FUNCTION public.is_teacher_or_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_teacher_or_admin() TO authenticated;

REVOKE ALL ON FUNCTION public.can_access_homework(TEXT, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_access_homework(TEXT, TEXT, UUID, UUID) TO authenticated;

-- ============================================================
-- 2. Tables
-- ============================================================
CREATE TABLE IF NOT EXISTS public.homework_tasks (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT,
  subject_id UUID REFERENCES public.subjects(id) ON DELETE SET NULL,
  subject_name TEXT,
  target_type TEXT NOT NULL DEFAULT 'all' CHECK (target_type IN ('all', 'level', 'class', 'student')),
  target_level TEXT,
  target_class_id UUID REFERENCES public.classes(id) ON DELETE CASCADE,
  target_student_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  attachment_url TEXT,
  attachment_name TEXT,
  due_at TIMESTAMPTZ NOT NULL,
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE TABLE IF NOT EXISTS public.homework_submissions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  homework_id UUID NOT NULL REFERENCES public.homework_tasks(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  answer_text TEXT,
  file_url TEXT,
  file_name TEXT,
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  score INTEGER CHECK (score IS NULL OR (score >= 0 AND score <= 100)),
  feedback TEXT,
  graded_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  graded_at TIMESTAMPTZ,
  UNIQUE (homework_id, student_id)
);

-- ============================================================
-- 3. Indexes (FK & Query Performance)
-- ============================================================
CREATE INDEX IF NOT EXISTS homework_tasks_due_idx ON public.homework_tasks (due_at DESC);
CREATE INDEX IF NOT EXISTS homework_tasks_subject_idx ON public.homework_tasks (subject_id);
CREATE INDEX IF NOT EXISTS homework_tasks_class_idx ON public.homework_tasks (target_class_id);
CREATE INDEX IF NOT EXISTS homework_tasks_student_idx ON public.homework_tasks (target_student_id);
CREATE INDEX IF NOT EXISTS homework_tasks_created_by_idx ON public.homework_tasks (created_by);
CREATE INDEX IF NOT EXISTS homework_submissions_homework_idx ON public.homework_submissions (homework_id);
CREATE INDEX IF NOT EXISTS homework_submissions_student_idx ON public.homework_submissions (student_id);
CREATE INDEX IF NOT EXISTS homework_submissions_graded_by_idx ON public.homework_submissions (graded_by);

-- ============================================================
-- 4. Grade Protection Trigger (mencegah siswa mengubah nilai sendiri)
-- ============================================================
CREATE OR REPLACE FUNCTION public.protect_homework_submission_grade()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT (SELECT public.is_teacher_or_admin()) THEN
    IF TG_OP = 'INSERT' THEN
      NEW.score := NULL;
      NEW.feedback := NULL;
      NEW.graded_by := NULL;
      NEW.graded_at := NULL;
    ELSE
      NEW.score := OLD.score;
      NEW.feedback := OLD.feedback;
      NEW.graded_by := OLD.graded_by;
      NEW.graded_at := OLD.graded_at;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.protect_homework_submission_grade() FROM PUBLIC, anon;

DROP TRIGGER IF EXISTS trg_protect_homework_grade ON public.homework_submissions;
CREATE TRIGGER trg_protect_homework_grade
  BEFORE INSERT OR UPDATE ON public.homework_submissions
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_homework_submission_grade();

-- ============================================================
-- 5. Row Level Security (Single policy per role/action)
-- ============================================================
ALTER TABLE public.homework_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.homework_submissions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Homework tasks viewable by staff and targeted students" ON public.homework_tasks
  FOR SELECT TO authenticated
  USING (
    (SELECT public.is_teacher_or_admin())
    OR (SELECT public.can_access_homework(target_type, target_level, target_class_id, target_student_id))
  );

CREATE POLICY "Teachers and admins create homework tasks" ON public.homework_tasks
  FOR INSERT TO authenticated
  WITH CHECK (
    (SELECT public.is_teacher_or_admin())
    AND created_by = (SELECT auth.uid())
  );

CREATE POLICY "Creator or admin updates homework tasks" ON public.homework_tasks
  FOR UPDATE TO authenticated
  USING (
    (SELECT public.is_super_admin())
    OR ((SELECT public.is_teacher_or_admin()) AND created_by = (SELECT auth.uid()))
  )
  WITH CHECK (
    (SELECT public.is_super_admin())
    OR ((SELECT public.is_teacher_or_admin()) AND created_by = (SELECT auth.uid()))
  );

CREATE POLICY "Creator or admin deletes homework tasks" ON public.homework_tasks
  FOR DELETE TO authenticated
  USING (
    (SELECT public.is_super_admin())
    OR ((SELECT public.is_teacher_or_admin()) AND created_by = (SELECT auth.uid()))
  );

CREATE POLICY "Homework submissions viewable by owner or staff" ON public.homework_submissions
  FOR SELECT TO authenticated
  USING (
    student_id = (SELECT auth.uid())
    OR (SELECT public.is_teacher_or_admin())
  );

CREATE POLICY "Targeted students insert own submission" ON public.homework_submissions
  FOR INSERT TO authenticated
  WITH CHECK (
    student_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1 FROM public.homework_tasks t
      WHERE t.id = homework_id
        AND (SELECT public.can_access_homework(t.target_type, t.target_level, t.target_class_id, t.target_student_id))
    )
  );

CREATE POLICY "Students update own or staff grade submission" ON public.homework_submissions
  FOR UPDATE TO authenticated
  USING (
    student_id = (SELECT auth.uid())
    OR (SELECT public.is_teacher_or_admin())
  )
  WITH CHECK (
    student_id = (SELECT auth.uid())
    OR (SELECT public.is_teacher_or_admin())
  );

CREATE POLICY "Admins delete homework submissions" ON public.homework_submissions
  FOR DELETE TO authenticated
  USING ((SELECT public.is_super_admin()));

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE
  public.homework_tasks,
  public.homework_submissions
TO authenticated;

-- ============================================================
-- 6. Storage Bucket untuk Lampiran PR & Jawaban Siswa
-- ============================================================
INSERT INTO storage.buckets (id, name, public)
VALUES ('homework-files', 'homework-files', true)
ON CONFLICT (id) DO NOTHING;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'Authenticated read homework files'
  ) THEN
    CREATE POLICY "Authenticated read homework files" ON storage.objects
      FOR SELECT TO authenticated
      USING (bucket_id = 'homework-files');
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'Authenticated upload homework files'
  ) THEN
    CREATE POLICY "Authenticated upload homework files" ON storage.objects
      FOR INSERT TO authenticated
      WITH CHECK (bucket_id = 'homework-files');
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'Owners update own homework files'
  ) THEN
    CREATE POLICY "Owners update own homework files" ON storage.objects
      FOR UPDATE TO authenticated
      USING (bucket_id = 'homework-files' AND owner = (SELECT auth.uid()));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'Owners or staff delete homework files'
  ) THEN
    CREATE POLICY "Owners or staff delete homework files" ON storage.objects
      FOR DELETE TO authenticated
      USING (bucket_id = 'homework-files' AND (owner = (SELECT auth.uid()) OR (SELECT public.is_teacher_or_admin())));
  END IF;
END $$;

NOTIFY pgrst, 'reload schema';

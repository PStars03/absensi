-- 11_exam_security_hardening.sql
-- Security & performance hardening untuk Strict Exam Mode (berdasarkan Supabase Advisors)

-- 1. Tambah covering index pada foreign key yang belum terindeks
CREATE INDEX IF NOT EXISTS exam_answers_question_idx ON public.exam_answers (question_id);
CREATE INDEX IF NOT EXISTS exam_audit_logs_actor_idx ON public.exam_audit_logs (actor_id);
CREATE INDEX IF NOT EXISTS exams_created_by_idx ON public.exams (created_by);

-- 2. Batasi eksekusi fungsi SECURITY DEFINER (cabut dari PUBLIC & anon)
REVOKE ALL ON FUNCTION public._compute_exam_attempt_score(UUID) FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.is_super_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_super_admin() TO authenticated;

REVOKE ALL ON FUNCTION public.is_exam_participant() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_exam_participant() TO authenticated;

REVOKE ALL ON FUNCTION public.start_exam_session(UUID, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_exam_session(UUID, TEXT, TEXT, BOOLEAN) TO authenticated;

REVOKE ALL ON FUNCTION public.get_student_exam_questions(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_student_exam_questions(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.save_exam_answer(UUID, UUID, TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_exam_answer(UUID, UUID, TEXT, BOOLEAN) TO authenticated;

REVOKE ALL ON FUNCTION public.record_exam_violation(UUID, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_exam_violation(UUID, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.submit_exam_attempt(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_exam_attempt(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_unlock_exam_attempt(UUID, TEXT, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_unlock_exam_attempt(UUID, TEXT, INTEGER) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_extend_exam_time(UUID, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_extend_exam_time(UUID, INTEGER) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_force_submit_attempt(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_force_submit_attempt(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_grade_exam_attempt(UUID, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_grade_exam_attempt(UUID, INTEGER) TO authenticated;

-- 3. Pastikan role authenticated memiliki akses Data API pada tabel ujian (tetap dijaga RLS)
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE
  public.exams,
  public.exam_modules,
  public.module_progress,
  public.exam_questions,
  public.exam_attempts,
  public.exam_answers,
  public.exam_violation_logs,
  public.exam_audit_logs
TO authenticated;

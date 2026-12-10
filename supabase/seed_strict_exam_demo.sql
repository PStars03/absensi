-- seed_strict_exam_demo.sql
-- Data demo Strict Exam Mode: 3 mapel (Matematika Wajib, Bahasa Indonesia, Fisika Dasar)
-- Idempotent: aman dijalankan ulang (ON CONFLICT DO NOTHING).

-- ============================================================
-- 1. Paket Ujian (dipublikasikan, jadwal aktif mulai 1 jam lalu s/d 14 hari ke depan)
-- ============================================================
INSERT INTO public.exams (
  id, title, description, subject_name, start_at, end_at, duration_minutes,
  passing_score, access_token, is_strict_mode, max_violations, violation_action,
  shuffle_questions, shuffle_options, show_score_immediately, is_published, created_by
) VALUES
(
  'e0000000-0000-0000-0000-000000000001',
  'Ujian Harian Matematika Wajib',
  'Kerjakan soal dengan teliti. Mode ketat aktif: jangan keluar aplikasi / pindah tab.',
  'Matematika Wajib',
  timezone('utc'::text, now()) - interval '1 hour',
  timezone('utc'::text, now()) + interval '14 days',
  30, 70, NULL, true, 3, 'lock', true, true, true, true,
  '00000000-0000-0000-0000-000000000301'
),
(
  'e0000000-0000-0000-0000-000000000002',
  'Ujian Harian Bahasa Indonesia',
  'Terdiri dari pilihan ganda, benar/salah, dan satu soal esai (dinilai Super Admin).',
  'Bahasa Indonesia',
  timezone('utc'::text, now()) - interval '1 hour',
  timezone('utc'::text, now()) + interval '14 days',
  30, 70, NULL, true, 3, 'auto_submit', false, true, true, true,
  '00000000-0000-0000-0000-000000000301'
),
(
  'e0000000-0000-0000-0000-000000000003',
  'Ujian Harian Fisika Dasar',
  'Baca modul prasyarat terlebih dahulu. Token akses: FISIKA123',
  'Fisika Dasar',
  timezone('utc'::text, now()) - interval '1 hour',
  timezone('utc'::text, now()) + interval '14 days',
  30, 70, 'FISIKA123', true, 2, 'lock', true, true, true, true,
  '00000000-0000-0000-0000-000000000301'
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================
-- 2. Modul Materi
-- ============================================================
INSERT INTO public.exam_modules (
  id, exam_id, title, content_type, content_body, sort_order, is_prerequisite, is_published, min_read_seconds
) VALUES
(
  'f0000000-0000-0000-0000-000000000001',
  'e0000000-0000-0000-0000-000000000001',
  'Ringkasan Aljabar & Persamaan Linear',
  'text',
  'Persamaan linear satu variabel berbentuk ax + b = c. Untuk mencari x: pindahkan b ke ruas kanan, lalu bagi dengan a. Contoh: 2x + 3 = 11 → 2x = 8 → x = 4.',
  1, false, true, 0
),
(
  'f0000000-0000-0000-0000-000000000002',
  'e0000000-0000-0000-0000-000000000002',
  'Ringkasan Kalimat Efektif & Majas',
  'text',
  'Kalimat efektif memiliki subjek dan predikat yang jelas, hemat kata, dan logis. Majas personifikasi memberi sifat manusia pada benda mati, contoh: "Angin berbisik di telingaku."',
  1, false, true, 0
),
(
  'f0000000-0000-0000-0000-000000000003',
  'e0000000-0000-0000-0000-000000000003',
  'Modul Prasyarat: Besaran & Gerak Lurus',
  'text',
  'Besaran pokok antara lain panjang (meter), massa (kilogram), dan waktu (sekon). Kecepatan = jarak / waktu. Percepatan gravitasi bumi ≈ 9,8 m/s². Satuan gaya adalah Newton (N).',
  1, true, true, 0
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================
-- 3. Bank Soal
-- ============================================================
INSERT INTO public.exam_questions (
  id, exam_id, question_type, question_text, options_json, correct_answer, score_weight, sort_order
) VALUES
-- Matematika Wajib
('a1000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000001', 'multiple_choice',
 'Nilai x yang memenuhi 2x + 3 = 11 adalah ...', '["2", "3", "4", "5"]'::jsonb, '4', 25, 1),
('a1000000-0000-0000-0000-000000000002', 'e0000000-0000-0000-0000-000000000001', 'multiple_choice',
 'Hasil dari 15 × 4 − 20 adalah ...', '["30", "40", "50", "60"]'::jsonb, '40', 25, 2),
('a1000000-0000-0000-0000-000000000003', 'e0000000-0000-0000-0000-000000000001', 'true_false',
 'Bilangan 17 adalah bilangan prima.', '["Benar", "Salah"]'::jsonb, 'Benar', 25, 3),
('a1000000-0000-0000-0000-000000000004', 'e0000000-0000-0000-0000-000000000001', 'multiple_select',
 'Pilih semua bilangan genap di bawah ini.', '["2", "7", "10", "13"]'::jsonb, '2||10', 25, 4),

-- Bahasa Indonesia
('a2000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000002', 'multiple_choice',
 'Kalimat berikut yang merupakan kalimat efektif adalah ...',
 '["Para siswa-siswa sedang belajar.", "Siswa sedang belajar di kelas.", "Bagi siswa diharap hadir.", "Kepada hadirin dimohon berdiri."]'::jsonb,
 'Siswa sedang belajar di kelas.', 30, 1),
('a2000000-0000-0000-0000-000000000002', 'e0000000-0000-0000-0000-000000000002', 'multiple_choice',
 '"Angin berbisik di telingaku." Kalimat tersebut mengandung majas ...',
 '["Hiperbola", "Personifikasi", "Metafora", "Litotes"]'::jsonb, 'Personifikasi', 30, 2),
('a2000000-0000-0000-0000-000000000003', 'e0000000-0000-0000-0000-000000000002', 'true_false',
 'Antonim dari kata "rajin" adalah "malas".', '["Benar", "Salah"]'::jsonb, 'Benar', 20, 3),
('a2000000-0000-0000-0000-000000000004', 'e0000000-0000-0000-0000-000000000002', 'essay',
 'Tuliskan satu contoh kalimat efektif tentang kegiatan di sekolah!', NULL, NULL, 20, 4),

-- Fisika Dasar
('a3000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000003', 'multiple_choice',
 'Satuan gaya dalam Sistem Internasional (SI) adalah ...', '["Joule", "Watt", "Newton", "Pascal"]'::jsonb, 'Newton', 25, 1),
('a3000000-0000-0000-0000-000000000002', 'e0000000-0000-0000-0000-000000000003', 'multiple_choice',
 'Sebuah mobil menempuh 100 km dalam 2 jam. Kecepatan rata-ratanya adalah ...',
 '["25 km/jam", "50 km/jam", "100 km/jam", "200 km/jam"]'::jsonb, '50 km/jam', 25, 2),
('a3000000-0000-0000-0000-000000000003', 'e0000000-0000-0000-0000-000000000003', 'true_false',
 'Percepatan gravitasi bumi kira-kira 9,8 m/s².', '["Benar", "Salah"]'::jsonb, 'Benar', 25, 3),
('a3000000-0000-0000-0000-000000000004', 'e0000000-0000-0000-0000-000000000003', 'multiple_select',
 'Manakah yang termasuk besaran pokok?', '["Panjang", "Kecepatan", "Massa", "Gaya"]'::jsonb, 'Panjang||Massa', 25, 4)
ON CONFLICT (id) DO NOTHING;

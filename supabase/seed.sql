-- Seeder untuk EduPresence
-- Disesuaikan dengan skema aktual database (Supabase CLI / SQL Editor).
-- PERINGATAN: Script ini menghapus seluruh akun terdaftar (auth.users) lalu membuat ulang akun seed.

DO $$
DECLARE
  -- UUIDs for Users
  s1_id UUID := '00000000-0000-0000-0000-000000000101';
  s2_id UUID := '00000000-0000-0000-0000-000000000102';
  s3_id UUID := '00000000-0000-0000-0000-000000000103';
  s4_id UUID := '00000000-0000-0000-0000-000000000104';
  s5_id UUID := '00000000-0000-0000-0000-000000000105';

  t1_id UUID := '00000000-0000-0000-0000-000000000201';
  t2_id UUID := '00000000-0000-0000-0000-000000000202';
  t3_id UUID := '00000000-0000-0000-0000-000000000203';

  a1_id UUID := '00000000-0000-0000-0000-000000000301';

  -- UUIDs for Subjects
  sub1_id UUID := '44444444-4444-4444-4444-444444444441';
  sub2_id UUID := '44444444-4444-4444-4444-444444444442';
  sub3_id UUID := '44444444-4444-4444-4444-444444444443';

  -- UUIDs for Classes & Location
  loc_id UUID;
  cls1_id UUID := '55555555-5555-5555-5555-555555555551';
  cls2_id UUID := '55555555-5555-5555-5555-555555555552';
  cls3_id UUID := '55555555-5555-5555-5555-555555555553';

  -- UUIDs for Schedules
  sch1_id UUID := '11111111-1111-1111-1111-111111111111';
  sch2_id UUID := '22222222-2222-2222-2222-222222222222';
  sch3_id UUID := '33333333-3333-3333-3333-333333333333';

  v_pass TEXT := extensions.crypt('password123', extensions.gen_salt('bf', 10));
BEGIN
  -- 1. Reset SEMUA akun terdaftar (profiles, students, teachers, attendances, notifications ikut terhapus via ON DELETE CASCADE)
  DELETE FROM auth.users;

  -- 2. Pastikan ada minimal 1 lokasi GPS aktif
  SELECT id INTO loc_id FROM public.attendance_locations WHERE is_active = true ORDER BY created_at LIMIT 1;
  IF loc_id IS NULL THEN
    INSERT INTO public.attendance_locations (name, latitude, longitude, radius_meters, is_active)
    VALUES ('Gerbang Utama Sekolah', -6.200000, 106.816666, 50, true)
    RETURNING id INTO loc_id;
  END IF;

  -- 3. Seed Mata Pelajaran (subjects: id, code, name)
  INSERT INTO public.subjects (id, code, name) VALUES
    (sub1_id, 'MTK302', 'Matematika Wajib'),
    (sub2_id, 'BIN401', 'Bahasa Indonesia'),
    (sub3_id, 'FIS401', 'Fisika Dasar')
  ON CONFLICT (code) DO NOTHING;

  SELECT id INTO sub1_id FROM public.subjects WHERE code = 'MTK302';
  SELECT id INTO sub2_id FROM public.subjects WHERE code = 'BIN401';
  SELECT id INTO sub3_id FROM public.subjects WHERE code = 'FIS401';

  -- 4. Seed Kelas (classes: id, name, level, academic_year, location_id)
  INSERT INTO public.classes (id, name, level, academic_year, location_id) VALUES
    (cls1_id, '12 IPA 1', '12', '2025/2026', loc_id),
    (cls2_id, '12 IPA 2', '12', '2025/2026', loc_id),
    (cls3_id, '12 IPS 1', '12', '2025/2026', loc_id)
  ON CONFLICT (name) DO NOTHING;

  SELECT id INTO cls1_id FROM public.classes WHERE name = '12 IPA 1';
  SELECT id INTO cls2_id FROM public.classes WHERE name = '12 IPA 2';
  SELECT id INTO cls3_id FROM public.classes WHERE name = '12 IPS 1';

  -- 5. Insert Students (Trigger handle_new_user otomatis mengisi profiles & students)
  INSERT INTO auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change_token_current,
    email_change, phone_change, phone_change_token, reauthentication_token
  )
  VALUES
    (
      '00000000-0000-0000-0000-000000000000', s1_id, 'authenticated', 'authenticated',
      'andi@email.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      jsonb_build_object('full_name', 'Andi Pratama', 'role', 'student', 'identity_number', '0051234567', 'class_name', '12 IPA 1', 'class_id', cls1_id::text),
      now(), now(), '', '', '', '', '', '', '', ''
    ),
    (
      '00000000-0000-0000-0000-000000000000', s2_id, 'authenticated', 'authenticated',
      'budi@email.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      jsonb_build_object('full_name', 'Budi Santoso', 'role', 'student', 'identity_number', '0051234568', 'class_name', '12 IPA 1', 'class_id', cls1_id::text),
      now(), now(), '', '', '', '', '', '', '', ''
    ),
    (
      '00000000-0000-0000-0000-000000000000', s3_id, 'authenticated', 'authenticated',
      'citra@email.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      jsonb_build_object('full_name', 'Citra Dewi', 'role', 'student', 'identity_number', '0051234569', 'class_name', '12 IPA 2', 'class_id', cls2_id::text),
      now(), now(), '', '', '', '', '', '', '', ''
    ),
    (
      '00000000-0000-0000-0000-000000000000', s4_id, 'authenticated', 'authenticated',
      'dian@email.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      jsonb_build_object('full_name', 'Dian Sari', 'role', 'student', 'identity_number', '0051234570', 'class_name', '12 IPS 1', 'class_id', cls3_id::text),
      now(), now(), '', '', '', '', '', '', '', ''
    ),
    (
      '00000000-0000-0000-0000-000000000000', s5_id, 'authenticated', 'authenticated',
      'eka@email.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      jsonb_build_object('full_name', 'Eka Putri', 'role', 'student', 'identity_number', '0051234571', 'class_name', '12 IPS 1', 'class_id', cls3_id::text),
      now(), now(), '', '', '', '', '', '', '', ''
    );

  -- 6. Insert Teachers
  INSERT INTO auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change_token_current,
    email_change, phone_change, phone_change_token, reauthentication_token
  )
  VALUES
    (
      '00000000-0000-0000-0000-000000000000', t1_id, 'authenticated', 'authenticated',
      'ahmad@sekolah.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      '{"full_name":"Pak Ahmad Fauzi","role":"teacher","identity_number":"198501012010011001"}',
      now(), now(), '', '', '', '', '', '', '', ''
    ),
    (
      '00000000-0000-0000-0000-000000000000', t2_id, 'authenticated', 'authenticated',
      'siti@sekolah.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      '{"full_name":"Bu Siti Nurhaliza","role":"teacher","identity_number":"198602022011012002"}',
      now(), now(), '', '', '', '', '', '', '', ''
    ),
    (
      '00000000-0000-0000-0000-000000000000', t3_id, 'authenticated', 'authenticated',
      'ridwan@sekolah.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      '{"full_name":"Pak Ridwan Kamil","role":"teacher","identity_number":"198703032012013003"}',
      now(), now(), '', '', '', '', '', '', '', ''
    );

  -- 7. Insert Admin
  INSERT INTO auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change_token_current,
    email_change, phone_change, phone_change_token, reauthentication_token
  )
  VALUES
    (
      '00000000-0000-0000-0000-000000000000', a1_id, 'authenticated', 'authenticated',
      'admin@sekolah.com', v_pass, now(),
      '{"provider":"email","providers":["email"]}',
      '{"full_name":"Super Admin","role":"admin"}',
      now(), now(), '', '', '', '', '', '', '', ''
    );

  -- 8. Insert auth.identities untuk semua user yang di-seed
  INSERT INTO auth.identities (
    id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
  )
  SELECT
    gen_random_uuid(),
    u.id,
    u.id::text,
    jsonb_build_object('sub', u.id::text, 'email', u.email),
    'email',
    now(),
    now(),
    now()
  FROM auth.users u;

  -- Set Pak Ahmad Fauzi sebagai Wali Kelas 12 IPA 1
  UPDATE public.teachers
  SET is_wali_kelas = true, wali_class_id = cls1_id
  WHERE profile_id = t1_id;

  -- 9. Seed Jadwal & tautkan jadwal lama yang teacher_id-nya ter-reset ke NULL
  UPDATE public.schedules SET teacher_id = t1_id WHERE teacher_id IS NULL;

  INSERT INTO public.schedules (id, mapel_name, subject_id, teacher_id, class_name, class_id, day, start_time, end_time, room, kode_mtk, sks, kel_praktek, kode_gabung)
  VALUES
    (sch1_id, 'Matematika Wajib', sub1_id, t1_id, '12 IPA 1', cls1_id, 'Senin', '07:15:00', '09:30:00', 'Ruang 12A', 'MTK302', 3, '-', '-'),
    (sch2_id, 'Bahasa Indonesia', sub2_id, t2_id, '12 IPA 1', cls1_id, 'Selasa', '09:45:00', '11:15:00', 'Ruang 12A', 'BIN401', 2, '-', '-'),
    (sch3_id, 'Fisika Dasar', sub3_id, t3_id, '12 IPA 1', cls1_id, 'Rabu', '07:15:00', '09:30:00', 'Lab Fisika', 'FIS401', 3, 'Praktek', '-')
  ON CONFLICT (id) DO NOTHING;

  -- 10. Seed Attendances Dummy
  INSERT INTO public.attendances (schedule_id, user_id, date, check_in, check_out, status)
  VALUES
    (sch1_id, s1_id, current_date, '07:15:00', '14:00:00', 'hadir'),
    (sch1_id, s2_id, current_date, '07:45:00', '14:00:00', 'terlambat'),
    (sch1_id, s3_id, current_date, '00:00:00', NULL, 'alpa'),
    (sch2_id, s4_id, current_date, '07:10:00', '14:00:00', 'hadir'),
    (sch2_id, s5_id, current_date, '00:00:00', NULL, 'izin')
  ON CONFLICT (schedule_id, user_id, date) DO NOTHING;

END $$;

-- Realistic user-data seed for the WBS-10.4 restore rehearsal.
--
-- The catalogue (exercises, program templates) is inserted by the EF Core
-- migrations. This script adds user accounts and records for every table that
-- stores user-generated or device-generated data so that the restore rehearsal
-- exceeds the WBS-10.2 rehearsal, which only contained catalogue rows.
--
-- All identifiers and timestamps are fixed so the source and restored databases
-- can be compared byte-for-byte.

BEGIN;

-- ---------------------------------------------------------------------------
-- Accounts
-- ---------------------------------------------------------------------------
INSERT INTO user_accounts (
    firebase_uid, age, auth_provider, available_equipment, created_at_utc,
    display_name, display_timezone, email, experience_level, height_cm,
    onboarding_completed, primary_goal, updated_at_utc, weight_kg
) VALUES
    ('wbs104-owner-hamza', 22, 'google.com',
     'barbell,dumbbell,cable,machine,bodyweight',
     TIMESTAMPTZ '2026-11-01 09:15:00+00',
     'Hamza Cevikbas', 'Europe/Istanbul', 'hamza.cevikbas@example.test',
     'intermediate', 180.50, TRUE, 'muscle_gain',
     TIMESTAMPTZ '2026-12-08 21:40:00+00', 78.40),
    ('wbs104-friend-elif', 24, 'password',
     'dumbbell,machine,bodyweight',
     TIMESTAMPTZ '2026-11-15 12:00:00+00',
     'Elif Kaya', 'Europe/Istanbul', 'elif.kaya@example.test',
     'beginner', 168.00, TRUE, 'fat_loss',
     TIMESTAMPTZ '2026-12-06 19:10:00+00', 63.20),
    ('wbs104-stranger-mert', 29, 'password',
     'barbell,machine',
     TIMESTAMPTZ '2026-11-20 07:45:00+00',
     'Mert Demir', 'Europe/Istanbul', 'mert.demir@example.test',
     'advanced', 184.00, FALSE, 'strength',
     TIMESTAMPTZ '2026-11-20 07:45:00+00', 92.60);

-- ---------------------------------------------------------------------------
-- Training programs and their versions
-- ---------------------------------------------------------------------------
INSERT INTO training_programs (
    id, owner_uid, name, description, source_template_id,
    current_version_number, current_version_id, is_archived,
    created_at_utc, updated_at_utc, published_version_id
) VALUES
    ('11111111-1111-4111-8111-111111111111', 'wbs104-owner-hamza',
     'Full Body Foundation',
     'Three full-body sessions per week with linear load progression.',
     'full-body-foundation', 2, 'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2', FALSE,
     TIMESTAMPTZ '2026-11-02 10:00:00+00',
     TIMESTAMPTZ '2026-12-01 08:30:00+00',
     'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2'),
    ('22222222-2222-4222-8222-222222222222', 'wbs104-owner-hamza',
     'Upper Lower Strength',
     'Alternating upper- and lower-body strength sessions.',
     'upper-lower-strength', 1, 'a3a3a3a3-a3a3-43a3-83a3-a3a3a3a3a3a3', FALSE,
     TIMESTAMPTZ '2026-11-24 15:20:00+00',
     TIMESTAMPTZ '2026-11-24 15:20:00+00', NULL),
    ('33333333-3333-4333-8333-333333333333', 'wbs104-friend-elif',
     'Imported Full Body Foundation',
     'Imported from Hamza''s public program on 2026-12-04.',
     NULL, 1, 'a4a4a4a4-a4a4-44a4-84a4-a4a4a4a4a4a4', FALSE,
     TIMESTAMPTZ '2026-12-04 12:00:00+00',
     TIMESTAMPTZ '2026-12-04 12:00:00+00', NULL);

INSERT INTO program_versions (
    id, program_id, version_number, name, description, created_at_utc
) VALUES
    ('a1a1a1a1-a1a1-41a1-81a1-a1a1a1a1a1a1', '11111111-1111-4111-8111-111111111111',
     1, 'Full Body Foundation v1', 'Initial template-based plan.',
     TIMESTAMPTZ '2026-11-02 10:00:00+00'),
    ('a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2', '11111111-1111-4111-8111-111111111111',
     2, 'Full Body Foundation v2', 'Increased loads after four weeks.',
     TIMESTAMPTZ '2026-12-01 08:30:00+00'),
    ('a3a3a3a3-a3a3-43a3-83a3-a3a3a3a3a3a3', '22222222-2222-4222-8222-222222222222',
     1, 'Upper Lower Strength v1', 'Four-day upper/lower split.',
     TIMESTAMPTZ '2026-11-24 15:20:00+00'),
    ('a4a4a4a4-a4a4-44a4-84a4-a4a4a4a4a4a4', '33333333-3333-4333-8333-333333333333',
     1, 'Imported Full Body Foundation v1', 'Copy of the public program snapshot.',
     TIMESTAMPTZ '2026-12-04 12:00:00+00');

INSERT INTO program_version_exercises (
    id, program_version_id, exercise_id, display_order,
    target_sets, target_reps, target_load_kg, rest_seconds
) VALUES
    ('b1000000-0000-4000-8000-000000000001', 'a1a1a1a1-a1a1-41a1-81a1-a1a1a1a1a1a1',
     'barbell-back-squat', 1, 5, 5, 80.00, 150),
    ('b1000000-0000-4000-8000-000000000002', 'a1a1a1a1-a1a1-41a1-81a1-a1a1a1a1a1a1',
     'barbell-bench-press', 2, 5, 5, 60.00, 150),
    ('b1000000-0000-4000-8000-000000000003', 'a1a1a1a1-a1a1-41a1-81a1-a1a1a1a1a1a1',
     'barbell-bent-over-row', 3, 4, 8, 50.00, 120),
    ('b1000000-0000-4000-8000-000000000004', 'a1a1a1a1-a1a1-41a1-81a1-a1a1a1a1a1a1',
     'conventional-deadlift', 4, 3, 5, 100.00, 180),
    ('b1000000-0000-4000-8000-000000000005', 'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2',
     'barbell-back-squat', 1, 5, 5, 85.00, 180),
    ('b1000000-0000-4000-8000-000000000006', 'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2',
     'barbell-bench-press', 2, 5, 5, 62.50, 180),
    ('b1000000-0000-4000-8000-000000000007', 'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2',
     'barbell-bent-over-row', 3, 4, 8, 52.50, 120),
    ('b1000000-0000-4000-8000-000000000008', 'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2',
     'conventional-deadlift', 4, 3, 5, 105.00, 180),
    ('b1000000-0000-4000-8000-000000000009', 'a3a3a3a3-a3a3-43a3-83a3-a3a3a3a3a3a3',
     'overhead-barbell-press', 1, 4, 6, 40.00, 150),
    ('b1000000-0000-4000-8000-000000000010', 'a3a3a3a3-a3a3-43a3-83a3-a3a3a3a3a3a3',
     'dumbbell-lateral-raise', 2, 3, 12, 10.00, 90),
    ('b1000000-0000-4000-8000-000000000011', 'a3a3a3a3-a3a3-43a3-83a3-a3a3a3a3a3a3',
     'face-pull', 3, 3, 15, 15.00, 60),
    ('b1000000-0000-4000-8000-000000000012', 'a3a3a3a3-a3a3-43a3-83a3-a3a3a3a3a3a3',
     'pull-up', 4, 3, 8, NULL, 120),
    ('b1000000-0000-4000-8000-000000000013', 'a4a4a4a4-a4a4-44a4-84a4-a4a4a4a4a4a4',
     'leg-press', 1, 4, 10, 120.00, 120),
    ('b1000000-0000-4000-8000-000000000014', 'a4a4a4a4-a4a4-44a4-84a4-a4a4a4a4a4a4',
     'walking-lunge', 2, 3, 12, 20.00, 90),
    ('b1000000-0000-4000-8000-000000000015', 'a4a4a4a4-a4a4-44a4-84a4-a4a4a4a4a4a4',
     'push-up', 3, 3, 15, NULL, 60),
    ('b1000000-0000-4000-8000-000000000016', 'a4a4a4a4-a4a4-44a4-84a4-a4a4a4a4a4a4',
     'hanging-leg-raise', 4, 3, 12, NULL, 60);

-- ---------------------------------------------------------------------------
-- Workout history
-- ---------------------------------------------------------------------------
INSERT INTO workout_records (
    id, owner_uid, performed_at_utc, program_version_id, created_at_utc, updated_at_utc
) VALUES
    ('c1000000-0000-4000-8000-000000000001', 'wbs104-owner-hamza',
     TIMESTAMPTZ '2026-11-20 18:00:00+00', 'a1a1a1a1-a1a1-41a1-81a1-a1a1a1a1a1a1',
     TIMESTAMPTZ '2026-11-20 19:05:00+00', TIMESTAMPTZ '2026-11-20 19:05:00+00'),
    ('c1000000-0000-4000-8000-000000000002', 'wbs104-owner-hamza',
     TIMESTAMPTZ '2026-12-01 18:00:00+00', 'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2',
     TIMESTAMPTZ '2026-12-01 19:10:00+00', TIMESTAMPTZ '2026-12-01 19:10:00+00'),
    ('c1000000-0000-4000-8000-000000000003', 'wbs104-owner-hamza',
     TIMESTAMPTZ '2026-12-03 18:05:00+00', 'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2',
     TIMESTAMPTZ '2026-12-03 19:15:00+00', TIMESTAMPTZ '2026-12-03 19:20:00+00'),
    ('c1000000-0000-4000-8000-000000000004', 'wbs104-friend-elif',
     TIMESTAMPTZ '2026-12-02 17:30:00+00', 'a4a4a4a4-a4a4-44a4-84a4-a4a4a4a4a4a4',
     TIMESTAMPTZ '2026-12-02 18:25:00+00', TIMESTAMPTZ '2026-12-02 18:25:00+00');

INSERT INTO workout_sets (
    id, workout_id, display_order, exercise_id, repetitions, load_kg
) VALUES
    ('d1000000-0000-4000-8000-000000000001', 'c1000000-0000-4000-8000-000000000001', 1, 'barbell-back-squat', 5, 80.00),
    ('d1000000-0000-4000-8000-000000000002', 'c1000000-0000-4000-8000-000000000001', 2, 'barbell-bench-press', 5, 60.00),
    ('d1000000-0000-4000-8000-000000000003', 'c1000000-0000-4000-8000-000000000001', 3, 'barbell-bent-over-row', 8, 50.00),
    ('d1000000-0000-4000-8000-000000000004', 'c1000000-0000-4000-8000-000000000001', 4, 'conventional-deadlift', 5, 100.00),
    ('d1000000-0000-4000-8000-000000000005', 'c1000000-0000-4000-8000-000000000002', 1, 'barbell-back-squat', 5, 85.00),
    ('d1000000-0000-4000-8000-000000000006', 'c1000000-0000-4000-8000-000000000002', 2, 'barbell-bench-press', 5, 62.50),
    ('d1000000-0000-4000-8000-000000000007', 'c1000000-0000-4000-8000-000000000002', 3, 'barbell-bent-over-row', 8, 52.50),
    ('d1000000-0000-4000-8000-000000000008', 'c1000000-0000-4000-8000-000000000002', 4, 'conventional-deadlift', 5, 105.00),
    ('d1000000-0000-4000-8000-000000000009', 'c1000000-0000-4000-8000-000000000003', 1, 'barbell-back-squat', 5, 87.50),
    ('d1000000-0000-4000-8000-000000000010', 'c1000000-0000-4000-8000-000000000003', 2, 'barbell-bench-press', 5, 65.00),
    ('d1000000-0000-4000-8000-000000000011', 'c1000000-0000-4000-8000-000000000003', 3, 'barbell-bent-over-row', 8, 55.00),
    ('d1000000-0000-4000-8000-000000000012', 'c1000000-0000-4000-8000-000000000003', 4, 'conventional-deadlift', 3, 110.00),
    ('d1000000-0000-4000-8000-000000000013', 'c1000000-0000-4000-8000-000000000004', 1, 'leg-press', 10, 120.00),
    ('d1000000-0000-4000-8000-000000000014', 'c1000000-0000-4000-8000-000000000004', 2, 'walking-lunge', 12, 20.00),
    ('d1000000-0000-4000-8000-000000000015', 'c1000000-0000-4000-8000-000000000004', 3, 'push-up', 15, NULL),
    ('d1000000-0000-4000-8000-000000000016', 'c1000000-0000-4000-8000-000000000004', 4, 'hanging-leg-raise', 12, NULL);

-- ---------------------------------------------------------------------------
-- Client sync receipts
-- ---------------------------------------------------------------------------
INSERT INTO workout_sync_operations (
    owner_uid, operation_id, request_hash, workout_id,
    response_status_code, response_json, created_at_utc
) VALUES
    ('wbs104-owner-hamza', 'e1000000-0000-4000-8000-000000000001',
     '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
     'c1000000-0000-4000-8000-000000000001', 201,
     '{"id":"c1000000-0000-4000-8000-000000000001"}',
     TIMESTAMPTZ '2026-11-20 19:05:00+00'),
    ('wbs104-friend-elif', 'e1000000-0000-4000-8000-000000000002',
     '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
     'c1000000-0000-4000-8000-000000000004', 201,
     '{"id":"c1000000-0000-4000-8000-000000000004"}',
     TIMESTAMPTZ '2026-12-02 18:25:00+00');

-- ---------------------------------------------------------------------------
-- Scheduled sessions and joint invitations
-- ---------------------------------------------------------------------------
INSERT INTO scheduled_sessions (
    id, owner_uid, start_at_utc, display_timezone, cancelled_at_utc,
    program_version_id, reminder_lead_minutes, completed_workout_id, reminder_sent_at_utc
) VALUES
    ('f1000000-0000-4000-8000-000000000001', 'wbs104-owner-hamza',
     TIMESTAMPTZ '2026-12-03 18:00:00+00', 'Europe/Istanbul', NULL,
     'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2', 30,
     'c1000000-0000-4000-8000-000000000003',
     TIMESTAMPTZ '2026-12-03 17:30:00+00'),
    ('f1000000-0000-4000-8000-000000000002', 'wbs104-owner-hamza',
     TIMESTAMPTZ '2026-12-12 18:30:00+00', 'Europe/Istanbul',
     TIMESTAMPTZ '2026-12-08 09:15:00+00',
     'a2a2a2a2-a2a2-42a2-82a2-a2a2a2a2a2a2', 60, NULL, NULL);

INSERT INTO joint_workout_invitations (
    id, scheduled_session_id, invitee_uid, status, created_at_utc, responded_at_utc
) VALUES
    ('1a000000-0000-4000-8000-000000000001', 'f1000000-0000-4000-8000-000000000001',
     'wbs104-friend-elif', 'accepted',
     TIMESTAMPTZ '2026-12-02 10:00:00+00', TIMESTAMPTZ '2026-12-02 10:05:00+00'),
    ('1a000000-0000-4000-8000-000000000002', 'f1000000-0000-4000-8000-000000000001',
     'wbs104-stranger-mert', 'declined',
     TIMESTAMPTZ '2026-12-02 10:10:00+00', TIMESTAMPTZ '2026-12-02 10:20:00+00');

-- ---------------------------------------------------------------------------
-- Public program import receipt
-- ---------------------------------------------------------------------------
INSERT INTO program_import_operations (
    owner_uid, idempotency_key, source_program_id, imported_program_id, created_at_utc
) VALUES
    ('wbs104-friend-elif', 'import-2026-12-04-0001',
     '11111111-1111-4111-8111-111111111111',
     '33333333-3333-4333-8333-333333333333',
     TIMESTAMPTZ '2026-12-04 12:00:00+00');

-- ---------------------------------------------------------------------------
-- Transformation photos
-- ---------------------------------------------------------------------------
INSERT INTO transformation_photos (
    owner_uid, pose, slot, taken_at_utc, weight_kg, fat_percent, score, image_bytes
) VALUES
    ('wbs104-owner-hamza', 'front', 0, TIMESTAMPTZ '2026-11-01 07:30:00+00',
     80.20, 18.50, 74, decode('89504e470d0a1a0a0000000d49484452', 'hex')),
    ('wbs104-owner-hamza', 'side', 0, TIMESTAMPTZ '2026-11-01 07:32:00+00',
     80.20, 18.50, 71, decode('89504e470d0a1a0a0000000d49484452', 'hex')),
    ('wbs104-owner-hamza', 'front', 1, TIMESTAMPTZ '2026-12-01 07:30:00+00',
     78.40, 17.20, 79, decode('89504e470d0a1a0a0000000d49484452', 'hex')),
    ('wbs104-friend-elif', 'front', 0, TIMESTAMPTZ '2026-11-15 08:00:00+00',
     64.10, 27.80, 58, decode('89504e470d0a1a0a0000000d49484452', 'hex'));

-- ---------------------------------------------------------------------------
-- Friendships and private workout summaries
-- ---------------------------------------------------------------------------
INSERT INTO friend_connections (
    id, first_uid, second_uid, requested_by_first, status, requested_at_utc
) VALUES
    ('2a000000-0000-4000-8000-000000000001', 'wbs104-friend-elif',
     'wbs104-owner-hamza', FALSE, 'Accepted',
     TIMESTAMPTZ '2026-12-01 09:00:00+00'),
    ('2a000000-0000-4000-8000-000000000002', 'wbs104-owner-hamza',
     'wbs104-stranger-mert', TRUE, 'Pending',
     TIMESTAMPTZ '2026-12-09 08:00:00+00');

INSERT INTO workout_shares (
    id, workout_id, friend_connection_id, recipient_uid, shared_at_utc, revoked_at_utc
) VALUES
    ('2b000000-0000-4000-8000-000000000001', 'c1000000-0000-4000-8000-000000000003',
     '2a000000-0000-4000-8000-000000000001', 'wbs104-friend-elif',
     TIMESTAMPTZ '2026-12-04 19:30:00+00', NULL),
    ('2b000000-0000-4000-8000-000000000002', 'c1000000-0000-4000-8000-000000000001',
     '2a000000-0000-4000-8000-000000000001', 'wbs104-friend-elif',
     TIMESTAMPTZ '2026-12-02 19:30:00+00', TIMESTAMPTZ '2026-12-08 10:00:00+00');

-- ---------------------------------------------------------------------------
-- AI coach conversations
-- ---------------------------------------------------------------------------
INSERT INTO coach_conversations (
    id, owner_uid, created_at_utc, updated_at_utc
) VALUES
    ('3a000000-0000-4000-8000-000000000001', 'wbs104-owner-hamza',
     TIMESTAMPTZ '2026-12-05 09:00:00+00', TIMESTAMPTZ '2026-12-05 09:05:00+00'),
    ('3a000000-0000-4000-8000-000000000002', 'wbs104-friend-elif',
     TIMESTAMPTZ '2026-12-06 18:00:00+00', TIMESTAMPTZ '2026-12-06 18:00:00+00');

INSERT INTO coach_messages (
    id, conversation_id, role, text, created_at_utc, image_bytes, image_mime_type
) VALUES
    ('4a000000-0000-4000-8000-000000000001', '3a000000-0000-4000-8000-000000000001',
     'user', 'How should I progress my squat next week?',
     TIMESTAMPTZ '2026-12-05 09:00:00+00', NULL, NULL),
    ('4a000000-0000-4000-8000-000000000002', '3a000000-0000-4000-8000-000000000001',
     'assistant',
     'Add 2.5 kg if all five reps felt solid and your depth stayed consistent.',
     TIMESTAMPTZ '2026-12-05 09:01:00+00', NULL, NULL),
    ('4a000000-0000-4000-8000-000000000003', '3a000000-0000-4000-8000-000000000001',
     'user', 'Here is my last set.',
     TIMESTAMPTZ '2026-12-05 09:03:00+00',
     decode('ffd8ffe000104a46494600010100000100010000', 'hex'), 'image/jpeg'),
    ('4a000000-0000-4000-8000-000000000004', '3a000000-0000-4000-8000-000000000001',
     'assistant',
     'Your depth looks consistent. Keep the same load for one more session before adding weight.',
     TIMESTAMPTZ '2026-12-05 09:05:00+00', NULL, NULL),
    ('4a000000-0000-4000-8000-000000000005', '3a000000-0000-4000-8000-000000000002',
     'user', 'Can I train legs twice a week?',
     TIMESTAMPTZ '2026-12-06 18:00:00+00', NULL, NULL);

-- ---------------------------------------------------------------------------
-- Device tokens
-- ---------------------------------------------------------------------------
INSERT INTO device_tokens (
    id, token, owner_uid, platform, created_at_utc, updated_at_utc
) VALUES
    ('5a000000-0000-4000-8000-000000000001', 'fcm-wbs104-owner-android-001',
     'wbs104-owner-hamza', 'android',
     TIMESTAMPTZ '2026-11-20 06:00:00+00', TIMESTAMPTZ '2026-12-08 21:30:00+00'),
    ('5a000000-0000-4000-8000-000000000002', 'fcm-wbs104-owner-android-002',
     'wbs104-owner-hamza', 'android',
     TIMESTAMPTZ '2026-11-28 19:00:00+00', TIMESTAMPTZ '2026-12-07 20:15:00+00'),
    ('5a000000-0000-4000-8000-000000000003', 'fcm-wbs104-friend-android-001',
     'wbs104-friend-elif', 'android',
     TIMESTAMPTZ '2026-11-15 12:05:00+00', TIMESTAMPTZ '2026-12-06 19:10:00+00');

COMMIT;

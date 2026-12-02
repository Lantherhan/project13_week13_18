CREATE DATABASE IF NOT EXISTS faculty_consultation_scheduler
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE faculty_consultation_scheduler;

CREATE TABLE IF NOT EXISTS users (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(120) NOT NULL,
  email VARCHAR(254) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('student', 'faculty', 'staff') NOT NULL DEFAULT 'student',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS consultation_slots (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  faculty_id BIGINT UNSIGNED NOT NULL,
  starts_at DATETIME NOT NULL,
  ends_at DATETIME NOT NULL,
  status ENUM('available', 'booked') NOT NULL DEFAULT 'available',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_slots_faculty FOREIGN KEY (faculty_id) REFERENCES users(id),
  CONSTRAINT chk_slot_times CHECK (ends_at > starts_at),
  INDEX idx_slots_faculty_start (faculty_id, starts_at),
  INDEX idx_slots_status_start (status, starts_at)
);

CREATE TABLE IF NOT EXISTS appointments (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  slot_id BIGINT UNSIGNED NOT NULL,
  student_id BIGINT UNSIGNED NOT NULL,
  topic VARCHAR(240) NOT NULL,
  status ENUM('confirmed', 'cancelled', 'completed') NOT NULL DEFAULT 'confirmed',
  active_slot_id BIGINT UNSIGNED
    GENERATED ALWAYS AS (IF(status = 'confirmed', slot_id, NULL)) STORED,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_appointments_slot FOREIGN KEY (slot_id) REFERENCES consultation_slots(id),
  CONSTRAINT fk_appointments_student FOREIGN KEY (student_id) REFERENCES users(id),
  UNIQUE KEY uq_active_slot (active_slot_id),
  INDEX idx_appointments_student (student_id, status)
);

CREATE TABLE IF NOT EXISTS waitlist (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  slot_id BIGINT UNSIGNED NOT NULL,
  student_id BIGINT UNSIGNED NOT NULL,
  topic VARCHAR(240) NOT NULL,
  status ENUM('waiting', 'promoted', 'cancelled') NOT NULL DEFAULT 'waiting',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_waitlist_slot FOREIGN KEY (slot_id) REFERENCES consultation_slots(id),
  CONSTRAINT fk_waitlist_student FOREIGN KEY (student_id) REFERENCES users(id),
  UNIQUE KEY uq_waitlist_student_slot (slot_id, student_id, status),
  INDEX idx_waitlist_queue (slot_id, status, created_at)
);

CREATE TABLE IF NOT EXISTS reminders (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  appointment_id BIGINT UNSIGNED NOT NULL,
  scheduled_at DATETIME NOT NULL,
  status ENUM('pending', 'sent', 'cancelled') NOT NULL DEFAULT 'pending',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_reminders_appointment FOREIGN KEY (appointment_id) REFERENCES appointments(id),
  INDEX idx_reminders_due (status, scheduled_at)
);

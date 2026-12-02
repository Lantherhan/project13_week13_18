const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { rateLimit } = require('express-rate-limit');

const allowedRoles = new Set(['student', 'faculty', 'staff']);

function createApp({ pool, env = process.env }) {
  const app = express();
  const jwtSecret = env.JWT_SECRET;
  if (!jwtSecret || jwtSecret.length < 32) {
    throw new Error('JWT_SECRET must contain at least 32 characters.');
  }

  app.disable('x-powered-by');
  app.use(helmet());
  app.use(cors({ origin: env.FRONTEND_ORIGIN || 'http://localhost:5000' }));
  app.use(express.json({ limit: '16kb' }));
  app.use('/api/auth', rateLimit({ windowMs: 15 * 60 * 1000, limit: 20 }));

  // Health and account creation/sign-in are public; all remaining API routes need a token.
  app.get('/api/health', async (_req, res) => {
    try {
      await pool.query('SELECT 1');
      res.json({ status: 'ok', database: 'connected' });
    } catch (error) {
      console.error('Database health check failed:', error.code || error.message);
      res.status(503).json({ status: 'unavailable', database: 'disconnected' });
    }
  });

  app.post('/api/auth/register', async (req, res, next) => {
    const { name, email, password } = req.body || {};
    if (
      typeof name !== 'string' || name.trim().length < 2 || name.trim().length > 120 ||
      typeof email !== 'string' || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ||
      typeof password !== 'string' || password.length < 12 || password.length > 128
    ) {
      return res.status(400).json({
        error: 'Provide a name, valid email, and password between 12 and 128 characters.',
      });
    }

    try {
      const passwordHash = await bcrypt.hash(password, 12);
      const [result] = await pool.execute(
        'INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
        [name.trim(), email.trim().toLowerCase(), passwordHash, 'student'],
      );
      return res.status(201).json({ id: result.insertId, role: 'student' });
    } catch (error) {
      if (error.code === 'ER_DUP_ENTRY') {
        return res.status(409).json({ error: 'An account already uses that email.' });
      }
      return next(error);
    }
  });

  app.post('/api/auth/login', async (req, res, next) => {
    const { email, password } = req.body || {};
    if (typeof email !== 'string' || typeof password !== 'string') {
      return res.status(400).json({ error: 'Email and password are required.' });
    }

    try {
      const [users] = await pool.execute(
        'SELECT id, name, email, password_hash, role FROM users WHERE email = ? LIMIT 1',
        [email.trim().toLowerCase()],
      );
      const user = users[0];
      if (!user || !(await bcrypt.compare(password, user.password_hash))) {
        return res.status(401).json({ error: 'Email or password is incorrect.' });
      }

      const token = jwt.sign(
        { sub: String(user.id), role: user.role },
        jwtSecret,
        { expiresIn: '2h', issuer: 'faculty-consultation-scheduler' },
      );
      return res.json({
        token,
        user: { id: user.id, name: user.name, email: user.email, role: user.role },
      });
    } catch (error) {
      return next(error);
    }
  });

  app.use('/api', (req, res, next) => {
    const authorization = req.get('authorization') || '';
    const [scheme, token] = authorization.split(' ');
    if (scheme !== 'Bearer' || !token) {
      return res.status(401).json({ error: 'Authentication is required.' });
    }

    try {
      req.user = jwt.verify(token, jwtSecret, {
        issuer: 'faculty-consultation-scheduler',
      });
      if (!allowedRoles.has(req.user.role)) {
        return res.status(403).json({ error: 'Account role is not permitted.' });
      }
      return next();
    } catch (_error) {
      return res.status(401).json({ error: 'Authentication token is invalid or expired.' });
    }
  });

  app.get('/api/slots', async (_req, res, next) => {
    try {
      const [rows] = await pool.execute(
        `SELECT s.id, s.starts_at AS startsAt, s.ends_at AS endsAt,
                s.status, u.name AS facultyName
         FROM consultation_slots s
         JOIN users u ON u.id = s.faculty_id
         WHERE s.starts_at >= UTC_TIMESTAMP()
         ORDER BY s.starts_at LIMIT 100`,
      );
      return res.json(rows);
    } catch (error) {
      return next(error);
    }
  });

  app.post('/api/slots', requireRole('faculty'), async (req, res, next) => {
    const { startsAt, endsAt } = req.body || {};
    const start = Date.parse(startsAt);
    const end = Date.parse(endsAt);
    const duration = end - start;
    if (
      !Number.isFinite(start) || !Number.isFinite(end) ||
      duration < 15 * 60 * 1000 || duration > 2 * 60 * 60 * 1000 ||
      start <= Date.now()
    ) {
      return res.status(400).json({
        error: 'Provide a future slot between 15 minutes and two hours long.',
      });
    }

    let connection;
    try {
      connection = await pool.getConnection();
      // Serialize slot publishing by faculty before checking for overlaps.
      await connection.beginTransaction();
      await connection.execute('SELECT id FROM users WHERE id = ? FOR UPDATE', [
        Number(req.user.sub),
      ]);
      const [overlaps] = await connection.execute(
        `SELECT id FROM consultation_slots
         WHERE faculty_id = ? AND starts_at < ? AND ends_at > ? LIMIT 1`,
        [Number(req.user.sub), new Date(end), new Date(start)],
      );
      if (overlaps.length) {
        await connection.rollback();
        return res.status(409).json({ error: 'This overlaps another published faculty slot.' });
      }
      const [result] = await connection.execute(
        'INSERT INTO consultation_slots (faculty_id, starts_at, ends_at) VALUES (?, ?, ?)',
        [Number(req.user.sub), new Date(start), new Date(end)],
      );
      await connection.commit();
      return res.status(201).json({ id: result.insertId });
    } catch (error) {
      if (connection) await connection.rollback();
      return next(error);
    } finally {
      if (connection) connection.release();
    }
  });

  app.get('/api/appointments', async (req, res, next) => {
    try {
      const [rows] = await pool.execute(
        `SELECT a.id, a.topic, a.status, s.starts_at AS startsAt,
                s.ends_at AS endsAt, u.name AS facultyName
         FROM appointments a
         JOIN consultation_slots s ON s.id = a.slot_id
         JOIN users u ON u.id = s.faculty_id
         WHERE a.status = 'confirmed' AND s.starts_at >= UTC_TIMESTAMP()
           AND (? = 'staff' OR a.student_id = ? OR s.faculty_id = ?)
         ORDER BY s.starts_at LIMIT 100`,
        [req.user.role, Number(req.user.sub), Number(req.user.sub)],
      );
      return res.json(rows);
    } catch (error) {
      return next(error);
    }
  });

  app.post('/api/appointments', requireRole('student'), async (req, res, next) => {
    const { slotId, topic } = req.body || {};
    if (!Number.isSafeInteger(Number(slotId)) || Number(slotId) < 1 ||
        typeof topic !== 'string' || topic.trim().length < 3 || topic.trim().length > 240) {
      return res.status(400).json({ error: 'Provide a valid slot and consultation topic.' });
    }

    let connection;
    try {
      connection = await pool.getConnection();
      // Locking the slot prevents concurrent students from booking it twice.
      // The appointment, slot state, and reminder are committed as one operation.
      await connection.beginTransaction();
      await connection.execute('SELECT id FROM users WHERE id = ? FOR UPDATE', [
        Number(req.user.sub),
      ]);
      const [slots] = await connection.execute(
        'SELECT id, status, starts_at, ends_at FROM consultation_slots WHERE id = ? FOR UPDATE',
        [Number(slotId)],
      );
      const slot = slots[0];
      if (!slot) {
        await connection.rollback();
        return res.status(404).json({ error: 'The selected slot was not found.' });
      }
      if (slot.status !== 'available') {
        await connection.rollback();
        return res.status(409).json({ error: 'The selected slot is no longer available.' });
      }

      const [overlaps] = await connection.execute(
        `SELECT a.id FROM appointments a
         JOIN consultation_slots booked_slot ON booked_slot.id = a.slot_id
         WHERE a.student_id = ? AND a.status = 'confirmed'
           AND booked_slot.starts_at < ? AND booked_slot.ends_at > ?
         LIMIT 1`,
        [Number(req.user.sub), slot.ends_at, slot.starts_at],
      );
      if (overlaps.length) {
        await connection.rollback();
        return res.status(409).json({ error: 'This conflicts with another confirmed consultation.' });
      }

      const [result] = await connection.execute(
        'INSERT INTO appointments (slot_id, student_id, topic) VALUES (?, ?, ?)',
        [Number(slotId), Number(req.user.sub), topic.trim()],
      );
      await connection.execute(
        "UPDATE consultation_slots SET status = 'booked' WHERE id = ?",
        [Number(slotId)],
      );
      await connection.execute(
        `INSERT INTO reminders (appointment_id, scheduled_at)
         SELECT ?, GREATEST(DATE_SUB(starts_at, INTERVAL 24 HOUR), UTC_TIMESTAMP())
         FROM consultation_slots WHERE id = ?`,
        [result.insertId, Number(slotId)],
      );
      await connection.commit();
      return res.status(201).json({ id: result.insertId, status: 'confirmed' });
    } catch (error) {
      if (connection) await connection.rollback();
      return next(error);
    } finally {
      if (connection) connection.release();
    }
  });

  app.post('/api/appointments/:id/cancel', async (req, res, next) => {
    const appointmentId = Number(req.params.id);
    if (!Number.isSafeInteger(appointmentId) || appointmentId < 1) {
      return res.status(400).json({ error: 'Appointment id is invalid.' });
    }
    let connection;
    try {
      connection = await pool.getConnection();
      // Cancellation and any wait-list promotion must leave the slot consistent.
      await connection.beginTransaction();
      const [rows] = await connection.execute(
        `SELECT a.id, a.student_id, a.slot_id, a.status
         FROM appointments a
         JOIN consultation_slots s ON s.id = a.slot_id
         WHERE a.id = ? AND (a.student_id = ? OR s.faculty_id = ? OR ? = 'staff')
         FOR UPDATE`,
        [appointmentId, Number(req.user.sub), Number(req.user.sub), req.user.role],
      );
      const appointment = rows[0];
      if (!appointment) {
        await connection.rollback();
        return res.status(404).json({ error: 'Appointment was not found.' });
      }
      if (appointment.status !== 'confirmed') {
        await connection.rollback();
        return res.status(409).json({ error: 'Only confirmed appointments can be cancelled.' });
      }

      await connection.execute(
        "UPDATE appointments SET status = 'cancelled' WHERE id = ?",
        [appointmentId],
      );
      await connection.execute(
        "UPDATE reminders SET status = 'cancelled' WHERE appointment_id = ? AND status = 'pending'",
        [appointmentId],
      );
      const [waiting] = await connection.execute(
        `SELECT id, student_id, topic FROM waitlist
         WHERE slot_id = ? AND status = 'waiting'
         ORDER BY created_at, id LIMIT 1 FOR UPDATE`,
        [appointment.slot_id],
      );
      if (waiting[0]) {
        const [promoted] = await connection.execute(
          `INSERT INTO appointments (slot_id, student_id, topic)
           VALUES (?, ?, ?)`,
          [appointment.slot_id, waiting[0].student_id, waiting[0].topic],
        );
        await connection.execute(
          "UPDATE waitlist SET status = 'promoted' WHERE id = ?",
          [waiting[0].id],
        );
        await connection.execute(
          `INSERT INTO reminders (appointment_id, scheduled_at)
           SELECT ?, GREATEST(DATE_SUB(starts_at, INTERVAL 24 HOUR), UTC_TIMESTAMP())
           FROM consultation_slots WHERE id = ?`,
          [promoted.insertId, appointment.slot_id],
        );
      } else {
        await connection.execute(
          "UPDATE consultation_slots SET status = 'available' WHERE id = ?",
          [appointment.slot_id],
        );
      }
      await connection.commit();
      return res.json({ status: 'cancelled', waitlistPromoted: waiting.length > 0 });
    } catch (error) {
      if (connection) await connection.rollback();
      return next(error);
    } finally {
      if (connection) connection.release();
    }
  });

  app.post('/api/waitlist', requireRole('student'), async (req, res, next) => {
    const { slotId, topic } = req.body || {};
    if (!Number.isSafeInteger(Number(slotId)) || Number(slotId) < 1 ||
        typeof topic !== 'string' || topic.trim().length < 3 || topic.trim().length > 240) {
      return res.status(400).json({ error: 'Provide a valid slot and consultation topic.' });
    }
    let connection;
    try {
      connection = await pool.getConnection();
      await connection.beginTransaction();
      const [slots] = await connection.execute(
        "SELECT id FROM consultation_slots WHERE id = ? AND status = 'booked' FOR UPDATE",
        [Number(slotId)],
      );
      if (!slots.length) {
        await connection.rollback();
        return res.status(409).json({ error: 'Wait-list requests require a booked slot.' });
      }
      const [result] = await connection.execute(
        `INSERT INTO waitlist (slot_id, student_id, topic)
         VALUES (?, ?, ?)`,
        [Number(slotId), Number(req.user.sub), topic.trim()],
      );
      await connection.commit();
      return res.status(201).json({ id: result.insertId, status: 'waiting' });
    } catch (error) {
      if (connection) await connection.rollback();
      if (error.code === 'ER_DUP_ENTRY') {
        return res.status(409).json({ error: 'You are already waiting for this slot.' });
      }
      return next(error);
    } finally {
      if (connection) connection.release();
    }
  });

  app.use((error, _req, res, _next) => {
    console.error('Request failed:', error.code || error.message);
    if (res.headersSent) return;
    return res.status(500).json({ error: 'The request could not be completed.' });
  });

  return app;
}

function requireRole(...roles) {
  return (req, res, next) => {
    if (!roles.includes(req.user.role)) {
      return res.status(403).json({ error: 'This action is not permitted for your role.' });
    }
    return next();
  };
}

module.exports = { createApp };

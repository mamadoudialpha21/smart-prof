/// Une version du schéma SQLite.
class Migration {
  const Migration(this.version, this.statements);

  final int version;
  final List<String> statements;
}

/// Historique du schéma. Règle : ne JAMAIS modifier une migration déjà
/// publiée ; ajouter une nouvelle entrée pour tout changement, afin de
/// conserver les données des utilisateurs lors des mises à jour.
///
/// Compatibilité : Android 7 embarque SQLite 3.9. Éviter `ON CONFLICT ... DO`,
/// `RETURNING`, les fonctions de fenêtre, `DROP COLUMN`, `RENAME COLUMN`,
/// `VACUUM INTO` et JSON (un test vérifie ces mots).
const appMigrations = <Migration>[
  // Version 1 (étape 2) : classes.
  Migration(1, [
    '''
    CREATE TABLE classrooms (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL CHECK (length(trim(name)) > 0),
      name_key TEXT NOT NULL,
      level TEXT NOT NULL CHECK (length(trim(level)) > 0),
      school_year TEXT NOT NULL CHECK (length(school_year) = 9),
      capacity INTEGER CHECK (capacity IS NULL OR (capacity BETWEEN 1 AND 500)),
      description TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE (name_key, school_year)
    )
    ''',
    'CREATE INDEX idx_classrooms_school_year ON classrooms (school_year)',
  ]),
  // Version 2 (étape 3) : élèves et parcours scolaire.
  Migration(2, [
    '''
    CREATE TABLE students (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      matricule TEXT NOT NULL CHECK (length(trim(matricule)) > 0),
      matricule_key TEXT NOT NULL UNIQUE,
      last_name TEXT NOT NULL CHECK (length(trim(last_name)) > 0),
      first_name TEXT NOT NULL CHECK (length(trim(first_name)) > 0),
      name_key TEXT NOT NULL,
      sex TEXT NOT NULL CHECK (sex IN ('M', 'F')),
      birth_date TEXT CHECK (birth_date IS NULL OR length(birth_date) = 10),
      parent_name TEXT,
      parent_phone TEXT,
      address TEXT,
      photo TEXT,
      classroom_id INTEGER NOT NULL
        REFERENCES classrooms (id) ON DELETE CASCADE,
      archived_at TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_students_classroom ON students (classroom_id)',
    'CREATE INDEX idx_students_name ON students (name_key)',
    // Les libellés sont copiés : l'historique reste lisible même si une
    // classe est supprimée plus tard.
    '''
    CREATE TABLE student_transfers (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      student_id INTEGER NOT NULL REFERENCES students (id) ON DELETE CASCADE,
      from_label TEXT,
      to_label TEXT NOT NULL,
      moved_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_transfers_student ON student_transfers (student_id)',
  ]),
  // Version 3 (étape 4) : présences.
  Migration(3, [
    '''
    CREATE TABLE attendance_records (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      classroom_id INTEGER NOT NULL
        REFERENCES classrooms (id) ON DELETE CASCADE,
      student_id INTEGER NOT NULL REFERENCES students (id) ON DELETE CASCADE,
      date TEXT NOT NULL CHECK (length(date) = 10),
      session INTEGER NOT NULL DEFAULT 1 CHECK (session BETWEEN 1 AND 10),
      status TEXT NOT NULL
        CHECK (status IN ('present', 'absent', 'late', 'excused')),
      reason TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE (student_id, classroom_id, date, session)
    )
    ''',
    'CREATE INDEX idx_attendance_class_date ON attendance_records (classroom_id, date)',
    'CREATE INDEX idx_attendance_student_date ON attendance_records (student_id, date)',
  ]),

  // Version 4 (étapes 5-6) : matières, évaluations et notes.
  // Une note absente n'a pas de ligne : elle n'est jamais enregistrée comme 0.
  Migration(4, [
    '''
    CREATE TABLE subjects (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      classroom_id INTEGER NOT NULL
        REFERENCES classrooms (id) ON DELETE CASCADE,
      name TEXT NOT NULL CHECK (length(trim(name)) > 0),
      name_key TEXT NOT NULL,
      coefficient REAL NOT NULL CHECK (coefficient > 0 AND coefficient <= 100),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE (classroom_id, name_key)
    )
    ''',
    '''
    CREATE TABLE evaluations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      subject_id INTEGER NOT NULL REFERENCES subjects (id) ON DELETE CASCADE,
      title TEXT NOT NULL CHECK (length(trim(title)) > 0),
      kind TEXT NOT NULL CHECK (
        kind IN ('devoir', 'interrogation', 'composition', 'examen', 'tp',
                 'oral', 'autre')
      ),
      date TEXT NOT NULL CHECK (length(date) = 10),
      trimester INTEGER NOT NULL CHECK (trimester BETWEEN 1 AND 3),
      max_score REAL NOT NULL CHECK (max_score > 0 AND max_score <= 1000),
      coefficient REAL NOT NULL CHECK (coefficient > 0 AND coefficient <= 100),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_evaluations_subject ON evaluations (subject_id, date)',
    '''
    CREATE TABLE grades (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      evaluation_id INTEGER NOT NULL
        REFERENCES evaluations (id) ON DELETE CASCADE,
      student_id INTEGER NOT NULL REFERENCES students (id) ON DELETE CASCADE,
      score REAL NOT NULL CHECK (score >= 0),
      comment TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE (evaluation_id, student_id)
    )
    ''',
    'CREATE INDEX idx_grades_student ON grades (student_id)',
  ]),
  // Version 5 (étape 7) : emploi du temps et calendrier. Les heures sont des
  // minutes depuis minuit (08:30 = 510) ; weekday suit DateTime.weekday
  // (1 = lundi ... 7 = dimanche).
  Migration(5, [
    '''
    CREATE TABLE lessons (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      classroom_id INTEGER NOT NULL
        REFERENCES classrooms (id) ON DELETE CASCADE,
      title TEXT NOT NULL CHECK (length(trim(title)) > 0),
      weekday INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),
      start_minutes INTEGER NOT NULL CHECK (start_minutes BETWEEN 0 AND 1439),
      end_minutes INTEGER NOT NULL CHECK (end_minutes BETWEEN 1 AND 1440),
      room TEXT,
      note TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK (end_minutes > start_minutes)
    )
    ''',
    'CREATE INDEX idx_lessons_week ON lessons (weekday, start_minutes)',
    '''
    CREATE TABLE calendar_events (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL CHECK (length(trim(title)) > 0),
      category TEXT NOT NULL CHECK (
        category IN ('reunion', 'examen', 'conge', 'sortie', 'autre')
      ),
      start_date TEXT NOT NULL CHECK (length(start_date) = 10),
      end_date TEXT NOT NULL CHECK (length(end_date) = 10),
      start_minutes INTEGER,
      end_minutes INTEGER,
      classroom_id INTEGER REFERENCES classrooms (id) ON DELETE CASCADE,
      description TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK (end_date >= start_date),
      CHECK ((start_minutes IS NULL) = (end_minutes IS NULL)),
      CHECK (
        start_minutes IS NULL OR (
          start_minutes BETWEEN 0 AND 1439
          AND end_minutes BETWEEN 1 AND 1440
          AND end_minutes > start_minutes
          AND end_date = start_date
        )
      )
    )
    ''',
    'CREATE INDEX idx_events_dates ON calendar_events (start_date, end_date)',
  ]),
];

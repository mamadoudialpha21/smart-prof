/// Une version du schéma SQLite.
class Migration {
  const Migration(this.version, this.statements);

  final int version;
  final List<String> statements;
}

/// Historique du schéma. Règle : ne JAMAIS modifier une migration déjà
/// publiée ; ajouter une nouvelle entrée pour tout changement, afin de
/// conserver les données des utilisateurs lors des mises à jour.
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
];
